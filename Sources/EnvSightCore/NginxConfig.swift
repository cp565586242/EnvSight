import Foundation

// MARK: - 模型

public enum NginxLocationKind: String, Codable, Hashable, Sendable {
    case root
    case alias
    case proxy
    case other

    public var title: String {
        switch self {
        case .root: return "静态目录 root"
        case .alias: return "静态目录 alias"
        case .proxy: return "反向代理"
        case .other: return "自定义"
        }
    }
}

public struct NginxLocation: Codable, Hashable, Identifiable, Sendable {
    public var path: String
    public var kind: NginxLocationKind
    public var target: String?
    public var indexFile: String?

    public var id: String { "\(path)|\(kind.rawValue)|\(target ?? "")" }

    public init(path: String, kind: NginxLocationKind, target: String? = nil, indexFile: String? = nil) {
        self.path = path
        self.kind = kind
        self.target = target
        self.indexFile = indexFile
    }

    public var summary: String {
        guard let target, !target.isEmpty else { return path }
        return "\(path) → \(target)"
    }
}

/// 一条 listen 指令。
public struct NginxListen: Codable, Hashable, Sendable {
    public var raw: String
    /// 显式绑定的主机/地址（不含 IPv6 方括号）；nil 表示只写了端口或通配。
    public var address: String?
    public var port: Int?
    public var isSSL: Bool
    public var isUnix: Bool
    /// 带 quic 参数的监听是 UDP/HTTP3 监听，不能当作普通 HTTP/HTTPS 地址打开。
    public var isQUIC: Bool

    public init(raw: String, address: String? = nil, port: Int? = nil, isSSL: Bool = false, isUnix: Bool = false, isQUIC: Bool = false) {
        self.raw = raw
        self.address = address
        self.port = port
        self.isSSL = isSSL
        self.isUnix = isUnix
        self.isQUIC = isQUIC
    }
}

