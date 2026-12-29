import Foundation

// MARK: - Enums

public enum ToolCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case runtime
    case versionManager
    case packageManager
    case ai
    case service
    case database
    case devTool
    case other

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .runtime: return "运行时"
        case .versionManager: return "版本与源"
        case .packageManager: return "包管理"
        case .ai: return "大模型命令"
        case .service: return "Web 服务"
        case .database: return "数据库与缓存"
        case .devTool: return "开发工具"
        case .other: return "其他命令"
        }
    }

    public var detail: String {
        switch self {
        case .runtime: return "Node、Python、Go 等语言运行时"
        case .versionManager: return "nvm、nrm、fnm 等多版本与源管理工具"
        case .packageManager: return "Homebrew、npm、pnpm、uv 等包管理器"
        case .ai: return "Claude Code、Codex、Ollama 等大模型命令行工具"
        case .service: return "Nginx、Caddy、Tomcat 等 Web 服务"
        case .database: return "MySQL、PostgreSQL、Redis 等数据库与缓存"
        case .devTool: return "Git、GitHub CLI、ripgrep 等开发工具"
        case .other: return "Homebrew 依赖组件与自定义 PATH 中的隐藏命令"
        }
    }

    public var symbolName: String {
        switch self {
        case .runtime: return "cube"
        case .versionManager: return "arrow.triangle.2.circlepath"
        case .packageManager: return "shippingbox"
        case .ai: return "sparkles"
        case .service: return "network"
        case .database: return "cylinder"
        case .devTool: return "wrench.and.screwdriver"
        case .other: return "terminal"
        }
    }
}

public enum InstallSource: String, Codable, Hashable, Sendable {
    case homebrew
    case nvm
    case fnm
    case nodeBundled
    case npmGlobal
    case pnpmGlobal
    case pipx
    case localTool
    case manual
    case unknown

    public var title: String {
        switch self {
        case .homebrew: return "Homebrew"
        case .nvm: return "nvm"
        case .fnm: return "fnm"
        case .nodeBundled: return "Node 附带"
        case .npmGlobal: return "npm 全局"
        case .pnpmGlobal: return "pnpm 全局"
        case .pipx: return "pipx"
        case .localTool: return "本地工具"
        case .manual: return "手动安装"
        case .unknown: return "未知来源"
        }
    }
}

public enum Severity: String, Codable, Comparable, Sendable {
    case info
    case warning
    case critical

    public var title: String {
        switch self {
        case .info: return "提示"
        case .warning: return "留意"
        case .critical: return "异常"
        }
    }

    private var rank: Int {
        switch self {
        case .info: return 0
        case .warning: return 1
        case .critical: return 2
        }
    }

    public static func < (lhs: Severity, rhs: Severity) -> Bool {
        lhs.rank < rhs.rank
    }
}

public enum HealthKind: String, Codable, Sendable {
    case duplicatePath
    case missingPath
    case loginShell
    case service
    case nodeDefault
    case npmMirror
    case npmCustomRegistry
    case npmEnvOverride
    case missingTools
    case scanWarning
}

// MARK: - Tool models

public struct ToolInstallation: Codable, Hashable, Identifiable, Sendable {
    public var path: String
    public var realPath: String?
    public var version: String?
    public var source: InstallSource
    public var context: String?
    public var packageName: String?
    public var formula: String?
    public var isSymlink: Bool
    public var pathIndex: Int?
    public var isOutdated: Bool
    public var latestVersion: String?

    public var id: String {
        "\(path)|\(source.rawValue)|\(context ?? "")|\(version ?? "")"
    }

    public var isOnPath: Bool { pathIndex != nil }

    public init(
        path: String,
        realPath: String? = nil,
        version: String? = nil,
        source: InstallSource,
        context: String? = nil,
        packageName: String? = nil,
        formula: String? = nil,
        isSymlink: Bool = false,
        pathIndex: Int? = nil,
        isOutdated: Bool = false,
        latestVersion: String? = nil
    ) {
        self.path = path
        self.realPath = realPath
        self.version = version
        self.source = source
        self.context = context
        self.packageName = packageName
        self.formula = formula
        self.isSymlink = isSymlink
        self.pathIndex = pathIndex
        self.isOutdated = isOutdated
        self.latestVersion = latestVersion
    }
}

