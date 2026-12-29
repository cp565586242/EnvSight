import Foundation

public enum EnvironmentScanner {
    public static func scan(progress: ((String) -> Void)? = nil) -> ScanSnapshot {
        let startedAt = Date()

        // 1. 登录 shell 的 PATH
        progress?("读取登录 shell 的 PATH")
        let shell = readLoginPath()
        let pathEntries = PathAuditor.audit(rawPath: shell.raw)
        let nonSystemEntries = pathEntries.filter { $0.exists && $0.isDirectory && !$0.isSystem }
        let pathDirectories = nonSystemEntries.map(\.path)

        // 2. Homebrew
        progress?("检查 Homebrew 软件与后台服务")
        let brewScan = HomebrewScanner.scan(path: shell.raw)

        // 3. nvm / fnm / Node 版本与全局包
        progress?("梳理 nvm / fnm、Node 版本与全局包")
        let nvmDir = resolvedNvmDir()
        let nvm = NodeScanner.scan(nvmDir: nvmDir, pathEntries: pathDirectories)
        let fnmDir = resolvedFnmDir(shellFnmDir: shell.fnmDir)
        let fnmExecutable = resolvedFNMExecutable(pathRaw: shell.raw, fnmDir: fnmDir)
        let fnm = NodeScanner.scanFNM(fnmDir: fnmDir, fnmExecutablePath: fnmExecutable, pathEntries: pathDirectories)
        let nodeManager = NodeManagerInfo.resolve(nvm: nvm, fnm: fnm)

        // 4. npm registry
        progress?("读取 npm registry 配置")
        let npmrcURL = resolvedNpmrcURL()
        var registry = scanRegistry(npmrcURL: npmrcURL)

        // 5. 构建工具清单
        progress?("发现 PATH 中的隐藏命令")
        let built = buildTools(
            pathEntries: pathEntries,
            nonSystemEntries: nonSystemEntries,
            brewScan: brewScan,
            nodeManager: nodeManager,
            home: FileManager.default.homeDirectoryForCurrentUser.path
        )
        var tools = built.tools
        var services = brewScan.services
        attachServices(&services, to: &tools, brewScan: brewScan)

        if let nrm = tools.first(where: { $0.id == "nrm" }), let primary = nrm.primaryInstallation {
            registry.nrmInstalled = true
            registry.nrmVersion = primary.version
            registry.nrmPath = primary.path
        }

        // 6. 未安装的常用工具与体检
        progress?("生成环境体检结果")
        let installedCatalogIDs = Set(tools.filter(\.isCataloged).map(\.id))
        let missingTools: [MissingTool] = ToolCatalog.entries.compactMap { entry in
            guard entry.featuredMissing, !installedCatalogIDs.contains(entry.id),
                  let installCommand = entry.installCommand else { return nil }
            return MissingTool(
                id: entry.id,
                name: entry.name,
                command: entry.command,
                category: entry.category,
                summary: entry.summary,
                installCommand: installCommand,
                homepage: entry.homepage
            )
        }

        var warnings = brewScan.warnings
        let findings = buildFindings(
            pathEntries: pathEntries,
            shell: shell,
            brewWarnings: brewScan.warnings,
            services: services,
            nodeManager: nodeManager,
            registry: registry,
            missingTools: missingTools
        )
        if !shell.fromLogin {
            warnings.append("未能读取登录 shell 的 PATH，已回退到应用进程环境")
        }
        if let registryError = registryReadError(npmrcURL: npmrcURL) {
            warnings.append(registryError)
        }

        // 7. Nginx 配置项目（仅在检测到 Nginx 时解析）
        progress?("解析 Nginx 项目配置")
        let nginxBinary = tools.first(where: { $0.id == "nginx" })?.primaryInstallation?.path
            ?? ExecutableLocator.find("nginx", inPath: shell.raw)
        let nginxRunning = services.first(where: { $0.name == "nginx" })?.isRunning ?? false
        let nginxInfo = NginxConfigScanner.scan(binaryPath: nginxBinary, isRunning: nginxRunning)

        return ScanSnapshot(
            scannedAt: Date(),
            duration: Date().timeIntervalSince(startedAt),
            shellName: shell.shellName,
            pathFromLoginShell: shell.fromLogin,
            pathRaw: shell.raw,
            pathEntries: pathEntries,
            tools: tools,
            services: services,
            nvm: nvm,
            fnm: fnm,
            registry: registry,
            health: findings,
            missingTools: missingTools,
            warnings: warnings,
            brewInstalled: brewScan.installed,
            brewPrefix: brewScan.prefix,
            brewExecutablePath: brewScan.brewPath,
            brewVersion: brewScan.version,
            brewFormulaCount: brewScan.formulae.count,
            brewLibraryCount: built.brewLibraryCount,
            customCommandCount: built.customCommandCount,
            brewFormulae: brewScan.formulae,
            nginx: nginxInfo
        )
    }

    // MARK: - 环境路径解析

