import Foundation

// MARK: - 版本比较

public enum VersionComparator {
    /// 解析 v22.23.1 / 22.23.1-rc.1 形式，返回数字段与预发布标记。
    public static func parse(_ raw: String) -> (numbers: [Int], prerelease: String?)? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("v") || text.hasPrefix("V") {
            text.removeFirst()
        }
        guard !text.isEmpty else { return nil }

        var prerelease: String?
        if let dash = text.firstIndex(of: "-") {
            prerelease = String(text[text.index(after: dash)...])
            text = String(text[..<dash])
        }
        if let plus = text.firstIndex(of: "+") {
            text = String(text[..<plus])
        }

        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        guard !parts.isEmpty else { return nil }
        var numbers: [Int] = []
        for part in parts {
            let digits = part.prefix { $0.isNumber }
            guard !digits.isEmpty, let value = Int(digits) else { return nil }
            numbers.append(value)
        }
        return (numbers, prerelease)
    }

    /// 升序比较：-1 表示 lhs < rhs。
    public static func compare(_ lhs: String, _ rhs: String) -> Int {
        guard let a = parse(lhs), let b = parse(rhs) else {
            return lhs.localizedStandardCompare(rhs) == .orderedAscending ? -1 : (lhs == rhs ? 0 : 1)
        }
        let count = max(a.numbers.count, b.numbers.count)
        for index in 0..<count {
            let x = index < a.numbers.count ? a.numbers[index] : 0
            let y = index < b.numbers.count ? b.numbers[index] : 0
            if x != y { return x < y ? -1 : 1 }
        }
        switch (a.prerelease, b.prerelease) {
        case (nil, nil): return 0
        case (nil, _): return 1       // 正式版 > 预发布版
        case (_, nil): return -1
        case let (x?, y?):
            return x.localizedStandardCompare(y) == .orderedAscending ? -1 : (x == y ? 0 : 1)
        }
    }

    public static func isVersionString(_ raw: String) -> Bool {
        parse(raw) != nil
    }

    public static func normalizeNodeVersion(_ raw: String) -> String? {
        guard let parsed = parse(raw) else { return nil }
        let core = parsed.numbers.map(String.init).joined(separator: ".")
        if let pre = parsed.prerelease { return "v" + core + "-" + pre }
        return "v" + core
    }

    public static func sortDescending(_ versions: [String]) -> [String] {
        versions.sorted { compare($0, $1) > 0 }
    }
}

// MARK: - Shell PATH 解析

public enum ShellPathParser {
    public static let beginMarker = "__ENVSIGHT_PATH_BEGIN__"
    public static let endMarker = "__ENVSIGHT_PATH_END__"
    public static let fnmDirBeginMarker = "__ENVSIGHT_FNMDIR_BEGIN__"
    public static let fnmDirEndMarker = "__ENVSIGHT_FNMDIR_END__"

    public static func extractPath(from output: String) -> String? {
        extract(from: output, begin: beginMarker, end: endMarker)
    }

    public static func extractFnmDir(from output: String) -> String? {
        extract(from: output, begin: fnmDirBeginMarker, end: fnmDirEndMarker)
    }

