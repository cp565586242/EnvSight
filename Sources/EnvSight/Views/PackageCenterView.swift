import SwiftUI
import AppKit
import EnvSightCore

// MARK: - 安装中心主视图

struct PackageCenterView: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var packages: PackageCenterModel

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 20) {
                header
                tabBar
                Group {
                    switch packages.selectedTab {
                    case .node:
                        NodePackageTab()
                    case .npm:
                        NpmPackageTab()
                    case .brew:
                        BrewPackageTab()
                    }
                }
                footer
            }
            .padding(.horizontal, ESLayout.pagePadding)
            .padding(.top, ESLayout.pageTopPadding)
            .padding(.bottom, 34)
            .frame(maxWidth: 1180, alignment: .leading)
        }
        .background(ESColor.canvas)
        .onAppear {
            if let snapshot = state.snapshot {
                packages.loadIfNeeded(snapshot: snapshot)
            }
        }
        .onChange(of: state.snapshot?.nodeManager.versions.map(\.version) ?? []) { _ in
            if let snapshot = state.snapshot {
                packages.normalizeTarget(availableVersions: snapshot.nodeManager.versions.map(\.version))
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text("安装中心")
                    .font(ESFont.display(27))
                    .foregroundStyle(ESColor.textPrimary)
                Text("在线浏览并安装、更新、卸载 Node 版本（nvm / fnm）、npm 与 Homebrew 软件。所有写操作都会先以中文确认，不调用 sudo，并记录到操作日志。")
                    .font(ESFont.body(13))
                    .foregroundStyle(ESColor.textSecondary)
            }
            Spacer(minLength: 12)
            VStack(alignment: .trailing, spacing: 5) {
                ActionButton(
                    title: packages.isRefreshing ? "刷新中…" : "刷新在线目录",
                    symbol: "arrow.clockwise",
                    kind: .secondary,
                    isLoading: packages.isRefreshing,
                    isDisabled: packages.isRefreshing,
                    action: {
                        if let snapshot = state.snapshot {
                            packages.refresh(snapshot: snapshot)
                        }
                    }
                )
                if let updated = packages.lastUpdated {
                    Text("更新于 \(AppState.formattedClock(updated))")
                        .font(ESFont.caption(10.5, weight: .regular))
                        .foregroundStyle(ESColor.textTertiary)
                } else {
                    Text(packages.isRefreshing ? "正在获取在线目录…" : "尚未获取在线目录")
                        .font(ESFont.caption(10.5, weight: .regular))
                        .foregroundStyle(ESColor.textTertiary)
                }
            }
        }
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            HStack(spacing: 4) {
                ForEach(PackageTab.allCases) { tab in
                    PackageTabButton(tab: tab, isSelected: packages.selectedTab == tab, count: tabCount(tab)) {
                        packages.selectedTab = tab
                    }
                }
            }
            .padding(4)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(ESColor.surfaceMuted)
            )
            Spacer(minLength: 0)
        }
    }

    private func tabCount(_ tab: PackageTab) -> String? {
        switch tab {
        case .node:
            let count = packages.nodeMajorReleases.count
            return count > 0 ? "\(count)" : nil
        case .npm:
            return "\(NpmRecommendedCatalog.all.count)"
        case .brew:
            return "\(BrewRecommendedCatalog.all.count)"
        }
    }

    private var footer: some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: "lock.shield")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(ESColor.textTertiary)
                .padding(.top, 1)
            Text("安全边界：所有安装、更新与卸载都需要在中文确认浮层中确认后执行；命令以参数数组方式直接调用 nvm.sh、fnm、npm 与 brew，不调用 sudo。完整输出记录在 ~/Library/Logs/EnvSight/actions.log。npm 包的安装脚本可能在你的用户权限下运行，请确认包名与来源可信。")
                .font(ESFont.caption(10.5, weight: .regular))
                .foregroundStyle(ESColor.textTertiary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, 2)
        .padding(.top, 4)
    }
}

// MARK: - 共享小组件

