import Foundation

public struct ParsedNpmPackage: Equatable, Sendable {
    public let name: String
    public let version: String
    public let summary: String?
    public let binCommands: [String]
}

public enum NodeScanner {
    public static func defaultNvmDir(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL {
        home.appendingPathComponent(".nvm")
    }

    public static func defaultFnmDir(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL {
        home.appendingPathComponent(".local/share/fnm")
    }

    public static func scan(nvmDir: URL = defaultNvmDir(), pathEntries: [String]) -> NVMInfo {
        let fm = FileManager.default
        let versionsDir = nvmDir.appendingPathComponent("versions/node")

        let scriptCandidates = [
            nvmDir.appendingPathComponent("nvm.sh").path,
            "/opt/homebrew/opt/nvm/libexec/nvm.sh",
            "/usr/local/opt/nvm/libexec/nvm.sh"
        ]
        let scriptPath = scriptCandidates.first(where: { fm.fileExists(atPath: $0) })
        var isDir: ObjCBool = false
        let hasVersionsDir = fm.fileExists(atPath: versionsDir.path, isDirectory: &isDir) && isDir.boolValue
        let isInstalled = scriptPath != nil || hasVersionsDir

        let aliasFile = nvmDir.appendingPathComponent("alias/default")
        let aliasPath = aliasFile.path
        var defaultRaw: String?
        if isInstalled, let content = try? String(contentsOf: aliasFile, encoding: .utf8) {
            let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { defaultRaw = trimmed }
        }

        var defaultVersion: String?
        var aliasError: String?
        if let defaultRaw {
            defaultVersion = NVMAliasResolver.resolve(raw: defaultRaw, nvmDir: nvmDir)
            if defaultVersion == nil {
                aliasError = "alias/default 的内容 “\(defaultRaw)” 无法解析为已安装版本"
            }
        }

        let activeVersion = activeNodeVersion(pathEntries: pathEntries, nvmDir: nvmDir)

        var versions: [NodeVersion] = []
        if let names = try? fm.contentsOfDirectory(atPath: versionsDir.path) {
            let versionNames = names.filter { $0.hasPrefix("v") && VersionComparator.isVersionString($0) }
            for name in VersionComparator.sortDescending(versionNames) {
                let versionPath = versionsDir.appendingPathComponent(name).path
                let binPath = versionsDir.appendingPathComponent(name).appendingPathComponent("bin").path
                let normalized = VersionComparator.normalizeNodeVersion(name) ?? name
                let packages = readGlobalPackages(versionDir: versionsDir.appendingPathComponent(name))
                versions.append(NodeVersion(
                    version: normalized,
                    path: versionPath,
                    binPath: binPath,
                    isDefault: defaultVersion == normalized,
                    isActive: activeVersion == normalized,
                    globalPackages: packages
                ))
            }
        }

        return NVMInfo(
            isInstalled: isInstalled,
            nvmDir: nvmDir.path,
            nvmScriptPath: scriptPath,
            defaultAliasRaw: defaultRaw,
            defaultVersion: defaultVersion,
            defaultAliasPath: isInstalled ? aliasPath : nil,
            aliasError: aliasError,
            versions: versions
        )
    }

    public static func activeNodeVersion(pathEntries: [String], nvmDir: URL = defaultNvmDir()) -> String? {
        let fm = FileManager.default
        for directory in pathEntries {
            let candidate = URL(fileURLWithPath: directory).appendingPathComponent("node").path
            guard fm.isExecutableFile(atPath: candidate) else { continue }
            let real = URL(fileURLWithPath: candidate).resolvingSymlinksInPath().path
            if let version = SystemPathClassifier.nodeVersion(fromNVMExecutablePath: real) {
                return VersionComparator.normalizeNodeVersion(version)
            }
            // 只认第一个遇到的 node，若它不属于 nvm 则没有激活的 nvm 版本
            return nil
        }
        return nil
    }

    /// 扫描 fnm 根目录：版本位于 node-versions/vX.Y.Z/installation，默认版本是 aliases/default 符号链接。
    public static func scanFNM(
        fnmDir: URL = defaultFnmDir(),
        fnmExecutablePath: String? = nil,
        pathEntries: [String]
    ) -> FNMInfo {
        let fm = FileManager.default
        let versionsDir = fnmDir.appendingPathComponent("node-versions")
        var isDir: ObjCBool = false
        let hasVersionsDir = fm.fileExists(atPath: versionsDir.path, isDirectory: &isDir) && isDir.boolValue
        let isInstalled = fnmExecutablePath != nil || hasVersionsDir

        let aliasFile = fnmDir.appendingPathComponent("aliases/default")
        let aliasPath = aliasFile.path
        var defaultRaw: String?
        var defaultVersion: String?
        var aliasError: String?

        if isInstalled {
            if let destination = try? fm.destinationOfSymbolicLink(atPath: aliasPath) {
                let resolvedTarget: String
                if destination.hasPrefix("/") {
                    resolvedTarget = destination
                } else {
                    resolvedTarget = aliasFile.deletingLastPathComponent()
                        .appendingPathComponent(destination).path
                }
                let standardized = URL(fileURLWithPath: resolvedTarget).standardizedFileURL.path
                if let version = SystemPathClassifier.nodeVersion(fromFNMExecutablePath: standardized) {
                    defaultRaw = version
                    defaultVersion = version
                } else {
                    // 可能指向另一个别名，继续解析完整符号链接链
                    let real = URL(fileURLWithPath: aliasPath).resolvingSymlinksInPath().path
                    if let version = SystemPathClassifier.nodeVersion(fromFNMExecutablePath: real) {
                        defaultRaw = version
                        defaultVersion = version
                    } else {
                        defaultRaw = destination
                        aliasError = "aliases/default 指向 “\(destination)”，无法解析为已安装版本"
                    }
                }
            } else if fm.fileExists(atPath: aliasPath),
                      let content = try? String(contentsOf: aliasFile, encoding: .utf8) {
                let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    defaultRaw = trimmed
                    if let normalized = VersionComparator.normalizeNodeVersion(trimmed) {
                        defaultVersion = normalized
                    } else {
                        aliasError = "aliases/default 的内容 “\(trimmed)” 无法解析为已安装版本"
                    }
                }
            }
        }

        let activeVersion = activeFNMNodeVersion(pathEntries: pathEntries)

        var versions: [NodeVersion] = []
        if let names = try? fm.contentsOfDirectory(atPath: versionsDir.path) {
            let versionNames = names.filter { $0.hasPrefix("v") && VersionComparator.isVersionString($0) }
            for name in VersionComparator.sortDescending(versionNames) {
                let installationDir = versionsDir.appendingPathComponent(name).appendingPathComponent("installation")
                var isInstallDir: ObjCBool = false
                guard fm.fileExists(atPath: installationDir.path, isDirectory: &isInstallDir),
                      isInstallDir.boolValue else { continue }
                let normalized = VersionComparator.normalizeNodeVersion(name) ?? name
                let packages = readGlobalPackages(versionDir: installationDir)
                versions.append(NodeVersion(
                    version: normalized,
                    path: installationDir.path,
                    binPath: installationDir.appendingPathComponent("bin").path,
                    isDefault: defaultVersion == normalized,
                    isActive: activeVersion == normalized,
                    globalPackages: packages
                ))
            }
        }

        return FNMInfo(
            isInstalled: isInstalled,
            fnmDir: fnmDir.path,
            fnmExecutablePath: fnmExecutablePath,
            defaultAliasRaw: defaultRaw,
            defaultVersion: defaultVersion,
            defaultAliasPath: isInstalled ? aliasPath : nil,
            aliasError: aliasError,
            versions: versions
        )
    }

    public static func activeFNMNodeVersion(pathEntries: [String]) -> String? {
        let fm = FileManager.default
        for directory in pathEntries {
            let candidate = URL(fileURLWithPath: directory).appendingPathComponent("node").path
            guard fm.isExecutableFile(atPath: candidate) else { continue }
            let real = URL(fileURLWithPath: candidate).resolvingSymlinksInPath().path
            if let version = SystemPathClassifier.nodeVersion(fromFNMExecutablePath: real) {
                return VersionComparator.normalizeNodeVersion(version)
            }
            // 只认第一个遇到的 node，若它不属于 fnm 则没有激活的 fnm 版本
            return nil
        }
        return nil
    }

    public static func readGlobalPackages(versionDir: URL) -> [NodeGlobalPackage] {
        let fm = FileManager.default
        let modulesDir = versionDir.appendingPathComponent("lib/node_modules")
        guard let entries = try? fm.contentsOfDirectory(atPath: modulesDir.path) else { return [] }

        var packages: [NodeGlobalPackage] = []
        for entry in entries where !entry.hasPrefix(".") {
            let entryURL = modulesDir.appendingPathComponent(entry)
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: entryURL.path, isDirectory: &isDir), isDir.boolValue else { continue }

            if entry.hasPrefix("@") {
                guard let scoped = try? fm.contentsOfDirectory(atPath: entryURL.path) else { continue }
                for child in scoped where !child.hasPrefix(".") {
                    let packageDir = entryURL.appendingPathComponent(child)
                    if let parsed = readPackage(at: packageDir) {
                        packages.append(makeGlobalPackage(from: parsed))
                    }
                }
            } else {
                if let parsed = readPackage(at: entryURL) {
                    packages.append(makeGlobalPackage(from: parsed))
                }
            }
        }
        return packages.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private static func makeGlobalPackage(from parsed: ParsedNpmPackage) -> NodeGlobalPackage {
        NodeGlobalPackage(
            name: parsed.name,
            version: parsed.version,
            summary: parsed.summary,
            binCommands: parsed.binCommands,
            toolID: ToolCatalog.byNPMPackage[parsed.name]
        )
    }

    public static func readPackage(at packageDir: URL) -> ParsedNpmPackage? {
        let packageJSON = packageDir.appendingPathComponent("package.json")
        guard let data = try? Data(contentsOf: packageJSON) else { return nil }
        return parsePackageJSON(data)
    }

    public static func parsePackageJSON(_ data: Data) -> ParsedNpmPackage? {
        struct BinField: Decodable {
            let commands: [String]

            init(from decoder: Decoder) throws {
                let container = try decoder.singleValueContainer()
                if (try? container.decode(String.self)) != nil {
                    // bin 为字符串时表示脚本路径，命令名应回退为包名末段
                    self.commands = []
                    return
                }
                let map = try container.decode([String: String].self)
                self.commands = map.keys.sorted()
            }
        }

        struct PackageJSON: Decodable {
            let name: String?
            let version: String?
            let description: String?
            let bin: BinField?
        }

        guard let package = try? JSONDecoder().decode(PackageJSON.self, from: data),
              let name = package.name, !name.isEmpty,
              let version = package.version, !version.isEmpty else {
            return nil
        }

        let shortName: String
        if name.hasPrefix("@"), let slash = name.lastIndex(of: "/") {
            shortName = String(name[name.index(after: slash)...])
        } else {
            shortName = name
        }
        var commands = package.bin?.commands ?? []
        if commands.isEmpty {
            commands = [shortName]
        }

        var summary: String?
        if let raw = package.description?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty {
            let collapsed = raw.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).joined(separator: " ")
            summary = collapsed.count > 180 ? String(collapsed.prefix(177)) + "..." : collapsed
        }

        var seen = Set<String>()
        let uniqueCommands = commands.filter { seen.insert($0).inserted }
        return ParsedNpmPackage(name: name, version: version, summary: summary, binCommands: uniqueCommands)
    }
}
