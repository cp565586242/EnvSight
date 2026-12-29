import Foundation
import Darwin

// MARK: - 新增项目草稿

public enum NginxLocationDraftKind: String, CaseIterable, Identifiable, Sendable {
    case root
    case alias
    case proxy

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .root: return "静态目录 root"
        case .alias: return "静态目录 alias"
        case .proxy: return "反向代理 proxy_pass"
        }
    }
}

public struct NginxLocationDraft: Identifiable, Equatable, Sendable {
    public let id: UUID
    public var path: String
    public var kind: NginxLocationDraftKind
    public var target: String
    public var indexFile: String

    public init(
        id: UUID = UUID(),
        path: String = "/",
        kind: NginxLocationDraftKind = .root,
        target: String = "",
        indexFile: String = "index.html"
    ) {
        self.id = id
        self.path = path
        self.kind = kind
        self.target = target
        self.indexFile = indexFile
    }
}

public struct NginxServerDraft: Equatable, Sendable {
    public var port: Int
    public var serverName: String
    public var locations: [NginxLocationDraft]

    public init(
        port: Int = 8080,
        serverName: String = "localhost",
        locations: [NginxLocationDraft] = [NginxLocationDraft()]
    ) {
        self.port = port
        self.serverName = serverName
        self.locations = locations
    }
}

// MARK: - 错误

public enum NginxConfigError: LocalizedError {
    case invalidField(String)
    case invalidBlock(String)
    case configUnavailable(String)
    case layoutChanged(String)
    case validationFailed(String)
    case writeFailed(String)
    case verificationFailed(String)
    case rollbackFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidField(let message):
            return message
        case .invalidBlock(let message):
            return "配置块不合法：\(message)"
        case .configUnavailable(let message):
            return message
        case .layoutChanged(let message):
            return message
        case .validationFailed(let message):
            return "nginx -t 配置校验未通过：\n\(message)"
        case .writeFailed(let message):
            return "写入 Nginx 配置失败：\(message)"
        case .verificationFailed(let message):
            return "写入后校验失败，已恢复原配置：\(message)"
        case .rollbackFailed(let message):
            return "写入后校验失败，且自动恢复原配置失败：\n\(message)"
        }
    }
}

// MARK: - 校验与生成

public enum NginxDraftValidator {
    public static func validate(_ draft: NginxServerDraft) throws {
        guard (1...65535).contains(draft.port) else {
            throw NginxConfigError.invalidField("监听端口必须是 1–65535 之间的数字")
        }
        let names = draft.serverName.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard !names.isEmpty else {
            throw NginxConfigError.invalidField("server_name 不能为空，例如 localhost")
        }
        for name in names {
            guard name.range(of: #"^[A-Za-z0-9._*-]+$"#, options: .regularExpression) != nil else {
                throw NginxConfigError.invalidField("server_name 含有不支持的字符：\(name)")
            }
        }
        guard !draft.locations.isEmpty else {
            throw NginxConfigError.invalidField("至少需要添加一个 location")
        }
        var seenPaths = Set<String>()
        for location in draft.locations {
            let path = location.path.trimmingCharacters(in: .whitespaces)
            guard !path.isEmpty else {
                throw NginxConfigError.invalidField("location 路径不能为空")
            }
            guard path.hasPrefix("/") else {
                throw NginxConfigError.invalidField("location 路径必须以 / 开头：\(location.path)")
            }
            guard !containsForbidden(path, allowWhitespace: false) else {
                throw NginxConfigError.invalidField("location 路径不能包含空格或 ; { } \" ' # 等字符：\(location.path)")
            }
            guard seenPaths.insert(path).inserted else {
                throw NginxConfigError.invalidField("location 路径重复：\(path)")
            }
            let target = location.target.trimmingCharacters(in: .whitespaces)
            guard !target.isEmpty else {
                throw NginxConfigError.invalidField("location \(path) 的\(location.kind == .proxy ? "代理地址" : "目录路径")不能为空")
            }
            guard !containsForbidden(target, allowWhitespace: location.kind != .proxy) else {
                throw NginxConfigError.invalidField("location \(path) 的目标含有不支持的字符：\(target)")
            }
            if location.kind == .proxy {
                let lower = target.lowercased()
                guard lower.hasPrefix("http://") || lower.hasPrefix("https://") else {
                    throw NginxConfigError.invalidField("反向代理地址必须以 http:// 或 https:// 开头：\(target)")
                }
                guard !target.contains(where: { $0.isWhitespace }) else {
                    throw NginxConfigError.invalidField("反向代理地址不能包含空格：\(target)")
                }
            } else {
                let index = location.indexFile.trimmingCharacters(in: .whitespaces)
                if !index.isEmpty, containsForbidden(index, allowWhitespace: true) {
                    throw NginxConfigError.invalidField("index 文件名含有不支持的字符：\(location.indexFile)")
                }
            }
        }
    }