struct PackageTabButton: View {
    let tab: PackageTab
    let isSelected: Bool
    let count: String?
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(isSelected ? ESColor.accent : ESColor.textSecondary)
                Text(tab.title)
                    .font(ESFont.medium(12.5))
                    .foregroundStyle(isSelected ? ESColor.textPrimary : ESColor.textSecondary)
                if let count {
                    Text(count)
                        .font(ESFont.mono(10, weight: .medium))
                        .foregroundStyle(isSelected ? ESColor.accent : ESColor.textTertiary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(isSelected ? ESColor.accentSoft : ESColor.surface)
                        )
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isSelected ? ESColor.surfaceElevated : (hovering ? ESColor.surface.opacity(0.6) : Color.clear))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(isSelected ? ESColor.border : Color.clear, lineWidth: 1)
            )
            .shadow(color: isSelected ? ESColor.shadow : Color.clear, radius: 4, x: 0, y: 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
    }
}

struct PackageFilterChip: View {
    let title: String
    var count: Int? = nil
    let selected: Bool
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                    .font(ESFont.medium(11.5))
                    .lineLimit(1)
                if let count {
                    Text("\(count)")
                        .font(ESFont.mono(10, weight: .medium))
                        .opacity(0.78)
                }
            }
            .foregroundStyle(selected ? ESColor.accent : ESColor.textSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(selected ? ESColor.accentSoft : (hovering ? ESColor.surfaceMuted : ESColor.surface))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(selected ? ESColor.accentBorder : ESColor.border, lineWidth: 1)
            )
            .contentShape(Rectangle())
            .fixedSize(horizontal: true, vertical: false)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
    }
}

struct PackageNoticeBanner: View {
    enum BannerStyle {
        case error
        case info
    }

    let style: BannerStyle
    let message: String
    var retryTitle: String? = nil
    var onRetry: (() -> Void)? = nil

    var body: some View {
        let foreground: Color
        let background: Color
        let symbol: String
        switch style {
        case .error:
            foreground = ESColor.amber
            background = ESColor.amberSoft
            symbol = "exclamationmark.triangle.fill"
        case .info:
            foreground = ESColor.blue
            background = ESColor.blueSoft
            symbol = "info.circle.fill"
        }
        return HStack(alignment: .center, spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(foreground)
            Text(message)
                .font(ESFont.caption(11.5, weight: .regular))
                .foregroundStyle(foreground)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if let retryTitle, let onRetry {
                ActionButton(title: retryTitle, symbol: "arrow.clockwise", kind: .secondary, size: .small, action: onRetry)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(background))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(foreground.opacity(0.25), lineWidth: 1)
        )
    }
}

enum PackageCategoryStyle {
    static func style(for category: String) -> (symbol: String, color: Color, background: Color) {
        switch category {
        case "源管理": return ("arrow.triangle.2.circlepath", ESColor.blue, ESColor.blueSoft)
        case "包管理": return ("shippingbox", ESColor.amber, ESColor.amberSoft)
        case "语言工具": return ("terminal", ESColor.accent, ESColor.accentSoft)
        case "构建与框架": return ("hammer", ESColor.category(.service), ESColor.categorySoft(.service))
        case "代码质量": return ("checkmark.seal", ESColor.green, ESColor.greenSoft)
        case "大模型": return ("sparkles", ESColor.category(.ai), ESColor.categorySoft(.ai))
        case "部署与托管": return ("cloud", ESColor.blue, ESColor.blueSoft)
        case "版本管理": return ("arrow.triangle.2.circlepath", ESColor.blue, ESColor.blueSoft)
        case "运行时": return ("cube", ESColor.category(.runtime), ESColor.categorySoft(.runtime))
        case "Web 服务": return ("network", ESColor.category(.service), ESColor.categorySoft(.service))
        case "数据库": return ("cylinder", ESColor.category(.database), ESColor.categorySoft(.database))
        case "开发工具": return ("wrench.and.screwdriver", ESColor.category(.devTool), ESColor.categorySoft(.devTool))
        default: return ("shippingbox", ESColor.amber, ESColor.amberSoft)
        }
    }
}

struct PackageWeeklyText {
    static func format(_ downloads: Int?) -> String? {
        guard let downloads, downloads > 0 else { return nil }
        if downloads >= 1_000_000 {
            return String(format: "%.1fM/周", Double(downloads) / 1_000_000)
        }
        if downloads >= 1_000 {
            return String(format: "%.1fk/周", Double(downloads) / 1_000)
        }
        return "\(downloads)/周"
    }
}

