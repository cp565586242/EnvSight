import SwiftUI
import EnvSightCore

private struct CategoryCount: Identifiable {
    let category: ToolCategory
    let count: Int
    var id: String { category.id }
}

struct OverviewView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        if let snapshot = state.snapshot {
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 16) {
                    header(snapshot)
                    discoveryCard(snapshot)
                    statCards(snapshot)
                    HStack(alignment: .top, spacing: 16) {
                        findingsCard(snapshot)
                        favoritesCard(snapshot)
                    }
                    sourceNote(snapshot)
                }
                .padding(.horizontal, ESLayout.pagePadding)
                .padding(.top, ESLayout.pageTopPadding)
                .padding(.bottom, 30)
                .frame(maxWidth: 1500, alignment: .leading)
            }
            .background(ESColor.canvas)
        }
    }

    // MARK: - 页头

    private func header(_ snapshot: ScanSnapshot) -> some View {
        HStack(alignment: .bottom, spacing: 16) {
            VStack(alignment: .leading, spacing: 5) {
                Text("环境总览")
                    .font(ESFont.display(27))
                    .foregroundStyle(ESColor.textPrimary)
                Text("已发现 \(snapshot.tools.count) 个非内置工具与命令 · 更新于 \(AppState.formattedClock(snapshot.scannedAt)) · 耗时 \(AppState.formattedDuration(snapshot.duration))")
                    .font(ESFont.body(13))
                    .foregroundStyle(ESColor.textSecondary)
            }
            Spacer(minLength: 0)
            ActionButton(
                title: state.isScanning ? "正在扫描" : "重新扫描",
                symbol: "arrow.clockwise",
                kind: .secondary,
                isLoading: state.isScanning,
                isDisabled: state.isScanning
            ) {
                state.rescan()
            }
        }
        .padding(.bottom, 4)
    }

    // MARK: - 发现概览

    private func discoveryCard(_ snapshot: ScanSnapshot) -> some View {
        let items = ToolCategory.allCases.compactMap { category -> CategoryCount? in
            let count = snapshot.categoryCounts[category] ?? 0
            return count > 0 ? CategoryCount(category: category, count: count) : nil
        }
        return Card(padding: 22) {
            HStack(alignment: .center, spacing: 28) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("已发现非内置工具与命令")
                        .font(ESFont.caption(11, weight: .semibold))
                        .foregroundStyle(ESColor.textTertiary)
                        .tracking(0.4)
                    HStack(alignment: .lastTextBaseline, spacing: 8) {
                        Text("\(snapshot.tools.count)")
                            .font(ESFont.number(56, weight: .bold))
                            .foregroundStyle(ESColor.textPrimary)
                            .monospacedDigit()
                        Text("个")
                            .font(ESFont.medium(13))
                            .foregroundStyle(ESColor.textSecondary)
                            .padding(.bottom, 9)
                    }
                    Text("已收录 \(snapshot.catalogTools.count) 个 · 其他组件 \(snapshot.otherTools.count) 个 · 其中 \(snapshot.customCommandCount) 个自定义 PATH 隐藏命令")
                        .font(ESFont.body(11.5))
                        .foregroundStyle(ESColor.textSecondary)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: 300, alignment: .leading)

                Rectangle()
                    .fill(ESColor.hairline)
                    .frame(width: 1, height: 96)

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("分类分布")
                            .font(ESFont.caption(11, weight: .semibold))
                            .foregroundStyle(ESColor.textTertiary)
                            .tracking(0.4)
                        Spacer()
                        Text("点击图例可进入对应分类")
                            .font(ESFont.caption(10.5, weight: .regular))
                            .foregroundStyle(ESColor.textTertiary)
                    }
                    CategoryDistributionBar(items: items, total: max(snapshot.tools.count, 1))
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 126), spacing: 10, alignment: .leading)], alignment: .leading, spacing: 9) {
                        ForEach(items) { item in
                            CategoryLegendButton(item: item, total: max(snapshot.tools.count, 1)) {
                                state.selectCategory(item.category)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: - 三张状态卡

    private func statCards(_ snapshot: ScanSnapshot) -> some View {
        HStack(alignment: .top, spacing: 16) {
            servicesCard(snapshot)
            nodeCard(snapshot)
            registryCard(snapshot)
        }
    }

    private func statHeader(symbol: String, title: String, category: ToolCategory, actionTitle: String, action: @escaping () -> Void) -> some View {
        HStack(spacing: 9) {
            IconTile(symbol: symbol, color: ESColor.category(category), background: ESColor.categorySoft(category), size: 28)
            Text(title)
                .font(ESFont.section(13))
                .foregroundStyle(ESColor.textPrimary)
            Spacer(minLength: 0)
            ActionButton(title: actionTitle, kind: .ghost, size: .small, action: action)
        }
    }

    private func servicesCard(_ snapshot: ScanSnapshot) -> some View {
        Card(padding: 16) {
            VStack(alignment: .leading, spacing: 11) {
                statHeader(symbol: "bolt.horizontal", title: "后台服务", category: .service, actionTitle: "管理") {
                    state.navigate(to: .services)
                }
                HStack(alignment: .lastTextBaseline, spacing: 6) {
                    Text("\(snapshot.runningServices.count)")
                        .font(ESFont.number(28, weight: .semibold))
                        .foregroundStyle(ESColor.textPrimary)
                    Text("/ \(snapshot.services.count) 个运行中")
                        .font(ESFont.body(12))
                        .foregroundStyle(ESColor.textSecondary)
                }
                if snapshot.services.isEmpty {
                    Text(snapshot.brewInstalled ? "没有由 Homebrew 管理的后台服务。" : "未检测到 Homebrew，无法读取后台服务。")
                        .font(ESFont.body(11.5))
                        .foregroundStyle(ESColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                } else {
                    VStack(alignment: .leading, spacing: 7) {
                        ForEach(snapshot.services.prefix(3)) { service in
                            HStack(spacing: 7) {
                                Circle()
                                    .fill(service.isRunning ? ESColor.green : (service.hasIssue ? ESColor.red : ESColor.textTertiary))
                                    .frame(width: 5.5, height: 5.5)
                                Text(service.displayName)
                                    .font(ESFont.body(12))
                                    .foregroundStyle(ESColor.textPrimary)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                Text(service.statusTitle)
                                    .font(ESFont.caption(10.5))
                                    .foregroundStyle(service.isRunning ? ESColor.green : (service.hasIssue ? ESColor.red : ESColor.textTertiary))
                            }
                        }
                    }
                    if snapshot.services.count > 3 {
                        Text("另有 \(snapshot.services.count - 3) 个服务")
                            .font(ESFont.caption(10.5, weight: .regular))
                            .foregroundStyle(ESColor.textTertiary)
                    }
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 160, alignment: .topLeading)
        }
    }

    private func nodeCard(_ snapshot: ScanSnapshot) -> some View {
        let manager = snapshot.nodeManager
        return Card(padding: 16) {
            VStack(alignment: .leading, spacing: 11) {
                statHeader(symbol: "cube", title: "Node 版本", category: .runtime, actionTitle: "版本") {
                    state.navigate(to: .versions)
                }
                if manager.isInstalled && !manager.versions.isEmpty {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(manager.activeVersion ?? "未激活")
                            .font(ESFont.mono(24, weight: .semibold))
                            .foregroundStyle(ESColor.textPrimary)
                        Text("\(manager.displayName) · 当前 PATH 生效版本")
                            .font(ESFont.caption(10.5, weight: .regular))
                            .foregroundStyle(ESColor.textTertiary)
                    }
                    HStack(spacing: 6) {
                        Badge(
                            text: "默认 \(manager.defaultVersion ?? "未设置")",
                            foreground: ESColor.textSecondary,
                            background: ESColor.surfaceMuted,
                            mono: true
                        )
                        Badge(text: "共 \(manager.versions.count) 个版本", foreground: ESColor.textSecondary, background: ESColor.surfaceMuted)
                    }
                    Spacer(minLength: 0)
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("未检测到 nvm 或 fnm")
                            .font(ESFont.medium(13))
                            .foregroundStyle(ESColor.textPrimary)
                        Text("可以通过默认的 fnm 安装命令完成配置，或在版本页查看说明。")
                            .font(ESFont.body(11.5))
                            .foregroundStyle(ESColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 160, alignment: .topLeading)
        }
    }

    private func registryCard(_ snapshot: ScanSnapshot) -> some View {
        let registry = snapshot.registry
        let isMirror = registry.currentPresetID != nil && registry.currentPresetID != "npm"
        let isOfficial = registry.currentPresetID == "npm"
        return Card(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                statHeader(symbol: "globe", title: "npm 软件源", category: .packageManager, actionTitle: "切换") {
                    state.navigate(to: .versions)
                }
                HStack(spacing: 7) {
                    Text(registry.currentName)
                        .font(ESFont.medium(15))
                        .foregroundStyle(ESColor.textPrimary)
                        .lineLimit(1)
                    if isMirror {
                        Badge(text: "镜像", foreground: ESColor.amber, background: ESColor.amberSoft)
                    } else if isOfficial {
                        Badge(text: "官方", foreground: ESColor.green, background: ESColor.greenSoft)
                    } else {
                        Badge(text: "自定义", foreground: ESColor.textSecondary, background: ESColor.surfaceMuted)
                    }
                }
                Text(registry.currentURL)
                    .font(ESFont.mono(11))
                    .foregroundStyle(ESColor.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    Circle()
                        .fill(registry.nrmInstalled ? ESColor.green : ESColor.textTertiary)
                        .frame(width: 5.5, height: 5.5)
                    Text(registry.nrmInstalled ? "nrm \(registry.nrmVersion ?? "") 已安装" : "nrm 未安装 · 使用内置源管理")
                        .font(ESFont.caption(10.5, weight: .regular))
                        .foregroundStyle(ESColor.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 160, alignment: .topLeading)
        }
    }

    // MARK: - 体检摘要与固定工具

    private func findingsCard(_ snapshot: ScanSnapshot) -> some View {
        Card(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text("需要留意")
                        .font(ESFont.section(13))
                        .foregroundStyle(ESColor.textPrimary)
                    if snapshot.warningCount > 0 {
                        Badge(text: "\(snapshot.warningCount) 条留意", foreground: ESColor.amber, background: ESColor.amberSoft)
                    }
                    if snapshot.infoCount > 0 {
                        Badge(text: "\(snapshot.infoCount) 条提示", foreground: ESColor.blue, background: ESColor.blueSoft)
                    }
                    Spacer(minLength: 0)
                    ActionButton(title: "查看体检", kind: .ghost, size: .small) {
                        state.navigate(to: .health)
                    }
                }
                if snapshot.health.isEmpty {
                    HStack(spacing: 10) {
                        IconTile(symbol: "checkmark.circle.fill", color: ESColor.green, background: ESColor.greenSoft, size: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("未发现需要处理的异常")
                                .font(ESFont.medium(12.5))
                                .foregroundStyle(ESColor.textPrimary)
                            Text("PATH、服务、nvm / fnm 与 npm 源的基础检查均已通过。")
                                .font(ESFont.body(11.5))
                                .foregroundStyle(ESColor.textSecondary)
                        }
                    }
                    .padding(.vertical, 6)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(snapshot.health.prefix(4).enumerated()), id: \.element.id) { index, finding in
                            FindingCompactRow(finding: finding)
                            if index < min(snapshot.health.count, 4) - 1 {
                                Hairline().padding(.vertical, 9)
                            }
                        }
                    }
                    if snapshot.health.count > 4 {
                        Text("还有 \(snapshot.health.count - 4) 条结果，前往环境体检查看。")
                            .font(ESFont.caption(10.5, weight: .regular))
                            .foregroundStyle(ESColor.textTertiary)
                            .padding(.top, 2)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func favoritesCard(_ snapshot: ScanSnapshot) -> some View {
        Card(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(ESColor.amber)
                    Text("固定工具")
                        .font(ESFont.section(13))
                        .foregroundStyle(ESColor.textPrimary)
                    Spacer(minLength: 0)
                    if !state.favoriteTools.isEmpty {
                        Text("\(state.favoriteTools.count)")
                            .font(ESFont.mono(11, weight: .medium))
                            .foregroundStyle(ESColor.textTertiary)
                    }
                }
                if state.favoriteTools.isEmpty {
                    EmptyStateView(
                        symbol: "star",
                        title: "还没有固定工具",
                        message: "在工具详情右上角点击星标，常用命令会固定到这里。",
                        actionTitle: "浏览工具库",
                        actionSymbol: "shippingbox",
                        action: { state.navigate(to: .tools) },
                        compact: true
                    )
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(state.favoriteTools.prefix(5)) { tool in
                            FavoriteToolRow(tool: tool) {
                                state.openTool(id: tool.id)
                            }
                        }
                    }
                    if state.favoriteTools.count > 5 {
                        Text("另有 \(state.favoriteTools.count - 5) 个固定工具")
                            .font(ESFont.caption(10.5, weight: .regular))
                            .foregroundStyle(ESColor.textTertiary)
                            .padding(.leading, 4)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: 276)
    }

    private func sourceNote(_ snapshot: ScanSnapshot) -> some View {
        Text("扫描来源：\(snapshot.shellName) 登录 shell PATH · nvm / fnm · Homebrew\(snapshot.brewVersion.map { " \($0)" } ?? "") · npm 配置 · 只读检查")
            .font(ESFont.caption(10.5, weight: .regular))
            .foregroundStyle(ESColor.textTertiary)
            .padding(.leading, 2)
            .padding(.top, 2)
    }
}

private struct CategoryDistributionBar: View {
    let items: [CategoryCount]
    let total: Int

    var body: some View {
        GeometryReader { geometry in
            let spacing = CGFloat(max(0, items.count - 1)) * 2
            let usable = max(geometry.size.width - spacing, 1)
            HStack(spacing: 2) {
                ForEach(items) { item in
                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                        .fill(ESColor.category(item.category))
                        .frame(width: max(4, usable * CGFloat(item.count) / CGFloat(max(total, 1))))
                }
            }
            .frame(width: geometry.size.width, alignment: .leading)
        }
        .frame(height: 12)
        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        .accessibilityLabel("分类分布图")
    }
}

private struct CategoryLegendButton: View {
    let item: CategoryCount
    let total: Int
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .fill(ESColor.category(item.category))
                    .frame(width: 8, height: 8)
                Text(item.category.title)
                    .font(ESFont.caption(11.5, weight: .medium))
                    .foregroundStyle(hovering ? ESColor.textPrimary : ESColor.textSecondary)
                    .lineLimit(1)
                Spacer(minLength: 2)
                Text("\(item.count)")
                    .font(ESFont.mono(11, weight: .semibold))
                    .foregroundStyle(ESColor.textPrimary)
                Text("\(Int((Double(item.count) / Double(max(total, 1)) * 100).rounded()))%")
                    .font(ESFont.mono(10, weight: .regular))
                    .foregroundStyle(ESColor.textTertiary)
                    .frame(width: 28, alignment: .trailing)
            }
            .padding(.vertical, 3)
            .padding(.horizontal, 4)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(hovering ? ESColor.surfaceMuted : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("查看\(item.category.title)")
        .onHover { hovering = $0 }
    }
}

private struct FindingCompactRow: View {
    let finding: HealthFinding

    var body: some View {
        let colors = ESColor.severity(finding.severity)
        HStack(alignment: .top, spacing: 10) {
            IconTile(symbol: colors.symbol, color: colors.foreground, background: colors.background, size: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(finding.title)
                    .font(ESFont.medium(12.5))
                    .foregroundStyle(ESColor.textPrimary)
                Text(finding.detail)
                    .font(ESFont.body(11.5))
                    .foregroundStyle(ESColor.textSecondary)
                    .lineSpacing(2)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
    }
}

private struct FavoriteToolRow: View {
    let tool: ToolItem
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                ToolIconTile(tool: tool, size: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text(tool.name)
                        .font(ESFont.medium(12.5))
                        .foregroundStyle(ESColor.textPrimary)
                        .lineLimit(1)
                    Text(tool.command)
                        .font(ESFont.mono(10.5))
                        .foregroundStyle(ESColor.textTertiary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Text(tool.versionDisplay)
                    .font(ESFont.mono(10.5, weight: .medium))
                    .foregroundStyle(ESColor.textSecondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(hovering ? ESColor.surfaceMuted : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}