    static func containsForbidden(_ value: String, allowWhitespace: Bool) -> Bool {
        value.unicodeScalars.contains { scalar in
            if scalar == ";" || scalar == "{" || scalar == "}" || scalar == "\"" || scalar == "'" || scalar == "#" || scalar == "\n" || scalar == "\r" {
                return true
            }
            if !allowWhitespace && CharacterSet.whitespaces.contains(scalar) {
                return true
            }
            return false
        }
    }
}

public enum NginxConfigRenderer {
    public static func render(_ draft: NginxServerDraft) -> String {
        var lines: [String] = []
        lines.append("server {")
        lines.append("    listen       \(draft.port);")
        let serverName = draft.serverName.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        lines.append("    server_name  \(serverName);")
        for location in draft.locations {
            let path = location.path.trimmingCharacters(in: .whitespaces)
            let target = location.target.trimmingCharacters(in: .whitespaces)
            lines.append("")
            lines.append("    location \(path) {")
            switch location.kind {
            case .proxy:
                lines.append("        proxy_pass  \(quoteIfNeeded(target));")
            case .root:
                lines.append("        root   \(quoteIfNeeded(target));")
            case .alias:
                lines.append("        alias  \(quoteIfNeeded(target));")
            }
            if location.kind != .proxy {
                let index = location.indexFile.trimmingCharacters(in: .whitespaces)
                if !index.isEmpty {
                    lines.append("        index  \(index);")
                }
            }
            lines.append("    }")
        }
        lines.append("}")
        return lines.joined(separator: "\n")
    }

    static func quoteIfNeeded(_ value: String) -> String {
        if value.contains(where: { $0.isWhitespace }) {
            return "\"\(value)\""
        }
        return value
    }
}

// MARK: - 变更操作

public enum NginxConfigOperation: Equatable, Sendable {
    case add(draft: NginxServerDraft, configPath: String)
    case update(project: NginxProject, newBlockText: String)
    case delete(project: NginxProject)

    public var title: String {
        switch self {
        case .add(let draft, _):
            return "新增 Nginx 项目：\(draft.serverName.trimmingCharacters(in: .whitespaces)):\(draft.port)"
        case .update(let project, _):
            return "修改 Nginx 项目：\(project.displayName)"
        case .delete(let project):
            return "删除 Nginx 项目：\(project.displayName)"
        }
    }

    public var confirmTitle: String {
        switch self {
        case .add: return "写入并重载"
        case .update: return "保存并重载"
        case .delete: return "删除并重载"
        }
    }

    public var isDestructive: Bool {
        if case .delete = self { return true }
        return false
    }

    public var symbol: String {
        switch self {
        case .add: return "plus.circle.fill"
        case .update: return "pencil.circle.fill"
        case .delete: return "trash.fill"
        }
    }

    public var auditLabel: String {
        switch self {
        case .add(let draft, let path):
            return "nginx add server \(draft.serverName.trimmingCharacters(in: .whitespaces)):\(draft.port) -> \(path)"
        case .update(let project, _):
            return "nginx update server \(project.displayName) -> \(project.sourceFile)"
        case .delete(let project):
            return "nginx delete server \(project.displayName) -> \(project.sourceFile)"
        }
    }

    public var targetFile: String {
        switch self {
        case .add(_, let configPath):
            return configPath
        case .update(let project, _), .delete(let project):
            return project.sourceFile
        }
    }

    public var previewBlockText: String {
        switch self {
        case .add(let draft, _):
            return NginxConfigRenderer.render(draft)
        case .update(_, let newBlockText):
            return newBlockText
        case .delete(let project):
            return project.rawText
        }
    }

