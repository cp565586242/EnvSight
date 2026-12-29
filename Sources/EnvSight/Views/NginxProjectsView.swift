import SwiftUI
import AppKit
import EnvSightCore

// MARK: - 编辑浮层上下文

struct NginxEditorContext: Identifiable {
    enum Mode {
        case add
        case edit(NginxProject)
    }

    let id = UUID()
    let mode: Mode
}

// MARK: - Nginx 项目列表（工具详情页内）

struct NginxProjectsSection: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        if let nginx = state.snapshot?.nginx {
            VStack(alignment: .leading, spacing: 9) {
                sectionHeader(nginx)
                content(nginx)
                footnote(nginx)
            }
        }
    }

    private func sectionHeader(_ nginx: NginxInfo) -> some View {
        HStack(alignment: .center, spacing: 10) {
            SectionLabel(
                title: "Nginx 项目",
                count: nginx.projects.count,
                caption: nginx.isRunning ? "来自 nginx 配置 · 服务运行中" : "来自 nginx 配置 · 服务未运行"
            )
            ActionButton(title: "新增项目", symbol: "plus", kind: .primary, size: .small) {
                state.openNginxEditor(.add)
            }
        }
    }

    @ViewBuilder
    private func content(_ nginx: NginxInfo) -> some View {
        if let error = nginx.error, nginx.projects.isEmpty {
            Card(padding: 8) {
                EmptyStateView(
                    symbol: "exclamationmark.triangle",
                    title: "无法读取 Nginx 配置",
                    message: error,
                    compact: true
                )
            }
        } else if nginx.projects.isEmpty {
            Card(padding: 8) {
                EmptyStateView(
                    symbol: "rectangle.stack.badge.plus",
                    title: "配置中还没有 server 项目",
                    message: "在 nginx 配置的 http 块中添加 server { ... } 项目后，可在这里增删改查并直接在浏览器打开。",
                    actionTitle: "新增第一个项目",
                    actionSymbol: "plus",
                    action: { state.openNginxEditor(.add) },
                    compact: true
                )
            }
        } else {
            VStack(spacing: 10) {
                ForEach(nginx.projects) { project in
                    NginxProjectCard(project: project, isServiceRunning: nginx.isRunning)
                }
            }
        }
    }

    private func footnote(_ nginx: NginxInfo) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: "doc.text")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(ESColor.textTertiary)
                if let configPath = nginx.configPath {
                    Text(ShellPathParser.abbreviateHome(configPath))
                        .font(ESFont.mono(10.5))
                        .foregroundStyle(ESColor.textTertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                    IconButton(symbol: "folder", help: "在 Finder 中显示配置文件", size: 22) {
                        state.revealInFinder(path: configPath)
                    }
                }
                Spacer(minLength: 8)
                Text("修改前先备份并执行 nginx -t 校验，通过后写入并重载")
                    .font(ESFont.caption(10.5, weight: .regular))
                    .foregroundStyle(ESColor.textTertiary)
                    .lineLimit(1)
            }
            if !nginx.warnings.isEmpty {
                Text(nginx.warnings.joined(separator: "；"))
                    .font(ESFont.caption(10.5, weight: .regular))
                    .foregroundStyle(ESColor.amber)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
        }
    }
}

// MARK: - 单个项目卡片

private struct NginxProjectCard: View {
    @EnvironmentObject private var state: AppState
    let project: NginxProject
    let isServiceRunning: Bool

    @State private var showRawText = false

