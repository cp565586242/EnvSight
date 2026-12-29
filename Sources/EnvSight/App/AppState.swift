import SwiftUI
import AppKit
import EnvSightCore

enum AppSection: String, CaseIterable, Identifiable {
    case overview
    case tools
    case versions
    case packages
    case health
    case services

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "环境总览"
        case .tools: return "工具库"
        case .versions: return "版本与源"
        case .packages: return "安装中心"
        case .health: return "环境体检"
        case .services: return "后台服务"
        }
    }

    var symbol: String {
        switch self {
        case .overview: return "square.grid.2x2"
        case .tools: return "shippingbox"
        case .versions: return "arrow.triangle.2.circlepath"
        case .packages: return "arrow.down.circle"
        case .health: return "stethoscope"
        case .services: return "bolt.horizontal"
        }
    }

    var shortcutNumber: Int {
        switch self {
        case .overview: return 1
        case .tools: return 2
        case .versions: return 3
        case .packages: return 4
        case .health: return 5
        case .services: return 6
        }
    }
}

enum ToastStyle {
    case success
    case error
    case info

    var symbol: String {
        switch self {
        case .success: return "checkmark.circle.fill"
        case .error: return "exclamationmark.triangle.fill"
        case .info: return "info.circle.fill"
        }
    }
}

struct ToastMessage: Identifiable, Equatable {
    let id = UUID()
    let style: ToastStyle
    let title: String
    let message: String?
}

struct PendingAction: Identifiable {
    enum Kind {
        case setNodeDefault(
            manager: NodeManagerKind,
            rootDir: String,
            aliasPath: String?,
            currentRaw: String?,
            currentResolved: String?,
            target: String
        )
        case switchRegistry(target: RegistryPreset, currentName: String, currentURL: String)
        case service(service: ServiceInfo, action: ServiceAction)
        case package(PackageOperation, message: String)
        case nginx(NginxConfigOperation)
    }

    let id = UUID()
    let kind: Kind

    var title: String {
        switch kind {
        case .setNodeDefault:
            return "切换默认 Node 版本"
        case .switchRegistry(let target, _, _):
            return "切换 npm registry 为 \(target.name)"
        case .service(let service, let action):
            return "\(action.title)：\(service.displayName)"
        case .package(let operation, _):
            return operation.title
        case .nginx(let operation):
            return operation.title
        }
    }

    var message: String {
        switch kind {
        case .setNodeDefault(let manager, let rootDir, let aliasPath, let currentRaw, let currentResolved, let target):
            let aliasName = manager == .nvm ? "alias/default" : "aliases/default"
            var currentText: String
            if let resolved = currentResolved {
                if let raw = currentRaw, raw != resolved {
                    currentText = "当前默认版本是 \(resolved)（\(aliasName): \(raw)）。"
                } else {
                    currentText = "当前默认版本是 \(resolved)。"
                }
            } else if let raw = currentRaw {
                currentText = "当前 \(aliasName) 指向 “\(raw)”，但未能解析为有效版本。"
            } else {
                currentText = "当前尚未设置默认版本。"
            }
            let aliasFile = aliasPath ?? (rootDir as NSString).appendingPathComponent(manager.defaultAliasRelativePath)
            let aliasDisplay = ShellPathParser.abbreviateHome(aliasFile)
            let backupFile: String
            switch manager {
            case .nvm:
                backupFile = aliasFile + ".envsight.bak"
            case .fnm:
                backupFile = (rootDir as NSString).appendingPathComponent(".envsight/default.envsight.bak")
            }
            let backupDisplay = ShellPathParser.abbreviateHome(backupFile)
            let writeDescription = manager == .nvm ? "写入 \(aliasDisplay)" : "更新 \(aliasDisplay) 符号链接"
            let managerName = manager.displayName
            let impactText: String
            switch manager {
            case .nvm:
                impactText = "影响范围：只影响之后新开的终端，当前已打开的终端、正在运行的进程与各版本全局包不会被改动。"
            case .fnm:
                impactText = "影响范围：之后新开的终端会使用新默认版本；仍停留在 default 别名的已打开 fnm 终端可能立即跟随新默认版本，已通过 fnm use 固定版本的终端不受影响。当前正在运行的进程与各版本全局包不会被改动。"
            }
            return currentText + "\n\n将把 \(managerName) 默认版本改为 \(target)。\n\n\(impactText)\n\n\(writeDescription)；原值会先备份为 \(backupDisplay)。"
        case .switchRegistry(let target, let currentName, let currentURL):
            return "当前源：\(currentName)\n\(currentURL)\n\n切换到：\(target.name)\n\(target.url)\n\nEnvSight 只修改 ~/.npmrc 中的 registry 行，其他配置（例如认证 Token）保持原样，并在修改前备份为 ~/.npmrc.envsight.bak。切换后新执行的 npm 命令会立即使用新源。"
        case .service(let service, let action):
            switch action {
            case .start:
                return "将执行 brew services start \(service.name)，立即启动服务并登记为登录时自动启动。"
            case .stop:
                return "将执行 brew services stop \(service.name)，停止服务并取消登录时自动启动。依赖它的本地站点或应用会暂时无法访问。"
            case .restart:
                return "将执行 brew services restart \(service.name)，服务会短暂中断后重新启动。"
            }
        case .package(_, let message):
            return message
        case .nginx(let operation):
            return operation.confirmMessage
        }
    }