    public var confirmMessage: String {
        let resolvedTarget = NginxConfigManager.resolveSymlinkTarget(targetFile)
        let targetDisplay = ShellPathParser.abbreviateHome(targetFile)
        let resolvedDisplay = ShellPathParser.abbreviateHome(resolvedTarget)
        let directory = (resolvedTarget as NSString).deletingLastPathComponent
        let backupPath = (directory as NSString).appendingPathComponent((resolvedTarget as NSString).lastPathComponent + ".envsight.bak")
        let backupDisplay = ShellPathParser.abbreviateHome(backupPath)
        let symlinkNote: String
        if resolvedTarget != URL(fileURLWithPath: targetFile).standardizedFileURL.path {
            symlinkNote = "\n目标是符号链接 \(targetDisplay)，将修改它指向的真实文件 \(resolvedDisplay)，符号链接本身保持不变。"
        } else {
            symlinkNote = ""
        }
        let safety = "校验与备份：主配置先写同目录临时副本执行 nginx -t，校验失败不会改动原配置；include 子配置在写入后立即对完整配置执行 nginx -t，不通过会自动恢复原文件并再次校验。原文件会先备份为 \(backupDisplay)，通过后若 Nginx 正在运行会自动重载使其生效。"
        let caution: String
        switch self {
        case .add, .update:
            caution = safety
        case .delete:
            caution = safety + "该端口上的站点在删除后将无法访问。"
        }
        let body: String
        switch self {
        case .add(let draft, _):
            let name = draft.serverName.trimmingCharacters(in: .whitespaces)
            body = "将在 \(targetDisplay) 的 http 块末尾新增一个 server 项目（\(name)，监听端口 \(draft.port)）：\n\n\(NginxConfigOperation.clip(previewBlockText))"
        case .update(let project, _):
            body = "将用编辑后的 server 块替换 \(targetDisplay) 第 \(project.startLine)–\(project.endLine) 行原有的「\(project.displayName)」配置。\n\n新配置：\n\(NginxConfigOperation.clip(previewBlockText))"
        case .delete(let project):
            var detail = "将从 \(targetDisplay) 第 \(project.startLine)–\(project.endLine) 行删除「\(project.displayName)」的 server 配置块。"
            if !project.locations.isEmpty {
                detail += "\n\n包含 location：\n" + project.locations.map { "  \($0.summary)" }.joined(separator: "\n")
            }
            body = detail
        }
        return body + symlinkNote + "\n\n" + caution
    }

    public static func clip(_ text: String, maxLines: Int = 14, maxChars: Int = 900) -> String {
        var lines = text.components(separatedBy: "\n")
        var clipped = false
        if lines.count > maxLines {
            lines = Array(lines.prefix(maxLines))
            clipped = true
        }
        var result = lines.joined(separator: "\n")
        if result.count > maxChars {
            result = String(result.prefix(maxChars))
            clipped = true
        }
        return clipped ? result + "\n…" : result
    }
}

// MARK: - 写操作

public struct NginxConfigApplyResult: Sendable {
    public let touchedFile: String
    public let backupPath: String?
    public let reloaded: Bool
    public let reloadNote: String?

    public init(touchedFile: String, backupPath: String?, reloaded: Bool, reloadNote: String?) {
        self.touchedFile = touchedFile
        self.backupPath = backupPath
        self.reloaded = reloaded
        self.reloadNote = reloadNote
    }
}