/// nginx.conf 中一个 server { ... } 块对应的“项目”。
public struct NginxProject: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var sourceFile: String
    public var startLine: Int
    public var endLine: Int
    /// server 关键字到结束花括号在 sourceFile 中的 UTF-16 偏移范围，用于精确替换/删除。
    public var startOffset: Int
    public var endOffset: Int
    public var serverNames: [String]
    public var listens: [NginxListen]
    public var listenPorts: [Int]
    public var hasSSL: Bool
    public var locations: [NginxLocation]
    /// 去掉公共缩进后的 server 块原文（用于展示与编辑）。
    public var rawText: String

    public init(
        id: String,
        sourceFile: String,
        startLine: Int,
        endLine: Int,
        startOffset: Int = 0,
        endOffset: Int = 0,
        serverNames: [String],
        listens: [NginxListen] = [],
        listenPorts: [Int]? = nil,
        hasSSL: Bool,
        locations: [NginxLocation],
        rawText: String
    ) {
        self.id = id
        self.sourceFile = sourceFile
        self.startLine = startLine
        self.endLine = endLine
        self.startOffset = startOffset
        self.endOffset = endOffset
        self.serverNames = serverNames
        self.listens = listens
        if let listenPorts {
            self.listenPorts = listenPorts
        } else {
            var ports: [Int] = []
            for listen in listens where !listen.isUnix {
                if let port = listen.port, !ports.contains(port) { ports.append(port) }
            }
            self.listenPorts = ports
        }
        self.hasSSL = hasSSL
        self.locations = locations
        self.rawText = rawText
    }

    public var portText: String {
        if listenPorts.isEmpty {
            if !listens.isEmpty && listens.allSatisfy({ $0.isUnix }) { return "Unix socket" }
            let fallback = hasSSL ? 443 : 80
            return "\(fallback)"
        }
        return listenPorts.map(String.init).joined(separator: " / ")
    }

    /// 实际生效的 listen 列表（兼容手写构造只填了 listenPorts 的情况）。
    private var effectiveListens: [NginxListen]? {
        if !listens.isEmpty {
            let tcp = listens.filter { !$0.isUnix && !$0.isQUIC && $0.port != nil }
            return tcp.isEmpty ? nil : tcp
        }
        if !listenPorts.isEmpty {
            return listenPorts.map { port in
                NginxListen(raw: "\(port)", address: nil, port: port, isSSL: hasSSL && port == 443, isUnix: false)
            }
        }
        if hasSSL {
            return [NginxListen(raw: "443", address: nil, port: 443, isSSL: true, isUnix: false)]
        }
        return nil
    }

    private var concreteServerName: String? {
        serverNames.first { name in
            let trimmed = name.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty, trimmed != "_" else { return false }
            guard !trimmed.contains("*"), !trimmed.hasPrefix("~"), !trimmed.hasPrefix(".") else { return false }
            return trimmed.range(of: #"^[A-Za-z0-9.-]+$"#, options: .regularExpression) != nil
        }
    }

    public var displayName: String {
        let ports = portText
        if serverNames.contains(where: { $0.lowercased() == "localhost" }) {
            return "localhost:\(ports)"
        }
        if let name = concreteServerName {
            return "\(name):\(ports)"
        }
        return "端口 \(ports)"
    }

    /// 点击“在浏览器打开”时访问的地址；仅监听 Unix socket 时返回 nil。
    public var browserURLString: String? {
        let candidates: [NginxListen]
        if let effective = effectiveListens {
            candidates = effective
        } else if !listens.isEmpty {
            // 只有 Unix socket 监听（或 listen 全是无效端口）
            return nil
        } else {
            // 没有 listen 指令时 nginx 默认监听 80
            candidates = [NginxListen(raw: "80", address: nil, port: 80, isSSL: false, isUnix: false)]
        }
        // 同时监听 80 与 443 时优先 http 监听；只有 SSL 监听时才用 https
        let chosen = candidates.first(where: { !$0.isSSL }) ?? candidates[0]
        let port = chosen.port ?? 80
        let useSSL = chosen.isSSL || (hasSSL && port == 443)
        let scheme = useSSL ? "https" : "http"
        let host = browserHost(for: chosen)
        let isDefaultPort = (!useSSL && port == 80) || (useSSL && port == 443)
        return isDefaultPort ? "\(scheme)://\(host)/" : "\(scheme)://\(host):\(port)/"
    }

    private func browserHost(for listen: NginxListen) -> String {
        // 显式绑定了具体地址（非通配、非回环）时直接访问该地址，避免连到 localhost 打不开
        if let rawAddress = listen.address, !rawAddress.isEmpty {
            let lowered = rawAddress.lowercased()
            let wildcards: Set<String> = ["*", "0.0.0.0", "::", "[::]"]
            if !wildcards.contains(lowered) {
                if lowered == "127.0.0.1" || lowered == "::1" || lowered == "[::1]" || lowered == "localhost" {
                    return "localhost"
                }
                if rawAddress.contains(":") {
                    return "[\(rawAddress)]"
                }
                return rawAddress
            }
        }
        if serverNames.contains(where: { $0.lowercased() == "localhost" }) {
            return "localhost"
        }
        if let name = concreteServerName {
            return name
        }
        return "localhost"
    }

    public var lineSummary: String {
        startLine == endLine ? "第 \(startLine) 行" : "第 \(startLine)–\(endLine) 行"
    }

    public var locationSummaryLines: [String] {
        locations.map { location in
            switch location.kind {
            case .proxy:
                return "\(location.path) → \(location.kind.title) \(location.target ?? "")"
            case .root, .alias:
                return "\(location.path) → \(location.target ?? "")"
            case .other:
                return location.path
            }
        }
    }
}

/// 扫描得到、写入快照的 Nginx 配置概况。
public struct NginxInfo: Codable, Hashable, Sendable {
    public var binaryPath: String?
    public var configPath: String?
    public var configExists: Bool
    public var isRunning: Bool
    public var projects: [NginxProject]
    public var warnings: [String]
    public var error: String?

