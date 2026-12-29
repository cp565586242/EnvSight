import SwiftUI
import EnvSightCore

struct ToolLibraryView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        HStack(spacing: 0) {
            listColumn
                .frame(width: 372)
                .background(ESColor.surface)
            Rectangle()
                .fill(ESColor.border)
                .frame(width: 1)
            detailColumn
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(ESColor.canvas)
        }
    }

    // MARK: - 左侧列表

    private var listColumn: some View {
        VStack(spacing: 0) {
            listHeader
            ScrollView(.vertical, showsIndicators: true) {
                LazyVStack(alignment: .leading, spacing: 0) {
                    let groups = state.groupedFilteredTools
                    if groups.isEmpty {
                        EmptyStateView(
                            symbol: "magnifyingglass",
                            title: "没有匹配的工具",
                            message: "试试更短的关键词，或清除分类与搜索条件。",
                            actionTitle: "清除筛选",
                            actionSymbol: "xmark",
                            action: {
                                state.searchText = ""
                                state.selectCategory(nil)
                            }
                        )
                        .padding(.top, 46)
                    } else {
                        ForEach(groups, id: \.category) { group in
                            HStack(spacing: 6) {
                                Image(systemName: group.category.symbolName)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(ESColor.category(group.category))
                                Text(group.category.title)
                                    .font(ESFont.caption(11, weight: .semibold))
                                    .foregroundStyle(ESColor.textSecondary)
                                Text("\(group.tools.count)")
                                    .font(ESFont.mono(10.5, weight: .medium))
                                    .foregroundStyle(ESColor.textTertiary)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 20)
                            .padding(.top, 16)
                            .padding(.bottom, 7)

                            ForEach(group.tools) { tool in
                                ToolListRow(
                                    tool: tool,
                                    isSelected: state.selectedTool?.id == tool.id,
                                    isFavorite: state.isFavorite(tool.id),
                                    service: state.service(for: tool)
                                ) {
                                    state.selectedToolID = tool.id
                                }
                            }
                        }
                        Spacer(minLength: 20)
                    }
                }
                .padding(.bottom, 18)
            }
        }
    }

    private var listHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                Text("工具库")
                    .font(ESFont.display(24))
                    .foregroundStyle(ESColor.textPrimary)
                if let category = state.selectedCategory {
                    Badge(
                        text: category.title,
                        foreground: ESColor.category(category),
                        background: ESColor.categorySoft(category)
                    )
                    IconButton(symbol: "xmark", help: "清除分类筛选", size: 22) {
                        state.selectCategory(nil)
                    }
                }
                Spacer(minLength: 0)
                Text("\(state.filteredTools.count) 个")
                    .font(ESFont.mono(11.5, weight: .medium))
                    .foregroundStyle(ESColor.textTertiary)
            }
            Text(listSubtitle)
                .font(ESFont.body(11.5))
                .foregroundStyle(ESColor.textSecondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            SearchField(placeholder: "搜索名称、命令、路径或来源", text: $state.searchText)
        }
        .padding(.horizontal, 20)
        .padding(.top, ESLayout.pageTopPadding)
        .padding(.bottom, 12)
        .overlay(alignment: .bottom) {
            Hairline()
        }
    }

    private var listSubtitle: String {
        if let category = state.selectedCategory {
            return "\(category.detail)。共 \(state.filteredTools.count) 个。"
        }
        let query = state.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !query.isEmpty {
            return "在全部工具中搜索 “\(query)”，命中 \(state.filteredTools.count) 个。"
        }
        return "非 macOS 内置的工具与隐藏命令；按来源、版本与 PATH 生效情况整理。"
    }

    // MARK: - 右侧详情

    @ViewBuilder
    private var detailColumn: some View {
        if let tool = state.selectedTool {
            ToolDetailView(tool: tool, service: state.service(for: tool))
        } else {
            EmptyStateView(
                symbol: "shippingbox",
                title: "选择一个工具查看详情",
                message: "左侧列表会展示已发现的运行时、版本管理器、Web 服务、数据库与大模型命令。"
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct ToolListRow: View {
    let tool: ToolItem
    let isSelected: Bool
    let isFavorite: Bool
    let service: ServiceInfo?
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 10) {
                ToolIconTile(tool: tool, size: 32)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(tool.name)
                            .font(ESFont.medium(13))
                            .foregroundStyle(ESColor.textPrimary)
                            .lineLimit(1)
                        if isFavorite {
                            Image(systemName: "star.fill")
                                .font(.system(size: 8.5, weight: .semibold))
                                .foregroundStyle(ESColor.amber)
                        }
                        if service?.isRunning == true {
                            Circle()
                                .fill(ESColor.green)
                                .frame(width: 5, height: 5)
                                .help("\(service?.displayName ?? tool.name) 服务正在运行")
                        }
                        Spacer(minLength: 4)
                        Text(tool.versionDisplay)
                            .font(ESFont.mono(10.5, weight: .medium))
                            .foregroundStyle(ESColor.textTertiary)
                            .lineLimit(1)
                    }
                    HStack(spacing: 5) {
                        Text(tool.command)
                            .font(ESFont.mono(11, weight: .regular))
                            .foregroundStyle(ESColor.textSecondary)
                            .lineLimit(1)
                        Text("·")
                            .font(ESFont.caption(10))
                            .foregroundStyle(ESColor.textTertiary)
                        Text(sourceText)
                            .font(ESFont.caption(10.5, weight: .regular))
                            .foregroundStyle(ESColor.textTertiary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        if !tool.installations.contains(where: \.isOnPath) {
                            Text("不在 PATH")
                                .font(ESFont.caption(9.5, weight: .semibold))
                                .foregroundStyle(ESColor.amber)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 9)
            .background(
                ZStack(alignment: .leading) {
                    (isSelected ? ESColor.accentSoft : (hovering ? ESColor.surfaceMuted : Color.clear))
                    if isSelected {
                        Rectangle()
                            .fill(ESColor.accent)
                            .frame(width: 2.5)
                    }
                }
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.1), value: hovering)
    }

    private var sourceText: String {
        tool.distinctSources.map(\.title).joined(separator: " / ")
    }
}