public enum NginxConfigManager {
    /// 校验一段编辑后的 server 块文本是否合法（结构完整、只有一个 server 块、listen 端口合法）。
    public static func validateServerBlock(_ rawText: String) throws {
        let text = NginxConfigParser.dedentText(rawText.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !text.isEmpty else {
            throw NginxConfigError.invalidBlock("配置内容不能为空")
        }
        let tokenized = NginxConfigLexer.tokenize(text)
        if let error = tokenized.error {
            throw NginxConfigError.invalidBlock(error)
        }
        let parsed = NginxConfigSyntax.parse(tokenized.tokens)
        if let error = parsed.error {
            throw NginxConfigError.invalidBlock(error)
        }
        guard parsed.nodes.count == 1, let node = parsed.nodes.first, node.name == "server", node.block != nil else {
            throw NginxConfigError.invalidBlock("内容必须是一个完整的 server { ... } 块")
        }
        guard node.closeBraceOffset != nil else {
            throw NginxConfigError.invalidBlock("server 块缺少结束的 }")
        }
        for child in node.block ?? [] where child.name == "listen" {
            guard let arg = child.args.first, NginxConfigParser.parseListenPort(arg) != nil else {
                throw NginxConfigError.invalidBlock("listen 指令的端口不合法")
            }
        }
    }

    @discardableResult
    public static func apply(
        _ operation: NginxConfigOperation,
        nginxBinary: String?,
        mainConfigPath: String?,
        isRunning: Bool,
        timeout: TimeInterval = 10
    ) throws -> NginxConfigApplyResult {
        guard let nginxBinary, FileManager.default.isExecutableFile(atPath: nginxBinary) else {
            throw NginxConfigError.configUnavailable("找不到可用的 nginx 可执行文件，无法用 nginx -t 校验配置，已取消修改。")
        }
        let fm = FileManager.default
        let requestedTarget = operation.targetFile
        let resolvedMain = mainConfigPath ?? requestedTarget
        // 配置文件可能是符号链接（如 sites-enabled/*.conf）：修改它指向的真实文件，链接本身保持不变
        let targetFile = resolveSymlinkTarget(requestedTarget)
        guard fm.fileExists(atPath: targetFile) else {
            throw NginxConfigError.configUnavailable("Nginx 配置文件不存在：\(requestedTarget)")
        }
        guard let originalData = fm.contents(atPath: targetFile),
              let originalContent = String(data: originalData, encoding: .utf8) else {
            throw NginxConfigError.configUnavailable("无法读取 Nginx 配置文件：\(targetFile)")
        }

        let newContent: String
        switch operation {
        case .add(let draft, let configPath):
            newContent = try contentByAdding(draft, originalContent: originalContent, configPath: configPath)
        case .update(let project, let newBlockText):
            newContent = try contentByUpdating(project, newBlockText: newBlockText, originalContent: originalContent)
        case .delete(let project):
            newContent = try contentByDeleting(project, originalContent: originalContent)
        }

        let targetComparePath = URL(fileURLWithPath: targetFile).resolvingSymlinksInPath().standardizedFileURL.path
        let mainComparePath = URL(fileURLWithPath: resolvedMain).resolvingSymlinksInPath().standardizedFileURL.path
        let isMainFile = targetComparePath == mainComparePath
        if isMainFile {
            try validateCandidate(nginxBinary: nginxBinary, mainConfigPath: resolvedMain, candidateContent: newContent, timeout: timeout)
        }

        let targetURL = URL(fileURLWithPath: targetFile)
        let backupURL = targetURL.deletingLastPathComponent()
            .appendingPathComponent(targetURL.lastPathComponent + ".envsight.bak")
        var backupPath: String?
        do {
            try originalData.write(to: backupURL, options: .atomic)
            backupPath = backupURL.path
        } catch {
            throw NginxConfigError.writeFailed("备份原配置失败：\(error.localizedDescription)")
        }

        do {
            try newContent.write(to: targetURL, atomically: true, encoding: .utf8)
        } catch {
            throw NginxConfigError.writeFailed(error.localizedDescription)
        }

        let readBack = (try? String(contentsOf: targetURL, encoding: .utf8)) ?? ""
        guard readBack == newContent else {
            guard restoreOriginal(originalData, to: targetURL) else {
                throw NginxConfigError.rollbackFailed("写入后回读内容与预期不一致，且自动恢复原配置失败。\n文件可能仍处于修改状态：\(targetFile)\n原内容备份在：\(backupPath ?? backupURL.path)，请手动恢复后重新扫描。")
            }
            throw NginxConfigError.verificationFailed("写入后回读内容与预期不一致")
        }

        // 修改 include 进来的子配置文件时，提前无法单独校验，改为写入后对完整配置做 nginx -t，失败恢复原文件
        if !isMainFile {
            let check = ProcessRunner.run(executable: nginxBinary, arguments: ["-t", "-c", resolvedMain], timeout: timeout)
            if !check.isSuccess {
                let checkSummary = formatOutput(check)
                guard restoreOriginal(originalData, to: targetURL) else {
                    throw NginxConfigError.rollbackFailed("nginx -t 校验失败：\(checkSummary)\n且自动恢复原配置失败，文件可能仍处于修改状态：\(targetFile)\n原内容备份在：\(backupPath ?? backupURL.path)，请手动恢复后重新扫描。")
                }
                let recheck = ProcessRunner.run(executable: nginxBinary, arguments: ["-t", "-c", resolvedMain], timeout: timeout)
                if recheck.isSuccess {
                    throw NginxConfigError.validationFailed("\(checkSummary)\n（已自动恢复原配置并再次执行 nginx -t 校验）")
                }
                throw NginxConfigError.validationFailed("\(checkSummary)\n（已自动恢复原配置，但恢复后 nginx -t 仍失败：\(formatOutput(recheck))，请检查原配置）")
            }
        }

        var reloaded = false
        var reloadNote: String?
        if isRunning {
            let reload = ProcessRunner.run(executable: nginxBinary, arguments: ["-s", "reload", "-c", resolvedMain], timeout: timeout)
            if reload.isSuccess {
                reloaded = true
            } else {
                reloadNote = "配置已保存，但自动重载 Nginx 失败：\(formatOutput(reload))。请在“后台服务”中重启 Nginx 使配置生效。"
            }
        } else {
            reloadNote = "Nginx 当前未运行，配置将在下次启动时生效。"
        }

        return NginxConfigApplyResult(
            touchedFile: targetFile,
            backupPath: backupPath,
            reloaded: reloaded,
            reloadNote: reloadNote
        )
    }

    /// 解析完整路径上的符号链接（包括父目录链接、相对 `..` 目标与循环检测），返回最终真实文件路径。
    static func resolveSymlinkTarget(_ path: String) -> String {
        if let resolved = realpath(path, nil) {
            defer { free(resolved) }
            return String(cString: resolved)
        }
        // 路径不存在或符号链接损坏/成环时退回词法解析，由调用方在后续存在性检查中报错
        return URL(fileURLWithPath: path).resolvingSymlinksInPath().standardizedFileURL.path
    }

    /// 写回原内容并回读确认；返回 true 表示确认恢复成功。
    static func restoreOriginal(_ originalData: Data, to targetURL: URL) -> Bool {
        do {
            try originalData.write(to: targetURL, options: .atomic)
        } catch {
            // 原子替换失败时再尝试直接写一次
            do {
                try originalData.write(to: targetURL)
            } catch {
                return false
            }
        }
        guard let readBack = try? Data(contentsOf: targetURL) else { return false }
        return readBack == originalData
    }

    // MARK: 内容变换

    static func contentByAdding(_ draft: NginxServerDraft, originalContent: String, configPath: String) throws -> String {
        try NginxDraftValidator.validate(draft)
        let document = NginxConfigParser.document(originalContent)
        if let error = document.error {
            throw NginxConfigError.invalidBlock("当前配置文件解析失败：\(error)")
        }
        guard let http = document.nodes.first(where: { $0.name == "http" && $0.block != nil }),
              let closeOffset = http.closeBraceOffset,
              let closeIndex = NginxConfigParser.stringIndex(forUTF16Offset: closeOffset, in: originalContent) else {
            throw NginxConfigError.invalidBlock("当前配置文件中找不到 http 块，无法插入 server 项目")
        }
        let content = originalContent
        let lineStart = content[..<closeIndex].lastIndex(of: "\n").map { content.index(after: $0) } ?? content.startIndex
        let prefixBeforeClose = String(content[lineStart..<closeIndex])
        let closeOnOwnLine = prefixBeforeClose.allSatisfy { $0 == " " || $0 == "\t" || $0 == "\r" }
        let lineIndent = NginxConfigParser.leadingWhitespace(of: prefixBeforeClose)
        var blockIndent = lineIndent + "    "
        if let firstServer = (http.block ?? []).first(where: { $0.name == "server" && $0.block != nil }),
           let serverStart = NginxConfigParser.stringIndex(forUTF16Offset: firstServer.startOffset, in: content) {
            let serverLineStart = content[..<serverStart].lastIndex(of: "\n").map { content.index(after: $0) } ?? content.startIndex
            let beforeServer = String(content[serverLineStart..<serverStart])
            if !beforeServer.isEmpty, beforeServer.allSatisfy({ $0 == " " || $0 == "\t" }) {
                blockIndent = beforeServer
            }
        }
        let blockLines = NginxConfigRenderer.render(draft).components(separatedBy: "\n").map { line in
            line.isEmpty ? "" : blockIndent + line
        }
        let blockText = blockLines.joined(separator: "\n")
        if closeOnOwnLine {
            // 结束花括号独占一行：在行首插入新块，前后保持原有缩进（前一行非空时补空行）
            var leadingBlank = ""
            if lineStart > content.startIndex {
                let prevEnd = content.index(before: lineStart)
                let prevStart = content[..<prevEnd].lastIndex(of: "\n").map { content.index(after: $0) } ?? content.startIndex
                let prevLine = content[prevStart..<prevEnd]
                if !prevLine.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    leadingBlank = "\n"
                }
            }
            return String(content[..<lineStart]) + leadingBlank + blockText + "\n" + String(content[lineStart...])
        }
        // 单行/压缩写法（如 `http { server {...} include x; }`）：在结束花括号前做字符级插入
        var trimIndex = closeIndex
        while trimIndex > lineStart {
            let prev = content.index(before: trimIndex)
            if content[prev] == " " || content[prev] == "\t" { trimIndex = prev } else { break }
        }
        let insertion = "\n" + blockText + "\n" + lineIndent
        return String(content[..<trimIndex]) + insertion + String(content[closeIndex...])
    }