    public init(
        binaryPath: String? = nil,
        configPath: String? = nil,
        configExists: Bool = false,
        isRunning: Bool = false,
        projects: [NginxProject] = [],
        warnings: [String] = [],
        error: String? = nil
    ) {
        self.binaryPath = binaryPath
        self.configPath = configPath
        self.configExists = configExists
        self.isRunning = isRunning
        self.projects = projects
        self.warnings = warnings
        self.error = error
    }
}

// MARK: - 词法 / 语法

struct NginxToken {
    enum Kind {
        case word
        case lbrace
        case rbrace
        case semicolon
    }

    let kind: Kind
    let text: String
    let start: Int
    let end: Int
}

struct NginxNode {
    let name: String
    let args: [String]
    let block: [NginxNode]?
    let startOffset: Int
    let endOffset: Int
    let closeBraceOffset: Int?
}

struct NginxStatementResult {
    let nodes: [NginxNode]
    let error: String?
}

/// 轻量 nginx 配置词法分析：跳过注释，正确处理引号字符串与 ${var}，记录 UTF-16 偏移。
enum NginxConfigLexer {
    struct Tokenized {
        let tokens: [NginxToken]
        let error: String?
    }

    static func tokenize(_ content: String) -> Tokenized {
        let scalars = Array(content.unicodeScalars)
        var utf16Offsets = [Int](repeating: 0, count: scalars.count + 1)
        var running = 0
        for (index, scalar) in scalars.enumerated() {
            utf16Offsets[index] = running
            running += scalar.utf16.count
        }
        utf16Offsets[scalars.count] = running

        var tokens: [NginxToken] = []
        var error: String?
        var i = 0
        let count = scalars.count

        func isWhitespace(_ scalar: Unicode.Scalar) -> Bool {
            CharacterSet.whitespacesAndNewlines.contains(scalar)
        }

        while i < count {
            let c = scalars[i]
            if isWhitespace(c) {
                i += 1
                continue
            }
            if c == "#" {
                while i < count && scalars[i] != "\n" { i += 1 }
                continue
            }
            if c == "{" {
                tokens.append(NginxToken(kind: .lbrace, text: "{", start: utf16Offsets[i], end: utf16Offsets[i + 1]))
                i += 1
                continue
            }
            if c == "}" {
                tokens.append(NginxToken(kind: .rbrace, text: "}", start: utf16Offsets[i], end: utf16Offsets[i + 1]))
                i += 1
                continue
            }
            if c == ";" {
                tokens.append(NginxToken(kind: .semicolon, text: ";", start: utf16Offsets[i], end: utf16Offsets[i + 1]))
                i += 1
                continue
            }
            if c == "\"" || c == "'" {
                let quote = c
                let startIndex = i
                i += 1
                var value = String.UnicodeScalarView()
                var closed = false
                while i < count {
                    let ch = scalars[i]
                    if ch == "\\" {
                        if i + 1 < count {
                            let next = scalars[i + 1]
                            if next == quote || next == "\\" {
                                value.append(next)
                            } else {
                                value.append("\\")
                                value.append(next)
                            }
                            i += 2
                            continue
                        }
                    }
                    if ch == quote {
                        closed = true
                        i += 1
                        break
                    }
                    value.append(ch)
                    i += 1
                }
                if !closed {
                    error = error ?? "配置中存在未闭合的引号"
                }
                tokens.append(NginxToken(kind: .word, text: String(value), start: utf16Offsets[startIndex], end: utf16Offsets[i]))
                continue
            }

            // 普通词
            let startIndex = i
            var value = String.UnicodeScalarView()
            while i < count {
                let ch = scalars[i]
                if isWhitespace(ch) || ch == ";" || ch == "{" || ch == "}" { break }
                if ch == "\\" {
                    // 普通词中的反斜杠转义：\空格、\;、\{、\}、\# 等按字面字符处理
                    if i + 1 < count {
                        value.append(scalars[i + 1])
                        i += 2
                        continue
                    }
                    value.append(ch)
                    i += 1
                    continue
                }
                if ch == "$" && i + 1 < count && scalars[i + 1] == "{" {
                    // ${var} 整体作为一个词，避免把变量里的花括号误判为块边界
                    value.append(ch)
                    value.append(scalars[i + 1])
                    i += 2
                    while i < count && scalars[i] != "}" {
                        value.append(scalars[i])
                        i += 1
                    }
                    if i < count {
                        value.append(scalars[i])
                        i += 1
                    }
                    continue
                }
                value.append(ch)
                i += 1
            }
            tokens.append(NginxToken(kind: .word, text: String(value), start: utf16Offsets[startIndex], end: utf16Offsets[i]))
        }
        return Tokenized(tokens: tokens, error: error)
    }
}

