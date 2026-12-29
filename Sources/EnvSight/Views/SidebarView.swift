import SwiftUI
import EnvSightCore

struct SidebarView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            brand
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 2) {
                    SidebarGroupLabel(title: "工作台")
                    ForEach(AppSection.allCases) { section in
                        SidebarNavRow(
                            section: section,
                            selected: state.selectedSection == section,
                            badge: badge(for: section)
                        ) {
                            state.navigate(to: section)
                        }
                    }

                    Spacer().frame(height: 20)
                    SidebarGroupLabel(title: "工具分类")
                    SidebarCategoryRow(
                        category: nil,
                        count: state.snapshot?.tools.count ?? 0,
                        selected: state.selectedSection == .tools && state.selectedCategory == nil
                    ) {
                        state.selectCategory(nil)
                    }
                    ForEach(ToolCategory.allCases) { category in
                        SidebarCategoryRow(
                            category: category,
                            count: state.snapshot?.categoryCounts[category] ?? 0,
                            selected: state.selectedSection == .tools && state.selectedCategory == category
                        ) {
                            state.selectCategory(category)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 24)
                .padding(.bottom, 14)
            }
            footer
        }
        .frame(width: ESLayout.sidebarWidth)
        .background(ESColor.sidebar)
        .overlay(alignment: .trailing) {
            Rectangle().fill(ESColor.sidebarBorder).frame(width: 1)
        }
    }

    private var brand: some View {
        HStack(spacing: 11) {
            BrandMark(size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text("EnvSight")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(ESColor.sidebarText)
                Text("Mac 隐藏环境管理")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(ESColor.sidebarMuted)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 54)
        .padding(.bottom, 4)
    }

    private func badge(for section: AppSection) -> Int? {
        guard let snapshot = state.snapshot else { return nil }
        switch section {
        case .services:
            let running = snapshot.runningServices.count
            return running > 0 ? running : nil
        case .health:
            let warnings = snapshot.warningCount
            return warnings > 0 ? warnings : nil
        default:
            return nil
        }
    }

    private var footer: some View {
        VStack(spacing: 0) {
            Rectangle().fill(ESColor.sidebarBorder).frame(height: 1)
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 9) {
                    Circle()
                        .fill(state.isScanning ? ESColor.amber : (state.snapshot != nil ? ESColor.sidebarAccent : ESColor.sidebarLabel))
                        .frame(width: 6, height: 6)
                        .padding(.top, 4)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(statusTitle)
                            .font(ESFont.medium(11.5))
                            .foregroundStyle(ESColor.sidebarText)
                        Text(statusDetail)
                            .font(ESFont.caption(10.5, weight: .regular))
                            .foregroundStyle(ESColor.sidebarMuted)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 0)
                }
                ActionButton(
                    title: state.isScanning ? "正在扫描" : "重新扫描",
                    symbol: "arrow.clockwise",
                    kind: .darkGhost,
                    size: .regular,
                    isLoading: state.isScanning,
                    isDisabled: state.isScanning,
                    shortcut: "r",
                    shortcutModifiers: .command
                ) {
                    state.rescan()
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 16)
            .padding(.top, 13)
            .padding(.bottom, 16)
        }
    }

    private var statusTitle: String {
        if state.isScanning { return "正在扫描隐藏环境" }
        if state.snapshot != nil { return "上次扫描完成" }
        return "尚未完成扫描"
    }

    private var statusDetail: String {
        if state.isScanning {
            return state.scanPhase.isEmpty ? "准备读取环境信息" : state.scanPhase
        }
        guard let snapshot = state.snapshot else {
            return "只读检查，不会修改系统"
        }
        return "\(AppState.formattedClock(snapshot.scannedAt)) · 耗时 \(AppState.formattedDuration(snapshot.duration)) · 只读扫描"
    }
}

private struct SidebarGroupLabel: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(ESColor.sidebarLabel)
            .tracking(0.8)
            .padding(.horizontal, 10)
            .padding(.top, 4)
            .padding(.bottom, 6)
    }
}

private struct SidebarNavRow: View {
    let section: AppSection
    let selected: Bool
    let badge: Int?
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: section.symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(selected ? ESColor.sidebarAccent : ESColor.sidebarMuted)
                    .frame(width: 18)
                Text(section.title)
                    .font(ESFont.medium(13))
                    .foregroundStyle(selected ? ESColor.sidebarText : ESColor.sidebarText.opacity(0.86))
                Spacer(minLength: 0)
                if let badge {
                    Text("\(badge)")
                        .font(ESFont.mono(10.5, weight: .semibold))
                        .foregroundStyle(selected ? ESColor.sidebarAccentContrast : ESColor.sidebarMuted)
                        .padding(.horizontal, 5.5)
                        .padding(.vertical, 1.5)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(selected ? ESColor.sidebarAccent : ESColor.sidebarHover)
                        )
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selected ? ESColor.sidebarActive : (hovering ? ESColor.sidebarHover : Color.clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .keyboardShortcut(KeyEquivalent(Character("\(section.shortcutNumber)")), modifiers: .command)
        .help("\(section.title)（⌘\(section.shortcutNumber)）")
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.1), value: hovering)
    }
}

private struct SidebarCategoryRow: View {
    let category: ToolCategory?
    let count: Int
    let selected: Bool
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: category?.symbolName ?? "square.grid.2x2")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(iconColor)
                    .frame(width: 18)
                Text(category?.title ?? "全部工具")
                    .font(ESFont.medium(12.5))
                    .foregroundStyle(selected ? ESColor.sidebarText : ESColor.sidebarText.opacity(0.80))
                Spacer(minLength: 0)
                Text("\(count)")
                    .font(ESFont.mono(10.5, weight: .medium))
                    .foregroundStyle(selected ? ESColor.sidebarAccent : ESColor.sidebarLabel)
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selected ? ESColor.sidebarActive : (hovering ? ESColor.sidebarHover : Color.clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("查看\(category?.title ?? "全部工具")（\(count)）")
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.1), value: hovering)
    }

    private var iconColor: Color {
        if let category { return ESColor.categoryOnDark(category) }
        return selected ? ESColor.sidebarAccent : ESColor.sidebarMuted
    }
}