    static func resolvedNvmDir() -> URL {
        let env = ProcessInfo.processInfo.environment
        if let value = env["NVM_DIR"], !value.trimmingCharacters(in: .whitespaces).isEmpty {
            return URL(fileURLWithPath: (value as NSString).expandingTildeInPath)
        }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".nvm")
    }

    /// 优先使用登录 shell 中的 FNM_DIR（可覆盖只在 .zshrc 里 export 的情况），
    /// 其次使用应用进程环境，最后探测常见 fnm 数据目录。
    public static func resolvedFnmDir(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        shellFnmDir: String? = nil
    ) -> URL {
        if let shellValue = shellFnmDir?.trimmingCharacters(in: .whitespacesAndNewlines), !shellValue.isEmpty {
            return URL(fileURLWithPath: (shellValue as NSString).expandingTildeInPath)
        }
        let env = ProcessInfo.processInfo.environment
        if let value = env["FNM_DIR"], !value.trimmingCharacters(in: .whitespaces).isEmpty {
            return URL(fileURLWithPath: (value as NSString).expandingTildeInPath)
        }
        let candidates = [
            home.appendingPathComponent(".local/share/fnm"),
            home.appendingPathComponent(".fnm"),
            home.appendingPathComponent("Library/Application Support/fnm")
        ]
        let fm = FileManager.default
        for candidate in candidates {
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: candidate.appendingPathComponent("node-versions").path, isDirectory: &isDir),
               isDir.boolValue {
                return candidate
            }
            if fm.fileExists(atPath: candidate.appendingPathComponent("aliases").path, isDirectory: &isDir),
               isDir.boolValue {
                return candidate
            }
        }
        return candidates[0]
    }

    static func resolvedFNMExecutable(pathRaw: String, fnmDir: URL) -> String? {
        if let found = ExecutableLocator.find("fnm", inPath: pathRaw) {
            return found
        }
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let candidates = [
            fnmDir.appendingPathComponent("fnm").path,
            "/opt/homebrew/bin/fnm",
            "/usr/local/bin/fnm",
            home + "/.local/bin/fnm",
            home + "/.cargo/bin/fnm"
        ]
        return candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) })
    }

    static func resolvedNpmrcURL() -> URL {
        let env = ProcessInfo.processInfo.environment
        if let value = env["NPM_CONFIG_USERCONFIG"], !value.trimmingCharacters(in: .whitespaces).isEmpty {
            return URL(fileURLWithPath: (value as NSString).expandingTildeInPath)
        }
        return NPMRCManager.defaultNPMRCURL()
    }

    public struct ShellPathReadResult: Sendable {
        public let raw: String
        public let fromLogin: Bool
        public let shellName: String
        public let fnmDir: String?

        public init(raw: String, fromLogin: Bool, shellName: String, fnmDir: String? = nil) {
            self.raw = raw
            self.fromLogin = fromLogin
            self.shellName = shellName
            self.fnmDir = fnmDir
        }
    }

    public static func readLoginPath() -> ShellPathReadResult {
        let env = ProcessInfo.processInfo.environment
        let envShell = env["SHELL"] ?? "/bin/zsh"
        let shellName = URL(fileURLWithPath: envShell).lastPathComponent
        let code = "printf \"\(ShellPathParser.beginMarker)%s\(ShellPathParser.endMarker)\\n\(ShellPathParser.fnmDirBeginMarker)%s\(ShellPathParser.fnmDirEndMarker)\" \"$PATH\" \"${FNM_DIR-}\""
        let fm = FileManager.default

        var attempts: [(path: String, label: String)] = []
        if shellName == "bash" {
            attempts.append(("/bin/bash", "bash"))
        } else if shellName == "zsh" {
            attempts.append((fm.isExecutableFile(atPath: envShell) ? envShell : "/bin/zsh", "zsh"))
        }
        // 其他 shell（fish 等）先尝试 zsh 配置，再回退
        if attempts.isEmpty {
            attempts.append(("/bin/zsh", "zsh"))
            attempts.append(("/bin/bash", "bash"))
        }

        for attempt in attempts where fm.isExecutableFile(atPath: attempt.path) {
            let result = ProcessRunner.run(
                executable: attempt.path,
                arguments: ["-lic", code],
                environment: ["NO_COLOR": "1", "TERM": "dumb"],
                timeout: 6
            )
            if let extracted = ShellPathParser.extractPath(from: result.stdoutText)
                ?? ShellPathParser.extractPath(from: result.stderrText), !extracted.isEmpty {
                let fnmDir = ShellPathParser.extractFnmDir(from: result.stdoutText)
                    ?? ShellPathParser.extractFnmDir(from: result.stderrText)
                return ShellPathReadResult(raw: extracted, fromLogin: true, shellName: attempt.label, fnmDir: fnmDir)
            }
        }

        let fallback = env["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"
        return ShellPathReadResult(raw: fallback, fromLogin: false, shellName: shellName.isEmpty ? "unknown" : shellName)
    }

    // MARK: - Registry

    static func scanRegistry(npmrcURL: URL) -> NPMRegistryState {
        let effective = NPMRCManager.effectiveRegistry(from: npmrcURL)
        let matched = RegistryPresets.match(url: effective.url)
        let official = RegistryPresets.normalize(RegistryPresets.officialURL)
        let normalizedCurrent = RegistryPresets.normalize(effective.url)
        let displayURL: String
        if matched != nil {
            displayURL = matched?.url ?? effective.url
        } else {
            displayURL = effective.url
        }
        let isDefault = !effective.isExplicit || normalizedCurrent == official
        let currentName: String
        if let matched {
            currentName = matched.name
        } else if normalizedCurrent == official {
            currentName = "npm 官方源"
        } else {
            currentName = "自定义源"
        }

        let env = ProcessInfo.processInfo.environment
        let envOverride = [env["npm_config_registry"], env["NPM_CONFIG_REGISTRY"]]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first(where: { !$0.isEmpty })

        return NPMRegistryState(
            currentURL: displayURL,
            currentName: currentName,
            currentPresetID: matched?.id ?? (normalizedCurrent == official ? "npm" : nil),
            isDefault: isDefault,
            npmrcPath: npmrcURL.path,
            npmrcExists: effective.exists,
            envOverride: envOverride,
            nrmInstalled: false,
            nrmVersion: nil,
            nrmPath: nil,
            presets: RegistryPresets.all
        )
    }

    private static func registryReadError(npmrcURL: URL) -> String? {
        let result = NPMRCManager.effectiveRegistry(from: npmrcURL)
        if let error = result.error {
            return "读取 npm 配置失败：\(error)"
        }
        return nil
    }

    // MARK: - 工具构建

    private struct PathClassification {
        let source: InstallSource
        let version: String?
        let formula: String?
        let packageName: String?
        let context: String
        let logicalKey: String?
        let outdated: Bool
        let latestVersion: String?
    }

    private struct BuiltTools {
        var tools: [ToolItem]
        var brewLibraryCount: Int
        var customCommandCount: Int
    }

    private static func buildTools(
        pathEntries: [PathEntryInfo],
        nonSystemEntries: [PathEntryInfo],
        brewScan: BrewScanResult,
        nodeManager: NodeManagerInfo,
        home: String
    ) -> BuiltTools {
        let fm = FileManager.default
        var installationsByTool: [String: [ToolInstallation]] = [:]
        var seenKeysByTool: [String: Set<String>] = [:]

        func addInstallation(
            toolID: String,
            path: String,
            version: String?,
            source: InstallSource,
            context: String?,
            packageName: String? = nil,
            formula: String? = nil,
            pathIndex: Int? = nil,
            logicalKey: String? = nil,
            outdated: Bool = false,
            latestVersion: String? = nil
        ) {
            guard ToolCatalog.byID[toolID] != nil else { return }
            let real = resolveRealPath(path)
            var keys: [String] = []
            if fm.fileExists(atPath: path) {
                keys.append("real:\(real)")
            }
            if let logicalKey { keys.append("logical:\(logicalKey)") }
            var seen = seenKeysByTool[toolID] ?? []
            if keys.contains(where: { seen.contains($0) }) { return }
            for key in keys { seen.insert(key) }
            seenKeysByTool[toolID] = seen
            let installation = ToolInstallation(
                path: path,
                realPath: fm.fileExists(atPath: path) ? real : nil,
                version: version,
                source: source,
                context: context,
                packageName: packageName,
                formula: formula,
                isSymlink: isSymbolicLink(path),
                pathIndex: pathIndex,
                isOutdated: outdated,
                latestVersion: latestVersion
            )
            installationsByTool[toolID, default: []].append(installation)
        }

        // A. PATH 目录中的内置目录工具
        for entry in nonSystemEntries {
            for catalogEntry in ToolCatalog.entries {
                guard let (command, fullPath) = firstExistingCommand(in: entry.path, commands: catalogEntry.commands) else { continue }
                let cls = classifyPath(
                    path: fullPath,
                    command: command,
                    toolID: catalogEntry.id,
                    brewScan: brewScan,
                    home: home
                )
                addInstallation(
                    toolID: catalogEntry.id,
                    path: fullPath,
                    version: cls.version,
                    source: cls.source,
                    context: cls.context,
                    packageName: cls.packageName,
                    formula: cls.formula,
                    pathIndex: entry.index,
                    logicalKey: cls.logicalKey,
                    outdated: cls.outdated,
                    latestVersion: cls.latestVersion
                )
            }
        }

        // B. 固定路径候选（例如未加入 PATH 的 Homebrew）
        for catalogEntry in ToolCatalog.entries where !catalogEntry.pathCandidates.isEmpty {
            for candidate in catalogEntry.pathCandidates where isExecutableFile(candidate) {
                let idx = pathIndexForFile(candidate, entries: nonSystemEntries)
                let version = catalogEntry.id == "homebrew" ? brewScan.version : nil
                let source: InstallSource = catalogEntry.id == "homebrew" ? .homebrew : .manual
                let context = catalogEntry.id == "homebrew" ? "Homebrew 安装" : "固定路径"
                addInstallation(
                    toolID: catalogEntry.id,
                    path: candidate,
                    version: version,
                    source: source,
                    context: context,
                    pathIndex: idx,
                    logicalKey: "candidate:\(candidate)"
                )
                break
            }
        }

        // C. Homebrew 公式映射
        for formula in brewScan.formulae {
            guard let toolID = ToolCatalog.brewCatalogID(forFormula: formula.name),
                  let catalogEntry = ToolCatalog.byID[toolID],
                  let version = formula.primaryVersion else { continue }
            let context = "Homebrew · \(formula.name)" + (formula.installedOnRequest ? "" : " · 依赖")
            let logicalKey = "brew:\(formula.name):\(version)"

            if toolID == "nvm" {
                let prefix = brewScan.prefix ?? ""
                let candidates = [
                    prefix + "/opt/\(formula.name)/libexec/nvm.sh",
                    prefix + "/opt/\(formula.name)/nvm.sh"
                ]
                if let path = candidates.first(where: { fm.fileExists(atPath: $0) }) {
                    addInstallation(
                        toolID: toolID,
                        path: path,
                        version: version,
                        source: .homebrew,
                        context: context,
                        formula: formula.name,
                        logicalKey: logicalKey
                    )
                }
                continue
            }

            if let (command, path) = brewInstallationPath(
                formula: formula.name,
                prefix: brewScan.prefix,
                commands: catalogEntry.commands,
                commandLinks: brewScan.commandLinksByFormula[formula.name] ?? [:]
            ) {
                let idx = pathIndexForFile(path, entries: nonSystemEntries)
                _ = command
                addInstallation(
                    toolID: toolID,
                    path: path,
                    version: version,
                    source: .homebrew,
                    context: context,
                    formula: formula.name,
                    pathIndex: idx,
                    logicalKey: logicalKey,
                    outdated: formula.outdated,
                    latestVersion: formula.latestVersion
                )
            }
        }

        // D. Node 版本管理器自身、Node 版本与各版本全局 npm 包
        if nodeManager.isInstalled {
            if nodeManager.kind == .nvm,
               let scriptPath = nodeManager.scriptPath, fm.fileExists(atPath: scriptPath) {
                let brewRecord = brewScan.formula(named: "nvm")
                let isBrewScript = resolveRealPath(scriptPath).contains("/Cellar/nvm/")
                addInstallation(
                    toolID: "nvm",
                    path: scriptPath,
                    version: brewRecord?.primaryVersion,
                    source: isBrewScript ? .homebrew : .nvm,
                    context: isBrewScript ? "Homebrew · nvm.sh" : "nvm 脚本",
                    formula: isBrewScript ? "nvm" : nil,
                    logicalKey: "nvm:script"
                )
            }
            if nodeManager.kind == .fnm,
               let fnmPath = nodeManager.executablePath, isExecutableFile(fnmPath) {
                let brewRecord = brewScan.formula(named: "fnm")
                let isBrewBinary = resolveRealPath(fnmPath).contains("/Cellar/fnm/")
                addInstallation(
                    toolID: "fnm",
                    path: fnmPath,
                    version: brewRecord?.primaryVersion,
                    source: isBrewBinary ? .homebrew : .fnm,
                    context: isBrewBinary ? "Homebrew · fnm" : "fnm 可执行文件",
                    formula: isBrewBinary ? "fnm" : nil,
                    logicalKey: "fnm:binary"
                )
            }

            for nodeVersion in nodeManager.versions {
                let nodeBinary = nodeVersion.binPath + "/node"
                let nodeIdx = nonSystemEntries.first(where: { $0.path == nodeVersion.binPath })?.index
                let nodeSource: InstallSource = nodeManager.kind == .fnm ? .fnm : .nvm
                addInstallation(
                    toolID: "node",
                    path: nodeBinary,
                    version: nodeVersion.version,
                    source: nodeSource,
                    context: "\(nodeManager.displayName) · \(nodeVersion.version)",
                    pathIndex: nodeIdx,
                    logicalKey: "\(nodeManager.kind.rawValue)node:\(nodeVersion.version)"
                )

                for pkg in nodeVersion.globalPackages {
                    guard let toolID = pkg.toolID, let catalogEntry = ToolCatalog.byID[toolID] else { continue }
                    let available = catalogEntry.commands.filter { isExecutableFile(nodeVersion.binPath + "/" + $0) }
                    let command = catalogEntry.commands.first(where: { pkg.binCommands.contains($0) && available.contains($0) })
                        ?? pkg.binCommands.first(where: { available.contains($0) })
                        ?? available.first
                    guard let command else { continue }

                    let bundled = toolID == "npm" || toolID == "corepack"
                    let source: InstallSource = bundled ? .nodeBundled : .npmGlobal
                    let context = bundled ? "Node \(nodeVersion.version) 附带" : "Node \(nodeVersion.version) 全局包"
                    addInstallation(
                        toolID: toolID,
                        path: nodeVersion.binPath + "/" + command,
                        version: pkg.version,
                        source: source,
                        context: context,
                        packageName: pkg.name,
                        pathIndex: nodeIdx,
                        logicalKey: "nodepkg:\(nodeVersion.version):\(pkg.name)"
                    )
                }
            }
        }

        // E. 组装目录工具并补齐版本号
        var catalogTools: [ToolItem] = []
        var probeCount = 0
        let maxProbes = 12
        for catalogEntry in ToolCatalog.entries {
            guard var installs = installationsByTool[catalogEntry.id], !installs.isEmpty else { continue }

            // 版本回填：Homebrew 自身版本已知
            if catalogEntry.id == "homebrew", let brewVersion = brewScan.version {
                for index in installs.indices where installs[index].version == nil {
                    installs[index].version = brewVersion
                }
            }

            if let primaryIndex = primaryInstallationIndex(in: installs), installs[primaryIndex].version == nil,
               let args = catalogEntry.versionArgs, probeCount < maxProbes {
                let executable = installs[primaryIndex].path
                if isExecutableFile(executable) {
                    probeCount += 1
                    if let probed = VersionProbe.probe(executable: executable, arguments: args) {
                        installs[primaryIndex].version = probed
                    }
                }
            }

            let formula = installs.compactMap(\.formula).first ?? catalogEntry.brewExact.first
            let tool = ToolItem(
                id: catalogEntry.id,
                name: catalogEntry.name,
                command: catalogEntry.command,
                aliases: catalogEntry.commands,
                category: catalogEntry.category,
                summary: catalogEntry.summary,
                homepage: catalogEntry.homepage,
                installCommand: catalogEntry.installCommand,
                brewFormula: formula,
                serviceName: nil,
                isCataloged: true,
                installations: installs
            )
            catalogTools.append(tool)
        }

        // F. 动态发现：Homebrew 依赖/未收录公式
        var dynamicBrewTools: [ToolItem] = []
        var dynamicBrewFormulae = Set<String>()
        var libraryCount = 0

        for formula in brewScan.formulae {
            if ToolCatalog.brewCatalogID(forFormula: formula.name) != nil { continue }
            let commandLinks = brewScan.commandLinksByFormula[formula.name] ?? [:]
            guard !commandLinks.isEmpty else {
                libraryCount += 1
                continue
            }
            let baseName = formula.name.split(separator: "@").first.map(String.init) ?? formula.name
            let primaryCommand = commandLinks[baseName] != nil ? baseName : (commandLinks.keys.sorted().first ?? baseName)
            guard let primaryPath = commandLinks[primaryCommand], !ToolCatalog.allCommands.contains(primaryCommand) else {
                libraryCount += 1
                continue
            }
            let tool = makeDynamicBrewTool(
                formula: formula,
                primaryCommand: primaryCommand,
                aliases: commandLinks.keys.sorted(),
                primaryPath: primaryPath,
                pathIndex: pathIndexForFile(primaryPath, entries: nonSystemEntries)
            )
            dynamicBrewTools.append(tool)
            dynamicBrewFormulae.insert(formula.name)
        }
        dynamicBrewTools.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }

        // G. 动态发现：未收录的 npm 全局包
        struct PackageGroup {
            var parsed: ParsedNpmPackage
            var command: String
            var installs: [(version: NodeVersion, path: String)]
        }
        var packageGroups: [String: PackageGroup] = [:]
        var allNodeBinCommands = Set<String>()
        for version in nodeManager.versions {
            for pkg in version.globalPackages {
                allNodeBinCommands.formUnion(pkg.binCommands)
                guard pkg.toolID == nil else { continue }
                let available = pkg.binCommands.filter { isExecutableFile(version.binPath + "/" + $0) }
                guard let command = available.first else { continue }
                let parsed = ParsedNpmPackage(name: pkg.name, version: pkg.version, summary: pkg.summary, binCommands: pkg.binCommands)
                if var group = packageGroups[pkg.name] {
                    group.installs.append((version, version.binPath + "/" + command))
                    packageGroups[pkg.name] = group
                } else {
                    packageGroups[pkg.name] = PackageGroup(
                        parsed: parsed,
                        command: command,
                        installs: [(version, version.binPath + "/" + command)]
                    )
                }
            }
        }
        var dynamicOtherTools: [ToolItem] = []
        for (_, group) in packageGroups.sorted(by: { $0.key < $1.key }) {
            let aliases = ([group.command] + group.parsed.binCommands).reduce(into: [String]()) { result, item in
                if !result.contains(item) { result.append(item) }
            }
            let installs: [ToolInstallation] = group.installs.map { item in
                ToolInstallation(
                    path: item.path,
                    realPath: resolveRealPath(item.path),
                    version: group.parsed.version,
                    source: .npmGlobal,
                    context: "Node \(item.version.version) 全局包",
                    packageName: group.parsed.name,
                    isSymlink: isSymbolicLink(item.path),
                    pathIndex: nonSystemEntries.first(where: { $0.path == item.version.binPath })?.index
                )
            }
            dynamicOtherTools.append(ToolItem(
                id: "npm.\(group.parsed.name)",
                name: packageShortName(group.parsed.name),
                command: group.command,
                aliases: aliases,
                category: .other,
                summary: group.parsed.summary ?? "通过 npm 全局安装的 Node.js 命令行包，未收录于内置目录。",
                homepage: nil,
                installCommand: "npm install -g \(group.parsed.name)",
                brewFormula: nil,
                serviceName: nil,
                isCataloged: false,
                installations: installs
            ))
        }
        let unknownNodePackageToolCount = dynamicOtherTools.count

        // H. 动态发现：自定义 PATH 中的其他可执行命令
        var handledCommands = ToolCatalog.allCommands
        handledCommands.formUnion(allNodeBinCommands)
        var dynamicOtherByID: [String: ToolItem] = [:]
        var dynamicOtherOrder: [String] = []

        for entry in nonSystemEntries {
            let names = PathAuditor.executableNames(in: entry.path)
            for name in names {
                if handledCommands.contains(name) { continue }
                let fullPath = entry.path + "/" + name
                let real = resolveRealPath(fullPath)
                if let (formula, version) = BrewPathParser.formulaAndVersion(fromRealPath: real) {
                    if ToolCatalog.brewCatalogID(forFormula: formula) != nil { continue }
                    if dynamicBrewFormulae.contains(formula) { continue }
                    // 未链接但通过 PATH 引入的未收录 Homebrew 公式
                    let record = brewScan.formula(named: formula) ?? BrewFormulaRecord(
                        name: formula,
                        installedVersions: [version],
                        installedOnRequest: true
                    )
                    let tool = makeDynamicBrewTool(
                        formula: record,
                        primaryCommand: name,
                        aliases: [name],
                        primaryPath: fullPath,
                        pathIndex: entry.index
                    )
                    dynamicBrewTools.append(tool)
                    dynamicBrewFormulae.insert(formula)
                    continue
                }
                // Node 全局包的可执行文件已由 catalog 或上方 packageGroups 处理
                if nodePackageFromPath(real) != nil { continue }

                let cls = classifyGeneric(path: fullPath, realPath: real, entryDirectory: entry.path, home: home)
                let toolID = "cmd.\(name)"
                let installation = ToolInstallation(
                    path: fullPath,
                    realPath: real,
                    version: nil,
                    source: cls.source,
                    context: cls.context,
                    isSymlink: isSymbolicLink(fullPath),
                    pathIndex: entry.index
                )
                if var existing = dynamicOtherByID[toolID] {
                    if !existing.installations.contains(where: { ($0.realPath ?? $0.path) == real }) {
                        existing.installations.append(installation)
                        dynamicOtherByID[toolID] = existing
                    }
                } else {
                    dynamicOtherByID[toolID] = ToolItem(
                        id: toolID,
                        name: name,
                        command: name,
                        aliases: [name],
                        category: .other,
                        summary: cls.summary,
                        homepage: nil,
                        installCommand: nil,
                        brewFormula: nil,
                        serviceName: nil,
                        isCataloged: false,
                        installations: [installation]
                    )
                    dynamicOtherOrder.append(toolID)
                }
            }
        }
        let genericTools = dynamicOtherOrder.compactMap { dynamicOtherByID[$0] }
        dynamicOtherTools.append(contentsOf: genericTools)
        dynamicBrewTools.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }

        let customCount = unknownNodePackageToolCount + genericTools.count
        return BuiltTools(
            tools: catalogTools + dynamicBrewTools + dynamicOtherTools,
            brewLibraryCount: libraryCount,
            customCommandCount: customCount
        )
    }

    private static func packageShortName(_ name: String) -> String {
        if name.hasPrefix("@"), let slash = name.lastIndex(of: "/") {
            return String(name[name.index(after: slash)...])
        }
        return name
    }

    private static func makeDynamicBrewTool(
        formula: BrewFormulaRecord,
        primaryCommand: String,
        aliases: [String],
        primaryPath: String,
        pathIndex: Int?
    ) -> ToolItem {
        var summary = formula.desc?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if summary.isEmpty { summary = "Homebrew 安装的命令行组件。" }
        if !formula.installedOnRequest {
            summary += "（作为其他公式的依赖安装）"
        }
        let context = "Homebrew · \(formula.name)" + (formula.installedOnRequest ? "" : " · 依赖")
        let installation = ToolInstallation(
            path: primaryPath,
            realPath: resolveRealPath(primaryPath),
            version: formula.primaryVersion,
            source: .homebrew,
            context: context,
            formula: formula.name,
            isSymlink: isSymbolicLink(primaryPath),
            pathIndex: pathIndex,
            isOutdated: formula.outdated,
            latestVersion: formula.latestVersion
        )
        return ToolItem(
            id: "brew.\(formula.name)",
            name: formula.name,
            command: primaryCommand,
            aliases: aliases,
            category: .other,
            summary: summary,
            homepage: formula.homepage,
            installCommand: "brew install \(formula.name)",
            brewFormula: formula.name,
            serviceName: nil,
            isCataloged: false,
            installations: [installation]
        )
    }

    private struct GenericClassification {
        let source: InstallSource
        let context: String
        let summary: String
    }

    private static func classifyGeneric(path: String, realPath: String, entryDirectory: String, home: String) -> GenericClassification {
        let abbrev = ShellPathParser.abbreviateHome(entryDirectory, home: home)
        let combined = path + " | " + realPath
        if combined.contains("/Library/pnpm") || combined.contains("/.pnpm/") {
            return GenericClassification(
                source: .pnpmGlobal,
                context: "pnpm 全局目录",
                summary: "由 pnpm 全局安装到 pnpm 目录的命令行工具，不在 macOS 自带命令之列。"
            )
        }
        if combined.contains("/pipx/venvs/") {
            return GenericClassification(
                source: .pipx,
                context: "pipx 虚拟环境",
                summary: "由 pipx 隔离环境安装的 Python 命令行工具。"
            )
        }
        if path.hasPrefix(home + "/.local/") || realPath.hasPrefix(home + "/.local/") {
            return GenericClassification(
                source: .localTool,
                context: "本地工具 · \(abbrev)",
                summary: "在本地工具目录中发现的隐藏可执行命令，不在 macOS 自带命令之列。"
            )
        }
        if path.contains("/.cargo/bin/") || realPath.contains("/.cargo/bin/") {
            return GenericClassification(
                source: .localTool,
                context: "Cargo 工具链",
                summary: "在 Cargo 工具链目录中发现的命令行工具。"
            )
        }
        if path.hasPrefix(home + "/.claude/") || path.hasPrefix(home + "/.claude") {
            return GenericClassification(
                source: .localTool,
                context: "本地工具 · \(abbrev)",
                summary: "在本地代理或工具目录中发现的隐藏可执行命令，不在 macOS 自带命令之列。"
            )
        }
        return GenericClassification(
            source: .manual,
            context: "PATH · \(abbrev)",
            summary: "在自定义 PATH 目录中发现的隐藏可执行命令，不在 macOS 自带命令之列。"
        )
    }

    private static func classifyPath(
        path: String,
        command: String,
        toolID: String,
        brewScan: BrewScanResult,
        home: String
    ) -> PathClassification {
        let real = resolveRealPath(path)

        if toolID == "homebrew" {
            return PathClassification(
                source: .homebrew, version: nil, formula: nil, packageName: nil,
                context: "Homebrew 安装", logicalKey: nil, outdated: false, latestVersion: nil
            )
        }

        if let (formula, version) = BrewPathParser.formulaAndVersion(fromRealPath: real) {
            let record = brewScan.formula(named: formula)
            let dependency = record?.installedOnRequest == false
            let context = "Homebrew · \(formula)" + (dependency ? " · 依赖" : "")
            return PathClassification(
                source: .homebrew,
                version: version,
                formula: formula,
                packageName: nil,
                context: context,
                logicalKey: "brew:\(formula):\(version)",
                outdated: record?.outdated ?? false,
                latestVersion: record?.latestVersion
            )
        }

        if let (nodeVersion, packageName) = nodePackageFromPath(real) {
            let packageDir = nvmPackageDirectory(fromRealPath: real, packageName: packageName)
            let parsed = packageDir.flatMap { NodeScanner.readPackage(at: URL(fileURLWithPath: $0)) }
            let bundled = command == "npm" || command == "npx" || command == "corepack" || toolID == "npm" || toolID == "corepack"
            let context = bundled ? "Node \(nodeVersion) 附带" : "Node \(nodeVersion) 全局包"
            return PathClassification(
                source: bundled ? .nodeBundled : .npmGlobal,
                version: parsed?.version,
                formula: nil,
                packageName: packageName,
                context: context,
                logicalKey: "nodepkg:\(nodeVersion):\(packageName)",
                outdated: false,
                latestVersion: nil
            )
        }

        if let nodeVersion = SystemPathClassifier.nodeVersion(fromNVMExecutablePath: real)
            ?? SystemPathClassifier.nodeVersion(fromNVMExecutablePath: path) {
            return PathClassification(
                source: .nvm,
                version: nodeVersion,
                formula: nil,
                packageName: nil,
                context: "nvm · \(nodeVersion)",
                logicalKey: "nvmnode:\(nodeVersion)",
                outdated: false,
                latestVersion: nil
            )
        }

        if let nodeVersion = SystemPathClassifier.nodeVersion(fromFNMExecutablePath: real)
            ?? SystemPathClassifier.nodeVersion(fromFNMExecutablePath: path) {
            return PathClassification(
                source: .fnm,
                version: nodeVersion,
                formula: nil,
                packageName: nil,
                context: "fnm · \(nodeVersion)",
                logicalKey: "fnmnode:\(nodeVersion)",
                outdated: false,
                latestVersion: nil
            )
        }

        let combined = path + " | " + real
        if combined.contains("/Library/pnpm") || combined.contains("/.pnpm/") {
            return PathClassification(
                source: .pnpmGlobal, version: nil, formula: nil, packageName: nil,
                context: "pnpm 全局目录", logicalKey: nil, outdated: false, latestVersion: nil
            )
        }
        if combined.contains("/pipx/venvs/") {
            return PathClassification(
                source: .pipx, version: nil, formula: nil, packageName: nil,
                context: "pipx 虚拟环境", logicalKey: nil, outdated: false, latestVersion: nil
            )
        }
        if path.hasPrefix(home + "/.local/") || real.hasPrefix(home + "/.local/") {
            return PathClassification(
                source: .localTool, version: nil, formula: nil, packageName: nil,
                context: "本地工具目录", logicalKey: nil, outdated: false, latestVersion: nil
            )
        }
        let parent = URL(fileURLWithPath: path).deletingLastPathComponent().path
        return PathClassification(
            source: .manual,
            version: nil,
            formula: nil,
            packageName: nil,
            context: "PATH · \(ShellPathParser.abbreviateHome(parent, home: home))",
            logicalKey: nil,
            outdated: false,
            latestVersion: nil
        )
    }

    // MARK: - 服务关联

    private static func attachServices(_ services: inout [ServiceInfo], to tools: inout [ToolItem], brewScan: BrewScanResult) {
        for index in services.indices {
            let service = services[index]
            if let toolID = ToolCatalog.brewCatalogID(forFormula: service.name),
               let entry = ToolCatalog.byID[toolID] {
                services[index].displayName = entry.name
            } else if let tool = tools.first(where: { $0.brewFormula == service.name }) {
                services[index].displayName = tool.name
            }
        }

        for index in tools.indices {
            let matched = services.first { service in
                if let toolID = ToolCatalog.brewCatalogID(forFormula: service.name) {
                    return toolID == tools[index].id
                }
                return tools[index].brewFormula == service.name
            }
            if let matched {
                tools[index].serviceName = matched.name
            }
        }

        services.sort { lhs, rhs in
            if lhs.isRunning != rhs.isRunning { return lhs.isRunning && !rhs.isRunning }
            return lhs.displayName.localizedStandardCompare(rhs.displayName) == .orderedAscending
        }
    }

    // MARK: - 体检发现

    private static func buildFindings(
        pathEntries: [PathEntryInfo],
        shell: ShellPathReadResult,
        brewWarnings: [String],
        services: [ServiceInfo],
        nodeManager: NodeManagerInfo,
        registry: NPMRegistryState,
        missingTools: [MissingTool]
    ) -> [HealthFinding] {
        var findings: [HealthFinding] = []

        // 1. 登录 shell
        if !shell.fromLogin {
            findings.append(HealthFinding(
                id: "path.login-shell",
                severity: .warning,
                kind: .loginShell,
                title: "未能读取登录 shell 的 PATH",
                detail: "已回退到应用进程的 PATH，由 \(shell.shellName) 配置注入的命令可能没有被发现。请检查 shell 启动文件是否可正常执行。"
            ))
        }

        // 2. 重复目录
        var groups: [String: [PathEntryInfo]] = [:]
        for entry in pathEntries where !entry.path.isEmpty {
            groups[entry.path, default: []].append(entry)
        }
        let duplicates = groups.filter { $0.value.count > 1 }.sorted { ($0.value.first?.index ?? 0) < ($1.value.first?.index ?? 0) }
        if !duplicates.isEmpty {
            let sample = duplicates.prefix(4).map { "\($0.key)（×\($0.value.count)）" }.joined(separator: "、")
            let more = duplicates.count > 4 ? " 等" : ""
            findings.append(HealthFinding(
                id: "path.duplicate",
                severity: .warning,
                kind: .duplicatePath,
                title: "PATH 中有 \(duplicates.count) 个重复目录",
                detail: "\(sample)\(more)。重复项通常来自 ~/.zshrc、~/.zprofile 中重复的 export PATH，建议合并为一次配置。"
            ))
        }

        // 3. 不存在的目录
        // 系统自带的 cryptex / var-run 目录可能暂时不存在，不当作异常；只报告用户或配置引入的失效路径。
        let missingPaths = pathEntries.filter { !$0.exists && !$0.isSystem }
        if !missingPaths.isEmpty {
            let sample = missingPaths.prefix(3).map(\.path).joined(separator: "、")
            let more = missingPaths.count > 3 ? " 等" : ""
            findings.append(HealthFinding(
                id: "path.missing",
                severity: .warning,
                kind: .missingPath,
                title: "PATH 指向 \(missingPaths.count) 个不存在的目录",
                detail: "\(sample)\(more)。常见原因是 shell 配置中缺少换行或路径被拼接错误，建议检查 ~/.zshrc 与 ~/.zprofile 中的 PATH 写法。"
            ))
        }

        // 4. Homebrew 读取警告
        if !brewWarnings.isEmpty {
            findings.append(HealthFinding(
                id: "brew.warnings",
                severity: .warning,
                kind: .scanWarning,
                title: "部分 Homebrew 信息读取失败",
                detail: brewWarnings.joined(separator: "；") + "。可稍后重新扫描，或在终端执行 brew doctor 排查。"
            ))
        }

        // 5. 后台服务异常
        for service in services where service.hasIssue {
            var detail = "Homebrew 服务 \(service.name) 当前状态为“\(service.statusTitle)”"
            if let exitCode = service.exitCode { detail += "，退出码 \(exitCode)" }
            detail += "。可在“后台服务”页查看详情并重启。"
            findings.append(HealthFinding(
                id: "service.\(service.name)",
                severity: .warning,
                kind: .service,
                title: "后台服务 \(service.displayName) 状态异常",
                detail: detail
            ))
        }

        // 6. Node 版本管理器（nvm / fnm）默认版本
        if nodeManager.isInstalled && !nodeManager.versions.isEmpty {
            let managerName = nodeManager.displayName
            let findingID = "\(nodeManager.kind.rawValue).default"
            let aliasName = nodeManager.kind == .nvm ? "alias/default" : "aliases/default"
            let locationNote = nodeManager.kind == .nvm ? "versions/node" : "node-versions"
            if let aliasError = nodeManager.aliasError, nodeManager.defaultAliasRaw != nil {
                findings.append(HealthFinding(
                    id: findingID,
                    severity: .warning,
                    kind: .nodeDefault,
                    title: "\(managerName) 默认版本无法解析",
                    detail: "\(aliasError)。可在“版本与源”页把已安装版本重新设为默认。"
                ))
            } else if nodeManager.defaultAliasRaw == nil {
                findings.append(HealthFinding(
                    id: findingID,
                    severity: .warning,
                    kind: .nodeDefault,
                    title: "\(managerName) 尚未设置默认版本",
                    detail: "新开的终端不会自动选中 Node 版本。可在“版本与源”页把某个已安装版本设为默认。"
                ))
            } else if let resolved = nodeManager.defaultVersion, !nodeManager.versions.contains(where: { $0.version == resolved }) {
                findings.append(HealthFinding(
                    id: findingID,
                    severity: .warning,
                    kind: .nodeDefault,
                    title: "\(managerName) 默认版本未安装",
                    detail: "\(aliasName) 指向 \(resolved)，但 \(locationNote) 中没有这个版本。可在“版本与源”页重新选择默认版本。"
                ))
            }
        }

        // 7. npm 源被环境变量覆盖
        if let envOverride = registry.envOverride,
           RegistryPresets.normalize(envOverride) != RegistryPresets.normalize(registry.currentURL) {
            findings.append(HealthFinding(
                id: "npm.env-override",
                severity: .warning,
                kind: .npmEnvOverride,
                title: "npm 源被环境变量覆盖",
                detail: "检测到 npm_config_registry=\(envOverride)，它会覆盖 ~/.npmrc 中的设置，界面切换可能不会生效。"
            ))
        }

        // 8. 镜像源 / 自定义源提示
        if let presetID = registry.currentPresetID, presetID != "npm" {
            findings.append(HealthFinding(
                id: "npm.mirror",
                severity: .info,
                kind: .npmMirror,
                title: "npm 正在使用镜像源",
                detail: "当前 registry 指向 \(registry.currentName)（\(registry.currentURL)）。日常安装通常没有问题；如需发布包或排查依赖差异，可切换回 npm 官方源。"
            ))
        } else if registry.currentPresetID == nil,
                  RegistryPresets.normalize(registry.currentURL) != RegistryPresets.normalize(RegistryPresets.officialURL) {
            findings.append(HealthFinding(
                id: "npm.custom",
                severity: .info,
                kind: .npmCustomRegistry,
                title: "npm 使用自定义 registry",
                detail: "当前 registry 为 \(registry.currentURL)，不在内置预设中。可在“版本与源”页切换为预设源。"
            ))
        }

        // 9. 未安装的常用工具
        if !missingTools.isEmpty {
            let names = missingTools.prefix(6).map(\.name).joined(separator: "、")
            let more = missingTools.count > 6 ? " 等" : ""
            findings.append(HealthFinding(
                id: "tools.missing",
                severity: .info,
                kind: .missingTools,
                title: "有 \(missingTools.count) 个常用工具尚未安装",
                detail: "包括 \(names)\(more)。可在本页下方复制安装命令，EnvSight 不会自动执行安装。"
            ))
        }

        // 按严重级别排序，级别相同保持生成顺序
        return findings.enumerated().sorted { lhs, rhs in
            if lhs.element.severity != rhs.element.severity { return lhs.element.severity > rhs.element.severity }
            return lhs.offset < rhs.offset
        }.map(\.element)
    }

    // MARK: - 小工具

    static func resolveRealPath(_ path: String) -> String {
        URL(fileURLWithPath: path).resolvingSymlinksInPath().path
    }

    static func isSymbolicLink(_ path: String) -> Bool {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: path) else { return false }
        return (attrs[.type] as? FileAttributeType) == .typeSymbolicLink
    }

    static func isExecutableFile(_ path: String) -> Bool {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: path, isDirectory: &isDir), !isDir.boolValue else { return false }
        return fm.isExecutableFile(atPath: path)
    }

    static func firstExistingCommand(in directory: String, commands: [String]) -> (command: String, path: String)? {
        for command in commands {
            let full = directory + "/" + command
            if isExecutableFile(full) { return (command, full) }
        }
        return nil
    }

    static func pathIndexForFile(_ path: String, entries: [PathEntryInfo]) -> Int? {
        let parent = ShellPathParser.canonicalPath(URL(fileURLWithPath: path).deletingLastPathComponent().path)
        if let match = entries.first(where: { $0.path == parent }) {
            return match.index
        }
        // 若目录是符号链接（如 /opt/homebrew/opt/...），按真实路径再试一次
        let realParent = ShellPathParser.canonicalPath(URL(fileURLWithPath: parent).resolvingSymlinksInPath().path)
        for entry in entries {
            let entryReal = ShellPathParser.canonicalPath(URL(fileURLWithPath: entry.path).resolvingSymlinksInPath().path)
            if entry.path == parent || entryReal == realParent {
                if isExecutableFile(entry.path + "/" + URL(fileURLWithPath: path).lastPathComponent) {
                    return entry.index
                }
            }
        }
        return nil
    }

    static func nodePackageFromPath(_ realPath: String) -> (nodeVersion: String, packageName: String)? {
        guard let modulesRange = realPath.range(of: "/lib/node_modules/") else { return nil }
        let prefix = String(realPath[..<modulesRange.lowerBound])
        var nodeVersion: String?
        if prefix.hasSuffix("/installation"), let range = prefix.range(of: "/node-versions/") {
            let rest = prefix[range.upperBound...].split(separator: "/", omittingEmptySubsequences: true)
            if rest.count == 2, rest[0].hasPrefix("v"), rest[1] == "installation" {
                nodeVersion = String(rest[0])
            }
        } else if let range = prefix.range(of: "/versions/node/") {
            let rest = prefix[range.upperBound...].split(separator: "/", omittingEmptySubsequences: true)
            if rest.count == 1, rest[0].hasPrefix("v") {
                nodeVersion = String(rest[0])
            }
        }
        guard let nodeVersion else { return nil }
        let packageParts = realPath[modulesRange.upperBound...].split(separator: "/", omittingEmptySubsequences: true)
        guard let firstPackage = packageParts.first.map(String.init) else { return nil }
        if firstPackage.hasPrefix("@"), packageParts.count >= 2 {
            return (nodeVersion, firstPackage + "/" + String(packageParts[1]))
        }
        return (nodeVersion, firstPackage)
    }

    static func nvmPackageDirectory(fromRealPath realPath: String, packageName: String) -> String? {
        guard let range = realPath.range(of: "/lib/node_modules/") else { return nil }
        let prefix = String(realPath[..<range.lowerBound])
        return prefix + "/lib/node_modules/" + packageName
    }

    static func brewInstallationPath(
        formula: String,
        prefix: String?,
        commands: [String],
        commandLinks: [String: String]
    ) -> (command: String, path: String)? {
        let fm = FileManager.default
        if let prefix {
            for command in commands {
                for sub in ["bin", "sbin"] {
                    let candidate = prefix + "/opt/" + formula + "/" + sub + "/" + command
                    if isExecutableFile(candidate) { return (command, candidate) }
                }
            }
            for command in commands {
                if let linked = commandLinks[command], fm.fileExists(atPath: linked) {
                    return (command, linked)
                }
            }
            for command in commands {
                for sub in ["bin", "sbin"] {
                    let candidate = prefix + "/" + sub + "/" + command
                    if isExecutableFile(candidate) {
                        let real = resolveRealPath(candidate)
                        if let parsed = BrewPathParser.formulaAndVersion(fromRealPath: real), parsed.formula == formula {
                            return (command, candidate)
                        }
                    }
                }
            }
        }
        for command in commands {
            if let linked = commandLinks[command], fm.fileExists(atPath: linked) {
                return (command, linked)
            }
        }
        return nil
    }

    private static func primaryInstallationIndex(in installs: [ToolInstallation]) -> Int? {
        let indexed = installs.enumerated().filter { $0.element.pathIndex != nil }
            .sorted { ($0.element.pathIndex ?? .max, $0.offset) < ($1.element.pathIndex ?? .max, $1.offset) }
        return indexed.first?.offset ?? (installs.isEmpty ? nil : 0)
    }
}