enum NginxConfigSyntax {
    static func parse(_ tokens: [NginxToken]) -> NginxStatementResult {
        var index = 0
        var error: String?

        func parseBlock(nested: Bool) -> (nodes: [NginxNode], close: NginxToken?) {
            var nodes: [NginxNode] = []
            while index < tokens.count {
                let token = tokens[index]
                if token.kind == .rbrace {
                    index += 1
                    if nested { return (nodes, token) }
                    error = error ?? "配置中存在多余的右花括号 }"
                    continue
                }
                if token.kind == .semicolon {
                    index += 1
                    continue
                }
                if token.kind == .lbrace {
                    error = error ?? "配置中出现孤立的左花括号 {"
                    index += 1
                    continue
                }
                let name = token.text
                let nameStart = token.start
                index += 1
                var args: [String] = []
                var terminator: NginxToken?
                while index < tokens.count {
                    let next = tokens[index]
                    if next.kind == .semicolon || next.kind == .lbrace || next.kind == .rbrace {
                        terminator = next
                        break
                    }
                    args.append(next.text)
                    index += 1
                }
                guard let term = terminator else {
                    error = error ?? "指令 “\(name)” 缺少分号或花括号"
                    break
                }
                switch term.kind {
                case .semicolon:
                    index += 1
                    nodes.append(NginxNode(
                        name: name,
                        args: args,
                        block: nil,
                        startOffset: nameStart,
                        endOffset: term.end,
                        closeBraceOffset: nil
                    ))
                case .lbrace:
                    index += 1
                    let (children, close) = parseBlock(nested: true)
                    let endOffset = close?.end ?? (children.last?.endOffset ?? term.end)
                    nodes.append(NginxNode(
                        name: name,
                        args: args,
                        block: children,
                        startOffset: nameStart,
                        endOffset: endOffset,
                        closeBraceOffset: close?.start
                    ))
                case .rbrace:
                    error = error ?? "指令 “\(name)” 缺少分号 ;"
                    nodes.append(NginxNode(
                        name: name,
                        args: args,
                        block: nil,
                        startOffset: nameStart,
                        endOffset: term.start,
                        closeBraceOffset: nil
                    ))
                    // 不消费 term，让上层循环处理右花括号
                case .word:
                    break
                }
            }
            if nested && error == nil {
                error = "配置中存在未闭合的花括号 {"
            }
            return (nodes, nil)
        }

        let (nodes, _) = parseBlock(nested: false)
        return NginxStatementResult(nodes: nodes, error: error)
    }
}

// MARK: - 解析器

public enum NginxConfigParser {
    struct Document {
        let nodes: [NginxNode]
        let error: String?
        let content: String
        let lines: [String]
    }

    struct Structure {
        let projects: [NginxProject]
        let includes: [NginxNode]
    }

    static func document(_ content: String) -> Document {
        let tokenized = NginxConfigLexer.tokenize(content)
        let parsed = NginxConfigSyntax.parse(tokenized.tokens)
        let error = tokenized.error ?? parsed.error
        return Document(
            nodes: parsed.nodes,
            error: error,
            content: content,
            lines: content.components(separatedBy: "\n")
        )
    }

