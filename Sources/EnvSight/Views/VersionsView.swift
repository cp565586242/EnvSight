import SwiftUI
import EnvSightCore

struct VersionsView: View {
    @EnvironmentObject private var state: AppState
    @State private var expandedVersions: Set<String> = []
    @State private var didInitializeExpansion = false

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 24) {
                header
                if let snapshot = state.snapshot {
                    nodeSection(snapshot)
                    registrySection(snapshot)
                }
            }
            .padding(.horizontal, ESLayout.pagePadding)
            .padding(.top, ESLayout.pageTopPadding)
            .padding(.bottom, 34)
            .frame(maxWidth: 1180, alignment: .leading)
        }
        .background(ESColor.canvas)
        .onAppear { initializeExpansionIfNeeded() }
        .onChange(of: state.snapshot?.nodeManager.versions.map(\.version) ?? []) { _ in
            initializeExpansionIfNeeded()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("版本与源")
                .font(ESFont.display(27))
                .foregroundStyle(ESColor.textPrimary)
            Text("管理 Node 多版本与 npm registry。所有变更都会先备份原配置，并在执行前向你确认。")
                .font(ESFont.body(13))
                .foregroundStyle(ESColor.textSecondary)
        }
    }

    private func initializeExpansionIfNeeded() {
        guard !didInitializeExpansion, let manager = state.snapshot?.nodeManager, !manager.versions.isEmpty else { return }
        didInitializeExpansion = true
        let preferred = manager.versions.filter { $0.isActive || $0.isDefault }.map(\.version)
        let initial = preferred.isEmpty ? Array(manager.versions.prefix(1)).map(\.version) : preferred
        expandedVersions = Set(initial)
    }

    // MARK: - Node 版本

    private func nodeSection(_ snapshot: ScanSnapshot) -> some View {
        let manager = snapshot.nodeManager
        return VStack(alignment: .leading, spacing: 10) {
            SectionLabel(
                title: "Node 版本",
                count: manager.versions.count,
                caption: manager.isInstalled ? "来自 \(manager.displayName) · \(ShellPathParser.abbreviateHome(manager.rootDir))" : nil
            )
            if !manager.isInstalled || manager.versions.isEmpty {
                Card(padding: 8) {
                    VStack(spacing: 4) {
                        EmptyStateView(
                            symbol: "cube",
                            title: "未检测到 nvm、fnm 或 Node 版本",
                            message: "EnvSight 支持 nvm 与 fnm。安装任意一个并完成 shell 初始化后，可在这里管理多个 Node 版本。",
                            actionTitle: "复制安装命令",
                            actionSymbol: "doc.on.doc",
                            action: {
                                state.copyText("brew install fnm", successTitle: "已复制 fnm 安装命令")
                            }
                        )
                        Text("fnm 需在 ~/.zshrc 中执行 eval \"$(fnm env --use-on-cd)\"；nvm 需加载 nvm.sh。完成后重新扫描。")
                            .font(ESFont.caption(11, weight: .regular))
                            .foregroundStyle(ESColor.textTertiary)
                            .padding(.bottom, 14)
                    }
                }
            } else {
                managerOverviewCard(manager)
                ForEach(manager.versions) { version in
                    NodeVersionCard(
                        version: version,
                        isExpanded: Binding(
                            get: { expandedVersions.contains(version.version) },
                            set: { expanded in
                                if expanded {
                                    expandedVersions.insert(version.version)
                                } else {
                                    expandedVersions.remove(version.version)
                                }
                            }
                        )
                    )
                }
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(ESColor.textTertiary)
                        .padding(.top, 1)
                    Text(defaultFooterText(manager))
                        .font(ESFont.caption(10.5, weight: .regular))
                        .foregroundStyle(ESColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.leading, 2)
                .padding(.top, 2)
            }
        }
    }

    private func defaultFooterText(_ manager: NodeManagerInfo) -> String {
        let aliasDisplay = ShellPathParser.abbreviateHome(manager.defaultAliasResolvedPath)
        let backupDisplay = ShellPathParser.abbreviateHome(manager.defaultBackupPath)
        switch manager.kind {
        case .nvm:
            return "默认版本写入 \(aliasDisplay)，只影响之后新开的终端；当前已打开的终端不会被修改。原值会备份为 \(backupDisplay)。"
        case .fnm:
            return "默认版本通过更新 \(aliasDisplay) 符号链接设置：之后新开的终端会使用新默认版本，仍停留在 default 别名的已打开 fnm 终端可能立即跟随，已通过 fnm use 固定版本的终端不受影响。原链接会先备份为 \(backupDisplay)。"
        }
    }

    private func managerOverviewCard(_ manager: NodeManagerInfo) -> some View {
        let managerName = manager.displayName
        let dirDisplay = ShellPathParser.abbreviateHome(manager.rootDir)
        return Card(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 16) {
                    overviewStat(
                        label: "当前 PATH",
                        value: manager.activeVersion ?? "未激活",
                        detail: manager.activeVersion == nil ? "当前 PATH 中的 node 不是 \(managerName) 版本" : "当前终端实际生效"
                    )
                    overviewDivider
                    overviewStat(
                        label: "\(managerName) 默认",
                        value: manager.defaultVersion ?? "未设置",
                        detail: defaultDetail(manager)
                    )
                    overviewDivider
                    overviewStat(
                        label: "已安装版本",
                        value: "\(manager.versions.count)",
                        detail: manager.versions.count > 1 ? "可在下方切换默认" : "仅一个版本"
                    )
                    Spacer(minLength: 6)
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("\(managerName) 目录")
                            .font(ESFont.caption(10.5))
                            .foregroundStyle(ESColor.textTertiary)
                        HStack(spacing: 4) {
                            Text(dirDisplay)
                                .font(ESFont.mono(10.5))
                                .foregroundStyle(ESColor.textSecondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            IconButton(symbol: "folder", help: "在 Finder 中显示 \(managerName) 目录", size: 24) {
                                state.revealInFinder(path: manager.rootDir)
                            }
                            IconButton(symbol: "doc.on.doc", help: "复制 \(managerName) 目录路径", size: 24) {
                                state.copyText(manager.rootDir, successTitle: "已复制 \(managerName) 目录路径")
                            }
                        }
                    }
                }
                if let aliasError = manager.aliasError {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(ESColor.amber)
                        Text(aliasError)
                            .font(ESFont.caption(11))
                            .foregroundStyle(ESColor.amber)
                    }
                }
            }
        }
    }

    private var overviewDivider: some View {
        Rectangle().fill(ESColor.hairline).frame(width: 1, height: 38)
    }

    private func overviewStat(label: String, value: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(ESFont.caption(10.5))
                .foregroundStyle(ESColor.textTertiary)
            Text(value)
                .font(ESFont.mono(16, weight: .semibold))
                .foregroundStyle(ESColor.textPrimary)
                .lineLimit(1)
            Text(detail)
                .font(ESFont.caption(10.5, weight: .regular))
                .foregroundStyle(ESColor.textSecondary)
                .lineLimit(1)
        }
    }

    private func defaultDetail(_ manager: NodeManagerInfo) -> String {
        guard let raw = manager.defaultAliasRaw else { return "新终端不会自动选中版本" }
        let aliasName = manager.kind == .nvm ? "alias/default" : "aliases/default"
        if let resolved = manager.defaultVersion {
            return raw == resolved ? "新终端默认生效版本" : "\(aliasName) = \(raw)"
        }
        return "\(aliasName) = \(raw)（未解析）"
    }

    // MARK: - npm registry

    private func registrySection(_ snapshot: ScanSnapshot) -> some View {
        let registry = snapshot.registry
        return VStack(alignment: .leading, spacing: 10) {
            SectionLabel(title: "npm 软件源", caption: "nrm 兼容 · 直接管理 \(ShellPathParser.abbreviateHome(registry.npmrcPath))")
            currentRegistryCard(registry)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], alignment: .leading, spacing: 12) {
                ForEach(registry.presets) { preset in
                    RegistryPresetCard(
                        preset: preset,
                        isCurrent: RegistryPresets.normalize(preset.url) == RegistryPresets.normalize(registry.currentURL)
                    ) {
                        state.requestRegistrySwitch(to: preset)
                    }
                }
            }
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "lock.shield")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(ESColor.textTertiary)
                    .padding(.top, 1)
                Text("EnvSight 只替换 ~/.npmrc 里的 registry 行，不会读取、展示或修改认证 Token 等其他配置。每次修改前会备份原文件为 ~/.npmrc.envsight.bak。与 nrm 切换 registry 的效果一致。")
                    .font(ESFont.caption(10.5, weight: .regular))
                    .foregroundStyle(ESColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.leading, 2)
            .padding(.top, 2)
        }
    }

    private func currentRegistryCard(_ registry: NPMRegistryState) -> some View {
        let isOfficial = registry.currentPresetID == "npm" || RegistryPresets.normalize(registry.currentURL) == RegistryPresets.normalize(RegistryPresets.officialURL)
        let isMirror = registry.currentPresetID != nil && !isOfficial
        return Card(padding: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 13) {
                    IconTile(symbol: "globe", color: ESColor.category(.packageManager), background: ESColor.categorySoft(.packageManager), size: 40)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text("当前 registry")
                                .font(ESFont.caption(10.5, weight: .semibold))
                                .foregroundStyle(ESColor.textTertiary)
                                .tracking(0.4)
                            if isMirror {
                                Badge(text: "镜像源", foreground: ESColor.amber, background: ESColor.amberSoft)
                            } else if isOfficial {
                                Badge(text: "官方源", foreground: ESColor.green, background: ESColor.greenSoft)
                            } else {
                                Badge(text: "自定义源", foreground: ESColor.textSecondary, background: ESColor.surfaceMuted)
                            }
                            if !registry.npmrcExists {
                                Badge(text: "未创建 ~/.npmrc", foreground: ESColor.textSecondary, background: ESColor.surfaceMuted)
                            }
                        }
                        Text(registry.currentName)
                            .font(ESFont.title(19))
                            .foregroundStyle(ESColor.textPrimary)
                        HStack(spacing: 4) {
                            Text(registry.currentURL)
                                .font(ESFont.mono(11.5))
                                .foregroundStyle(ESColor.textSecondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .textSelection(.enabled)
                            IconButton(symbol: "doc.on.doc", help: "复制 registry 地址", size: 22) {
                                state.copyText(registry.currentURL, successTitle: "已复制 registry 地址")
                            }
                        }
                        HStack(spacing: 14) {
                            HStack(spacing: 4) {
                                Image(systemName: "doc.text")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(ESColor.textTertiary)
                                Text(registry.isDefault ? "未显式配置，使用 npm 默认源" : "来自 \(ShellPathParser.abbreviateHome(registry.npmrcPath))")
                                    .font(ESFont.caption(10.5, weight: .regular))
                                    .foregroundStyle(ESColor.textSecondary)
                            }
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(registry.nrmInstalled ? ESColor.green : ESColor.textTertiary)
                                    .frame(width: 5, height: 5)
                                Text(registry.nrmInstalled
                                     ? "nrm \(registry.nrmVersion ?? "") 已安装"
                                     : "未安装 nrm，EnvSight 直接管理 registry")
                                    .font(ESFont.caption(10.5, weight: .regular))
                                    .foregroundStyle(ESColor.textSecondary)
                            }
                        }
                        .padding(.top, 2)
                    }
                    Spacer(minLength: 8)
                    if !registry.nrmInstalled {
                        ActionButton(title: "复制 nrm 安装命令", symbol: "doc.on.doc", kind: .secondary, size: .small) {
                            state.copyText("npm install -g nrm", successTitle: "已复制 nrm 安装命令")
                        }
                    } else if let nrmPath = registry.nrmPath {
                        IconButton(symbol: "folder", help: "在 Finder 中显示 nrm 路径", size: 26) {
                            state.revealInFinder(path: nrmPath)
                        }
                    }
                }
                if let envOverride = registry.envOverride,
                   RegistryPresets.normalize(envOverride) != RegistryPresets.normalize(registry.currentURL) {
                    HStack(alignment: .top, spacing: 7) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(ESColor.amber)
                            .padding(.top, 1)
                        Text("环境变量 npm_config_registry=\(envOverride) 会覆盖 ~/.npmrc，界面切换可能不会生效。")
                            .font(ESFont.caption(11))
                            .foregroundStyle(ESColor.amber)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(ESColor.amberSoft))
                }
            }
        }
    }
}