public struct ToolItem: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var command: String
    public var aliases: [String]
    public var category: ToolCategory
    public var summary: String
    public var homepage: String?
    public var installCommand: String?
    public var brewFormula: String?
    public var serviceName: String?
    public var isCataloged: Bool
    public var installations: [ToolInstallation]

    public init(
        id: String,
        name: String,
        command: String,
        aliases: [String],
        category: ToolCategory,
        summary: String,
        homepage: String? = nil,
        installCommand: String? = nil,
        brewFormula: String? = nil,
        serviceName: String? = nil,
        isCataloged: Bool,
        installations: [ToolInstallation]
    ) {
        self.id = id
        self.name = name
        self.command = command
        self.aliases = aliases
        self.category = category
        self.summary = summary
        self.homepage = homepage
        self.installCommand = installCommand
        self.brewFormula = brewFormula
        self.serviceName = serviceName
        self.isCataloged = isCataloged
        self.installations = installations
    }

    /// 当前 PATH 中最先生效的安装；若都不在 PATH 中则取第一个。
    public var primaryInstallation: ToolInstallation? {
        orderedInstallations.first
    }

    /// 生效路径在前（按 PATH 顺序），其余保持发现顺序。
    public var orderedInstallations: [ToolInstallation] {
        let indexed = installations.enumerated().filter { $0.element.pathIndex != nil }
            .sorted { lhs, rhs in
                let l = lhs.element.pathIndex ?? .max
                let r = rhs.element.pathIndex ?? .max
                if l == r { return lhs.offset < rhs.offset }
                return l < r
            }
            .map { $0.element }
        let rest = installations.filter { $0.pathIndex == nil }
        return indexed + rest
    }

    public var distinctVersions: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for installation in orderedInstallations {
            guard let version = installation.version, !version.isEmpty, !seen.contains(version) else { continue }
            seen.insert(version)
            result.append(version)
        }
        return result
    }

    public var versionDisplay: String {
        let versions = distinctVersions
        if versions.count == 1 { return versions[0] }
        if versions.count > 1 { return "\(versions.count) 个版本" }
        return "版本未知"
    }

    public var distinctSources: [InstallSource] {
        var seen = Set<InstallSource>()
        var result: [InstallSource] = []
        for installation in orderedInstallations where !seen.contains(installation.source) {
            seen.insert(installation.source)
            result.append(installation.source)
        }
        return result
    }

    public var searchText: String {
        var parts: [String] = [name, command, summary, category.title]
        parts.append(contentsOf: aliases)
        if let installCommand { parts.append(installCommand) }
        if let brewFormula { parts.append(brewFormula) }
        for installation in installations {
            parts.append(installation.path)
            if let context = installation.context { parts.append(context) }
            if let packageName = installation.packageName { parts.append(packageName) }
            if let formula = installation.formula { parts.append(formula) }
            if let version = installation.version { parts.append(version) }
        }
        return parts.joined(separator: " ").lowercased()
    }
}

// MARK: - Services

public struct ServiceInfo: Codable, Hashable, Identifiable, Sendable {
    public var name: String
    public var displayName: String
    public var statusRaw: String
    public var isRunning: Bool
    public var isRegistered: Bool
    public var pid: Int?
    public var user: String?
    public var plistPath: String?
    public var command: String?
    public var logPath: String?
    public var errorLogPath: String?
    public var exitCode: Int?

    public var id: String { name }

    public init(
        name: String,
        displayName: String? = nil,
        statusRaw: String,
        isRunning: Bool,
        isRegistered: Bool = false,
        pid: Int? = nil,
        user: String? = nil,
        plistPath: String? = nil,
        command: String? = nil,
        logPath: String? = nil,
        errorLogPath: String? = nil,
        exitCode: Int? = nil
    ) {
        self.name = name
        self.displayName = displayName ?? name
        self.statusRaw = statusRaw
        self.isRunning = isRunning
        self.isRegistered = isRegistered
        self.pid = pid
        self.user = user
        self.plistPath = plistPath
        self.command = command
        self.logPath = logPath
        self.errorLogPath = errorLogPath
        self.exitCode = exitCode
    }

