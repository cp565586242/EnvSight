import SwiftUI
import EnvSightCore

// MARK: - npm 在线搜索

struct NpmSearchSection: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var packages: PackageCenterModel
    let context: NpmTargetContext

    var body: some View {
        if let snapshot = state.snapshot {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(
                    title: "在线搜索 npm 包",
                    caption: "从 \(registryHost(snapshot)) 搜索 · 最多 25 条 · 安装使用 latest 标签"
                )
                HStack(spacing: 8) {
                    SearchField(
                        placeholder: "搜索 npm 包，例如 eslint、nestjs、claude",
                        text: $packages.npmSearchText,
                        onSubmit: { packages.searchNpm(snapshot: snapshot) }
                    )
                    .frame(maxWidth: 520)
                    ActionButton(
                        title: "搜索",
                        symbol: "magnifyingglass",
                        kind: .primary,
                        isLoading: packages.npmSearchState.isLoading,
                        action: { packages.searchNpm(snapshot: snapshot) }
                    )
                    if packages.npmHasSearched {
                        ActionButton(title: "清除", kind: .ghost) {
                            packages.resetNpmSearch()
                        }
                    }
                    Spacer(minLength: 0)
                }
                if packages.npmHasSearched {
                    searchContent(snapshot)
                }
            }
        }
    }

    @ViewBuilder
    private func searchContent(_ snapshot: ScanSnapshot) -> some View {
        switch packages.npmSearchState {
        case .idle:
            EmptyView()
        case .loading:
            Card(padding: 14) {
                HStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                        .scaleEffect(0.75)
                    Text("正在搜索 “\(packages.npmSearchQueryUsed)”…")
                        .font(ESFont.body(12))
                        .foregroundStyle(ESColor.textSecondary)
                    Spacer(minLength: 0)
                }
            }
        case .failed(let message):
            PackageNoticeBanner(style: .error, message: "搜索失败：\(message)", retryTitle: "重试") {
                packages.searchNpm(snapshot: snapshot)
            }
        case .loaded:
            if packages.npmSearchResults.isEmpty {
                Card(padding: 6) {
                    EmptyStateView(
                        symbol: "magnifyingglass",
                        title: "没有找到匹配的 npm 包",
                        message: "没有找到与 “\(packages.npmSearchQueryUsed)” 匹配的结果，可以尝试更短或更通用的关键词。",
                        compact: true
                    )
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text("搜索结果")
                            .font(ESFont.medium(12.5))
                            .foregroundStyle(ESColor.textPrimary)
                        Text("\(packages.npmSearchResults.count) 条 · “\(packages.npmSearchQueryUsed)”")
                            .font(ESFont.caption(10.5, weight: .regular))
                            .foregroundStyle(ESColor.textTertiary)
                        Spacer(minLength: 0)
                    }
                    Card(padding: 0) {
                        VStack(spacing: 0) {
                            ForEach(Array(packages.npmSearchResults.enumerated()), id: \.element.id) { index, item in
                                NpmSearchResultRow(
                                    item: item,
                                    installed: context.installedNames.contains(item.name),
                                    context: context
                                )
                                if index < packages.npmSearchResults.count - 1 {
                                    Hairline().padding(.horizontal, 14)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func registryHost(_ snapshot: ScanSnapshot) -> String {
        if let url = URL(string: snapshot.registry.currentURL), let host = url.host, !host.isEmpty {
            return "\(snapshot.registry.currentName)（\(host)）"
        }
        return snapshot.registry.currentName
    }
}

private struct NpmSearchResultRow: View {
    @EnvironmentObject private var state: AppState
    let item: NpmPackageInfo
    let installed: Bool
    let context: NpmTargetContext

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            IconTile(symbol: "shippingbox", color: ESColor.amber, background: ESColor.amberSoft, size: 30)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.name)
                        .font(ESFont.mono(12, weight: .semibold))
                        .foregroundStyle(ESColor.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(item.version)
                        .font(ESFont.mono(10.5))
                        .foregroundStyle(ESColor.textSecondary)
                    if let weekly = PackageWeeklyText.format(item.weeklyDownloads) {
                        Text(weekly)
                            .font(ESFont.caption(10, weight: .regular))
                            .foregroundStyle(ESColor.textTertiary)
                    }
                    Spacer(minLength: 4)
                }
                if let summary = item.summary, !summary.isEmpty {
                    Text(summary)
                        .font(ESFont.body(11))
                        .foregroundStyle(ESColor.textSecondary)
                        .lineLimit(1)
                }
            }
            if installed {
                Badge(text: "已安装", foreground: ESColor.green, background: ESColor.greenSoft, dot: ESColor.green)
                    .frame(width: 76, alignment: .trailing)
            } else {
                ActionButton(
                    title: "安装",
                    symbol: "arrow.down.circle",
                    kind: .primary,
                    size: .small,
                    isDisabled: !context.canInstall
                ) {
                    state.requestInstallNpm(name: item.name, targetVersion: item.version, targetNodeVersion: context.targetNodeVersion)
                }
                .help(context.canInstall ? "安装 \(item.name) 到目标 Node 环境" : "目标环境没有可用的 npm")
                .frame(width: 76, alignment: .trailing)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}

// MARK: - npm 推荐目录

struct NpmRecommendedSection: View {
    @EnvironmentObject private var packages: PackageCenterModel
    let context: NpmTargetContext

    private let columns = [GridItem(.adaptive(minimum: 300), spacing: 12, alignment: .top)]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(
                title: "推荐安装的 npm 包",
                count: NpmRecommendedCatalog.all.count,
                caption: "精选常用 CLI、构建工具与大模型命令 · 最新版本来自 npm registry"
            )
            LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                ForEach(NpmRecommendedCatalog.all) { item in
                    NpmRecommendedCard(
                        item: item,
                        latestVersion: packages.npmLatestByName[item.name]?.version,
                        isChecking: packages.npmLatestState.isLoading,
                        isInstalled: context.installedNames.contains(item.name),
                        canInstall: context.canInstall,
                        targetNodeVersion: context.targetNodeVersion
                    )
                }
            }
        }
    }
}

private struct NpmRecommendedCard: View {
    @EnvironmentObject private var state: AppState
    let item: NpmRecommendedPackage
    let latestVersion: String?
    let isChecking: Bool
    let isInstalled: Bool
    let canInstall: Bool
    let targetNodeVersion: String?

    var body: some View {
        let style = PackageCategoryStyle.style(for: item.category)
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                IconTile(symbol: style.symbol, color: style.color, background: style.background, size: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.name)
                        .font(ESFont.medium(12.5))
                        .foregroundStyle(ESColor.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(item.category)
                        .font(ESFont.caption(10, weight: .medium))
                        .foregroundStyle(ESColor.textTertiary)
                }
                Spacer(minLength: 4)
                if isInstalled {
                    Badge(text: "已安装", foreground: ESColor.green, background: ESColor.greenSoft, dot: ESColor.green)
                }
            }
            Text(item.summary)
                .font(ESFont.body(11.5))
                .foregroundStyle(ESColor.textSecondary)
                .lineSpacing(2)
                .lineLimit(2)
                .frame(maxWidth: .infinity, minHeight: 32, alignment: .topLeading)
            HStack(spacing: 6) {
                versionLabel
                Spacer(minLength: 4)
                if isInstalled {
                    Text("可在上方管理")
                        .font(ESFont.caption(10, weight: .regular))
                        .foregroundStyle(ESColor.textTertiary)
                } else {
                    ActionButton(
                        title: "安装",
                        symbol: "arrow.down.circle",
                        kind: .primary,
                        size: .small,
                        isDisabled: !canInstall
                    ) {
                        state.requestInstallNpm(name: item.name, targetVersion: latestVersion, targetNodeVersion: targetNodeVersion)
                    }
                    .help(canInstall ? "安装 \(item.name) 到目标 Node 环境" : "目标环境没有可用的 npm")
                }
            }
            .frame(height: 26)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(ESColor.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(ESColor.border, lineWidth: 1)
        )
        .shadow(color: ESColor.shadow, radius: 8, x: 0, y: 2)
    }

    @ViewBuilder
    private var versionLabel: some View {
        if let latestVersion {
            Text("latest \(latestVersion)")
                .font(ESFont.mono(10))
                .foregroundStyle(ESColor.textTertiary)
                .lineLimit(1)
        } else if isChecking {
            HStack(spacing: 4) {
                ProgressView()
                    .controlSize(.mini)
                    .scaleEffect(0.6)
                Text("获取版本…")
                    .font(ESFont.caption(10, weight: .regular))
                    .foregroundStyle(ESColor.textTertiary)
            }
        } else {
            Text("最新版本待获取")
                .font(ESFont.caption(10, weight: .regular))
                .foregroundStyle(ESColor.textTertiary)
        }
    }
}

