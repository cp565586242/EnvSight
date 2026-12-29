import SwiftUI
import EnvSightCore

struct ServicesView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 24) {
                header
                if let snapshot = state.snapshot {
                    content(snapshot)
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
                Text("后台服务")
                    .font(ESFont.display(27))
                    .foregroundStyle(ESColor.textPrimary)
                Text("查看并管理由 Homebrew services 维护的后台服务，例如 Nginx、Redis、MySQL 与 Tomcat。")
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

    @ViewBuilder
    private func content(_ snapshot: ScanSnapshot) -> some View {
        if !snapshot.brewInstalled {
            Card(padding: 8) {
                VStack(spacing: 2) {
                    EmptyStateView(
                        symbol: "mug",
                        title: "未检测到 Homebrew",
                        message: "EnvSight 通过 brew services 管理与检查后台服务。安装 Homebrew 并重新扫描后，Nginx、Redis、MySQL 等服务会显示在这里。",
                        actionTitle: "复制 Homebrew 安装命令",
                        actionSymbol: "doc.on.doc",
                        action: {
                            state.copyText(
                                "/bin/bash -c \"$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\"",
                                successTitle: "已复制 Homebrew 安装命令"
                            )
                        }
                    )
                    Text("EnvSight 不会自动执行安装脚本，请在终端中确认命令内容后手动运行。")
                        .font(ESFont.caption(11, weight: .regular))
                        .foregroundStyle(ESColor.textTertiary)
                        .padding(.bottom, 14)
                }
            }
        } else if snapshot.services.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(title: "已登记的服务", count: 0)
                Card(padding: 8) {
                    EmptyStateView(
                        symbol: "bolt.horizontal",
                        title: "没有发现 Homebrew 后台服务",
                        message: "当前通过 Homebrew 安装的软件里，没有登记为 brew services 的服务。安装 nginx、redis、mysql 等带有服务定义的软件后，可在这里启动、停止或重启它们。",
                        compact: false
                    )
                }
                footnote
            }
        } else {
            summaryStrip(snapshot)
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(
                    title: "已登记的服务",
                    count: snapshot.services.count,
                    caption: "状态来自 brew services info，运行中的服务优先显示"
                )
                VStack(spacing: 12) {
                    ForEach(snapshot.services) { service in
                        ServiceCard(service: service)
                    }
                }
            }
            footnote
        }
    }

    private func summaryStrip(_ snapshot: ScanSnapshot) -> some View {
        let running = snapshot.services.filter(\.isRunning).count
        let issues = snapshot.services.filter(\.hasIssue).count
        let inactive = snapshot.services.count - running
        return Card(padding: 14) {
            HStack(spacing: 18) {
                summaryItem(color: ESColor.green, title: "运行中", value: "\(running)")
                summaryDivider
                summaryItem(color: activeIssueColor(issues), title: "未运行", value: "\(inactive)")
                summaryDivider
                summaryItem(color: issues > 0 ? ESColor.red : ESColor.textTertiary, title: "状态异常", value: "\(issues)")
                Spacer(minLength: 10)
                VStack(alignment: .trailing, spacing: 3) {
                    Text("由 brew services 管理")
                        .font(ESFont.caption(11, weight: .semibold))
                        .foregroundStyle(ESColor.textSecondary)
                    Text("仅操作当前用户 LaunchAgents，不调用 sudo")
                        .font(ESFont.caption(10.5, weight: .regular))
                        .foregroundStyle(ESColor.textTertiary)
                }
            }
        }
    }

    private func activeIssueColor(_ issues: Int) -> Color {
        issues > 0 ? ESColor.amber : ESColor.textTertiary
    }

    private var summaryDivider: some View {
        Rectangle().fill(ESColor.hairline).frame(width: 1, height: 26)
    }

    private func summaryItem(color: Color, title: String, value: String) -> some View {
        HStack(spacing: 7) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(value)
                .font(ESFont.number(18))
                .foregroundStyle(ESColor.textPrimary)
            Text(title)
                .font(ESFont.caption(11))
                .foregroundStyle(ESColor.textSecondary)
        }
    }

    private var footnote: some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: "info.circle")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(ESColor.textTertiary)
                .padding(.top, 1)
            Text("启动、停止与重启都会先弹出中文确认说明，仅执行当前用户的 brew services 命令，不调用 sudo。每次操作会记录到 ~/Library/Logs/EnvSight/actions.log。")
                .font(ESFont.caption(10.5, weight: .regular))
                .foregroundStyle(ESColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, 2)
    }
}