    private static func extract(from output: String, begin: String, end: String) -> String? {
        guard let start = output.range(of: begin),
              let endRange = output.range(of: end, range: start.upperBound..<output.endIndex) else {
            return nil
        }
        let value = String(output[start.upperBound..<endRange.lowerBound])
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    public static func split(_ raw: String) -> [String] {
        raw.split(separator: ":", omittingEmptySubsequences: true).map(String.init)
    }

    /// 用于比较重复目录：去掉末尾斜杠（根目录除外）。
    public static func canonicalPath(_ raw: String) -> String {
        var path = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while path.count > 1 && path.hasSuffix("/") {
            path.removeLast()
        }
        return path
    }

    public static func abbreviateHome(_ path: String, home: String = FileManager.default.homeDirectoryForCurrentUser.path) -> String {
        if path == home { return "~" }
        if path.hasPrefix(home + "/") {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}

public enum SystemPathClassifier {
    private static let systemBases: [String] = [
        "/usr/bin", "/bin", "/usr/sbin", "/sbin", "/usr/libexec",
        "/Library/Apple/usr/bin", "/Library/Apple/usr/libexec", "/Library/Apple/usr/share",
        "/System/Volumes/Preboot/Cryptexes/App/System"
    ]

    private static let systemPrefixes: [String] = [
        "/System/", "/Library/Developer/", "/var/run/com.apple.", "/private/var/run/com.apple.",
        "/private/tmp/com.apple."
    ]

    /// 系统内置目录判定。注意使用“目录边界”匹配，避免把 /Library/Apple/usr/binexportexportexport
    /// 这类被拼错的用户 PATH 误判为系统目录。
    public static func isSystemExecutablePath(_ path: String) -> Bool {
        let standardized = URL(fileURLWithPath: path).standardizedFileURL.path
        for base in systemBases {
            if standardized == base || standardized.hasPrefix(base + "/") { return true }
        }
        for prefix in systemPrefixes where standardized.hasPrefix(prefix) {
            return true
        }
        return false
    }

    public static func isSystemDirectory(_ path: String) -> Bool {
        let standardized = URL(fileURLWithPath: path).standardizedFileURL.path
        return isSystemExecutablePath(standardized + "/probe")
    }

    public static func kind(for path: String, home: String = FileManager.default.homeDirectoryForCurrentUser.path) -> String {
        let p = ShellPathParser.canonicalPath(path)
        if isSystemDirectory(p) { return "系统目录" }
        if p.hasPrefix("/opt/homebrew") || p.hasPrefix("/usr/local/Homebrew") || p.hasPrefix("/usr/local/Cellar") || p.hasPrefix("/usr/local/opt") {
            return "Homebrew"
        }
        if p == "/usr/local/bin" || p == "/usr/local/sbin" {
            return "本地目录"
        }
        if let version = nodeVersion(fromNVMExecutablePath: p) {
            return "nvm · Node \(version)"
        }
        if let version = nodeVersion(fromFNMExecutablePath: p) {
            return "fnm · Node \(version)"
        }
        if p.contains("/.nvm") { return "nvm" }
        if p.contains("/fnm_multishells/") || p.contains("/.local/share/fnm") || p.contains("/.fnm/") {
            return "fnm"
        }
        if p.contains("/Library/pnpm") || p.hasSuffix("/pnpm") { return "pnpm 全局" }
        if p.contains("/.local/") { return "本地工具" }
        if p.contains("/.cargo/") { return "Cargo" }
        if p.contains("/.pyenv/") { return "pyenv" }
        if p.contains("/.rbenv/") { return "rbenv" }
        if p.contains("/.volta/") { return "Volta" }
        if p.contains("/.bun/") { return "Bun" }
        if p.contains("/.claude/") { return "本地工具" }
        if !home.isEmpty, p.hasPrefix(home) { return "用户目录" }
        return "自定义目录"
    }

    public static func nodeVersion(fromNVMExecutablePath path: String) -> String? {
        // 同时接受 PATH 目录和可执行文件路径
        guard let marker = path.range(of: "/.nvm/versions/node/") else { return nil }
        let rest = path[marker.upperBound...]
        let version = rest.split(separator: "/").first.map(String.init)
        guard let version, version.hasPrefix("v") else { return nil }
        return version
    }

    /// 从 fnm 的 node-versions/vX.Y.Z/installation/... 路径（含 PATH 目录与可执行文件）提取版本号。
    public static func nodeVersion(fromFNMExecutablePath path: String) -> String? {
        guard let marker = path.range(of: "/node-versions/") else { return nil }
        let rest = path[marker.upperBound...]
        let parts = rest.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
        guard parts.count >= 2, parts[0].hasPrefix("v"), parts[1] == "installation",
              VersionComparator.isVersionString(parts[0]) else { return nil }
        return VersionComparator.normalizeNodeVersion(parts[0])
    }
}

// MARK: - PATH 审计

public enum PathAuditor {
    public static func audit(rawPath: String) -> [PathEntryInfo] {
        let parts = ShellPathParser.split(rawPath)
        var frequencies: [String: Int] = [:]
        for part in parts {
            frequencies[ShellPathParser.canonicalPath(part), default: 0] += 1
        }

        let fileManager = FileManager.default
        var entries: [PathEntryInfo] = []
        for (index, raw) in parts.enumerated() {
            let canonical = ShellPathParser.canonicalPath(raw)
            var isDirectory: ObjCBool = false
            let exists = fileManager.fileExists(atPath: canonical, isDirectory: &isDirectory)
            let dir = exists && isDirectory.boolValue
            let isSystem = SystemPathClassifier.isSystemDirectory(canonical)
            var commandCount = 0
            if dir && !isSystem {
                commandCount = countExecutables(in: canonical)
            }
            entries.append(PathEntryInfo(
                index: index,
                path: canonical,
                exists: exists,
                isDirectory: dir,
                isSystem: isSystem,
                kind: SystemPathClassifier.kind(for: canonical),
                commandCount: commandCount,
                duplicateCount: frequencies[canonical] ?? 1
            ))
        }
        return entries
    }

    public static func countExecutables(in directory: String) -> Int {
        var count = 0
        let fm = FileManager.default
        guard let names = try? fm.contentsOfDirectory(atPath: directory) else { return 0 }
        for name in names {
            if name.hasPrefix(".") { continue }
            let full = URL(fileURLWithPath: directory).appendingPathComponent(name).path
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: full, isDirectory: &isDir), !isDir.boolValue else { continue }
            if fm.isExecutableFile(atPath: full) { count += 1 }
        }
        return count
    }

    public static func executableNames(in directory: String, limit: Int = 600) -> [String] {
        let fm = FileManager.default
        guard let names = try? fm.contentsOfDirectory(atPath: directory) else { return [] }
        var result: [String] = []
        for name in names.sorted() {
            if name.hasPrefix(".") { continue }
            let full = URL(fileURLWithPath: directory).appendingPathComponent(name).path
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: full, isDirectory: &isDir), !isDir.boolValue else { continue }
            if fm.isExecutableFile(atPath: full) {
                result.append(name)
                if result.count >= limit { break }
            }
        }
        return result
    }
}
