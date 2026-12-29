import SwiftUI
import EnvSightCore

struct HealthCheckView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 24) {
                header
                if let snapshot = state.snapshot {
                    statsRow(snapshot)
                    findingsSection(snapshot)
                    missingToolsSection(snapshot)
                    pathSection(snapshot)
                    scanInfoCard(snapshot)
                }
            }
            .padding(.horizontal, ESLayout.pagePadding)
            .padding(.top, ESLayout.pageTopPadding)
            .padding(.bottom, 34)
            .frame(maxWidth: 1180, alignment: .leading)
        }
        .background(ESColor.canvas)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text("环境体检")
                    .font(ESFont.display(27))
                    .foregroundStyle(ESColor.textPrimary)
                Text("检查 PATH、登录 shell 与常见隐藏软件，发现环境中的缺失与风险。所有建议只提供命令复制，不会自动执行。")
                    .font(ESFont.body(13))
                    .foregroundStyle(ESColor.textSecondary)
            }
            Spacer(minLength: 12)
            ActionButton(
                title: state.isScanning ? "扫描中…" : "重新扫描",
                symbol: "arrow.clockwise",
                kind: .secondary,
                isLoading: state.isScanning,
                action: { state.rescan() }
            )
        }
    }

    // MARK: - 统计

    private func statsRow(_ snapshot: ScanSnapshot) -> some View {
        let pathIssueCount = snapshot.pathEntries.filter { (!$0.exists && !$0.isSystem) || $0.isDuplicate }.count
        return HStack(spacing: 12) {
            statCard(
                label: "需要留意",
                value: "\(snapshot.warningCount)",
                detail: snapshot.warningCount == 0 ? "未发现明确风险" : "警告与异常项",
                symbol: "exclamationmark.triangle",
                color: snapshot.warningCount == 0 ? ESColor.green : ESColor.amber,
                background: snapshot.warningCount == 0 ? ESColor.greenSoft : ESColor.amberSoft
            )
            statCard(
                label: "优化提示",
                value: "\(snapshot.infoCount)",
                detail: snapshot.infoCount == 0 ? "没有额外提示" : "可选的改进建议",
                symbol: "lightbulb",
                color: ESColor.blue,
                background: ESColor.blueSoft
            )
            statCard(
                label: "PATH 条目",
                value: "\(snapshot.pathEntries.count)",
                detail: pathIssueCount == 0 ? "全部有效且唯一" : "\(pathIssueCount) 项重复或缺失",
                symbol: "list.bullet.indent",
                color: pathIssueCount == 0 ? ESColor.accent : ESColor.amber,
                background: pathIssueCount == 0 ? ESColor.accentSoft : ESColor.amberSoft
            )
            statCard(
                label: "缺失常用工具",
                value: "\(snapshot.missingTools.count)",
                detail: snapshot.missingTools.isEmpty ? "常用工具齐全" : "仅提示，不自动安装",
                symbol: "shippingbox",
                color: ESColor.textSecondary,
                background: ESColor.surfaceMuted
            )
        }
    }

    private func statCard(label: String, value: String, detail: String, symbol: String, color: Color, background: Color) -> some View {
        Card(padding: 14) {
            HStack(alignment: .center, spacing: 11) {
                IconTile(symbol: symbol, color: color, background: background, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(label)
                        .font(ESFont.caption(10.5))
                        .foregroundStyle(ESColor.textTertiary)
                    Text(value)
                        .font(ESFont.number(22))
                        .foregroundStyle(ESColor.textPrimary)
                    Text(detail)
                        .font(ESFont.caption(10.5, weight: .regular))
                        .foregroundStyle(ESColor.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - 检查结果

    private func findingsSection(_ snapshot: ScanSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(
                title: "检查结果",
                count: snapshot.health.count,
                caption: snapshot.health.isEmpty ? nil : "按严重程度排序 · 点击右侧按钮可复制相关路径"
            )
            if snapshot.health.isEmpty {
                Card(padding: 6) {
                    EmptyStateView(
                        symbol: "checkmark.seal",
                        title: "没有需要处理的问题",
                        message: "PATH、登录 shell、nvm / fnm 默认版本、npm 源与后台服务均未发现异常。",
                        compact: true
                    )
                }
            } else {
                VStack(spacing: 8) {
                    ForEach(snapshot.health) { finding in
                        FindingCard(finding: finding)
                    }
                }
            }
        }
    }

    // MARK: - 缺失工具

    private func missingToolsSection(_ snapshot: ScanSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(
                title: "缺失的常用工具",
                count: snapshot.missingTools.count,
                caption: "来自内置参考目录；只列出未在本机发现的工具"
            )
            if snapshot.missingTools.isEmpty {
                Card(padding: 14) {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(ESColor.green)
                        Text("参考目录中的常用工具都已安装。")
                            .font(ESFont.body(12.5))
                            .foregroundStyle(ESColor.textSecondary)
                        Spacer(minLength: 0)
                    }
                }
            } else {
                Card(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(snapshot.missingTools.enumerated()), id: \.element.id) { index, tool in
                            MissingToolRow(tool: tool)
                            if index < snapshot.missingTools.count - 1 {
                                Hairline().padding(.horizontal, 14)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - PATH 排查

    private func pathSection(_ snapshot: ScanSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(
                title: "PATH 排查",
                count: snapshot.pathEntries.count,
                caption: snapshot.pathFromLoginShell
                    ? "来自 \(snapshot.shellName) 登录 shell，按生效顺序排列"
                    : "未能读取登录 shell，已回退到进程环境 PATH"
            )
            Card(padding: 0) {
                VStack(spacing: 0) {
                    pathTableHeader
                    Hairline()
                    if snapshot.pathEntries.isEmpty {
                        EmptyStateView(
                            symbol: "list.bullet.indent",
                            title: "PATH 为空",
                            message: "未能读取到任何 PATH 目录，请检查 shell 配置。",
                            compact: true
                        )
                    } else {
                        ForEach(Array(snapshot.pathEntries.enumerated()), id: \.element.id) { index, entry in
                            PathEntryRow(entry: entry)
                            if index < snapshot.pathEntries.count - 1 {
                                Hairline().padding(.horizontal, 12)
                            }
                        }
                    }
                }
            }
        }
    }

    private var pathTableHeader: some View {
        HStack(spacing: 8) {
            Text("#")
                .frame(width: 22, alignment: .leading)
            Text("路径")
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("类型")
                .frame(width: 126, alignment: .leading)
            Text("状态")
                .frame(width: 92, alignment: .leading)
            Text("命令")
                .frame(width: 40, alignment: .trailing)
            Text("")
                .frame(width: 24)
        }
        .font(ESFont.caption(10, weight: .semibold))
        .foregroundStyle(ESColor.textTertiary)
        .tracking(0.4)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }

    // MARK: - 扫描信息

    private func scanInfoCard(_ snapshot: ScanSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(title: "扫描信息")
            Card(padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    KeyValueRow(label: "扫描时间") {
                        HStack(spacing: 6) {
                            Text(AppState.formattedDateTime(snapshot.scannedAt))
                                .font(ESFont.body(12))
                                .foregroundStyle(ESColor.textPrimary)
                            Text("· 耗时 \(AppState.formattedDuration(snapshot.duration))")
                                .font(ESFont.body(12))
                                .foregroundStyle(ESColor.textSecondary)
                        }
                    }
                    KeyValueRow(label: "PATH 来源") {
                        Text(snapshot.pathFromLoginShell
                             ? "\(snapshot.shellName) 登录 shell（读取 shell 初始化文件后的 PATH）"
                             : "进程环境（读取登录 shell 失败，可能缺少 ~/.zshrc 中的配置）")
                            .font(ESFont.body(12))
                            .foregroundStyle(ESColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    KeyValueRow(label: "Homebrew") {
                        Text(homebrewSummary(snapshot))
                            .font(ESFont.body(12))
                            .foregroundStyle(snapshot.brewInstalled ? ESColor.textPrimary : ESColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    KeyValueRow(label: "数据来源") {
                        Text("只读检查登录 shell PATH、Homebrew、nvm / fnm、Node 全局包、~/.npmrc 的 registry 行与 ~/Library/LaunchAgents。不会自动安装软件或修改系统配置。")
                            .font(ESFont.body(12))
                            .foregroundStyle(ESColor.textSecondary)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !snapshot.warnings.isEmpty {
                        Hairline()
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(Array(snapshot.warnings.enumerated()), id: \.offset) { _, warning in
                                HStack(alignment: .top, spacing: 6) {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundStyle(ESColor.amber)
                                        .padding(.top, 1)
                                    Text(warning)
                                        .font(ESFont.caption(11, weight: .regular))
                                        .foregroundStyle(ESColor.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func homebrewSummary(_ snapshot: ScanSnapshot) -> String {
        guard snapshot.brewInstalled else { return "未检测到 Homebrew，动态发现能力受限。" }
        var parts: [String] = []
        if let version = snapshot.brewVersion { parts.append("Homebrew \(version)") }
        if let prefix = snapshot.brewPrefix { parts.append(prefix) }
        parts.append("\(snapshot.brewFormulaCount) 个已安装软件")
        if snapshot.brewLibraryCount > 0 {
            parts.append("\(snapshot.brewLibraryCount) 个依赖组件")
        }
        return parts.joined(separator: " · ")
    }
}

// MARK: - 检查项卡片

private struct FindingCard: View {
    @EnvironmentObject private var state: AppState
    let finding: HealthFinding

    private var colors: (foreground: Color, background: Color, symbol: String) {
        ESColor.severity(finding.severity)
    }

    var body: some View {
        Card(padding: 13) {
            HStack(alignment: .top, spacing: 11) {
                IconTile(symbol: colors.symbol, color: colors.foreground, background: colors.background, size: 30)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(finding.title)
                            .font(ESFont.medium(13))
                            .foregroundStyle(ESColor.textPrimary)
                        Badge(text: finding.severity.title, foreground: colors.foreground, background: colors.background)
                    }
                    Text(finding.detail)
                        .font(ESFont.body(12))
                        .foregroundStyle(ESColor.textSecondary)
                        .lineSpacing(2.5)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
                Spacer(minLength: 4)
            }
        }
    }
}

// MARK: - 缺失工具行

private struct MissingToolRow: View {
    @EnvironmentObject private var state: AppState
    let tool: MissingTool
    @State private var hovering = false

    var body: some View {
        HStack(alignment: .center, spacing: 11) {
            CategoryIconTile(category: tool.category, size: 30)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(tool.name)
                        .font(ESFont.medium(12.5))
                        .foregroundStyle(ESColor.textPrimary)
                    Text(tool.command)
                        .font(ESFont.mono(10.5))
                        .foregroundStyle(ESColor.textTertiary)
                    Badge(text: tool.category.title, foreground: ESColor.textSecondary, background: ESColor.surfaceMuted)
                }
                Text(tool.summary)
                    .font(ESFont.body(11.5))
                    .foregroundStyle(ESColor.textSecondary)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Image(systemName: "terminal")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(ESColor.textTertiary)
                    Text(tool.installCommand)
                        .font(ESFont.mono(10.5))
                        .foregroundStyle(ESColor.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                }
                .padding(.top, 1)
            }
            Spacer(minLength: 8)
            if let homepage = tool.homepage, !homepage.isEmpty {
                IconButton(symbol: "globe", help: "打开 \(tool.name) 主页", size: 26) {
                    state.openHomepage(homepage)
                }
            }
            ActionButton(title: "复制安装命令", symbol: "doc.on.doc", kind: .secondary, size: .small) {
                state.copyText(tool.installCommand, successTitle: "已复制 \(tool.name) 安装命令")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(hovering ? ESColor.surfaceMuted.opacity(0.45) : Color.clear)
        .onHover { hovering = $0 }
    }
}

// MARK: - PATH 行

private struct PathEntryRow: View {
    @EnvironmentObject private var state: AppState
    let entry: PathEntryInfo
    @State private var hovering = false

    private var isMissing: Bool { !entry.exists && !entry.isSystem }

    var body: some View {
        HStack(spacing: 8) {
            Text("\(entry.index + 1)")
                .font(ESFont.mono(10.5))
                .foregroundStyle(ESColor.textTertiary)
                .frame(width: 22, alignment: .leading)
            HStack(spacing: 5) {
                Text(entry.path)
                    .font(ESFont.mono(10.5))
                    .foregroundStyle(entry.exists ? ESColor.textPrimary : ESColor.textSecondary)
                    .strikethrough(isMissing, color: ESColor.red.opacity(0.6))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
                if entry.isSystem {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(ESColor.textTertiary)
                        .help("macOS 系统目录，EnvSight 不会修改")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(entry.kind)
                .font(ESFont.caption(10.5, weight: .regular))
                .foregroundStyle(entry.isSystem ? ESColor.textTertiary : ESColor.textSecondary)
                .lineLimit(1)
                .frame(width: 126, alignment: .leading)
            statusView
                .frame(width: 92, alignment: .leading)
            Text(entry.isDirectory ? "\(entry.commandCount)" : "—")
                .font(ESFont.mono(10.5))
                .foregroundStyle(ESColor.textSecondary)
                .frame(width: 40, alignment: .trailing)
            IconButton(symbol: "doc.on.doc", help: "复制该 PATH 路径", size: 24) {
                state.copyText(entry.path, successTitle: "已复制 PATH 路径")
            }
            .frame(width: 24)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(background)
        .onHover { hovering = $0 }
    }

    private var background: Color {
        if isMissing { return ESColor.redSoft.opacity(hovering ? 0.9 : 0.55) }
        if entry.isDuplicate { return ESColor.amberSoft.opacity(hovering ? 0.9 : 0.55) }
        return hovering ? ESColor.surfaceMuted.opacity(0.45) : Color.clear
    }

    @ViewBuilder
    private var statusView: some View {
        if isMissing {
            Badge(text: "不存在", foreground: ESColor.red, background: ESColor.redSoft, dot: ESColor.red)
        } else if entry.isDuplicate {
            Badge(text: "重复 ×\(entry.duplicateCount)", foreground: ESColor.amber, background: ESColor.amberSoft, dot: ESColor.amber)
        } else if !entry.exists && entry.isSystem {
            Badge(text: "未挂载", foreground: ESColor.textSecondary, background: ESColor.surfaceMuted)
        } else if !entry.isDirectory {
            Badge(text: "非目录", foreground: ESColor.amber, background: ESColor.amberSoft)
        } else {
            HStack(spacing: 4) {
                Image(systemName: "checkmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(ESColor.green)
                Text("正常")
                    .font(ESFont.caption(10.5, weight: .regular))
                    .foregroundStyle(ESColor.textTertiary)
            }
        }
    }
}