    var body: some View {
        Card(padding: 14) {
            VStack(alignment: .leading, spacing: 11) {
                header
                locations
                if showRawText {
                    rawTextBlock
                }
                actionRow
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            IconTile(
                symbol: "network",
                color: ESColor.category(.service),
                background: ESColor.categorySoft(.service),
                size: 30
            )
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(project.displayName)
                        .font(ESFont.medium(13.5))
                        .foregroundStyle(ESColor.textPrimary)
                        .lineLimit(1)
                    if project.hasSSL {
                        Badge(text: "HTTPS", foreground: ESColor.green, background: ESColor.greenSoft)
                    }
                    if !isServiceRunning {
                        Badge(text: "服务未运行", foreground: ESColor.amber, background: ESColor.amberSoft)
                    }
                    Spacer(minLength: 0)
                }
                HStack(spacing: 6) {
                    Image(systemName: "globe")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(ESColor.textTertiary)
                    if let urlString = project.browserURLString {
                        Text(urlString)
                            .font(ESFont.mono(10.5))
                            .foregroundStyle(ESColor.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                    } else {
                        Text("仅 Unix socket / QUIC 监听，无法用浏览器打开")
                            .font(ESFont.mono(10.5))
                            .foregroundStyle(ESColor.textTertiary)
                            .lineLimit(1)
                    }
                }
            }
            Spacer(minLength: 6)
            Text("\(URL(fileURLWithPath: project.sourceFile).lastPathComponent) \(project.lineSummary)")
                .font(ESFont.caption(10.5, weight: .regular))
                .foregroundStyle(ESColor.textTertiary)
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private var locations: some View {
        if project.locations.isEmpty {
            Text("未声明 location，访问时将使用 Nginx 默认行为。")
                .font(ESFont.caption(11, weight: .regular))
                .foregroundStyle(ESColor.textTertiary)
        } else {
            VStack(alignment: .leading, spacing: 5) {
                ForEach(Array(project.locations.enumerated()), id: \.offset) { _, location in
                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        Text(location.path)
                            .font(ESFont.mono(11, weight: .semibold))
                            .foregroundStyle(ESColor.textPrimary)
                            .lineLimit(1)
                        Badge(
                            text: location.kind.title,
                            foreground: locationColor(location.kind),
                            background: locationBackground(location.kind)
                        )
                        if let target = location.target, !target.isEmpty {
                            Text(target)
                                .font(ESFont.mono(10.5))
                                .foregroundStyle(ESColor.textSecondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .textSelection(.enabled)
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(ESColor.surfaceMuted.opacity(0.65))
            )
        }
    }

    private func locationColor(_ kind: NginxLocationKind) -> Color {
        switch kind {
        case .proxy: return ESColor.blue
        case .root, .alias: return ESColor.accent
        case .other: return ESColor.textSecondary
        }
    }

    private func locationBackground(_ kind: NginxLocationKind) -> Color {
        switch kind {
        case .proxy: return ESColor.blueSoft
        case .root, .alias: return ESColor.accentSoft
        case .other: return ESColor.surfaceMuted
        }
    }

    private var rawTextBlock: some View {
        Text(project.rawText)
            .font(ESFont.mono(11))
            .foregroundStyle(ESColor.textSecondary)
            .lineSpacing(2)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(11)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(ESColor.surfaceElevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(ESColor.border, lineWidth: 1)
            )
    }

    private var actionRow: some View {
        HStack(spacing: 8) {
            ActionButton(title: "在浏览器打开", symbol: "safari", kind: .primary, size: .small, isDisabled: project.browserURLString == nil) {
                state.openNginxProjectInBrowser(project)
            }
            ActionButton(title: "编辑", symbol: "pencil", kind: .secondary, size: .small) {
                state.openNginxEditor(.edit(project))
            }
            ActionButton(title: "删除", symbol: "trash", kind: .dangerSoft, size: .small) {
                state.requestNginxDelete(project)
            }
            Spacer(minLength: 0)
            ActionButton(
                title: showRawText ? "收起配置" : "查看配置",
                symbol: showRawText ? "chevron.up" : "chevron.down",
                kind: .ghost,
                size: .small
            ) {
                withAnimation(.easeOut(duration: 0.14)) { showRawText.toggle() }
            }
            if let urlString = project.browserURLString {
                IconButton(symbol: "doc.on.doc", help: "复制访问地址", size: 26) {
                    state.copyText(urlString, successTitle: "已复制访问地址")
                }
            }
        }
    }
}

// MARK: - 新增 / 编辑浮层

struct NginxEditorOverlay: View {
    @EnvironmentObject private var state: AppState
    let context: NginxEditorContext
    let onCancel: () -> Void

    @State private var portText: String
    @State private var serverName: String
    @State private var locations: [NginxLocationDraft]
    @State private var blockText: String
    @State private var errorMessage: String?

    init(context: NginxEditorContext, onCancel: @escaping () -> Void) {
        self.context = context
        self.onCancel = onCancel
        switch context.mode {
        case .add:
            _portText = State(initialValue: "8080")
            _serverName = State(initialValue: "localhost")
            _locations = State(initialValue: [NginxLocationDraft()])
            _blockText = State(initialValue: "")
        case .edit(let project):
            _portText = State(initialValue: "")
            _serverName = State(initialValue: "")
            _locations = State(initialValue: [])
            _blockText = State(initialValue: project.rawText)
        }
    }

    private var editProject: NginxProject? {
        if case .edit(let project) = context.mode { return project }
        return nil
    }

    private var isAddMode: Bool { editProject == nil }

    var body: some View {
        ZStack {
            ESColor.overlay.opacity(0.42)
                .ignoresSafeArea()
                .onTapGesture { onCancel() }
            VStack(alignment: .leading, spacing: 14) {
                header
                if isAddMode {
                    addForm
                } else {
                    editForm
                }
                if let errorMessage {
                    errorBanner(errorMessage)
                }
                footer
            }
            .padding(22)
            .frame(width: 720)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(ESColor.surfaceElevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(ESColor.border, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.24), radius: 34, x: 0, y: 16)
            .onExitCommand { onCancel() }
        }
        .transition(.opacity)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            IconTile(
                symbol: isAddMode ? "plus.circle.fill" : "pencil.circle.fill",
                color: ESColor.accent,
                background: ESColor.accentSoft,
                size: 38
            )
            VStack(alignment: .leading, spacing: 6) {
                Text(editorTitle)
                    .font(ESFont.title(17))
                    .foregroundStyle(ESColor.textPrimary)
                Text(editorSubtitle)
                    .font(ESFont.body(12))
                    .foregroundStyle(ESColor.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var editorTitle: String {
        if let editProject { return "编辑 Nginx 项目：\(editProject.displayName)" }
        return "新增 Nginx 项目"
    }

    private var editorSubtitle: String {
        if let editProject {
            return "直接编辑该 server 块的完整配置，原有的 add_header、try_files 等指令会原样保留。写入位置：\(ShellPathParser.abbreviateHome(editProject.sourceFile)) \(editProject.lineSummary)。"
        }
        return "填写监听端口、server_name 与 location，EnvSight 会生成标准 server 块并插入 nginx 配置的 http 块内。"
    }

    // MARK: 新增表单

    private var addForm: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 11) {
                HStack(alignment: .center, spacing: 8) {
                    Text("监听端口")
                        .font(ESFont.caption(11))
                        .foregroundStyle(ESColor.textTertiary)
                        .frame(width: 68, alignment: .leading)
                    NginxInputField(placeholder: "8080", text: $portText, mono: true, width: 104)
                    Text("server_name")
                        .font(ESFont.caption(11))
                        .foregroundStyle(ESColor.textTertiary)
                        .padding(.leading, 8)
                    NginxInputField(placeholder: "localhost", text: $serverName, mono: true, width: 180)
                    Spacer(minLength: 0)
                }
                HStack(alignment: .center, spacing: 8) {
                    Text("location 规则")
                        .font(ESFont.caption(11))
                        .foregroundStyle(ESColor.textTertiary)
                    Spacer(minLength: 0)
                    ActionButton(title: "添加 location", symbol: "plus", kind: .secondary, size: .small) {
                        locations.append(NginxLocationDraft())
                    }
                }
                ForEach(Array(locations.enumerated()), id: \.element.id) { index, _ in
                    locationRow(index: index)
                }
                previewBlock
            }
            .padding(.vertical, 2)
        }
        .frame(maxHeight: 440)
    }

    private func locationRow(index: Int) -> some View {
        let binding = $locations[index]
        let kind = binding.wrappedValue.kind
        return VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .center, spacing: 7) {
                NginxInputField(placeholder: "/ 或 /api", text: binding.path, mono: true, width: 128)
                Picker("location 类型", selection: binding.kind) {
                    ForEach(NginxLocationDraftKind.allCases) { kind in
                        Text(kind.title).tag(kind)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(width: 164)
                NginxInputField(
                    placeholder: kind == .proxy ? "http://127.0.0.1:8080" : "/Users/.../dist",
                    text: binding.target,
                    mono: true
                )
                IconButton(symbol: "trash", help: "移除这个 location", tint: ESColor.red, size: 26, isDisabled: locations.count <= 1) {
                    if locations.count > 1 {
                        locations.remove(at: index)
                    }
                }
            }
            if kind != .proxy {
                HStack(alignment: .center, spacing: 7) {
                    Spacer(minLength: 0)
                    Text("index")
                        .font(ESFont.caption(10.5))
                        .foregroundStyle(ESColor.textTertiary)
                    NginxInputField(placeholder: "index.html（可留空）", text: binding.indexFile, mono: true, width: 190)
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(ESColor.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(ESColor.border, lineWidth: 1)
        )
    }

    private var previewBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("配置预览")
                .font(ESFont.caption(11))
                .foregroundStyle(ESColor.textTertiary)
            Text(previewText)
                .font(ESFont.mono(11))
                .foregroundStyle(ESColor.textSecondary)
                .lineSpacing(2)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(ESColor.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .stroke(ESColor.border, lineWidth: 1)
                )
        }
    }

    private var previewText: String {
        let port = Int(portText.trimmingCharacters(in: .whitespaces)) ?? 8080
        let previewLocations = locations.map { location -> NginxLocationDraft in
            var copy = location
            if copy.path.trimmingCharacters(in: .whitespaces).isEmpty {
                copy.path = "/"
            }
            if copy.target.trimmingCharacters(in: .whitespaces).isEmpty {
                copy.target = copy.kind == .proxy ? "http://127.0.0.1:8080" : "/path/to/site"
            }
            return copy
        }
        let name = serverName.trimmingCharacters(in: .whitespaces).isEmpty ? "localhost" : serverName
        let draft = NginxServerDraft(port: port, serverName: name, locations: previewLocations)
        return NginxConfigRenderer.render(draft)
    }

    // MARK: 编辑表单

    private var editForm: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("server 配置块")
                .font(ESFont.caption(11))
                .foregroundStyle(ESColor.textTertiary)
            TextEditor(text: $blockText)
                .font(ESFont.mono(11.5))
                .foregroundStyle(ESColor.textPrimary)
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(height: 360)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(ESColor.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .stroke(ESColor.border, lineWidth: 1)
                )
                .accessibilityLabel("server 配置块")
        }
    }

    // MARK: 提示与底部

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(ESColor.amber)
                .padding(.top, 1)
            Text(message)
                .font(ESFont.caption(11.5, weight: .regular))
                .foregroundStyle(ESColor.amber)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(ESColor.amberSoft))
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Text("保存后还会弹出确认说明，确认后才写入配置。")
                .font(ESFont.caption(10.5, weight: .regular))
                .foregroundStyle(ESColor.textTertiary)
            Spacer(minLength: 8)
            ActionButton(title: "取消", kind: .secondary, action: onCancel)
            ActionButton(title: "保存", symbol: "checkmark", kind: .primary, action: submit)
        }
    }

    private func submit() {
        errorMessage = nil
        switch context.mode {
        case .add:
            let trimmedPort = portText.trimmingCharacters(in: .whitespaces)
            guard let port = Int(trimmedPort) else {
                errorMessage = "监听端口必须是 1–65535 之间的数字"
                return
            }
            let draft = NginxServerDraft(port: port, serverName: serverName, locations: locations)
            do {
                try NginxDraftValidator.validate(draft)
            } catch {
                errorMessage = error.localizedDescription
                return
            }
            guard let configPath = state.snapshot?.nginx?.configPath else {
                errorMessage = "未找到 Nginx 配置文件路径，请重新扫描后再试。"
                return
            }
            state.submitNginxOperation(.add(draft: draft, configPath: configPath))
        case .edit(let project):
            do {
                try NginxConfigManager.validateServerBlock(blockText)
            } catch {
                errorMessage = error.localizedDescription
                return
            }
            state.submitNginxOperation(.update(project: project, newBlockText: blockText))
        }
    }
}

// MARK: - 输入框

private struct NginxInputField: View {
    let placeholder: String
    @Binding var text: String
    var mono: Bool = false
    var width: CGFloat? = nil
    @FocusState private var focused: Bool

    var body: some View {
        TextField(placeholder, text: $text)
            .textFieldStyle(.plain)
            .font(mono ? ESFont.mono(11.5) : ESFont.body(12.5))
            .foregroundStyle(ESColor.textPrimary)
            .focused($focused)
            .padding(.horizontal, 8)
            .frame(height: 30)
            .frame(width: width)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(ESColor.surfaceElevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(focused ? ESColor.accent : ESColor.border, lineWidth: focused ? 1.5 : 1)
            )
            .accessibilityLabel(placeholder)
    }
}