    public var statusTitle: String {
        if isRunning { return statusRaw == "scheduled" ? "已计划" : "运行中" }
        if statusRaw == "error" { return "异常" }
        if statusRaw == "none" { return "未启动" }
        if statusRaw == "stopped" { return isRegistered ? "已停止" : "未启动" }
        return "未知"
    }

    public var hasIssue: Bool {
        if statusRaw == "error" { return true }
        if let exitCode, exitCode != 0, !isRunning { return true }
        return isRegistered && !isRunning && statusRaw != "none"
    }
}

// MARK: - Node / nvm

public struct NodeGlobalPackage: Codable, Hashable, Identifiable, Sendable {
    public var name: String
    public var version: String
    public var summary: String?
    public var binCommands: [String]
    public var toolID: String?

    public var id: String { name }

    public init(name: String, version: String, summary: String? = nil, binCommands: [String] = [], toolID: String? = nil) {
        self.name = name
        self.version = version
        self.summary = summary
        self.binCommands = binCommands
        self.toolID = toolID
    }

    public var shortName: String {
        if let slash = name.lastIndex(of: "/"), name.hasPrefix("@") {
            return String(name[name.index(after: slash)...])
        }
        return name
    }
}

public struct NodeVersion: Codable, Hashable, Identifiable, Sendable {
    public var version: String
    public var path: String
    public var binPath: String
    public var isDefault: Bool
    public var isActive: Bool
    public var globalPackages: [NodeGlobalPackage]

    public var id: String { version }

    public init(
        version: String,
        path: String,
        binPath: String,
        isDefault: Bool = false,
        isActive: Bool = false,
        globalPackages: [NodeGlobalPackage] = []
    ) {
        self.version = version
        self.path = path
        self.binPath = binPath
        self.isDefault = isDefault
        self.isActive = isActive
        self.globalPackages = globalPackages
    }
}

public struct NVMInfo: Codable, Hashable, Sendable {
    public var isInstalled: Bool
    public var nvmDir: String
    public var nvmScriptPath: String?
    public var defaultAliasRaw: String?
    public var defaultVersion: String?
    public var defaultAliasPath: String?
    public var aliasError: String?
    public var versions: [NodeVersion]

    public init(
        isInstalled: Bool = false,
        nvmDir: String,
        nvmScriptPath: String? = nil,
        defaultAliasRaw: String? = nil,
        defaultVersion: String? = nil,
        defaultAliasPath: String? = nil,
        aliasError: String? = nil,
        versions: [NodeVersion] = []
    ) {
        self.isInstalled = isInstalled
        self.nvmDir = nvmDir
        self.nvmScriptPath = nvmScriptPath
        self.defaultAliasRaw = defaultAliasRaw
        self.defaultVersion = defaultVersion
        self.defaultAliasPath = defaultAliasPath
        self.aliasError = aliasError
        self.versions = versions
    }

    public var activeVersion: String? {
        versions.first(where: { $0.isActive })?.version
    }
}

// MARK: - Node 版本管理器（nvm / fnm）

public enum NodeManagerKind: String, Codable, Hashable, Sendable {
    case nvm
    case fnm

    public var displayName: String { rawValue }

    /// 对应的 Homebrew formula 名称，用于安装/更新管理工具自身。
    public var brewFormula: String { rawValue }

    /// 默认别名文件的相对路径（位于管理器根目录下）。
    public var defaultAliasRelativePath: String {
        switch self {
        case .nvm: return "alias/default"
        case .fnm: return "aliases/default"
        }
    }
}

public struct FNMInfo: Codable, Hashable, Sendable {
    public var isInstalled: Bool
    public var fnmDir: String
    public var fnmExecutablePath: String?
    public var defaultAliasRaw: String?
    public var defaultVersion: String?
    public var defaultAliasPath: String?
    public var aliasError: String?
    public var versions: [NodeVersion]