// MARK: - Node 版本标签页

struct NodePackageTab: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var packages: PackageCenterModel

    var body: some View {
        if let snapshot = state.snapshot {
            VStack(alignment: .leading, spacing: 22) {
                managerCard(snapshot)
                installedSection(snapshot)
                onlineSection(snapshot)
            }
        }
    }

    private func managerCard(_ snapshot: ScanSnapshot) -> some View {
        let manager = snapshot.nodeManager
        let managerName = manager.displayName
        let formulaName = manager.kind.brewFormula
        let record = snapshot.brewFormulae.first(where: { $0.name == formulaName })
        let installedVersion = record?.primaryVersion
        let latestVersion = record.flatMap { packages.brewLatestVersion(for: $0) }
        let hasUpdate = record.map { packages.brewNeedsUpdate($0) } ?? false

        return Card(padding: 15) {
            HStack(alignment: .center, spacing: 13) {
                IconTile(
                    symbol: "arrow.triangle.2.circlepath",
                    color: ESColor.category(.versionManager),
                    background: ESColor.categorySoft(.versionManager),
                    size: 38
                )
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 7) {
                        Text(managerName)
                            .font(ESFont.title(16))
                            .foregroundStyle(ESColor.textPrimary)
                        if manager.isInstalled {
                            if let installedVersion {
                                Text(installedVersion)
                                    .font(ESFont.mono(11.5, weight: .medium))
                                    .foregroundStyle(ESColor.textSecondary)
                            }
                            Badge(text: "已安装", foreground: ESColor.green, background: ESColor.greenSoft, dot: ESColor.green)
                            if record != nil {
                                Badge(text: "Homebrew", foreground: ESColor.amber, background: ESColor.amberSoft)
                            } else {
                                Badge(text: "手动安装", foreground: ESColor.textSecondary, background: ESColor.surfaceMuted)
                            }
                            if hasUpdate {
                                if let latestVersion, let installedVersion, VersionComparator.compare(latestVersion, installedVersion) > 0 {
                                    Badge(text: "可更新至 \(latestVersion)", foreground: ESColor.amber, background: ESColor.amberSoft)
                                } else {
                                    Badge(text: "可更新", foreground: ESColor.amber, background: ESColor.amberSoft)
                                }
                            }
                        } else {
                            Badge(text: "未安装", foreground: ESColor.textSecondary, background: ESColor.surfaceMuted)
                        }
                    }
                    Text(managerSummary(manager))
                        .font(ESFont.body(11.5))
                        .foregroundStyle(ESColor.textSecondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 5) {
                    if manager.isInstalled {
                        if record != nil, hasUpdate {
                            ActionButton(title: "更新 \(managerName)", symbol: "arrow.up.circle", kind: .secondary, size: .small) {
                                state.requestUpdateBrew(formula: formulaName)
                            }
                        } else if record == nil {
                            Text(manager.kind == .nvm ? "由 nvm 脚本管理" : "由 fnm 可执行文件管理")
                                .font(ESFont.caption(10.5, weight: .regular))
                                .foregroundStyle(ESColor.textTertiary)
                        } else {
                            Text("\(managerName) 已是最新")
                                .font(ESFont.caption(10.5, weight: .regular))
                                .foregroundStyle(ESColor.textTertiary)
                        }
                    } else if snapshot.brewInstalled {
                        ActionButton(title: "通过 Homebrew 安装 \(managerName)", symbol: "arrow.down.circle", kind: .primary, size: .small) {
                            state.requestInstallBrew(formula: formulaName)
                        }
                    } else {
                        ActionButton(title: "复制安装命令", symbol: "doc.on.doc", kind: .secondary, size: .small) {
                            state.copyText("brew install \(formulaName)", successTitle: "已复制 \(managerName) 安装命令")
                        }
                    }
                    if manager.isInstalled {
                        Text(ShellPathParser.abbreviateHome(manager.rootDir))
                            .font(ESFont.mono(10))
                            .foregroundStyle(ESColor.textTertiary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            }
        }
    }

    private func managerSummary(_ manager: NodeManagerInfo) -> String {
        if manager.isInstalled {
            let defaultText = manager.defaultVersion ?? "未设置"
            let activeText = manager.activeVersion ?? "无"
            return "Node 版本管理器 · 已安装 \(manager.versions.count) 个版本 · 默认 \(defaultText) · 当前 PATH \(activeText)"
        }
        switch manager.kind {
        case .nvm:
            return "Node 版本管理器。nvm 以 shell 函数形式加载，需在 ~/.zshrc 中加载 nvm.sh；安装后重新扫描即可在这里安装、切换与卸载 Node 版本。"
        case .fnm:
            return "Node 版本管理器。需安装 fnm 并在 ~/.zshrc 中执行 eval \"$(fnm env --use-on-cd)\"；安装后重新扫描即可在这里安装、切换与卸载 Node 版本。"
        }
    }

    private var managerReady: Bool {
        state.snapshot?.nodeManager.isReady ?? false
    }

    private func installedSection(_ snapshot: ScanSnapshot) -> some View {
        let manager = snapshot.nodeManager
        let versions = manager.versions
        return VStack(alignment: .leading, spacing: 10) {
            SectionLabel(
                title: "已安装的 Node 版本",
                count: versions.count,
                caption: versions.isEmpty ? nil : "默认 \(manager.defaultVersion ?? "未设置") · 多版本并存"
            )
            if versions.isEmpty {
                Card(padding: 6) {
                    EmptyStateView(
                        symbol: "cube",
                        title: manager.isInstalled ? "还没有安装 Node 版本" : "未检测到 nvm 或 fnm",
                        message: manager.isInstalled
                            ? "从下方在线列表选择版本安装；安装后可在这里设为默认或卸载。"
                            : "请先安装 nvm 或 fnm（例如 brew install fnm）并完成 shell 配置，然后重新扫描。",
                        compact: true
                    )
                }
            } else {
                Card(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(versions.enumerated()), id: \.element.id) { index, version in
                            InstalledNodeRow(version: version, managerName: manager.displayName)
                            if index < versions.count - 1 {
                                Hairline().padding(.horizontal, 14)
                            }
                        }
                    }
                }
            }
        }
    }

    private func onlineSection(_ snapshot: ScanSnapshot) -> some View {
        let manager = snapshot.nodeManager
        let rows = packages.filteredNodeReleases
        let ready = managerReady
        return VStack(alignment: .leading, spacing: 10) {
            SectionLabel(
                title: "在线 Node 版本",
                count: rows.count,
                caption: packages.nodeState == .loading
                    ? "正在获取 nodejs.org 版本列表…"
                    : "来自 nodejs.org/dist/index.json · 每个系列显示最新稳定补丁"
            )
            HStack(spacing: 6) {
                ForEach(NodeReleaseFilter.allCases) { filter in
                    PackageFilterChip(
                        title: filter.title,
                        count: packages.nodeFilterCount(filter),
                        selected: packages.nodeFilter == filter
                    ) {
                        packages.nodeFilter = filter
                    }
                }
                Spacer(minLength: 8)
                if !ready {
                    Text("需先安装并配置 \(manager.displayName) 才能安装 Node 版本")
                        .font(ESFont.caption(10.5, weight: .regular))
                        .foregroundStyle(ESColor.amber)
                } else if !packages.nodeReleases.isEmpty {
                    Text("共 \(packages.nodeReleases.count) 个稳定版本")
                        .font(ESFont.caption(10.5, weight: .regular))
                        .foregroundStyle(ESColor.textTertiary)
                }
            }
            if let message = packages.nodeState.errorMessage {
                PackageNoticeBanner(style: .error, message: "无法获取在线 Node 版本：\(message)", retryTitle: "重试") {
                    if let snapshot = state.snapshot {
                        packages.refresh(snapshot: snapshot)
                    }
                }
            }
            if rows.isEmpty {
                if packages.nodeState == .loading || packages.nodeState == .idle {
                    Card(padding: 16) {
                        HStack(spacing: 10) {
                            ProgressView()
                                .controlSize(.small)
                                .scaleEffect(0.75)
                            Text("正在从 nodejs.org 获取 Node 版本列表…")
                                .font(ESFont.body(12))
                                .foregroundStyle(ESColor.textSecondary)
                            Spacer(minLength: 0)
                        }
                    }
                } else if packages.nodeState.isLoaded {
                    Card(padding: 6) {
                        EmptyStateView(
                            symbol: "cube",
                            title: "没有符合条件的版本",
                            message: "尝试切换上方筛选条件，或点击右上角刷新在线目录。",
                            compact: true
                        )
                    }
                }
            } else {
                Card(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.element.id) { index, release in
                            let installed = manager.versions.contains(where: { $0.version == release.version })
                            NodeReleaseRow(
                                release: release,
                                installedVersion: manager.versions.first(where: { $0.version == release.version })?.version,
                                canInstall: ready && !installed,
                                managerName: manager.displayName
                            ) {
                                state.requestInstallNode(version: release.version)
                            }
                            if index < rows.count - 1 {
                                Hairline().padding(.horizontal, 14)
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct InstalledNodeRow: View {
    @EnvironmentObject private var state: AppState
    let version: NodeVersion
    let managerName: String

    private var uninstallBlocked: Bool {
        version.isActive || version.isDefault
    }

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            IconTile(
                symbol: "cube",
                color: ESColor.category(.runtime),
                background: ESColor.categorySoft(.runtime),
                size: 30
            )
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(version.version)
                        .font(ESFont.mono(13.5, weight: .semibold))
                        .foregroundStyle(ESColor.textPrimary)
                    if version.isDefault {
                        Badge(text: "默认", foreground: ESColor.blue, background: ESColor.blueSoft, dot: ESColor.blue)
                    }
                    if version.isActive {
                        Badge(text: "当前 PATH", foreground: ESColor.accent, background: ESColor.accentSoft, dot: ESColor.accent)
                    }
                    Text("\(version.globalPackages.count) 个全局包")
                        .font(ESFont.caption(10.5, weight: .regular))
                        .foregroundStyle(ESColor.textTertiary)
                }
                Text(ShellPathParser.abbreviateHome(version.path))
                    .font(ESFont.mono(10))
                    .foregroundStyle(ESColor.textTertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 8)
            if version.isDefault {
                ActionButton(title: "当前默认", symbol: "checkmark", kind: .ghost, size: .small, isDisabled: true) {}
                    .help("可通过“设为默认”切换其他版本")
            } else {
                ActionButton(title: "设为默认", symbol: "checkmark", kind: .secondary, size: .small) {
                    state.requestSetDefaultNode(version: version.version)
                }
                .help("把 \(version.version) 设为 \(managerName) 默认版本")
            }
            ActionButton(
                title: "卸载",
                symbol: "trash",
                kind: .dangerSoft,
                size: .small,
                isDisabled: uninstallBlocked
            ) {
                state.requestUninstallNode(version: version.version)
            }
            .help(uninstallBlocked ? "当前生效或默认版本不能卸载，请先切换默认版本并重新打开终端" : "卸载 Node \(version.version) 及其全局包")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }
}

private struct NodeReleaseRow: View {
    let release: NodeRelease
    let installedVersion: String?
    let canInstall: Bool
    let managerName: String
    let onInstall: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text(release.version)
                .font(ESFont.mono(12.5, weight: .semibold))
                .foregroundStyle(ESColor.textPrimary)
                .frame(minWidth: 78, alignment: .leading)
            if let lts = release.lts {
                Badge(text: "LTS · \(lts)", foreground: ESColor.green, background: ESColor.greenSoft)
            }
            Spacer(minLength: 8)
            if let date = release.date {
                Text(date)
                    .font(ESFont.mono(10.5))
                    .foregroundStyle(ESColor.textTertiary)
                    .frame(width: 88, alignment: .trailing)
            }
            if let npm = release.npmVersion {
                Text("npm \(npm)")
                    .font(ESFont.mono(10.5))
                    .foregroundStyle(ESColor.textTertiary)
                    .frame(width: 96, alignment: .leading)
            } else {
                Spacer().frame(width: 96)
            }
            if installedVersion != nil {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(ESColor.green)
                    Text("已安装")
                        .font(ESFont.caption(11, weight: .semibold))
                        .foregroundStyle(ESColor.green)
                }
                .frame(width: 84, alignment: .trailing)
            } else {
                ActionButton(
                    title: "安装",
                    symbol: "arrow.down.circle",
                    kind: .primary,
                    size: .small,
                    isDisabled: !canInstall,
                    action: onInstall
                )
                .help(canInstall ? "安装 Node \(release.version)" : "请先安装并配置 \(managerName)")
                .frame(width: 84, alignment: .trailing)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}

// MARK: - npm 目标上下文

struct NpmTargetContext {
    let effectiveNode: NodeVersion?
    let selectedNodeVersion: String?
    let installedPackages: [NodeGlobalPackage]
    let installedNames: Set<String>
    let canInstall: Bool
    let targetNodeVersion: String?

    init(snapshot: ScanSnapshot, selectedNodeVersion: String?) {
        self.selectedNodeVersion = selectedNodeVersion
        let versions = snapshot.nodeManager.versions
        let selectedNode = selectedNodeVersion.flatMap { value in
            versions.first(where: { $0.version == value })
        }
        let activeNode = versions.first(where: { $0.isActive })
        let effective = selectedNode ?? (selectedNodeVersion == nil ? activeNode : nil)
        self.effectiveNode = effective

        if let effective {
            self.installedPackages = effective.globalPackages.sorted {
                $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
            self.installedNames = Set(effective.globalPackages.map(\.name))
            self.targetNodeVersion = effective.version
            self.canInstall = FileManager.default.isExecutableFile(atPath: effective.binPath + "/npm")
        } else {
            self.installedPackages = []
            self.installedNames = []
            self.targetNodeVersion = nil
            let fallback: String?
            if let primary = snapshot.tool(id: "npm")?.primaryInstallation,
               FileManager.default.isExecutableFile(atPath: primary.path) {
                fallback = primary.path
            } else {
                fallback = ExecutableLocator.find("npm", inPath: snapshot.pathRaw)
            }
            self.canInstall = fallback != nil
        }
    }
}

// MARK: - npm 全局包标签页

struct NpmPackageTab: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var packages: PackageCenterModel

    var body: some View {
        if let snapshot = state.snapshot {
            let context = NpmTargetContext(snapshot: snapshot, selectedNodeVersion: packages.selectedNodeVersion)
            VStack(alignment: .leading, spacing: 22) {
                targetCard(snapshot, context: context)
                if let message = packages.npmLatestState.errorMessage {
                    PackageNoticeBanner(
                        style: .error,
                        message: "无法获取 npm 最新版本：\(message)。已安装包的更新检查可能不准确。",
                        retryTitle: "重试"
                    ) {
                        packages.refresh(snapshot: snapshot)
                    }
                }
                installedSection(snapshot, context: context)
                NpmSearchSection(context: context)
                NpmRecommendedSection(context: context)
            }
        }
    }

    private func targetCard(_ snapshot: ScanSnapshot, context: NpmTargetContext) -> some View {
        let versions = snapshot.nodeManager.versions
        return Card(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 12) {
                    IconTile(
                        symbol: "shippingbox",
                        color: ESColor.category(.packageManager),
                        background: ESColor.categorySoft(.packageManager),
                        size: 36
                    )
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text("目标 Node 环境")
                                .font(ESFont.caption(10.5, weight: .semibold))
                                .foregroundStyle(ESColor.textTertiary)
                                .tracking(0.4)
                            if let node = context.effectiveNode {
                                Text(node.version)
                                    .font(ESFont.mono(13.5, weight: .semibold))
                                    .foregroundStyle(ESColor.textPrimary)
                                if node.isActive {
                                    Badge(text: "当前 PATH", foreground: ESColor.accent, background: ESColor.accentSoft, dot: ESColor.accent)
                                }
                                if node.isDefault {
                                    Badge(text: "默认", foreground: ESColor.blue, background: ESColor.blueSoft, dot: ESColor.blue)
                                }
                            } else if versions.isEmpty {
                                Text("当前 PATH 中的 npm")
                                    .font(ESFont.medium(13.5))
                                    .foregroundStyle(ESColor.textPrimary)
                            } else {
                                Text("未选择可用的 Node 版本")
                                    .font(ESFont.medium(13.5))
                                    .foregroundStyle(ESColor.amber)
                            }
                        }
                        Text(targetDetail(snapshot, context: context))
                            .font(ESFont.caption(11, weight: .regular))
                            .foregroundStyle(ESColor.textSecondary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    if context.canInstall {
                        Badge(text: "npm 可用", foreground: ESColor.green, background: ESColor.greenSoft, dot: ESColor.green)
                    } else {
                        Badge(text: "npm 不可用", foreground: ESColor.amber, background: ESColor.amberSoft, dot: ESColor.amber)
                    }
                }
                if !versions.isEmpty {
                    Hairline()
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            Text("全局包目标")
                                .font(ESFont.caption(10.5, weight: .regular))
                                .foregroundStyle(ESColor.textTertiary)
                            PackageFilterChip(title: "自动（跟随 PATH）", selected: packages.selectedNodeVersion == nil) {
                                packages.selectedNodeVersion = nil
                            }
                            ForEach(versions) { node in
                                PackageFilterChip(
                                    title: node.isActive ? "\(node.version) · 当前" : node.version,
                                    selected: packages.selectedNodeVersion == node.version
                                ) {
                                    packages.selectedNodeVersion = node.version
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func targetDetail(_ snapshot: ScanSnapshot, context: NpmTargetContext) -> String {
        let manager = snapshot.nodeManager
        if let node = context.effectiveNode {
            return "全局包目录：\(ShellPathParser.abbreviateHome(node.path))/lib/node_modules · 只影响此 Node 版本"
        }
        if !manager.versions.isEmpty {
            return "当前 PATH 没有激活 \(manager.displayName) 版本，请在上方选择目标版本；也可以使用当前 PATH 中的 npm 安装，但无法在下方枚举其全局包。"
        }
        if let primary = snapshot.tool(id: "npm")?.primaryInstallation {
            return "未检测到由 nvm 或 fnm 管理的 Node 版本；使用 \(ShellPathParser.abbreviateHome(primary.path))。未受版本管理器管理的全局包不会显示在下方。"
        }
        if ExecutableLocator.find("npm", inPath: snapshot.pathRaw) != nil {
            return "未检测到由 nvm 或 fnm 管理的 Node 版本；将使用当前 PATH 中的 npm。未受版本管理器管理的全局包不会显示在下方。"
        }
        return "未找到可用的 npm。请先安装 Node（例如通过上面的 Node 版本标签页安装一个版本），然后重新扫描。"
    }

    private func installedSection(_ snapshot: ScanSnapshot, context: NpmTargetContext) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(
                title: "已安装的 npm 全局包",
                count: context.installedPackages.count,
                caption: sectionCaption(context)
            )
            if context.effectiveNode == nil {
                let manager = snapshot.nodeManager
                let hasVersions = !manager.versions.isEmpty
                Card(padding: 6) {
                    EmptyStateView(
                        symbol: "shippingbox",
                        title: context.selectedNodeVersion == nil && hasVersions
                            ? "当前 PATH 没有激活 \(manager.displayName) 版本"
                            : "无法列出全局包",
                        message: context.selectedNodeVersion == nil && hasVersions
                            ? "请选择一个目标 Node 版本查看其全局包；也可以直接使用下方的搜索或推荐安装。"
                            : "当前 npm 不受 nvm 或 fnm 管理或尚未安装。仍可使用下方搜索与推荐安装，但这里无法枚举其全局包。",
                        compact: true
                    )
                }
            } else if context.installedPackages.isEmpty {
                Card(padding: 6) {
                    EmptyStateView(
                        symbol: "shippingbox",
                        title: "这个 Node 版本还没有全局包",
                        message: "从下方在线搜索或推荐列表安装常用 CLI、构建工具与大模型命令。",
                        compact: true
                    )
                }
            } else {
                Card(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(context.installedPackages.enumerated()), id: \.element.id) { index, package in
                            InstalledNpmRow(
                                package: package,
                                context: context,
                                tool: package.toolID.flatMap { snapshot.tool(id: $0) }
                            )
                            if index < context.installedPackages.count - 1 {
                                Hairline().padding(.horizontal, 14)
                            }
                        }
                    }
                }
            }
        }
    }

    private func sectionCaption(_ context: NpmTargetContext) -> String? {
        guard let node = context.effectiveNode else { return nil }
        return "Node \(node.version) · 与 npm registry 最新版本对照"
    }
}

private struct InstalledNpmRow: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var packages: PackageCenterModel
    let package: NodeGlobalPackage
    let context: NpmTargetContext
    let tool: ToolItem?

    private var category: ToolCategory {
        tool?.category ?? .other
    }

    private var isProtected: Bool {
        package.name == "npm"
    }

    private var latestVersion: String? {
        packages.npmLatestByName[package.name]?.version
    }

    private var isChecking: Bool {
        latestVersion == nil && (packages.npmLatestState.isLoading || packages.npmLatestState == .idle)
    }

    private var canUpdate: Bool {
        if isChecking { return false }
        if let latestVersion {
            return VersionComparator.compare(latestVersion, package.version) > 0
        }
        return true
    }

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            IconTile(
                symbol: tool?.category.symbolName ?? "shippingbox",
                color: ESColor.category(category),
                background: ESColor.categorySoft(category),
                size: 30
            )
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(package.shortName)
                        .font(ESFont.medium(13))
                        .foregroundStyle(ESColor.textPrimary)
                        .lineLimit(1)
                    if package.shortName != package.name {
                        Text(package.name)
                            .font(ESFont.mono(10))
                            .foregroundStyle(ESColor.textTertiary)
                            .lineLimit(1)
                    }
                    if tool != nil {
                        Badge(text: "已收录", foreground: ESColor.accent, background: ESColor.accentSoft)
                    }
                    if isProtected {
                        Badge(text: "Node 自带", foreground: ESColor.textSecondary, background: ESColor.surfaceMuted)
                    }
                    if isChecking {
                        Text("检查更新…")
                            .font(ESFont.caption(10, weight: .regular))
                            .foregroundStyle(ESColor.textTertiary)
                    } else if let latestVersion {
                        if VersionComparator.compare(latestVersion, package.version) > 0 {
                            Badge(text: "可更新至 \(latestVersion)", foreground: ESColor.amber, background: ESColor.amberSoft)
                        } else {
                            Badge(text: "已是最新", foreground: ESColor.green, background: ESColor.greenSoft)
                        }
                    }
                    Spacer(minLength: 4)
                    Text(package.version)
                        .font(ESFont.mono(10.5, weight: .medium))
                        .foregroundStyle(ESColor.textSecondary)
                }
                if let summary = package.summary, !summary.isEmpty {
                    Text(summary)
                        .font(ESFont.body(11))
                        .foregroundStyle(ESColor.textSecondary)
                        .lineLimit(1)
                } else if !package.binCommands.isEmpty {
                    Text("命令：\(package.binCommands.joined(separator: "、"))")
                        .font(ESFont.mono(10))
                        .foregroundStyle(ESColor.textTertiary)
                        .lineLimit(1)
                }
            }
            if isChecking {
                ActionButton(title: "检查中", kind: .secondary, size: .small, isLoading: true, isDisabled: true) {}
            } else if canUpdate {
                ActionButton(title: "更新", symbol: "arrow.up.circle", kind: .secondary, size: .small) {
                    state.requestUpdateNpm(name: package.name, targetNodeVersion: context.targetNodeVersion)
                }
                .help(latestVersion.map { "把 \(package.name) 从 \(package.version) 更新到 \($0)" } ?? "更新 \(package.name) 到 latest")
            } else {
                ActionButton(title: "已是最新", kind: .ghost, size: .small, isDisabled: true) {}
            }
            ActionButton(
                title: "卸载",
                symbol: "trash",
                kind: .dangerSoft,
                size: .small,
                isDisabled: isProtected
            ) {
                state.requestUninstallNpm(name: package.name, targetNodeVersion: context.targetNodeVersion)
            }
            .help(isProtected ? "npm 随 Node 附带，卸载会破坏该 Node 环境，EnvSight 已禁止卸载" : "卸载 \(package.name)（仅影响当前目标 Node 版本）")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }
}