    static func contentByUpdating(_ project: NginxProject, newBlockText: String, originalContent: String) throws -> String {
        let trimmedBlock = newBlockText.trimmingCharacters(in: .whitespacesAndNewlines)
        try validateServerBlock(trimmedBlock)
        try verifyProjectSlice(project, content: originalContent)
        guard let startIndex = NginxConfigParser.stringIndex(forUTF16Offset: project.startOffset, in: originalContent),
              let endIndex = NginxConfigParser.stringIndex(forUTF16Offset: project.endOffset, in: originalContent),
              startIndex < endIndex else {
            throw NginxConfigError.layoutChanged("Nginx 配置在扫描后已发生变化（字符偏移越界）。请重新扫描后再试。")
        }
        let normalized = NginxConfigParser.dedentText(trimmedBlock)
        let normalizedLines = normalized.components(separatedBy: "\n").map(NginxConfigParser.stripCR)
        let lineStart = originalContent[..<startIndex].lastIndex(of: "\n").map { originalContent.index(after: $0) } ?? originalContent.startIndex
        let linePrefix = String(originalContent[lineStart..<startIndex])
        let lineIndent = NginxConfigParser.leadingWhitespace(of: String(originalContent[lineStart...]))
        let onlyWhitespacePrefix = linePrefix.allSatisfy { $0 == " " || $0 == "\t" }
        // 同一行前面还有别的内容时（例如一行写多个 server 块），第一行不额外缩进，后续行按行首缩进再加一级
        let continuationIndent = onlyWhitespacePrefix ? linePrefix : lineIndent + "    "
        let firstLine = normalizedLines.first ?? ""
        let restLines = normalizedLines.dropFirst().map { line -> String in
            line.trimmingCharacters(in: .whitespaces).isEmpty ? "" : continuationIndent + line
        }
        let replacement = ([firstLine] + restLines).joined(separator: "\n")
        return String(originalContent[..<startIndex]) + replacement + String(originalContent[endIndex...])
    }

