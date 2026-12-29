import SwiftUI
import EnvSightCore

struct ToolDetailView: View {
    @EnvironmentObject private var state: AppState
    let tool: ToolItem
    let service: ServiceInfo?

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 18) {
                header
                summary
                actionRow

                if let service {
                    serviceCard(service)
                }

                if tool.id == "nginx" {
                    NginxProjectsSection()
                }

                if tool.id == "node" || tool.id == "nvm" || tool.id == "fnm" {
                    versionsBanner
                }

                installationsSection
                if tool.aliases.count > 1 {
                    aliasesSection
                }
                detailsSection
            }
            .padding(.horizontal, 28)
            .padding(.top, ESLayout.pageTopPadding)
            .padding(.bottom, 34)
            .frame(maxWidth: 920, alignment: .leading)
        }
    }

    // MARK: - 标题

    private var header: some View {
        HStack(alignment: .top, spacing: 14) {
            ToolIconTile(tool: tool, size: 52)
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .center, spacing: 8) {
                    Text(tool.name)
                        .font(ESFont.display(25))
                        .foregroundStyle(ESColor.textPrimary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Badge(
                        text: tool.category.title,
                        foreground: ESColor.category(tool.category),
                        background: ESColor.categorySoft(tool.category)
                    )
                    if !tool.isCataloged {
                        Badge(text: "动态发现", foreground: ESColor.blue, background: ESColor.blueSoft)
                    }
                    Spacer(minLength: 0)
                }
                HStack(spacing: 6) {
                    Image(systemName: "terminal")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(ESColor.textTertiary)
                    Text(tool.command)
                        .font(ESFont.mono(12, weight: .semibold))
                        .foregroundStyle(ESColor.textPrimary)
                    Text("·")
                        .foregroundStyle(ESColor.textTertiary)
                    Text("\(tool.orderedInstallations.count) 个安装实例")
                        .font(ESFont.caption(11))
                        .foregroundStyle(ESColor.textSecondary)
                    if let primary = tool.primaryInstallation {
                        Text("·")
                            .foregroundStyle(ESColor.textTertiary)
                        Text(primary.version ?? "版本未知")
                            .font(ESFont.mono(11, weight: .medium))
                            .foregroundStyle(ESColor.textSecondary)
                    }
                }
            }
            Spacer(minLength: 8)
            IconButton(
                symbol: state.isFavorite(tool.id) ? "star.fill" : "star",
                help: state.isFavorite(tool.id) ? "取消固定" : "固定到总览",
                tint: state.isFavorite(tool.id) ? ESColor.amber : ESColor.textSecondary,
                size: 34
            ) {
                state.toggleFavorite(tool.id)
            }
        }
    }

    private var summary: some View {
        Text(tool.summary)
            .font(ESFont.body(13))
            .foregroundStyle(ESColor.textSecondary)
            .lineSpacing(3.5)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
    }

    private var actionRow: some View {
        HStack(spacing: 8) {
            ActionButton(title: "复制命令", symbol: "doc.on.doc", kind: .primary) {
                state.copyText(tool.command, successTitle: "已复制命令")
            }
            if let primary = tool.primaryInstallation, FileManager.default.fileExists(atPath: primary.path) {
                ActionButton(title: "在 Finder 中显示", symbol: "folder", kind: .secondary) {
                    state.revealInFinder(path: primary.path)
                }
            }
            if let homepage = tool.homepage {
                ActionButton(title: "打开主页", symbol: "arrow.up.right", kind: .secondary) {
                    state.openHomepage(homepage)
                }
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - 服务控制

    private func serviceCard(_ service: ServiceInfo) -> some View {
        Card(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "bolt.horizontal")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(ESColor.category(.service))
                    Text("Homebrew 后台服务")
                        .font(ESFont.section(13))
                        .foregroundStyle(ESColor.textPrimary)
                    ServiceStatusBadge(service: service)
                    Spacer(minLength: 0)
                    if let pid = service.pid, service.isRunning {
                        Text("PID \(pid)")
                            .font(ESFont.mono(11, weight: .medium))
                            .foregroundStyle(ESColor.textTertiary)
                    }
                }
                if let command = service.command {
                    Text(command)
                        .font(ESFont.mono(11))
                        .foregroundStyle(ESColor.textSecondary)
                        .lineLimit(2)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                }
                if let exitCode = service.exitCode, exitCode != 0, !service.isRunning {
                    Text("上次退出码：\(exitCode)")
                        .font(ESFont.caption(11))
                        .foregroundStyle(ESColor.red)
                }
                HStack(spacing: 8) {
                    if service.isRunning {
                        ActionButton(title: "重启服务", symbol: "arrow.clockwise", kind: .secondary, size: .small) {
                            state.requestServiceAction(service, .restart)
                        }
                        ActionButton(title: "停止服务", symbol: "stop.fill", kind: .dangerSoft, size: .small) {
                            state.requestServiceAction(service, .stop)
                        }
                    } else {
                        ActionButton(title: "启动服务", symbol: "play.fill", kind: .primary, size: .small) {
                            state.requestServiceAction(service, .start)
                        }
                    }
                    Spacer(minLength: 0)
                    Text("启动会登记为登录自启，停止会取消登记")
                        .font(ESFont.caption(10.5, weight: .regular))
                        .foregroundStyle(ESColor.textTertiary)
                }
            }
        }
    }

    private var versionsBanner: some View {
        Card(padding: 14, fill: ESColor.accentSoft) {
            HStack(spacing: 10) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(ESColor.accent)
                Text(nodeBannerText)
                    .font(ESFont.body(12))
                    .foregroundStyle(ESColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                ActionButton(title: "管理 Node 版本", symbol: "chevron.right", kind: .secondary, size: .small) {
                    state.navigate(to: .versions)
                }
            }
        }
    }

    private var nodeBannerText: String {
        guard let manager = state.snapshot?.nodeManager, !manager.versions.isEmpty else {
            return "尚未发现通过 nvm 或 fnm 安装的 Node 版本。"
        }
        var text = "\(manager.displayName) 中有 \(manager.versions.count) 个 Node 版本"
        if let active = manager.activeVersion { text += "，当前 PATH 使用 \(active)" }
        if let def = manager.defaultVersion { text += "，默认版本为 \(def)" }
        switch manager.kind {
        case .nvm:
            return text + "。切换默认版本只会影响之后新开的终端。"
        case .fnm:
            return text + "。新开的终端会使用新默认版本；仍停留在 default 别名的已打开 fnm 终端可能立即跟随，已用 fnm use 固定版本的终端不受影响。"
        }
    }

    // MARK: - 安装实例

    private var installationsSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(
                title: "安装实例",
                count: tool.orderedInstallations.count,
                caption: tool.orderedInstallations.count > 1 ? "PATH 生效的实例排在最前" : nil
            )
            VStack(spacing: 0) {
                let installs = tool.orderedInstallations
                ForEach(Array(installs.enumerated()), id: \.element.id) { index, installation in
                    InstallationRow(tool: tool, installation: installation, isPrimary: index == 0)
                    if index < installs.count - 1 {
                        Hairline().padding(.horizontal, 14)
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: ESLayout.cardRadius, style: .continuous)
                    .fill(ESColor.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: ESLayout.cardRadius, style: .continuous)
                    .stroke(ESColor.border, lineWidth: 1)
            )
            .shadow(color: ESColor.shadow, radius: 10, x: 0, y: 2)
        }
    }

    // MARK: - 命令与别名

    private var aliasesSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(title: "命令与别名", count: tool.aliases.count, caption: "点击复制命令名")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 124), spacing: 8, alignment: .leading)], alignment: .leading, spacing: 8) {
                ForEach(tool.aliases, id: \.self) { alias in
                    Button(action: {
                        state.copyText(alias, successTitle: "已复制命令名")
                    }) {
                        HStack(spacing: 5) {
                            Text(alias)
                                .font(ESFont.mono(11.5, weight: alias == tool.command ? .semibold : .regular))
                                .foregroundStyle(alias == tool.command ? ESColor.textPrimary : ESColor.textSecondary)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                            if alias == tool.command {
                                Circle().fill(ESColor.accent).frame(width: 4.5, height: 4.5)
                            }
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6.5)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(ESColor.surfaceElevated)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .stroke(alias == tool.command ? ESColor.accentBorder : ESColor.border, lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("复制 \(alias)")
                }
            }
        }
    }

    // MARK: - 详细信息

    private var detailsSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(title: "详细信息")
            Card(padding: 16) {
                VStack(alignment: .leading, spacing: 11) {
                    KeyValueRow(label: "分类") {
                        HStack(spacing: 6) {
                            Image(systemName: tool.category.symbolName)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(ESColor.category(tool.category))
                            Text(tool.category.title)
                                .font(ESFont.medium(12.5))
                                .foregroundStyle(ESColor.textPrimary)
                            Text("· \(tool.category.detail)")
                                .font(ESFont.body(11.5))
                                .foregroundStyle(ESColor.textSecondary)
                                .lineLimit(2)
                        }
                    }
                    KeyValueRow(label: "来源") {
                        HStack(spacing: 6) {
                            ForEach(tool.distinctSources, id: \.self) { source in
                                SourceBadge(source: source)
                            }
                        }
                    }
                    KeyValueRow(label: "版本") {
                        Text(versionDetailText)
                            .font(ESFont.mono(11.5, weight: .medium))
                            .foregroundStyle(ESColor.textSecondary)
                            .textSelection(.enabled)
                    }
                    if let primary = tool.primaryInstallation {
                        KeyValueRow(label: "生效路径") {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(primary.path)
                                    .font(ESFont.mono(11))
                                    .foregroundStyle(ESColor.textSecondary)
                                    .lineLimit(2)
                                    .truncationMode(.middle)
                                    .textSelection(.enabled)
                                if !primary.isOnPath {
                                    Text("不在当前 PATH 中")
                                        .font(ESFont.caption(11))
                                        .foregroundStyle(ESColor.amber)
                                }
                            }
                        }
                    }
                    if let formula = tool.brewFormula {
                        KeyValueRow(label: "Homebrew") {
                            Text(formula)
                                .font(ESFont.mono(11.5))
                                .foregroundStyle(ESColor.textSecondary)
                                .textSelection(.enabled)
                        }
                    }
                    if let packageName = tool.orderedInstallations.compactMap(\.packageName).first {
                        KeyValueRow(label: "npm 包名") {
                            Text(packageName)
                                .font(ESFont.mono(11.5))
                                .foregroundStyle(ESColor.textSecondary)
                                .textSelection(.enabled)
                        }
                    }
                    if let homepage = tool.homepage {
                        KeyValueRow(label: "主页") {
                            Text(homepage)
                                .font(ESFont.mono(11))
                                .foregroundStyle(ESColor.textSecondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .textSelection(.enabled)
                        }
                    }
                    if let installCommand = tool.installCommand {
                        KeyValueRow(label: "安装命令") {
                            HStack(spacing: 6) {
                                Text(installCommand)
                                    .font(ESFont.mono(11))
                                    .foregroundStyle(ESColor.textSecondary)
                                    .lineLimit(2)
                                    .truncationMode(.middle)
                                    .textSelection(.enabled)
                                Spacer(minLength: 4)
                                IconButton(symbol: "doc.on.doc", help: "复制安装命令", size: 24) {
                                    state.copyText(installCommand, successTitle: "已复制安装命令")
                                }
                            }
                        }
                    }
                    KeyValueRow(label: "发现方式") {
                        Text(tool.isCataloged
                             ? "内置工具目录 + PATH / Homebrew / nvm / fnm / npm 全局包扫描"
                             : "扫描非系统 PATH 目录与 Homebrew / npm 全局目录后动态发现")
                            .font(ESFont.body(11.5))
                            .foregroundStyle(ESColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private var versionDetailText: String {
        let versions = tool.distinctVersions
        if versions.isEmpty { return "版本未知" }
        return versions.joined(separator: "、")
    }
}

private struct InstallationRow: View {
    @EnvironmentObject private var state: AppState
    let tool: ToolItem
    let installation: ToolInstallation
    let isPrimary: Bool

    private var nodeInfo: NodeVersion? {
        guard tool.id == "node", let version = installation.version else { return nil }
        return state.snapshot?.nodeManager.versions.first(where: { $0.version == version })
    }

    private var nodeManagerName: String {
        state.snapshot?.nodeManager.displayName ?? "nvm"
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    SourceBadge(source: installation.source)
                    if let version = installation.version {
                        Badge(text: version, foreground: ESColor.textPrimary, background: ESColor.surfaceMuted, mono: true)
                    }
                    if installation.isOnPath {
                        Badge(text: "PATH 生效", foreground: ESColor.accent, background: ESColor.accentSoft)
                    }
                    if let nodeInfo {
                        if nodeInfo.isDefault {
                            Badge(text: "\(nodeManagerName) 默认", foreground: ESColor.blue, background: ESColor.blueSoft)
                        }
                        if nodeInfo.isActive {
                            Badge(text: "当前版本", foreground: ESColor.accent, background: ESColor.accentSoft)
                        }
                    }
                    if installation.isOutdated {
                        Badge(
                            text: installation.latestVersion.map { "可更新至 \($0)" } ?? "有可用更新",
                            foreground: ESColor.amber,
                            background: ESColor.amberSoft
                        )
                    }
                    Spacer(minLength: 0)
                }
                if let context = installation.context, !context.isEmpty {
                    Text(context)
                        .font(ESFont.medium(12.5))
                        .foregroundStyle(ESColor.textPrimary)
                }
                Text(installation.path)
                    .font(ESFont.mono(11))
                    .foregroundStyle(ESColor.textSecondary)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
                if let packageName = installation.packageName {
                    Text("包：\(packageName)")
                        .font(ESFont.mono(10.5))
                        .foregroundStyle(ESColor.textTertiary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            HStack(spacing: 2) {
                IconButton(symbol: "doc.on.doc", help: "复制路径", size: 26) {
                    state.copyText(installation.path, successTitle: "已复制路径")
                }
                if FileManager.default.fileExists(atPath: installation.path) {
                    IconButton(symbol: "folder", help: "在 Finder 中显示", size: 26) {
                        state.revealInFinder(path: installation.path)
                    }
                }
            }
        }
        .padding(14)
    }
}