// MARK: - Homebrew 标签页

enum BrewInstalledFilter: String, CaseIterable, Identifiable {
    case manual
    case all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .manual: return "手动安装"
        case .all: return "全部"
        }
    }
}

struct BrewPackageTab: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var packages: PackageCenterModel
    @State private var installedFilter: BrewInstalledFilter = .manual

    private let columns = [GridItem(.adaptive(minimum: 300), spacing: 12, alignment: .top)]

    var body: some View {
        if let snapshot = state.snapshot {
            if snapshot.brewInstalled {
                VStack(alignment: .leading, spacing: 22) {
                    if let message = packages.brewCatalogState.errorMessage {
                        PackageNoticeBanner(
                            style: .error,
                            message: "无法获取 Homebrew 最新版本：\(message)。可更新状态将以最近一次扫描为准。",
                            retryTitle: "重试"
                        ) {
                            packages.refresh(snapshot: snapshot)
                        }
                    }
                    installedSection(snapshot)
                    recommendedSection
                    searchSection(snapshot)
                }
            } else {
                notInstalledCard
            }
        }
    }

    private var notInstalledCard: some View {
        Card(padding: 8) {
            VStack(spacing: 4) {
                EmptyStateView(
                    symbol: "cup.and.saucer",
                    title: "未检测到 Homebrew",
                    message: "安装 Homebrew 后，可在本页浏览、安装、更新与卸载常用命令行软件。EnvSight 只会在你确认后运行 brew，不会自动执行安装脚本，也不会调用 sudo。",
                    actionTitle: "复制 Homebrew 安装命令",
                    actionSymbol: "doc.on.doc",
                    action: {
                        state.copyText(
                            "/bin/bash -c \"$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\"",
                            successTitle: "已复制 Homebrew 安装命令"
                        )
                    }
                )
                Text("安装完成后重新扫描，即可在这里管理已安装与可在线安装的软件。")
                    .font(ESFont.caption(11, weight: .regular))
                    .foregroundStyle(ESColor.textTertiary)
                    .padding(.bottom, 14)
            }
        }
    }

    private func installedSection(_ snapshot: ScanSnapshot) -> some View {
        let all = snapshot.brewFormulae
        let manualCount = all.filter(\.installedOnRequest).count
        let base = installedFilter == .manual ? all.filter(\.installedOnRequest) : all
        let sorted = base.sorted { lhs, rhs in
            let lhsUpdate = packages.brewNeedsUpdate(lhs)
            let rhsUpdate = packages.brewNeedsUpdate(rhs)
            if lhsUpdate != rhsUpdate { return lhsUpdate && !rhsUpdate }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
        let updateCount = all.filter { packages.brewNeedsUpdate($0) }.count

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                SectionLabel(
                    title: "已安装的 Homebrew 软件",
                    count: sorted.count,
                    caption: updateCount > 0 ? "\(updateCount) 个可更新 · 可更新项优先" : "全部为最新版本"
                )
                PackageFilterChip(title: "手动安装", count: manualCount, selected: installedFilter == .manual) {
                    installedFilter = .manual
                }
                PackageFilterChip(title: "全部", count: all.count, selected: installedFilter == .all) {
                    installedFilter = .all
                }
            }
            if sorted.isEmpty {
                Card(padding: 6) {
                    EmptyStateView(
                        symbol: "shippingbox",
                        title: installedFilter == .manual ? "没有手动安装的 Homebrew 软件" : "没有已安装的 Homebrew 软件",
                        message: installedFilter == .manual
                            ? "当前只显示标记为手动安装的 formula；可切换到“全部”查看作为依赖安装的组件。"
                            : "从下方推荐列表或在线搜索安装软件。",
                        compact: true
                    )
                }
            } else {
                Card(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(sorted.indices, id: \.self) { index in
                            let record = sorted[index]
                            BrewInstalledRow(
                                record: record,
                                latestVersion: packages.brewLatestVersion(for: record),
                                needsUpdate: packages.brewNeedsUpdate(record),
                                summary: installedSummary(record)
                            )
                            if index < sorted.count - 1 {
                                Hairline().padding(.horizontal, 14)
                            }
                        }
                    }
                }
            }
        }
    }

    private func installedSummary(_ record: BrewFormulaRecord) -> String? {
        if let recommended = BrewRecommendedCatalog.all.first(where: { $0.name == record.name }) {
            return recommended.summary
        }
        return packages.brewInfoByName[record.name]?.summary ?? record.desc
    }

    private var recommendedSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(
                title: "推荐安装的 Homebrew 软件",
                count: BrewRecommendedCatalog.all.count,
                caption: "常用运行时、服务与开发工具 · 最新版本来自 brew info"
            )
            LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                ForEach(BrewRecommendedCatalog.all) { item in
                    BrewRecommendedCard(
                        item: item,
                        latestVersion: packages.brewInfoByName[item.name]?.version,
                        isChecking: packages.brewCatalogState.isLoading,
                        isInstalled: state.snapshot?.brewFormulae.contains(where: { $0.name == item.name }) ?? false
                    )
                }
            }
        }
    }

    private func searchSection(_ snapshot: ScanSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(
                title: "在线搜索 Homebrew 软件",
                caption: "调用 brew search --formula · 最多显示 30 条 · 仅支持 Homebrew core 名称"
            )
            HStack(spacing: 8) {
                SearchField(
                    placeholder: "搜索 formula，例如 node、python、redis",
                    text: $packages.brewSearchText,
                    onSubmit: { packages.searchBrew(snapshot: snapshot) }
                )
                .frame(maxWidth: 520)
                ActionButton(
                    title: "搜索",
                    symbol: "magnifyingglass",
                    kind: .primary,
                    isLoading: packages.brewSearchState.isLoading,
                    action: { packages.searchBrew(snapshot: snapshot) }
                )
                if packages.brewHasSearched {
                    ActionButton(title: "清除", kind: .ghost) {
                        packages.resetBrewSearch()
                    }
                }
                Spacer(minLength: 0)
            }
            if packages.brewHasSearched {
                searchContent(snapshot)
            }
        }
    }

    @ViewBuilder
    private func searchContent(_ snapshot: ScanSnapshot) -> some View {
        switch packages.brewSearchState {
        case .idle:
            EmptyView()
        case .loading:
            Card(padding: 14) {
                HStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                        .scaleEffect(0.75)
                    Text("正在执行 brew search --formula \(packages.brewSearchQueryUsed)…")
                        .font(ESFont.body(12))
                        .foregroundStyle(ESColor.textSecondary)
                    Spacer(minLength: 0)
                }
            }
        case .failed(let message):
            PackageNoticeBanner(style: .error, message: "搜索失败：\(message)", retryTitle: "重试") {
                packages.searchBrew(snapshot: snapshot)
            }
        case .loaded:
            if packages.brewSearchResults.isEmpty {
                Card(padding: 6) {
                    EmptyStateView(
                        symbol: "magnifyingglass",
                        title: "没有找到匹配的 formula",
                        message: "没有找到与 “\(packages.brewSearchQueryUsed)” 匹配的 Homebrew core formula，可以尝试更短的关键词。",
                        compact: true
                    )
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text("搜索结果")
                            .font(ESFont.medium(12.5))
                            .foregroundStyle(ESColor.textPrimary)
                        Text("\(packages.brewSearchResults.count) 条 · “\(packages.brewSearchQueryUsed)”")
                            .font(ESFont.caption(10.5, weight: .regular))
                            .foregroundStyle(ESColor.textTertiary)
                        Spacer(minLength: 0)
                    }
                    Card(padding: 0) {
                        VStack(spacing: 0) {
                            ForEach(Array(packages.brewSearchResults.enumerated()), id: \.element) { index, name in
                                BrewSearchResultRow(
                                    name: name,
                                    installed: snapshot.brewFormulae.contains(where: { $0.name == name }),
                                    latestVersion: packages.brewInfoByName[name]?.version,
                                    summary: searchSummary(name: name, snapshot: snapshot)
                                )
                                if index < packages.brewSearchResults.count - 1 {
                                    Hairline().padding(.horizontal, 14)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func searchSummary(name: String, snapshot: ScanSnapshot) -> String? {
        if let recommended = BrewRecommendedCatalog.all.first(where: { $0.name == name }) {
            return recommended.summary
        }
        if let info = packages.brewInfoByName[name]?.summary { return info }
        return snapshot.brewFormulae.first(where: { $0.name == name })?.desc
    }
}

private struct BrewInstalledRow: View {
    @EnvironmentObject private var state: AppState
    let record: BrewFormulaRecord
    let latestVersion: String?
    let needsUpdate: Bool
    let summary: String?

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            IconTile(symbol: "shippingbox", color: ESColor.amber, background: ESColor.amberSoft, size: 30)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(record.name)
                        .font(ESFont.mono(12.5, weight: .semibold))
                        .foregroundStyle(ESColor.textPrimary)
                        .lineLimit(1)
                    Text(record.versionDisplay)
                        .font(ESFont.mono(10.5))
                        .foregroundStyle(ESColor.textSecondary)
                        .lineLimit(1)
                    if !record.installedOnRequest {
                        Badge(text: "依赖", foreground: ESColor.textSecondary, background: ESColor.surfaceMuted)
                    }
                    if needsUpdate {
                        if let latestVersion, let installed = record.primaryVersion, VersionComparator.compare(latestVersion, installed) > 0 {
                            Badge(text: "可更新至 \(latestVersion)", foreground: ESColor.amber, background: ESColor.amberSoft)
                        } else {
                            Badge(text: "可更新", foreground: ESColor.amber, background: ESColor.amberSoft)
                        }
                    }
                    Spacer(minLength: 4)
                }
                if let summary, !summary.isEmpty {
                    Text(summary)
                        .font(ESFont.body(11))
                        .foregroundStyle(ESColor.textSecondary)
                        .lineLimit(1)
                }
            }
            if needsUpdate {
                ActionButton(title: "更新", symbol: "arrow.up.circle", kind: .secondary, size: .small) {
                    state.requestUpdateBrew(formula: record.name)
                }
                .help(latestVersion.map { "把 \(record.name) 从 \(record.versionDisplay) 更新到 \($0)" } ?? "更新 \(record.name)")
            } else {
                Text("已是最新")
                    .font(ESFont.caption(10.5, weight: .regular))
                    .foregroundStyle(ESColor.textTertiary)
                    .frame(width: 56, alignment: .trailing)
            }
            ActionButton(title: "卸载", symbol: "trash", kind: .dangerSoft, size: .small) {
                state.requestUninstallBrew(formula: record.name)
            }
            .help("卸载 Homebrew 软件 \(record.name)")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }
}

private struct BrewRecommendedCard: View {
    @EnvironmentObject private var state: AppState
    let item: BrewRecommendedFormula
    let latestVersion: String?
    let isChecking: Bool
    let isInstalled: Bool

    var body: some View {
        let style = PackageCategoryStyle.style(for: item.category)
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                IconTile(symbol: style.symbol, color: style.color, background: style.background, size: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.name)
                        .font(ESFont.mono(12.5, weight: .semibold))
                        .foregroundStyle(ESColor.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(item.category)
                        .font(ESFont.caption(10, weight: .medium))
                        .foregroundStyle(ESColor.textTertiary)
                }
                Spacer(minLength: 4)
                if isInstalled {
                    Badge(text: "已安装", foreground: ESColor.green, background: ESColor.greenSoft, dot: ESColor.green)
                }
            }
            Text(item.summary)
                .font(ESFont.body(11.5))
                .foregroundStyle(ESColor.textSecondary)
                .lineSpacing(2)
                .lineLimit(2)
                .frame(maxWidth: .infinity, minHeight: 32, alignment: .topLeading)
            HStack(spacing: 6) {
                versionLabel
                Spacer(minLength: 4)
                if isInstalled {
                    Text("可在上方管理")
                        .font(ESFont.caption(10, weight: .regular))
                        .foregroundStyle(ESColor.textTertiary)
                } else {
                    ActionButton(title: "安装", symbol: "arrow.down.circle", kind: .primary, size: .small) {
                        state.requestInstallBrew(formula: item.name)
                    }
                    .help("安装 Homebrew 软件 \(item.name)")
                }
            }
            .frame(height: 26)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(ESColor.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(ESColor.border, lineWidth: 1)
        )
        .shadow(color: ESColor.shadow, radius: 8, x: 0, y: 2)
    }

    @ViewBuilder
    private var versionLabel: some View {
        if let latestVersion {
            Text("最新 \(latestVersion)")
                .font(ESFont.mono(10))
                .foregroundStyle(ESColor.textTertiary)
                .lineLimit(1)
        } else if isChecking {
            HStack(spacing: 4) {
                ProgressView()
                    .controlSize(.mini)
                    .scaleEffect(0.6)
                Text("获取版本…")
                    .font(ESFont.caption(10, weight: .regular))
                    .foregroundStyle(ESColor.textTertiary)
            }
        } else {
            Text("最新版本待获取")
                .font(ESFont.caption(10, weight: .regular))
                .foregroundStyle(ESColor.textTertiary)
        }
    }
}

private struct BrewSearchResultRow: View {
    @EnvironmentObject private var state: AppState
    let name: String
    let installed: Bool
    let latestVersion: String?
    let summary: String?

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            IconTile(symbol: "cup.and.saucer", color: ESColor.amber, background: ESColor.amberSoft, size: 30)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(name)
                        .font(ESFont.mono(12.5, weight: .semibold))
                        .foregroundStyle(ESColor.textPrimary)
                        .lineLimit(1)
                    if let latestVersion {
                        Text("最新 \(latestVersion)")
                            .font(ESFont.mono(10.5))
                            .foregroundStyle(ESColor.textSecondary)
                    }
                    Spacer(minLength: 4)
                }
                if let summary, !summary.isEmpty {
                    Text(summary)
                        .font(ESFont.body(11))
                        .foregroundStyle(ESColor.textSecondary)
                        .lineLimit(1)
                } else {
                    Text("Homebrew core formula")
                        .font(ESFont.caption(10.5, weight: .regular))
                        .foregroundStyle(ESColor.textTertiary)
                }
            }
            if installed {
                Badge(text: "已安装", foreground: ESColor.green, background: ESColor.greenSoft, dot: ESColor.green)
                    .frame(width: 76, alignment: .trailing)
            } else {
                ActionButton(title: "安装", symbol: "arrow.down.circle", kind: .primary, size: .small) {
                    state.requestInstallBrew(formula: name)
                }
                .help("安装 Homebrew 软件 \(name)")
                .frame(width: 76, alignment: .trailing)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}