    var confirmTitle: String {
        switch kind {
        case .setNodeDefault: return "设为默认"
        case .switchRegistry: return "切换软件源"
        case .service(_, let action):
            switch action {
            case .start: return "启动并设为自启"
            case .stop: return "停止服务"
            case .restart: return "重启服务"
            }
        case .package(let operation, _):
            return operation.confirmTitle
        case .nginx(let operation):
            return operation.confirmTitle
        }
    }

    var isDestructive: Bool {
        switch kind {
        case .service(_, let action):
            return action == .stop
        case .package(let operation, _):
            return operation.isDestructive
        case .nginx(let operation):
            return operation.isDestructive
        default:
            return false
        }
    }

    var symbol: String {
        switch kind {
        case .setNodeDefault: return "arrow.triangle.2.circlepath"
        case .switchRegistry: return "globe"
        case .service(_, let action):
            switch action {
            case .start: return "play.fill"
            case .stop: return "stop.fill"
            case .restart: return "arrow.clockwise"
            }
        case .package(let operation, _):
            return operation.symbol
        case .nginx(let operation):
            return operation.symbol
        }
    }

    var auditLabel: String {
        switch kind {
        case .setNodeDefault(let manager, _, _, _, _, let target):
            return "set \(manager.displayName) default -> \(target)"
        case .switchRegistry(let target, _, _):
            return "switch npm registry -> \(target.url)"
        case .service(let service, let action):
            return "brew services \(action.rawValue) \(service.name)"
        case .package(let operation, _):
            return operation.auditLabel
        case .nginx(let operation):
            return operation.auditLabel
        }
    }
}

private struct ServiceExecutionError: LocalizedError {
    let message: String
    var alreadyLogged: Bool = false
    var errorDescription: String? { message }
}

final class AppState: ObservableObject {
    @Published var snapshot: ScanSnapshot?
    @Published var isScanning = false
    @Published var scanPhase = ""
    @Published var selectedSection: AppSection = .overview
    @Published var selectedCategory: ToolCategory?
    @Published var selectedToolID: String?
    @Published var searchText = ""
    @Published var favorites: Set<String>
    @Published var toast: ToastMessage?
    @Published var pendingAction: PendingAction?
    @Published var isPerformingAction = false
    /// 非 nil 时显示 Nginx 项目的新增/编辑浮层。
    @Published var nginxEditor: NginxEditorContext?

    let packageCenter = PackageCenterModel()

    private var scanGeneration = 0
    private var toastDismissWorkItem: DispatchWorkItem?
    private let favoritesKey = "envsight.favoriteToolIDs"

    init() {
        let defaults = UserDefaults.standard
        favorites = Set(defaults.stringArray(forKey: favoritesKey) ?? [])
        snapshot = SnapshotStore.load()
        DispatchQueue.main.async { [weak self] in
            self?.rescan()
        }
    }

    // MARK: - 扫描