private struct NodeVersionCard: View {
    @EnvironmentObject private var state: AppState
    let version: NodeVersion
    @Binding var isExpanded: Bool

    var body: some View {
        Card(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 10) {
                    Text(version.version)
                        .font(ESFont.mono(20, weight: .semibold))
                        .foregroundStyle(ESColor.textPrimary)
                    HStack(spacing: 5) {
                        if version.isDefault {
                            Badge(text: "默认", foreground: ESColor.blue, background: ESColor.blueSoft, dot: ESColor.blue)
                        }
                        if version.isActive {
                            Badge(text: "当前 PATH", foreground: ESColor.accent, background: ESColor.accentSoft, dot: ESColor.accent)
                        }
                        Badge(text: "\(version.globalPackages.count) 个全局包", foreground: ESColor.textSecondary, background: ESColor.surfaceMuted)
                    }
                    Spacer(minLength: 8)
                    ActionButton(
                        title: isExpanded ? "收起全局包" : "展开全局包",
                        symbol: isExpanded ? "chevron.up" : "chevron.down",
                        kind: .ghost,
                        size: .small
                    ) {
                        withAnimation(.easeOut(duration: 0.15)) { isExpanded.toggle() }
                    }
                    if version.isDefault {
                        ActionButton(title: "当前默认", symbol: "checkmark", kind: .ghost, size: .small, isDisabled: true) {}
                    } else {
                        ActionButton(title: "设为默认", symbol: "checkmark", kind: .secondary, size: .small) {
                            state.requestSetDefaultNode(version: version.version)
                        }
                    }
                }
                HStack(spacing: 6) {
                    Image(systemName: "folder")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(ESColor.textTertiary)
                    Text(ShellPathParser.abbreviateHome(version.path))
                        .font(ESFont.mono(10.5))
                        .foregroundStyle(ESColor.textTertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 0)
                }

                if isExpanded {
                    Hairline()
                    if version.globalPackages.isEmpty {
                        Text("这个 Node 版本下没有全局 npm 包。")
                            .font(ESFont.body(11.5))
                            .foregroundStyle(ESColor.textTertiary)
                            .padding(.vertical, 4)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(version.globalPackages.enumerated()), id: \.element.id) { index, pkg in
                                NodePackageRow(package: pkg)
                                if index < version.globalPackages.count - 1 {
                                    Hairline()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct NodePackageRow: View {
    @EnvironmentObject private var state: AppState
    let package: NodeGlobalPackage

    private var tool: ToolItem? {
        guard let toolID = package.toolID else { return nil }
        return state.snapshot?.tool(id: toolID)
    }

    var body: some View {
        let category = tool?.category ?? .other
        HStack(alignment: .center, spacing: 10) {
            IconTile(
                symbol: category.symbolName,
                color: ESColor.category(category),
                background: ESColor.categorySoft(category),
                size: 28
            )
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(package.shortName)
                        .font(ESFont.medium(12.5))
                        .foregroundStyle(ESColor.textPrimary)
                        .lineLimit(1)
                    if tool != nil {
                        Badge(text: "已收录", foreground: ESColor.accent, background: ESColor.accentSoft)
                    }
                    Spacer(minLength: 4)
                    Text(package.version)
                        .font(ESFont.mono(10.5, weight: .medium))
                        .foregroundStyle(ESColor.textSecondary)
                }
                HStack(spacing: 5) {
                    Text(package.name)
                        .font(ESFont.mono(10.5))
                        .foregroundStyle(ESColor.textTertiary)
                        .lineLimit(1)
                    if let summary = package.summary {
                        Text("· \(summary)")
                            .font(ESFont.body(11))
                            .foregroundStyle(ESColor.textSecondary)
                            .lineLimit(1)
                    }
                }
            }
            if let toolID = package.toolID {
                IconButton(symbol: "arrow.up.right", help: "打开 \(package.shortName) 详情", size: 24) {
                    state.openTool(id: toolID)
                }
            } else {
                Text("未收录")
                    .font(ESFont.caption(9.5, weight: .medium))
                    .foregroundStyle(ESColor.textTertiary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 4).fill(ESColor.surfaceMuted))
            }
        }
        .padding(.vertical, 8)
    }
}

private struct RegistryPresetCard: View {
    let preset: RegistryPreset
    let isCurrent: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ZStack {
                Circle()
                    .stroke(isCurrent ? ESColor.accent : ESColor.borderStrong, lineWidth: 1.5)
                    .frame(width: 14, height: 14)
                if isCurrent {
                    Circle().fill(ESColor.accent).frame(width: 7, height: 7)
                }
            }
            .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(preset.name)
                        .font(ESFont.medium(13.5))
                        .foregroundStyle(ESColor.textPrimary)
                    if isCurrent {
                        Badge(text: "当前使用", foreground: ESColor.accent, background: ESColor.accentSoft)
                    }
                }
                Text(preset.note)
                    .font(ESFont.body(11.5))
                    .foregroundStyle(ESColor.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text(preset.url)
                    .font(ESFont.mono(10.5))
                    .foregroundStyle(ESColor.textTertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .padding(.top, 1)
            }
            Spacer(minLength: 6)
            if isCurrent {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(ESColor.accent)
                    .padding(.top, 1)
            } else {
                ActionButton(title: "切换", kind: .secondary, size: .small, action: action)
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: ESLayout.cardRadius, style: .continuous)
                .fill(isCurrent ? ESColor.accentSoft.opacity(0.55) : (hovering ? ESColor.surfaceElevated : ESColor.surface))
        )
        .overlay(
            RoundedRectangle(cornerRadius: ESLayout.cardRadius, style: .continuous)
                .stroke(isCurrent ? ESColor.accentBorder : ESColor.border, lineWidth: 1)
        )
        .shadow(color: ESColor.shadow, radius: 8, x: 0, y: 2)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
    }
}
