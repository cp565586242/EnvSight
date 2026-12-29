import Foundation

public struct BrewFormulaRecord: Codable, Hashable, Sendable {
    public var name: String
    public var desc: String?
    public var homepage: String?
    public var installedVersions: [String]
    public var installedOnRequest: Bool
    public var outdated: Bool
    public var latestVersion: String?

    public var primaryVersion: String? { installedVersions.last }
    public var versionDisplay: String { installedVersions.joined(separator: ", ") }

    public init(
        name: String,
        desc: String? = nil,
        homepage: String? = nil,
        installedVersions: [String],
        installedOnRequest: Bool,
        outdated: Bool = false,
        latestVersion: String? = nil
    ) {
        self.name = name
        self.desc = desc
        self.homepage = homepage
        self.installedVersions = installedVersions
        self.installedOnRequest = installedOnRequest
        self.outdated = outdated
        self.latestVersion = latestVersion
    }
}

public struct BrewScanResult: Sendable {
    public var installed: Bool
    public var brewPath: String?
    public var prefix: String?
    public var version: String?
    public var formulae: [BrewFormulaRecord]
    public var services: [ServiceInfo]
    public var commandLinksByFormula: [String: [String: String]]
    public var warnings: [String]

    public init(
        installed: Bool = false,
        brewPath: String? = nil,
        prefix: String? = nil,
        version: String? = nil,
        formulae: [BrewFormulaRecord] = [],
        services: [ServiceInfo] = [],
        commandLinksByFormula: [String: [String: String]] = [:],
        warnings: [String] = []
    ) {
        self.installed = installed
        self.brewPath = brewPath
        self.prefix = prefix
        self.version = version
        self.formulae = formulae
        self.services = services
        self.commandLinksByFormula = commandLinksByFormula
        self.warnings = warnings
    }

    public func formula(named name: String) -> BrewFormulaRecord? {
        formulae.first(where: { $0.name == name })
    }
}

public enum BrewPathParser {
    /// 从 Homebrew Cellar 真实路径解析 formula 与版本，例如
    /// /opt/homebrew/Cellar/nginx/1.29.3/bin/nginx → ("nginx", "1.29.3")
    public static func formulaAndVersion(fromRealPath path: String) -> (formula: String, version: String)? {
        guard let range = path.range(of: "/Cellar/") else { return nil }
        let rest = path[range.upperBound...]
        let parts = rest.split(separator: "/", maxSplits: 2, omittingEmptySubsequences: true)
        guard parts.count >= 2 else { return nil }
        return (String(parts[0]), String(parts[1]))
    }
}

public enum HomebrewScanner {
    static let brewEnvironment: [String: String] = [
        "HOMEBREW_NO_AUTO_UPDATE": "1",
        "HOMEBREW_NO_ANALYTICS": "1",
        "HOMEBREW_NO_ENV_HINTS": "1",
        "HOMEBREW_NO_INSTALL_CLEANUP": "1",
        "HOMEBREW_NO_COLOR": "1",
        "NO_COLOR": "1"
    ]

    public static func locateBrew(inPath path: String? = nil) -> String? {
        let candidates = ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"]
        for candidate in candidates where FileManager.default.isExecutableFile(atPath: candidate) {
            return candidate
        }
        if let path, let found = ExecutableLocator.find("brew", inPath: path) {
            return found
        }
        return nil
    }

    public static func scan(path: String? = nil) -> BrewScanResult {
        guard let brewPath = locateBrew(inPath: path) else {
            return BrewScanResult(installed: false)
        }

        var result = BrewScanResult(installed: true, brewPath: brewPath)
        let prefix = derivePrefix(fromBrewPath: brewPath)
        result.prefix = prefix

        // brew --version
        let versionResult = ProcessRunner.run(executable: brewPath, arguments: ["--version"], environment: brewEnvironment, timeout: 5)
        if versionResult.isSuccess {
            let firstLine = versionResult.stdoutText.split(separator: "\n").first.map(String.init) ?? ""
            result.version = VersionProbe.firstVersion(in: firstLine) ?? firstLine.replacingOccurrences(of: "Homebrew ", with: "")
        }

        // brew info --json=v2 --installed
        let infoResult = ProcessRunner.run(executable: brewPath, arguments: ["info", "--json=v2", "--installed"], environment: brewEnvironment, timeout: 15)
        if infoResult.isSuccess {
            result.formulae = parseInfoJSON(infoResult.stdout)
        } else if infoResult.timedOut {
            result.warnings.append("brew info 执行超时，Homebrew 软件信息可能不完整")
        } else {
            let reason = firstLine(infoResult.stderrText) ?? "退出码 \(infoResult.status)"
            result.warnings.append("brew info 执行失败：\(reason)")
        }

        // brew services info --all --json
        let servicesResult = ProcessRunner.run(executable: brewPath, arguments: ["services", "info", "--all", "--json"], environment: brewEnvironment, timeout: 10)
        if servicesResult.isSuccess, let data = servicesResult.stdoutText.data(using: .utf8) {
            let parsed = parseServicesJSON(data)
            if parsed != nil {
                result.services = parsed ?? []
            } else {
                result.services = fallbackServices(brewPath: brewPath)
            }
        } else {
            result.services = fallbackServices(brewPath: brewPath)
            if servicesResult.timedOut {
                result.warnings.append("brew services 查询超时，后台服务状态可能不完整")
            }
        }

        result.commandLinksByFormula = scanLinkedCommands(prefix: prefix)
        return result
    }