    static func structure(in document: Document, sourceFile: String, isMain: Bool) -> Structure {
        let serverNodes: [NginxNode]
        let includeNodes: [NginxNode]
        if isMain {
            guard let http = document.nodes.first(where: { $0.name == "http" && $0.block != nil }) else {
                return Structure(projects: [], includes: [])
            }
            let children = http.block ?? []
            serverNodes = children.filter { $0.name == "server" && $0.block != nil }
            includeNodes = children.filter { $0.name == "include" && $0.block == nil }
        } else {
            var servers: [NginxNode] = []
            var includes: [NginxNode] = []
            for node in document.nodes {
                if node.name == "server", node.block != nil {
                    servers.append(node)
                } else if node.name == "include", node.block == nil {
                    includes.append(node)
                } else if node.name == "http", let children = node.block {
                    servers.append(contentsOf: children.filter { $0.name == "server" && $0.block != nil })
                    includes.append(contentsOf: children.filter { $0.name == "include" && $0.block == nil })
                }
            }
            serverNodes = servers
            includeNodes = includes
        }
        let projects = serverNodes.enumerated().map { _, node in
            makeProject(node: node, document: document, sourceFile: sourceFile)
        }
        return Structure(projects: projects, includes: includeNodes)
    }

    /// 解析单份配置文本中的 server 项目（不展开 include）。
    public static func parseProjects(content: String, sourceFile: String, isMain: Bool = true) -> [NginxProject] {
        structure(in: document(content), sourceFile: sourceFile, isMain: isMain).projects
    }

    static func stringIndex(forUTF16Offset offset: Int, in content: String) -> String.Index? {
        guard offset >= 0, offset <= content.utf16.count else { return nil }
        return String.Index(utf16Offset: offset, in: content)
    }

    static func makeProject(node: NginxNode, document: Document, sourceFile: String) -> NginxProject {
        let startLine = lineNumber(forUTF16Offset: node.startOffset, in: document.content)
        let lastOffset = max(node.startOffset, node.endOffset - 1)
        let endLine = lineNumber(forUTF16Offset: lastOffset, in: document.content)
        var rawText = node.name
        if let startIndex = stringIndex(forUTF16Offset: node.startOffset, in: document.content),
           let endIndex = stringIndex(forUTF16Offset: node.endOffset, in: document.content),
           startIndex < endIndex {
            rawText = dedentBlock(String(document.content[startIndex..<endIndex]))
        }

        var serverNames: [String] = []
        var listens: [NginxListen] = []
        var hasSSL = false
        var locations: [NginxLocation] = []

        for child in node.block ?? [] {
            switch child.name {
            case "listen":
                if let listen = parseListen(child.args) {
                    if !listens.contains(where: { $0.raw == listen.raw && $0.isUnix == listen.isUnix && $0.port == listen.port && $0.isSSL == listen.isSSL && $0.address == listen.address }) {
                        listens.append(listen)
                    }
                    if listen.isSSL { hasSSL = true }
                }
            case "server_name":
                for name in child.args where !name.isEmpty {
                    serverNames.append(name)
                }
            case "ssl_certificate", "ssl_certificate_key":
                hasSSL = true
            case "location":
                let path = child.args.isEmpty ? "/" : child.args.joined(separator: " ")
                var proxyTarget: String?
                var aliasTarget: String?
                var rootTarget: String?
                var indexFile: String?
                for sub in child.block ?? [] {
                    switch sub.name {
                    case "proxy_pass":
                        if proxyTarget == nil { proxyTarget = sub.args.first }
                    case "alias":
                        if aliasTarget == nil { aliasTarget = sub.args.first }
                    case "root":
                        if rootTarget == nil { rootTarget = sub.args.first }
                    case "index":
                        if indexFile == nil { indexFile = sub.args.first }
                    default:
                        break
                    }
                }
                let kind: NginxLocationKind
                let target: String?
                if let proxyTarget {
                    kind = .proxy
                    target = proxyTarget
                } else if let aliasTarget {
                    kind = .alias
                    target = aliasTarget
                } else if let rootTarget {
                    kind = .root
                    target = rootTarget
                } else {
                    kind = .other
                    target = nil
                }
                locations.append(NginxLocation(path: path, kind: kind, target: target, indexFile: indexFile))
            default:
                break
            }
        }

        return NginxProject(
            id: "\(sourceFile)#\(node.startOffset)-\(node.endOffset)",
            sourceFile: sourceFile,
            startLine: startLine,
            endLine: endLine,
            startOffset: node.startOffset,
            endOffset: node.endOffset,
            serverNames: serverNames,
            listens: listens,
            hasSSL: hasSSL,
            locations: locations,
            rawText: rawText
        )
    }