    static func contentByDeleting(_ project: NginxProject, originalContent: String) throws -> String {
        try verifyProjectSlice(project, content: originalContent)
        guard let startIndex = NginxConfigParser.stringIndex(forUTF16Offset: project.startOffset, in: originalContent),
              let endIndex = NginxConfigParser.stringIndex(forUTF16Offset: project.endOffset, in: originalContent),
              startIndex < endIndex else {
            throw NginxConfigError.layoutChanged("Nginx 配置在扫描后已发生变化（字符偏移越界）。请重新扫描后再试。")
        }
        let lineStart = originalContent[..<startIndex].lastIndex(of: "\n").map { originalContent.index(after: $0) } ?? originalContent.startIndex
        let linePrefix = originalContent[lineStart..<startIndex]
        let prefixIsWhitespace = linePrefix.allSatisfy { $0 == " " || $0 == "\t" }
        let lineEnd = originalContent[endIndex...].firstIndex(of: "\n") ?? originalContent.endIndex
        let lineSuffix = originalContent[endIndex..<lineEnd]
        let suffixIsWhitespace = lineSuffix.allSatisfy { $0 == " " || $0 == "\t" || $0 == "\r" }
        if prefixIsWhitespace && suffixIsWhitespace {
            // server 块独占整行：连带换行删除整行，并折叠边界处多余的空行
            var lines = originalContent.components(separatedBy: "\n")
            let startLine = NginxConfigParser.lineNumber(forUTF16Offset: project.startOffset, in: originalContent)
            let endLine = NginxConfigParser.lineNumber(forUTF16Offset: max(project.startOffset, project.endOffset - 1), in: originalContent)
            guard startLine >= 1, endLine >= startLine, endLine <= lines.count else {
                throw NginxConfigError.layoutChanged("Nginx 配置在扫描后已发生变化（行号越界）。请重新扫描后再试。")
            }
            lines.removeSubrange((startLine - 1)...(endLine - 1))
            let boundary = startLine - 1
            if boundary >= 0, boundary <= lines.count {
                let prevIndex = boundary - 1
                let prevBlank = prevIndex >= 0 && prevIndex < lines.count && lines[prevIndex].trimmingCharacters(in: .whitespaces).isEmpty
                let nextBlank = boundary < lines.count && lines[boundary].trimmingCharacters(in: .whitespaces).isEmpty
                if prevBlank, nextBlank {
                    lines.remove(at: boundary)
                } else if prevBlank, boundary < lines.count, lines[boundary].trimmingCharacters(in: .whitespaces) == "}" {
                    lines.remove(at: prevIndex)
                } else if nextBlank, prevIndex >= 0, prevIndex < lines.count,
                          lines[prevIndex].trimmingCharacters(in: .whitespaces).hasSuffix("{") {
                    lines.remove(at: boundary)
                }
            }
            return lines.joined(separator: "\n")
        }
        // 与其它指令/块同行：只删除该 server 块自身的字符范围，避免误删同行其他内容
        return String(originalContent[..<startIndex]) + String(originalContent[endIndex...])
    }