    private static func derivePrefix(fromBrewPath brewPath: String) -> String {
        let url = URL(fileURLWithPath: brewPath)
        // <prefix>/bin/brew → <prefix>
        let parent = url.deletingLastPathComponent()
        if parent.lastPathComponent == "bin" || parent.lastPathComponent == "sbin" {
            return parent.deletingLastPathComponent().path
        }
        return parent.path
    }

    private static func scanLinkedCommands(prefix: String) -> [String: [String: String]] {
        let fm = FileManager.default
        var result: [String: [String: String]] = [:]
        for sub in ["bin", "sbin"] {
            let dir = prefix + "/" + sub
            guard let names = try? fm.contentsOfDirectory(atPath: dir) else { continue }
            for name in names where !name.hasPrefix(".") {
                let full = dir + "/" + name
                let real = URL(fileURLWithPath: full).resolvingSymlinksInPath().path
                guard let parsed = BrewPathParser.formulaAndVersion(fromRealPath: real) else { continue }
                result[parsed.formula, default: [:]][name] = full
            }
        }
        return result
    }

    // MARK: - JSON 解析

    private struct InfoResponse: Decodable {
        let formulae: [FormulaJSON]
    }

    private struct FormulaJSON: Decodable {
        let name: String
        let desc: String?
        let homepage: String?
        let versions: VersionsJSON?
        let installed: [InstalledJSON]?
        let outdated: Bool?

        struct VersionsJSON: Decodable {
            let stable: String?
        }

        struct InstalledJSON: Decodable {
            let version: String
            let installed_on_request: Bool?
            let installed_as_dependency: Bool?
        }
    }

    public static func parseInfoJSON(_ data: Data) -> [BrewFormulaRecord] {
        guard let response = try? JSONDecoder().decode(InfoResponse.self, from: data) else { return [] }
        return response.formulae.compactMap { formula in
            let installed = formula.installed ?? []
            guard !installed.isEmpty else { return nil }
            let versions = installed.map(\.version)
            let onRequest = installed.contains(where: { $0.installed_on_request == true })
                || installed.contains(where: { $0.installed_as_dependency == false })
            return BrewFormulaRecord(
                name: formula.name,
                desc: formula.desc?.trimmingCharacters(in: .whitespacesAndNewlines),
                homepage: formula.homepage,
                installedVersions: versions,
                installedOnRequest: onRequest,
                outdated: formula.outdated ?? false,
                latestVersion: formula.outdated == true ? formula.versions?.stable : nil
            )
        }
    }

    private struct ServiceJSON: Decodable {
        let name: String
        let service_name: String?
        let running: Bool?
        let loaded: Bool?
        let pid: Int?
        let exit_code: Int?
        let user: String?
        let status: String?
        let file: String?
        let registered: Bool?
        let command: String?
        let log_path: String?
        let error_log_path: String?
    }

    public static func parseServicesJSON(_ data: Data) -> [ServiceInfo]? {
        guard let list = try? JSONDecoder().decode([ServiceJSON].self, from: data) else { return nil }
        return list.map { item in
            let raw = item.status ?? ((item.running == true) ? "started" : "none")
            let running = item.running ?? (raw == "started" || raw == "scheduled")
            let registered = item.registered ?? (item.file != nil && raw != "none")
            return ServiceInfo(
                name: item.name,
                displayName: item.name,
                statusRaw: raw,
                isRunning: running,
                isRegistered: registered,
                pid: item.pid,
                user: item.user,
                plistPath: item.file,
                command: item.command,
                logPath: item.log_path,
                errorLogPath: item.error_log_path,
                exitCode: item.exit_code
            )
        }
    }

    private static func fallbackServices(brewPath: String) -> [ServiceInfo] {
        let result = ProcessRunner.run(executable: brewPath, arguments: ["services", "list", "--json"], environment: brewEnvironment, timeout: 8)
        guard result.isSuccess, let data = result.stdoutText.data(using: .utf8) else { return [] }

        struct ListItem: Decodable {
            let name: String
            let status: String?
            let user: String?
            let exit_code: Int?
            let pid: Int?
            let file: String?
        }
        guard let list = try? JSONDecoder().decode([ListItem].self, from: data) else { return [] }
        return list.map { item in
            let raw = item.status ?? "none"
            let running = raw == "started" || raw == "scheduled"
            return ServiceInfo(
                name: item.name,
                displayName: item.name,
                statusRaw: raw,
                isRunning: running,
                isRegistered: running,
                pid: item.pid,
                user: item.user,
                plistPath: item.file,
                exitCode: item.exit_code
            )
        }
    }

    private static func firstLine(_ text: String) -> String? {
        let line = text.split(separator: "\n").map(String.init).first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty })
        return line?.trimmingCharacters(in: .whitespaces)
    }
}