    /// 解析一条 listen 指令（地址、端口、是否 ssl、是否 quic、是否 unix socket）。
    public static func parseListen(_ args: [String]) -> NginxListen? {
        guard let firstRaw = args.first else { return nil }
        let first = firstRaw.trimmingCharacters(in: .whitespaces)
        guard !first.isEmpty else { return nil }
        let raw = args.joined(separator: " ")
        let isSSL = args.dropFirst().contains { $0.lowercased() == "ssl" }
        let isQUIC = args.dropFirst().contains { $0.lowercased() == "quic" }
        if first.lowercased().hasPrefix("unix:") {
            return NginxListen(raw: raw, address: nil, port: nil, isSSL: isSSL, isUnix: true, isQUIC: isQUIC)
        }
        var address: String?
        var port: Int?
        if first.hasPrefix("[") {
            if let close = first.firstIndex(of: "]") {
                let host = String(first[first.index(after: first.startIndex)..<close])
                address = host.isEmpty ? nil : host
                let rest = first[first.index(after: close)...]
                if rest.hasPrefix(":") {
                    if let parsed = Int(rest.dropFirst()), (1...65535).contains(parsed) { port = parsed }
                } else if rest.isEmpty {
                    port = 80
                }
            }
        } else if first.contains(":") {
            let parts = first.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            if parts.count == 2 {
                let host = String(parts[0])
                address = host.isEmpty ? nil : host
                if let parsed = Int(parts[1]), (1...65535).contains(parsed) { port = parsed }
            }
        } else if let parsed = Int(first) {
            if (1...65535).contains(parsed) { port = parsed }
        } else if first.range(of: #"^[A-Za-z0-9._*-]+$"#, options: .regularExpression) != nil {
            address = first
            port = 80
        }
        guard let port else { return nil }
        return NginxListen(raw: raw, address: address, port: port, isSSL: isSSL, isUnix: false, isQUIC: isQUIC)
    }

    public static func parseListenPort(_ raw: String) -> Int? {
        parseListen([raw])?.port
    }

    /// 1-based 行号。
    static func lineNumber(forUTF16Offset offset: Int, in content: String) -> Int {
        guard offset > 0 else { return 1 }
        var line = 1
        var count = 0
        for unit in content.utf16 {
            if count >= offset { break }
            if unit == 0x0A { line += 1 }
            count += 1
        }
        return line
    }

    static func stripCR(_ line: String) -> String {
        line.hasSuffix("\r") ? String(line.dropLast()) : line
    }

    static func leadingWhitespace(of line: String) -> String {
        String(line.prefix(while: { $0 == " " || $0 == "\t" }))
    }

    /// 去掉所有非空行的公共缩进，并剔除首尾空行。
    static func dedent(_ lines: [String]) -> String {
        let indentations = lines.compactMap { line -> Int? in
            guard !line.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
            return line.prefix(while: { $0 == " " || $0 == "\t" }).count
        }
        let minIndent = indentations.min() ?? 0
        var result = lines.map { line -> String in
            guard !line.trimmingCharacters(in: .whitespaces).isEmpty else { return "" }
            return String(line.dropFirst(min(minIndent, line.count)))
        }
        while let first = result.first, first.isEmpty { result.removeFirst() }
        while let last = result.last, last.isEmpty { result.removeLast() }
        return result.joined(separator: "\n")
    }

    static func dedentText(_ text: String) -> String {
        dedent(text.components(separatedBy: "\n").map(stripCR))
    }