    static func verifyProjectSlice(_ project: NginxProject, content: String) throws {
        guard project.startOffset >= 0, project.endOffset > project.startOffset, project.endOffset <= content.utf16.count,
              let startIndex = NginxConfigParser.stringIndex(forUTF16Offset: project.startOffset, in: content),
              let endIndex = NginxConfigParser.stringIndex(forUTF16Offset: project.endOffset, in: content),
              startIndex < endIndex else {
            throw NginxConfigError.layoutChanged("Nginx 配置在扫描后已发生变化（字符偏移越界）。请重新扫描后再试。")
        }
        let current = NginxConfigParser.dedentBlock(String(content[startIndex..<endIndex]))
        guard current == project.rawText else {
            throw NginxConfigError.layoutChanged("Nginx 配置在扫描后已被修改，找不到原来的 server 块。请重新扫描后再试。")
        }
    }

    // MARK: 校验与重载

    static func validateCandidate(nginxBinary: String, mainConfigPath: String, candidateContent: String, timeout: TimeInterval) throws {
        let fm = FileManager.default
        let url = URL(fileURLWithPath: mainConfigPath)
        let directory = url.deletingLastPathComponent()
        // 使用同目录下不可预测的独占临时文件，避免覆盖用户已有文件或多实例并发冲突
        let tempURL = directory.appendingPathComponent(".\(url.lastPathComponent).envsight-test-\(UUID().uuidString)")
        let data = Data(candidateContent.utf8)
        var fd: Int32 = -1
        for _ in 0..<5 {
            fd = open(tempURL.path, O_WRONLY | O_CREAT | O_EXCL, 0o600)
            if fd >= 0 { break }
            if errno != EEXIST {
                throw NginxConfigError.writeFailed("无法创建临时校验文件 \(tempURL.path)：\(String(cString: strerror(errno)))")
            }
        }
        guard fd >= 0 else {
            throw NginxConfigError.writeFailed("无法创建临时校验文件 \(tempURL.path)")
        }
        defer { try? fm.removeItem(at: tempURL) }
        let writtenOK: Bool = data.withUnsafeBytes { raw -> Bool in
            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return data.isEmpty }
            var written = 0
            while written < data.count {
                let n = write(fd, base.advanced(by: written), data.count - written)
                if n < 0 {
                    if errno == EINTR { continue }
                    return false
                }
                if n == 0 { return false }
                written += n
            }
            return true
        }
        close(fd)
        guard writtenOK else {
            throw NginxConfigError.writeFailed("无法写入临时校验文件 \(tempURL.path)")
        }
        let result = ProcessRunner.run(executable: nginxBinary, arguments: ["-t", "-c", tempURL.path], timeout: timeout)
        guard result.isSuccess else {
            throw NginxConfigError.validationFailed(formatOutput(result) + "\n（主配置校验未通过，未改动原配置）")
        }
    }

    static func formatOutput(_ result: ProcessResult) -> String {
        let text = result.combinedOutput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return "exit=\(result.status)" }
        return NginxConfigOperation.clip(text, maxLines: 8, maxChars: 500)
    }
}