    public init(
        isInstalled: Bool = false,
        fnmDir: String,
        fnmExecutablePath: String? = nil,
        defaultAliasRaw: String? = nil,
        defaultVersion: String? = nil,
        defaultAliasPath: String? = nil,
        aliasError: String? = nil,
        versions: [NodeVersion] = []
    ) {
        self.isInstalled = isInstalled
        self.fnmDir = fnmDir
        self.fnmExecutablePath = fnmExecutablePath
        self.defaultAliasRaw = defaultAliasRaw
        self.defaultVersion = defaultVersion
        self.defaultAliasPath = defaultAliasPath
        self.aliasError = aliasError
        self.versions = versions
    }

    public var activeVersion: String? {
        versions.first(where: { $0.isActive })?.version
    }
}

/// 当前生效的 Node 版本管理器视图，把 nvm 与 fnm 的差异收敛到同一组字段。
public struct NodeManagerInfo: Hashable, Sendable {
    public var kind: NodeManagerKind
    public var isInstalled: Bool
    public var rootDir: String
    public var scriptPath: String?
    public var executablePath: String?
    public var defaultAliasRaw: String?
    public var defaultVersion: String?
    public var defaultAliasPath: String?
    public var aliasError: String?
    public var versions: [NodeVersion]

    public init(
        kind: NodeManagerKind,
        isInstalled: Bool,
        rootDir: String,
        scriptPath: String? = nil,
        executablePath: String? = nil,
        defaultAliasRaw: String? = nil,
        defaultVersion: String? = nil,
        defaultAliasPath: String? = nil,
        aliasError: String? = nil,
        versions: [NodeVersion] = []
    ) {
        self.kind = kind
        self.isInstalled = isInstalled
        self.rootDir = rootDir
        self.scriptPath = scriptPath
        self.executablePath = executablePath
        self.defaultAliasRaw = defaultAliasRaw
        self.defaultVersion = defaultVersion
        self.defaultAliasPath = defaultAliasPath
        self.aliasError = aliasError
        self.versions = versions
    }

    public var displayName: String { kind.displayName }

    public var activeVersion: String? {
        versions.first(where: { $0.isActive })?.version
    }

    /// 是否具备执行安装、卸载等写操作的前置条件。
    public var isReady: Bool {
        guard isInstalled else { return false }
        let fm = FileManager.default
        switch kind {
        case .nvm:
            if let scriptPath, fm.fileExists(atPath: scriptPath) { return true }
            return fm.fileExists(atPath: rootDir + "/nvm.sh")
        case .fnm:
            guard let executablePath else { return false }
            return fm.isExecutableFile(atPath: executablePath)
        }
    }

    public var defaultAliasResolvedPath: String {
        defaultAliasPath ?? (rootDir as NSString).appendingPathComponent(kind.defaultAliasRelativePath)
    }

    /// 默认版本备份路径。fnm 的备份放在 .envsight/ 下，避免被 fnm 当作真实别名。
    public var defaultBackupPath: String {
        switch kind {
        case .nvm:
            return defaultAliasResolvedPath + ".envsight.bak"
        case .fnm:
            return (rootDir as NSString).appendingPathComponent(".envsight/default.envsight.bak")
        }
    }

    /// 在同时安装 nvm 与 fnm 时选择当前生效的管理器：
    /// 1. 当前 PATH 中 node 来自哪个管理器；
    /// 2. 否则优先已安装的 nvm（保持原有默认行为），再回退 fnm；
    /// 3. 都没安装时返回 nvm 视图，用于展示空状态。
    public static func resolve(nvm: NVMInfo, fnm: FNMInfo?) -> NodeManagerInfo {
        if let fnm, fnm.isInstalled, fnm.activeVersion != nil {
            return fnm.managerInfo
        }
        if nvm.isInstalled, nvm.activeVersion != nil {
            return nvm.managerInfo
        }
        if nvm.isInstalled {
            return nvm.managerInfo
        }
        if let fnm, fnm.isInstalled {
            return fnm.managerInfo
        }
        return nvm.managerInfo
    }
}