    /// 对从 `server` 关键字开始、到结束花括号结束的精确切片去外层缩进。
    /// 首行不包含行首缩进，因此以首行之后各行的最小缩进作为基准，保证 rawText 反映相对缩进；
    /// 这样编辑保存回写时不会随着原配置缩进逐次叠加。
    static func dedentBlock(_ text: String) -> String {
        let lines = text.components(separatedBy: "\n").map(stripCR)
        guard lines.count > 1 else { return lines.joined(separator: "\n") }
        let tail = lines.dropFirst()
        let indentations = tail.compactMap { line -> Int? in
            guard !line.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
            return line.prefix(while: { $0 == " " || $0 == "\t" }).count
        }
        let minIndent = indentations.min() ?? 0
        var result: [String] = [lines[0]]
        for line in tail {
            if line.trimmingCharacters(in: .whitespaces).isEmpty {
                result.append("")
            } else {
                result.append(String(line.dropFirst(min(minIndent, line.count))))
            }
        }
        while let last = result.last, last.isEmpty { result.removeLast() }
        return result.joined(separator: "\n")
    }
}

// MARK: - 扫描

public struct NginxScanResult: Sendable {
    public let projects: [NginxProject]
    public let warnings: [String]
    public let error: String?

    public init(projects: [NginxProject], warnings: [String], error: String?) {
        self.projects = projects
        self.warnings = warnings
        self.error = error
    }
}

public enum NginxConfigScanner {
    public static let configCandidates = [
        "/opt/homebrew/etc/nginx/nginx.conf",
        "/usr/local/etc/nginx/nginx.conf",
        "/etc/nginx/nginx.conf"
    ]

    /// 只有在发现 Nginx 可执行文件时才返回概况；否则返回 nil。
    public static func scan(binaryPath: String?, isRunning: Bool) -> NginxInfo? {
        guard let binaryPath, FileManager.default.isExecutableFile(atPath: binaryPath) else { return nil }
        guard let configPath = locateConfigPath(binaryPath: binaryPath) else {
            return NginxInfo(
                binaryPath: binaryPath,
                configPath: nil,
                configExists: false,
                isRunning: isRunning,
                projects: [],
                warnings: [],
                error: "未找到 Nginx 配置文件"
            )
        }
        guard FileManager.default.fileExists(atPath: configPath) else {
            return NginxInfo(
                binaryPath: binaryPath,
                configPath: configPath,
                configExists: false,
                isRunning: isRunning,
                projects: [],
                warnings: [],
                error: "Nginx 配置文件不存在：\(configPath)"
            )
        }
        let result = projectScan(mainConfigPath: configPath)
        return NginxInfo(
            binaryPath: binaryPath,
            configPath: configPath,
            configExists: true,
            isRunning: isRunning,
            projects: result.projects,
            warnings: result.warnings,
            error: result.error
        )
    }

    /// 优先通过 `nginx -V` 的 `--conf-path=` 定位主配置，失败时回退常见路径。
    public static func locateConfigPath(binaryPath: String) -> String? {
        let result = ProcessRunner.run(executable: binaryPath, arguments: ["-V"], timeout: 5)
        let output = result.combinedOutput
        if let range = output.range(of: #"--conf-path=[^\s]+"#, options: .regularExpression) {
            let token = String(output[range])
            if let equalIndex = token.firstIndex(of: "=") {
                let path = String(token[token.index(after: equalIndex)...])
                if !path.isEmpty { return path }
            }
        }
        for candidate in configCandidates where FileManager.default.fileExists(atPath: candidate) {
            return candidate
        }
        return nil
    }

    /// 解析主配置及其 include 的 server 块（include 相对当前配置文件目录解析）。
    public static func projectScan(mainConfigPath: String) -> NginxScanResult {
        guard let content = try? String(contentsOfFile: mainConfigPath, encoding: .utf8) else {
            return NginxScanResult(projects: [], warnings: [], error: "无法读取 Nginx 配置文件：\(mainConfigPath)")
        }
        var projects: [NginxProject] = []
        var warnings: [String] = []
        var visited: Set<String> = []
        var mainError: String?
        // nginx 的相对 include 始终相对于主配置（-c 指定的配置文件）所在目录，而不是每一层子文件目录
        let includeBaseDir = URL(fileURLWithPath: mainConfigPath).deletingLastPathComponent().path
        walkConfig(
            path: mainConfigPath,
            content: content,
            isMain: true,
            depth: 0,
            includeBaseDir: includeBaseDir,
            visited: &visited,
            projects: &projects,
            warnings: &warnings,
            mainError: &mainError
        )
        return NginxScanResult(projects: projects, warnings: warnings, error: mainError)
    }