    func rescan() {
        guard !isScanning else { return }
        isScanning = true
        scanPhase = "准备扫描"
        scanGeneration += 1
        let generation = scanGeneration
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = EnvironmentScanner.scan { phase in
                DispatchQueue.main.async {
                    guard let self, self.scanGeneration == generation else { return }
                    self.scanPhase = phase
                }
            }
            try? SnapshotStore.save(result)
            DispatchQueue.main.async {
                guard let self, self.scanGeneration == generation else { return }
                self.snapshot = result
                self.isScanning = false
                self.scanPhase = ""
                self.ensureSelectionValid()
            }
        }
    }

    private func ensureSelectionValid() {
        if let id = selectedToolID, snapshot?.tool(id: id) == nil {
            selectedToolID = nil
        }
    }

    // MARK: - 派生数据

    var filteredTools: [ToolItem] {
        guard let snapshot else { return [] }
        let terms = searchText.lowercased().split(whereSeparator: { $0.isWhitespace }).map(String.init)
        return snapshot.tools.filter { tool in
            if let category = selectedCategory, tool.category != category { return false }
            if terms.isEmpty { return true }
            let haystack = tool.searchText
            return terms.allSatisfy { haystack.contains($0) }
        }
    }

    var groupedFilteredTools: [(category: ToolCategory, tools: [ToolItem])] {
        let tools = filteredTools
        var result: [(ToolCategory, [ToolItem])] = []
        for category in ToolCategory.allCases {
            let items = tools.filter { $0.category == category }
            if !items.isEmpty { result.append((category, items)) }
        }
        return result
    }

    var selectedTool: ToolItem? {
        let tools = filteredTools
        if let id = selectedToolID, let match = tools.first(where: { $0.id == id }) {
            return match
        }
        return tools.first
    }

    var favoriteTools: [ToolItem] {
        guard let snapshot else { return [] }
        return snapshot.tools.filter { favorites.contains($0.id) }
    }

    func service(for tool: ToolItem) -> ServiceInfo? {
        guard let name = tool.serviceName else { return nil }
        return snapshot?.service(named: name)
    }

    var totalCatalogCount: Int {
        snapshot?.catalogTools.count ?? 0
    }

    // MARK: - 导航

    func navigate(to section: AppSection) {
        selectedSection = section
    }

    func selectCategory(_ category: ToolCategory?) {
        if selectedSection == .tools && selectedCategory == category { return }
        selectedCategory = category
        selectedSection = .tools
        selectedToolID = nil
    }

    func openTool(id: String) {
        selectedSection = .tools
        selectedCategory = nil
        searchText = ""
        selectedToolID = id
    }

    func toggleFavorite(_ id: String) {
        if favorites.contains(id) {
            favorites.remove(id)
        } else {
            favorites.insert(id)
        }
        UserDefaults.standard.set(Array(favorites), forKey: favoritesKey)
    }

    func isFavorite(_ id: String) -> Bool {
        favorites.contains(id)
    }

    // MARK: - 通用动作

    func copyText(_ text: String, successTitle: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        let preview = text.count > 80 ? String(text.prefix(77)) + "..." : text
        showToast(.success, title: successTitle, message: preview)
    }

    func revealInFinder(path: String) {
        let fm = FileManager.default
        guard fm.fileExists(atPath: path) else {
            showToast(.error, title: "路径不存在", message: path)
            return
        }
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }

    func openHomepage(_ urlString: String) {
        guard let url = URL(string: urlString), url.scheme?.lowercased() == "https" else {
            showToast(.error, title: "无法打开主页", message: "只允许打开 https 链接")
            return
        }
        NSWorkspace.shared.open(url)
    }

    func showToast(_ style: ToastStyle, title: String, message: String?) {
        toastDismissWorkItem?.cancel()
        let newToast = ToastMessage(style: style, title: title, message: message)
        withAnimation(.easeOut(duration: 0.16)) {
            self.toast = newToast
        }
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.toast?.id == newToast.id else { return }
            withAnimation(.easeOut(duration: 0.18)) {
                self.toast = nil
            }
        }
        toastDismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (style == .error ? 5.0 : 3.4), execute: work)
    }

    // MARK: - 需要确认的变更

    func requestSetDefaultNode(version: String) {
        guard let snapshot else { return }
        let manager = snapshot.nodeManager
        pendingAction = PendingAction(kind: .setNodeDefault(
            manager: manager.kind,
            rootDir: manager.rootDir,
            aliasPath: manager.defaultAliasPath,
            currentRaw: manager.defaultAliasRaw,
            currentResolved: manager.defaultVersion,
            target: version
        ))
    }

    func requestRegistrySwitch(to preset: RegistryPreset) {
        guard let snapshot else { return }
        if RegistryPresets.normalize(preset.url) == RegistryPresets.normalize(snapshot.registry.currentURL) { return }
        pendingAction = PendingAction(kind: .switchRegistry(
            target: preset,
            currentName: snapshot.registry.currentName,
            currentURL: snapshot.registry.currentURL
        ))
    }

    func requestServiceAction(_ service: ServiceInfo, _ action: ServiceAction) {
        pendingAction = PendingAction(kind: .service(service: service, action: action))
    }

    // MARK: - Nginx 项目

    func openNginxEditor(_ mode: NginxEditorContext.Mode) {
        nginxEditor = NginxEditorContext(mode: mode)
    }

    func closeNginxEditor() {
        nginxEditor = nil
    }

    /// 表单校验通过后，关闭编辑浮层并弹出统一的中文确认浮层。
    func submitNginxOperation(_ operation: NginxConfigOperation) {
        nginxEditor = nil
        pendingAction = PendingAction(kind: .nginx(operation))
    }

    func requestNginxDelete(_ project: NginxProject) {
        pendingAction = PendingAction(kind: .nginx(.delete(project: project)))
    }

    /// 在默认浏览器打开该 server 项目对应的本地地址（http/https）。
    func openNginxProjectInBrowser(_ project: NginxProject) {
        guard let urlString = project.browserURLString,
              let url = URL(string: urlString),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = url.host, !host.isEmpty else {
            let message = project.browserURLString == nil
                ? "该项目没有可通过浏览器访问的 HTTP/HTTPS 监听（仅 Unix socket 或 QUIC）。"
                : "无法从 server 配置生成有效的访问地址。"
            showToast(.error, title: "无法打开项目", message: message)
            return
        }
        NSWorkspace.shared.open(url)
    }

    // MARK: - 安装中心

    private func nodeManagerReady(_ snapshot: ScanSnapshot) -> Bool {
        snapshot.nodeManager.isReady
    }

    private func resolvedNpmTargetNode(in snapshot: ScanSnapshot, explicit: String?) -> NodeVersion? {
        let manager = snapshot.nodeManager
        if let explicit {
            let normalized = PackageValidator.normalizeNodeVersion(explicit) ?? explicit
            return manager.versions.first(where: { $0.version == normalized })
        }
        if let active = manager.activeVersion {
            return manager.versions.first(where: { $0.version == active })
        }
        return nil
    }

    private func fallbackNpmPath(in snapshot: ScanSnapshot) -> String? {
        if let primary = snapshot.tool(id: "npm")?.primaryInstallation,
           FileManager.default.isExecutableFile(atPath: primary.path) {
            return primary.path
        }
        return ExecutableLocator.find("npm", inPath: snapshot.pathRaw)
    }

    private func npmTargetDescription(node: NodeVersion?, snapshot: ScanSnapshot) -> String {
        if let node {
            return "Node \(node.version)（\(ShellPathParser.abbreviateHome(node.binPath))）"
        }
        if let npmPath = fallbackNpmPath(in: snapshot) {
            return "当前 PATH 中的 npm（\(ShellPathParser.abbreviateHome(npmPath))）"
        }
        return "当前 PATH 中的 npm"
    }

    private func presentPackageAction(_ operation: PackageOperation, message: String) {
        pendingAction = PendingAction(kind: .package(operation, message: message))
    }

    func requestInstallNode(version: String) {
        guard let snapshot else { return }
        let manager = snapshot.nodeManager
        let arguments: [String]?
        switch manager.kind {
        case .nvm:
            arguments = PackageCommandBuilder.nvmArguments(action: .install, version: version)
        case .fnm:
            arguments = PackageCommandBuilder.fnmArguments(action: .install, version: version)
        }
        guard let normalized = PackageValidator.normalizeNodeVersion(version), arguments != nil else {
            showToast(.error, title: "无法安装 Node", message: "版本号不合法：\(version)")
            return
        }
        guard nodeManagerReady(snapshot) else {
            let message: String
            switch manager.kind {
            case .nvm:
                message = "未检测到可用的 nvm。请先安装 nvm 并在 ~/.zshrc 中加载 nvm.sh，再重新扫描。"
            case .fnm:
                message = "未检测到可用的 fnm。请先安装 fnm 并在 ~/.zshrc 中加载 fnm 环境，再重新扫描。"
            }
            showToast(.error, title: "无法安装 Node", message: message)
            return
        }
        if manager.versions.contains(where: { $0.version == normalized }) {
            showToast(.info, title: "Node \(normalized) 已安装", message: "该版本已在已安装列表中，可切换默认版本或卸载。")
            return
        }
        let operation = PackageOperation(
            action: .install,
            ecosystem: .nvm,
            name: normalized,
            targetVersion: normalized,
            nodeManager: manager.kind
        )
        let installLocation: String
        switch manager.kind {
        case .nvm:
            installLocation = "\(ShellPathParser.abbreviateHome(manager.rootDir))/versions/node/\(normalized)"
        case .fnm:
            installLocation = "\(ShellPathParser.abbreviateHome(manager.rootDir))/node-versions/\(normalized)/installation"
        }
        let message = "将执行 \(manager.displayName) install \(normalized)，从 nodejs.org 下载并安装 Node \(normalized)。\n\n安装位置：\(installLocation)\n\n不会修改当前默认版本；安装完成后可在“已安装的 Node 版本”中设为默认。下载与安装可能需要几分钟，完整输出会记录到操作日志。"
        presentPackageAction(operation, message: message)
    }

    func requestUninstallNode(version: String) {
        guard let snapshot else { return }
        let manager = snapshot.nodeManager
        guard let normalized = PackageValidator.normalizeNodeVersion(version),
              let existing = manager.versions.first(where: { $0.version == normalized }) else {
            showToast(.error, title: "无法卸载 Node", message: "未找到已安装的 Node 版本 \(version)。")
            return
        }
        guard nodeManagerReady(snapshot) else {
            let message: String
            switch manager.kind {
            case .nvm:
                message = "未检测到可用的 nvm，请重新扫描后再试。"
            case .fnm:
                message = "未检测到可用的 fnm，请重新扫描后再试。"
            }
            showToast(.error, title: "无法卸载 Node", message: message)
            return
        }
        if existing.isActive || existing.isDefault {
            showToast(.error, title: "无法卸载 Node \(normalized)", message: "\(normalized) 是当前生效或默认版本。请先把其他版本设为默认并重新打开终端，再卸载这个版本。")
            return
        }
        let operation = PackageOperation(
            action: .uninstall,
            ecosystem: .nvm,
            name: normalized,
            installedVersion: normalized,
            nodeManager: manager.kind
        )
        let aliasNote = manager.kind == .fnm
            ? "\n\n注意：fnm uninstall 还会一并删除 aliases/ 下指向该版本的自定义别名。"
            : ""
        let message = "将执行 \(manager.displayName) uninstall \(normalized)，删除 Node \(normalized) 及其下安装的 \(existing.globalPackages.count) 个全局 npm 包。\n\n将永久删除目录：\(ShellPathParser.abbreviateHome(existing.path))\n\n该操作无法通过 EnvSight 撤销。\(aliasNote)"
        presentPackageAction(operation, message: message)
    }

    func requestInstallNpm(name: String, targetVersion: String?, targetNodeVersion: String?) {
        guard let snapshot else { return }
        guard PackageValidator.isValidNpmPackageName(name),
              let spec = PackageValidator.npmInstallSpec(name: name, versionSelector: "latest") else {
            showToast(.error, title: "无法安装 npm 包", message: "包名不合法：\(name)")
            return
        }
        let targetNode = resolvedNpmTargetNode(in: snapshot, explicit: targetNodeVersion)
        if targetNodeVersion != nil && targetNode == nil {
            showToast(.error, title: "目标 Node 版本不可用", message: "请重新扫描或重新选择目标 Node 版本。")
            return
        }
        if let targetNode {
            if let existing = targetNode.globalPackages.first(where: { $0.name == name }) {
                showToast(.info, title: "\(name) 已安装", message: "在 Node \(targetNode.version) 中已安装版本 \(existing.version)。可在已安装列表中更新或卸载。")
                return
            }
            guard FileManager.default.isExecutableFile(atPath: targetNode.binPath + "/npm") else {
                showToast(.error, title: "无法安装 npm 包", message: "Node \(targetNode.version) 中找不到可用的 npm，请重新扫描或重装该版本。")
                return
            }
        } else if fallbackNpmPath(in: snapshot) == nil {
            showToast(.error, title: "无法安装 npm 包", message: "未找到可用的 npm。请先安装 Node，或通过 nvm / fnm 安装一个 Node 版本。")
            return
        }
        let operation = PackageOperation(
            action: .install,
            ecosystem: .npm,
            name: name,
            versionSelector: "latest",
            targetVersion: targetVersion,
            targetNodeVersion: targetNode?.version ?? targetNodeVersion
        )
        let latestNote = targetVersion.map { "（latest 标签当前指向 \($0)）" } ?? ""
        let targetText = npmTargetDescription(node: targetNode, snapshot: snapshot)
        let message = "将执行 npm install -g \(spec)\(latestNote)，安装全局命令行包 \(name)。\n\n目标：\(targetText)\n\n将使用当前 npm registry：\(snapshot.registry.currentName)（\(snapshot.registry.currentURL)）。不会修改其他 Node 版本的全局包。\n\nnpm 包的安装脚本（postinstall）会以你的用户权限运行，请确认包名与来源可信。"
        presentPackageAction(operation, message: message)
    }

    func requestUpdateNpm(name: String, targetNodeVersion: String?) {
        guard let snapshot else { return }
        guard PackageValidator.isValidNpmPackageName(name) else {
            showToast(.error, title: "无法更新 npm 包", message: "包名不合法：\(name)")
            return
        }
        let targetNode = resolvedNpmTargetNode(in: snapshot, explicit: targetNodeVersion)
        guard let targetNode else {
            showToast(.error, title: "无法更新 npm 包", message: "请选择一个已安装的 Node 版本作为目标环境。")
            return
        }
        guard let existing = targetNode.globalPackages.first(where: { $0.name == name }) else {
            showToast(.error, title: "无法更新 npm 包", message: "Node \(targetNode.version) 中未安装 \(name)，请重新扫描后再试。")
            return
        }
        guard FileManager.default.isExecutableFile(atPath: targetNode.binPath + "/npm") else {
            showToast(.error, title: "无法更新 npm 包", message: "Node \(targetNode.version) 中找不到可用的 npm，请重新扫描或重装该版本。")
            return
        }
        let latest = packageCenter.npmLatestByName[name]?.version
        if let latest, VersionComparator.compare(latest, existing.version) <= 0 {
            showToast(.info, title: "已是最新版本", message: "\(name) 当前版本 \(existing.version) 已是最新。")
            return
        }
        let operation = PackageOperation(
            action: .update,
            ecosystem: .npm,
            name: name,
            versionSelector: "latest",
            installedVersion: existing.version,
            targetVersion: latest,
            targetNodeVersion: targetNode.version
        )
        let changeText: String
        if let latest {
            changeText = "将执行 npm install -g \(name)@latest，把 \(name) 从 \(existing.version) 更新到 latest（当前指向 \(latest)）。"
        } else {
            changeText = "将执行 npm install -g \(name)@latest，把 \(name) 从 \(existing.version) 更新到最新版。"
        }
        let targetText = npmTargetDescription(node: targetNode, snapshot: snapshot)
        let message = "\(changeText)\n\n目标：\(targetText)\n\n只影响该 Node 版本的全局包；更新会替换现有包文件。"
        presentPackageAction(operation, message: message)
    }

    func requestUninstallNpm(name: String, targetNodeVersion: String?) {
        guard let snapshot else { return }
        guard PackageValidator.isValidNpmPackageName(name) else {
            showToast(.error, title: "无法卸载 npm 包", message: "包名不合法：\(name)")
            return
        }
        if name == "npm" {
            showToast(.error, title: "禁止卸载 npm", message: "npm 随 Node 附带，卸载会破坏该 Node 环境。如需升级 npm，请使用“更新”。")
            return
        }
        let targetNode = resolvedNpmTargetNode(in: snapshot, explicit: targetNodeVersion)
        guard let targetNode else {
            showToast(.error, title: "无法卸载 npm 包", message: "请选择一个已安装的 Node 版本作为目标环境。")
            return
        }
        guard let existing = targetNode.globalPackages.first(where: { $0.name == name }) else {
            showToast(.error, title: "无法卸载 npm 包", message: "Node \(targetNode.version) 中未安装 \(name)，请重新扫描后再试。")
            return
        }
        guard FileManager.default.isExecutableFile(atPath: targetNode.binPath + "/npm") else {
            showToast(.error, title: "无法卸载 npm 包", message: "Node \(targetNode.version) 中找不到可用的 npm，请重新扫描或重装该版本。")
            return
        }
        let operation = PackageOperation(
            action: .uninstall,
            ecosystem: .npm,
            name: name,
            installedVersion: existing.version,
            targetNodeVersion: targetNode.version
        )
        let targetText = npmTargetDescription(node: targetNode, snapshot: snapshot)
        let message = "将执行 npm uninstall -g \(name)（当前版本 \(existing.version)）。\n\n目标：\(targetText)\n\n只从该 Node 版本的全局包目录移除此包；该包依赖的其他全局包不会自动清理。"
        presentPackageAction(operation, message: message)
    }

    private func brewReady(_ snapshot: ScanSnapshot) -> Bool {
        guard snapshot.brewInstalled, let brewPath = snapshot.brewExecutablePath else { return false }
        return FileManager.default.isExecutableFile(atPath: brewPath)
    }

    func requestInstallBrew(formula: String) {
        guard let snapshot else { return }
        guard brewReady(snapshot) else {
            showToast(.error, title: "无法安装 Homebrew 软件", message: "未检测到可用的 Homebrew，请先安装 Homebrew 并重新扫描。")
            return
        }
        guard PackageValidator.isValidBrewFormula(formula) else {
            showToast(.error, title: "无法安装 Homebrew 软件", message: "非法的 Homebrew formula 名称：\(formula)")
            return
        }
        if let existing = snapshot.brewFormulae.first(where: { $0.name == formula }) {
            showToast(.info, title: "\(formula) 已安装", message: "当前版本：\(existing.versionDisplay)。")
            return
        }
        let latest = packageCenter.brewInfoByName[formula]?.version
        let operation = PackageOperation(action: .install, ecosystem: .brew, name: formula, targetVersion: latest)
        let latestNote = latest.map { "（当前最新 \($0)）" } ?? ""
        let message = "将执行 brew install \(formula)\(latestNote)，从 Homebrew 下载并安装。\n\n安装位置：\(snapshot.brewPrefix ?? "/opt/homebrew")；不会调用 sudo。\n\nHomebrew 可能同时安装所需依赖并运行 formula 的安装脚本，过程可能需要几分钟。"
        presentPackageAction(operation, message: message)
    }

    func requestUpdateBrew(formula: String) {
        guard let snapshot else { return }
        guard brewReady(snapshot) else {
            showToast(.error, title: "无法更新 Homebrew 软件", message: "未检测到可用的 Homebrew，请重新扫描后再试。")
            return
        }
        guard PackageValidator.isValidBrewFormula(formula) else {
            showToast(.error, title: "无法更新 Homebrew 软件", message: "非法的 Homebrew formula 名称：\(formula)")
            return
        }
        guard let record = snapshot.brewFormulae.first(where: { $0.name == formula }) else {
            showToast(.error, title: "无法更新 \(formula)", message: "未找到通过 Homebrew 安装的 \(formula)，请重新扫描后再试。")
            return
        }
        let installed = record.versionDisplay
        let latest = packageCenter.brewLatestVersion(for: record)
        if !packageCenter.brewNeedsUpdate(record) {
            showToast(.info, title: "\(formula) 已是最新版本", message: "当前版本：\(installed)。")
            return
        }
        let operation = PackageOperation(
            action: .update,
            ecosystem: .brew,
            name: formula,
            installedVersion: installed,
            targetVersion: latest
        )
        let changeText = latest.map { "从 \(installed) 更新到 \($0)" } ?? "更新到最新版（当前 \(installed)）"
        let message = "将执行 brew upgrade \(formula)，将 \(formula) \(changeText)。\n\n目标位置：\(snapshot.brewPrefix ?? "/opt/homebrew")；不会调用 sudo。\n\n升级会替换可执行文件，正在运行的相关服务可能需要重新启动。"
        presentPackageAction(operation, message: message)
    }

    func requestUninstallBrew(formula: String) {
        guard let snapshot else { return }
        guard brewReady(snapshot) else {
            showToast(.error, title: "无法卸载 Homebrew 软件", message: "未检测到可用的 Homebrew，请重新扫描后再试。")
            return
        }
        guard PackageValidator.isValidBrewFormula(formula) else {
            showToast(.error, title: "无法卸载 Homebrew 软件", message: "非法的 Homebrew formula 名称：\(formula)")
            return
        }
        guard let record = snapshot.brewFormulae.first(where: { $0.name == formula }) else {
            showToast(.error, title: "无法卸载 \(formula)", message: "未找到通过 Homebrew 安装的 \(formula)，请重新扫描后再试。")
            return
        }
        let operation = PackageOperation(
            action: .uninstall,
            ecosystem: .brew,
            name: formula,
            installedVersion: record.versionDisplay
        )
        let dependencyNote = record.installedOnRequest ? "" : "\n\n\(formula) 当前标记为依赖安装；如果它只是其他软件的依赖，卸载可能影响相关软件。"
        let message = "将执行 brew uninstall \(formula)，移除 Homebrew 软件 \(formula)（当前版本 \(record.versionDisplay)）。\n\n不会调用 sudo；如果其他已安装软件依赖 \(formula)，Homebrew 可能会拒绝卸载。\(dependencyNote)"
        presentPackageAction(operation, message: message)
    }

    func cancelPendingAction() {
        guard !isPerformingAction else { return }
        pendingAction = nil
    }

    func confirmPendingAction() {
        guard let pending = pendingAction, !isPerformingAction else { return }
        isPerformingAction = true
        let snapshot = self.snapshot
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = AppState.execute(pending: pending, snapshot: snapshot)
            DispatchQueue.main.async {
                guard let self else { return }
                self.isPerformingAction = false
                self.pendingAction = nil
                switch result {
                case .success(let message):
                    self.showToast(.success, title: "操作完成", message: message)
                    self.rescan()
                case .failure(let error):
                    if let executionError = error as? ServiceExecutionError, executionError.alreadyLogged {
                        // 执行层已写入包含完整输出的失败日志，避免重复记录
                    } else {
                        ActionLogger.log(action: pending.auditLabel, success: false, detail: error.localizedDescription)
                    }
                    self.showToast(.error, title: "操作失败", message: error.localizedDescription)
                }
            }
        }
    }

    private static func execute(pending: PendingAction, snapshot: ScanSnapshot?) -> Result<String, Error> {
        do {
            switch pending.kind {
            case .setNodeDefault(let manager, let rootDir, _, _, _, let target):
                guard snapshot != nil else {
                    throw ServiceExecutionError(message: "尚未完成扫描，无法读取 Node 管理器配置")
                }
                let managerDir = URL(fileURLWithPath: rootDir)
                let previousRaw: String?
                let backupPath: String?
                switch manager {
                case .nvm:
                    let result = try NVMDefaultManager.setDefault(version: target, nvmDir: managerDir)
                    previousRaw = result.previousRaw
                    backupPath = result.backupPath
                case .fnm:
                    let result = try FNMDefaultManager.setDefault(version: target, fnmDir: managerDir)
                    previousRaw = result.previousRaw
                    backupPath = result.backupPath
                }
                let backup = backupPath.map { " · 备份 \(ShellPathParser.abbreviateHome($0))" } ?? ""
                ActionLogger.log(action: pending.auditLabel, success: true, detail: "previous=\(previousRaw ?? "nil")\(backup)")
                switch manager {
                case .nvm:
                    return .success("\(manager.displayName) 默认版本已设为 \(target)，新开的终端会使用该版本。")
                case .fnm:
                    return .success("\(manager.displayName) 默认版本已设为 \(target)，新开的终端会使用该版本；仍停留在 default 别名的已打开 fnm 终端可能立即跟随。")
                }

            case .switchRegistry(let target, _, _):
                guard let snapshot else {
                    throw ServiceExecutionError(message: "尚未完成扫描，无法定位 ~/.npmrc")
                }
                let npmrcURL = URL(fileURLWithPath: snapshot.registry.npmrcPath)
                let result = try NPMRCManager.updateRegistry(target.url, npmrcURL: npmrcURL)
                ActionLogger.log(action: pending.auditLabel, success: true, detail: "from=\(result.previousURL) backup=\(result.backupPath ?? "none")")
                return .success("npm registry 已切换为 \(target.name)，新执行的 npm 命令会立即使用新源。")

            case .service(let service, let action):
                guard let snapshot, let brewPath = snapshot.brewExecutablePath else {
                    throw ServiceActionError.brewUnavailable
                }
                let result = try EnvironmentActions.runServiceAction(action, formula: service.name, brewPath: brewPath)
                if result.success {
                    ActionLogger.log(action: pending.auditLabel, success: true, detail: result.output)
                    switch action {
                    case .start: return .success("已启动 \(service.displayName) 并登记为登录时自启。")
                    case .stop: return .success("已停止 \(service.displayName) 并取消登录自启。")
                    case .restart: return .success("已重启 \(service.displayName)。")
                    }
                } else {
                    let detail = result.summary + (result.output.isEmpty ? "" : "。完整输出见 ~/Library/Logs/EnvSight/actions.log")
                    ActionLogger.log(action: pending.auditLabel, success: false, detail: result.output)
                    throw ServiceExecutionError(message: detail, alreadyLogged: true)
                }

            case .package(let operation, _):
                guard let snapshot else {
                    throw ServiceExecutionError(message: "尚未完成扫描，无法执行\(operation.action.title)操作")
                }
                let result = try PackageActionExecutor.execute(operation, snapshot: snapshot)
                if result.success {
                    ActionLogger.log(action: pending.auditLabel, success: true, detail: "\(operation.commandPreview) :: \(result.output)")
                    return .success(AppState.packageSuccessMessage(for: operation))
                }
                ActionLogger.log(action: pending.auditLabel, success: false, detail: result.output.isEmpty ? "exit=\(result.status)" : result.output)
                throw ServiceExecutionError(message: "\(operation.title) 失败：\(result.summary)。完整输出见 ~/Library/Logs/EnvSight/actions.log", alreadyLogged: true)

            case .nginx(let operation):
                guard let snapshot, let nginx = snapshot.nginx else {
                    throw ServiceExecutionError(message: "尚未完成扫描或未检测到 Nginx，无法定位配置文件")
                }
                let result = try NginxConfigManager.apply(
                    operation,
                    nginxBinary: nginx.binaryPath,
                    mainConfigPath: nginx.configPath,
                    isRunning: snapshot.service(named: "nginx")?.isRunning ?? nginx.isRunning
                )
                ActionLogger.log(
                    action: pending.auditLabel,
                    success: true,
                    detail: "file=\(result.touchedFile) backup=\(result.backupPath ?? "none") reloaded=\(result.reloaded)"
                )
                var message: String
                switch operation {
                case .add(let draft, _):
                    message = "已新增 Nginx 项目 \(draft.serverName.trimmingCharacters(in: .whitespaces))（端口 \(draft.port)）"
                case .update(let project, _):
                    message = "已保存 Nginx 项目 \(project.displayName) 的配置"
                case .delete(let project):
                    message = "已删除 Nginx 项目 \(project.displayName)"
                }
                if let note = result.reloadNote {
                    message += "。" + note
                } else if result.reloaded {
                    message += "，Nginx 已自动重载生效。"
                }
                return .success(message)
            }
        } catch {
            return .failure(error)
        }
    }

    private static func packageSuccessMessage(for operation: PackageOperation) -> String {
        switch operation.ecosystem {
        case .nvm:
            if operation.action == .install {
                return "Node \(operation.name) 安装完成。可在“已安装的 Node 版本”中设为默认版本。"
            }
            return "已卸载 Node \(operation.name)。"
        case .npm:
            let target = operation.targetNodeVersion.map { "Node \($0)" } ?? "当前 PATH 中的 npm"
            switch operation.action {
            case .install:
                let version = operation.targetVersion.map { "（latest 当前为 \($0)）" } ?? ""
                return "已安装 npm 包 \(operation.name)\(version)。目标：\(target)。"
            case .update:
                let versionText = operation.targetVersion.map { "至 \($0)" } ?? "至最新版"
                return "已更新 npm 包 \(operation.name) \(versionText)。目标：\(target)。"
            case .uninstall:
                return "已卸载 npm 包 \(operation.name)。目标：\(target)。"
            }
        case .brew:
            switch operation.action {
            case .install: return "已安装 Homebrew 软件 \(operation.name)。"
            case .update: return "已更新 Homebrew 软件 \(operation.name)。"
            case .uninstall: return "已卸载 Homebrew 软件 \(operation.name)。"
            }
        }
    }

    // MARK: - 格式化

    static func formattedClock(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }

    static func formattedDateTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 HH:mm"
        return formatter.string(from: date)
    }

    static func formattedDuration(_ interval: TimeInterval) -> String {
        if interval < 1 { return String(format: "%.0f 毫秒", interval * 1000) }
        return String(format: "%.1f 秒", interval)
    }
}