// MARK: - 服务卡片

private struct ServiceCard: View {
    @EnvironmentObject private var state: AppState
    let service: ServiceInfo

    var body: some View {
        Card(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    IconTile(
                        symbol: "bolt.horizontal",
                        color: ESColor.category(.service),
                        background: ESColor.categorySoft(.service),
                        size: 38
                    )
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 7) {
                            Text(service.displayName)
                                .font(ESFont.title(16))
                                .foregroundStyle(ESColor.textPrimary)
                                .lineLimit(1)
                            ServiceStatusBadge(service: service)
                            if let exitCode = service.exitCode, exitCode != 0, !service.isRunning {
                                Badge(text: "退出码 \(exitCode)", foreground: ESColor.red, background: ESColor.redSoft)
                            }
                        }
                        HStack(spacing: 7) {
                            Text(service.name)
                                .font(ESFont.mono(11, weight: .medium))
                                .foregroundStyle(ESColor.textSecondary)
                            if let user = service.user, !user.isEmpty {
                                Text("· 用户 \(user)")
                                    .font(ESFont.caption(11, weight: .regular))
                                    .foregroundStyle(ESColor.textTertiary)
                            }
                            if !service.isRegistered && !service.isRunning {
                                Text("· 未登记为登录自启")
                                    .font(ESFont.caption(11, weight: .regular))
                                    .foregroundStyle(ESColor.textTertiary)
                            }
                        }
                    }
                    Spacer(minLength: 8)
                    actionButtons
                }

                Hairline()

                VStack(alignment: .leading, spacing: 8) {
                    if let command = service.command, !command.isEmpty {
                        KeyValueRow(label: "服务命令") {
                            Text(command)
                                .font(ESFont.mono(11))
                                .foregroundStyle(ESColor.textSecondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .textSelection(.enabled)
                                .help(command)
                        }
                    }
                    HStack(alignment: .top, spacing: 16) {
                        KeyValueRow(label: "进程 PID") {
                            Text(service.pid.map { "\($0)" } ?? "—")
                                .font(ESFont.mono(11.5, weight: service.pid == nil ? .regular : .medium))
                                .foregroundStyle(service.pid == nil ? ESColor.textTertiary : ESColor.textPrimary)
                        }
                        KeyValueRow(label: "原始状态") {
                            Text(service.statusRaw.isEmpty ? "—" : service.statusRaw)
                                .font(ESFont.mono(11.5))
                                .foregroundStyle(ESColor.textSecondary)
                        }
                    }
                    pathRow(label: "配置文件", path: service.plistPath)
                    if let logPath = service.logPath, !logPath.isEmpty {
                        pathRow(label: "日志", path: logPath)
                    }
                    if let errorLogPath = service.errorLogPath, !errorLogPath.isEmpty, errorLogPath != service.logPath {
                        pathRow(label: "错误日志", path: errorLogPath)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var actionButtons: some View {
        HStack(spacing: 7) {
            if service.isRunning {
                ActionButton(title: "重启", symbol: "arrow.clockwise", kind: .secondary, size: .small) {
                    state.requestServiceAction(service, .restart)
                }
                ActionButton(title: "停止", symbol: "stop.fill", kind: .dangerSoft, size: .small) {
                    state.requestServiceAction(service, .stop)
                }
            } else if service.isRegistered || service.hasIssue {
                ActionButton(title: "重启", symbol: "arrow.clockwise", kind: .secondary, size: .small) {
                    state.requestServiceAction(service, .restart)
                }
                ActionButton(title: "启动", symbol: "play.fill", kind: .primary, size: .small) {
                    state.requestServiceAction(service, .start)
                }
            } else {
                ActionButton(title: "启动", symbol: "play.fill", kind: .primary, size: .small) {
                    state.requestServiceAction(service, .start)
                }
            }
        }
    }

    @ViewBuilder
    private func pathRow(label: String, path: String?) -> some View {
        if let path, !path.isEmpty {
            KeyValueRow(label: label) {
                HStack(spacing: 3) {
                    Text(ShellPathParser.abbreviateHome(path))
                        .font(ESFont.mono(10.5))
                        .foregroundStyle(ESColor.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                        .help(path)
                    IconButton(symbol: "doc.on.doc", help: "复制\(label)路径", size: 22) {
                        state.copyText(path, successTitle: "已复制\(label)路径")
                    }
                    IconButton(symbol: "folder", help: "在 Finder 中显示\(label)", size: 22) {
                        state.revealInFinder(path: path)
                    }
                }
            }
        }
    }
}