    private static func walkConfig(
        path: String,
        content: String,
        isMain: Bool,
        depth: Int,
        includeBaseDir: String,
        visited: inout Set<String>,
        projects: inout [NginxProject],
        warnings: inout [String],
        mainError: inout String?
    ) {
        let identity = URL(fileURLWithPath: path).resolvingSymlinksInPath().standardizedFileURL.path
        guard !visited.contains(identity) else { return }
        visited.insert(identity)
        guard depth <= 5 else {
            warnings.append("include 嵌套层级过深，已跳过：\(path)")
            return
        }
        let document = NginxConfigParser.document(content)
        if let error = document.error {
            if isMain {
                mainError = mainError ?? error
            } else {
                warnings.append("解析 \(path) 时出现问题：\(error)")
            }
        }
        if isMain, document.nodes.first(where: { $0.name == "http" && $0.block != nil }) == nil {
            mainError = mainError ?? "Nginx 配置中未找到 http 块"
            return
        }
        let parsed = NginxConfigParser.structure(in: document, sourceFile: path, isMain: isMain)
        projects.append(contentsOf: parsed.projects)
        for includeNode in parsed.includes {
            guard let pattern = includeNode.args.first, !pattern.trimmingCharacters(in: .whitespaces).isEmpty else { continue }
            let matches = expandInclude(pattern: pattern, baseDir: includeBaseDir)
            if matches.isEmpty {
                if !pattern.contains("*") && !pattern.contains("?") {
                    warnings.append("include 指向的文件不存在：\(pattern)")
                }
                continue
            }
            for includedPath in matches {
                guard let includedContent = try? String(contentsOfFile: includedPath, encoding: .utf8) else {
                    warnings.append("无法读取 include 文件：\(includedPath)")
                    continue
                }
                walkConfig(
                    path: includedPath,
                    content: includedContent,
                    isMain: false,
                    depth: depth + 1,
                    includeBaseDir: includeBaseDir,
                    visited: &visited,
                    projects: &projects,
                    warnings: &warnings,
                    mainError: &mainError
                )
            }
        }
    }

    public static func expandInclude(pattern: String, baseDir: String) -> [String] {
        let raw = pattern.trimmingCharacters(in: .whitespaces)
        guard !raw.isEmpty else { return [] }
        let fullPattern: String
        if raw.hasPrefix("/") {
            fullPattern = raw
        } else {
            fullPattern = (baseDir as NSString).appendingPathComponent(raw)
        }
        let fm = FileManager.default
        if fullPattern.contains("*") || fullPattern.contains("?") {
            let directory = (fullPattern as NSString).deletingLastPathComponent
            let filePattern = (fullPattern as NSString).lastPathComponent
            guard let entries = try? fm.contentsOfDirectory(atPath: directory) else { return [] }
            var result: [String] = []
            var isDir: ObjCBool = false
            for entry in entries.sorted() {
                let full = (directory as NSString).appendingPathComponent(entry)
                guard fm.fileExists(atPath: full, isDirectory: &isDir), !isDir.boolValue else { continue }
                if globMatch(pattern: filePattern, name: entry) {
                    result.append(full)
                }
            }
            return result
        }
        return fm.fileExists(atPath: fullPattern) ? [fullPattern] : []
    }

    static func globMatch(pattern: String, name: String) -> Bool {
        var regex = "^"
        for ch in pattern {
            switch ch {
            case "*": regex += ".*"
            case "?": regex += "."
            case ".", "+", "(", ")", "[", "]", "{", "}", "^", "$", "|", "\\":
                regex += "\\\(ch)"
            default:
                regex += String(ch)
            }
        }
        regex += "$"
        return name.range(of: regex, options: .regularExpression) != nil
    }
}