public extension NVMInfo {
    var managerInfo: NodeManagerInfo {
        NodeManagerInfo(
            kind: .nvm,
            isInstalled: isInstalled,
            rootDir: nvmDir,
            scriptPath: nvmScriptPath,
            executablePath: nil,
            defaultAliasRaw: defaultAliasRaw,
            defaultVersion: defaultVersion,
            defaultAliasPath: defaultAliasPath,
            aliasError: aliasError,
            versions: versions
        )
    }
}

public extension FNMInfo {
    var managerInfo: NodeManagerInfo {
        NodeManagerInfo(
            kind: .fnm,
            isInstalled: isInstalled,
            rootDir: fnmDir,
            scriptPath: nil,
            executablePath: fnmExecutablePath,
            defaultAliasRaw: defaultAliasRaw,
            defaultVersion: defaultVersion,
            defaultAliasPath: defaultAliasPath,
            aliasError: aliasError,
            versions: versions
        )
    }
}

// MARK: - npm registry

public struct RegistryPreset: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var url: String
    public var note: String

    public init(id: String, name: String, url: String, note: String) {
        self.id = id
        self.name = name
        self.url = url
        self.note = note
    }
}

public struct NPMRegistryState: Codable, Hashable, Sendable {
    public var currentURL: String
    public var currentName: String
    public var currentPresetID: String?
    public var isDefault: Bool
    public var npmrcPath: String
    public var npmrcExists: Bool
    public var envOverride: String?
    public var nrmInstalled: Bool
    public var nrmVersion: String?
    public var nrmPath: String?
    public var presets: [RegistryPreset]

    public init(
        currentURL: String,
        currentName: String,
        currentPresetID: String? = nil,
        isDefault: Bool = false,
        npmrcPath: String,
        npmrcExists: Bool = false,
        envOverride: String? = nil,
        nrmInstalled: Bool = false,
        nrmVersion: String? = nil,
        nrmPath: String? = nil,
        presets: [RegistryPreset] = RegistryPresets.all
    ) {
        self.currentURL = currentURL
        self.currentName = currentName
        self.currentPresetID = currentPresetID
        self.isDefault = isDefault
        self.npmrcPath = npmrcPath
        self.npmrcExists = npmrcExists
        self.envOverride = envOverride
        self.nrmInstalled = nrmInstalled
        self.nrmVersion = nrmVersion
        self.nrmPath = nrmPath
        self.presets = presets
    }
}

// MARK: - PATH / health / snapshot

public struct PathEntryInfo: Codable, Hashable, Identifiable, Sendable {
    public var index: Int
    public var path: String
    public var exists: Bool
    public var isDirectory: Bool
    public var isSystem: Bool
    public var kind: String
    public var commandCount: Int
    public var duplicateCount: Int

    public var id: String { "\(index)|\(path)" }
    public var isDuplicate: Bool { duplicateCount > 1 }

    public init(
        index: Int,
        path: String,
        exists: Bool,
        isDirectory: Bool,
        isSystem: Bool,
        kind: String,
        commandCount: Int,
        duplicateCount: Int = 1
    ) {
        self.index = index
        self.path = path
        self.exists = exists
        self.isDirectory = isDirectory
        self.isSystem = isSystem
        self.kind = kind
        self.commandCount = commandCount
        self.duplicateCount = duplicateCount
    }
}

public struct HealthFinding: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var severity: Severity
    public var kind: HealthKind
    public var title: String
    public var detail: String

    public init(id: String, severity: Severity, kind: HealthKind, title: String, detail: String) {
        self.id = id
        self.severity = severity
        self.kind = kind
        self.title = title
        self.detail = detail
    }
}

public struct MissingTool: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var command: String
    public var category: ToolCategory
    public var summary: String
    public var installCommand: String
    public var homepage: String?

    public init(
        id: String,
        name: String,
        command: String,
        category: ToolCategory,
        summary: String,
        installCommand: String,
        homepage: String? = nil
    ) {
        self.id = id
        self.name = name
        self.command = command
        self.category = category
        self.summary = summary
        self.installCommand = installCommand
        self.homepage = homepage
    }
}

public struct ScanSnapshot: Codable, Sendable {
    public static let currentSchemaVersion = 5

    public var schemaVersion: Int
    public var scannedAt: Date
    public var duration: TimeInterval
    public var shellName: String
    public var pathFromLoginShell: Bool
    public var pathRaw: String
    public var pathEntries: [PathEntryInfo]
    public var tools: [ToolItem]
    public var services: [ServiceInfo]
    public var nvm: NVMInfo
    /// 检测到的 fnm 信息；旧版本快照为 nil。ui 与写操作统一通过 nodeManager 视图读取。
    public var fnm: FNMInfo?
    public var registry: NPMRegistryState
    public var health: [HealthFinding]
    public var missingTools: [MissingTool]
    public var warnings: [String]
    public var brewInstalled: Bool
    public var brewPrefix: String?
    public var brewExecutablePath: String?
    public var brewVersion: String?
    public var brewFormulaCount: Int
    public var brewLibraryCount: Int
    public var customCommandCount: Int
    public var brewFormulae: [BrewFormulaRecord]
    /// 检测到 Nginx 时的配置项目概况；未安装 Nginx 时为 nil。
    public var nginx: NginxInfo?

    public init(
        schemaVersion: Int = ScanSnapshot.currentSchemaVersion,
        scannedAt: Date,
        duration: TimeInterval,
        shellName: String,
        pathFromLoginShell: Bool,
        pathRaw: String,
        pathEntries: [PathEntryInfo],
        tools: [ToolItem],
        services: [ServiceInfo],
        nvm: NVMInfo,
        fnm: FNMInfo? = nil,
        registry: NPMRegistryState,
        health: [HealthFinding],
        missingTools: [MissingTool],
        warnings: [String],
        brewInstalled: Bool,
        brewPrefix: String?,
        brewExecutablePath: String?,
        brewVersion: String?,
        brewFormulaCount: Int,
        brewLibraryCount: Int,
        customCommandCount: Int,
        brewFormulae: [BrewFormulaRecord] = [],
        nginx: NginxInfo? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.scannedAt = scannedAt
        self.duration = duration
        self.shellName = shellName
        self.pathFromLoginShell = pathFromLoginShell
        self.pathRaw = pathRaw
        self.pathEntries = pathEntries
        self.tools = tools
        self.services = services
        self.nvm = nvm
        self.fnm = fnm
        self.registry = registry
        self.health = health
        self.missingTools = missingTools
        self.warnings = warnings
        self.brewInstalled = brewInstalled
        self.brewPrefix = brewPrefix
        self.brewExecutablePath = brewExecutablePath
        self.brewVersion = brewVersion
        self.brewFormulaCount = brewFormulaCount
        self.brewLibraryCount = brewLibraryCount
        self.customCommandCount = customCommandCount
        self.brewFormulae = brewFormulae
        self.nginx = nginx
    }

    /// 当前生效的 Node 版本管理器（nvm 或 fnm）。
    public var nodeManager: NodeManagerInfo {
        NodeManagerInfo.resolve(nvm: nvm, fnm: fnm)
    }

    public var catalogTools: [ToolItem] { tools.filter(\.isCataloged) }
    public var otherTools: [ToolItem] { tools.filter { !$0.isCataloged } }
    public var runningServices: [ServiceInfo] { services.filter(\.isRunning) }

    public func tool(id: String) -> ToolItem? {
        tools.first(where: { $0.id == id })
    }

    public func service(named name: String) -> ServiceInfo? {
        services.first(where: { $0.name == name })
    }

    public var categoryCounts: [ToolCategory: Int] {
        var counts: [ToolCategory: Int] = [:]
        for tool in tools {
            counts[tool.category, default: 0] += 1
        }
        return counts
    }

    public var warningCount: Int {
        health.filter { $0.severity == .warning || $0.severity == .critical }.count
    }

    public var infoCount: Int {
        health.filter { $0.severity == .info }.count
    }

    public var activeCategoryCount: Int {
        categoryCounts.values.filter { $0 > 0 }.count
    }
}
