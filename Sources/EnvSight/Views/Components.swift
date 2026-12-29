import SwiftUI
import AppKit
import EnvSightCore

// MARK: - 基础容器

struct Card<Content: View>: View {
    var padding: CGFloat = 18
    var fill: Color = ESColor.surface
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: ESLayout.cardRadius, style: .continuous)
                    .fill(fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: ESLayout.cardRadius, style: .continuous)
                    .stroke(ESColor.border, lineWidth: 1)
            )
            .shadow(color: ESColor.shadow, radius: 10, x: 0, y: 2)
    }
}

struct Hairline: View {
    var body: some View {
        Rectangle().fill(ESColor.hairline).frame(height: 1)
    }
}

struct SectionLabel: View {
    let title: String
    var count: Int?
    var caption: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title).font(ESFont.section(13)).foregroundStyle(ESColor.textPrimary)
            if let count {
                Text("\(count)")
                    .font(ESFont.mono(11, weight: .medium))
                    .foregroundStyle(ESColor.textTertiary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(ESColor.surfaceMuted))
            }
            if let caption {
                Text(caption).font(ESFont.caption(11)).foregroundStyle(ESColor.textTertiary)
            }
            Spacer(minLength: 0)
        }
    }
}

struct IconTile: View {
    let symbol: String
    let color: Color
    let background: Color
    var size: CGFloat = 34

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .fill(background)
            )
    }
}

struct ToolIconTile: View {
    let tool: ToolItem
    var size: CGFloat = 34

    var body: some View {
        IconTile(
            symbol: tool.category.symbolName,
            color: ESColor.category(tool.category),
            background: ESColor.categorySoft(tool.category),
            size: size
        )
    }
}

struct CategoryIconTile: View {
    let category: ToolCategory
    var size: CGFloat = 34

    var body: some View {
        IconTile(
            symbol: category.symbolName,
            color: ESColor.category(category),
            background: ESColor.categorySoft(category),
            size: size
        )
    }
}

struct Badge: View {
    let text: String
    var foreground: Color = ESColor.textSecondary
    var background: Color = ESColor.surfaceMuted
    var dot: Color? = nil
    var mono: Bool = false

    var body: some View {
        HStack(spacing: 4) {
            if let dot {
                Circle().fill(dot).frame(width: 4.5, height: 4.5)
            }
            Text(text)
                .font(mono ? ESFont.mono(10.5, weight: .medium) : ESFont.caption(10.5, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, 6.5)
        .padding(.vertical, 3)
        .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(background))
        .fixedSize(horizontal: true, vertical: false)
    }
}

struct SourceBadge: View {
    let source: InstallSource

    var body: some View {
        Badge(text: source.title, foreground: ESColor.textSecondary, background: ESColor.surfaceMuted, dot: ESColor.sourceDot(source))
    }
}

struct ServiceStatusBadge: View {
    let service: ServiceInfo

    var body: some View {
        let colors = ESColor.serviceState(isRunning: service.isRunning, hasIssue: service.hasIssue)
        Badge(text: service.statusTitle, foreground: colors.foreground, background: colors.background, dot: colors.dot)
    }
}

struct KeyValueRow<Content: View>: View {
    let label: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(label)
                .font(ESFont.caption(11))
                .foregroundStyle(ESColor.textTertiary)
                .frame(width: 84, alignment: .leading)
                .padding(.top, 1)
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - 按钮

enum ActionButtonKind {
    case primary
    case secondary
    case ghost
    case danger
    case dangerSoft
    case darkGhost
}

enum ActionButtonSize {
    case regular
    case small

    var height: CGFloat {
        switch self {
        case .regular: return 32
        case .small: return 26
        }
    }

    var horizontalPadding: CGFloat {
        switch self {
        case .regular: return 12
        case .small: return 9
        }
    }

    var font: Font {
        switch self {
        case .regular: return ESFont.medium(12.5)
        case .small: return ESFont.medium(11.5)
        }
    }

    var iconSize: CGFloat {
        switch self {
        case .regular: return 11.5
        case .small: return 10
        }
    }
}

extension View {
    @ViewBuilder
    func applyIf<T: View>(_ condition: Bool, transform: (Self) -> T) -> some View {
        if condition { transform(self) } else { self }
    }
}

private struct OptionalKeyboardShortcut: ViewModifier {
    let shortcut: KeyEquivalent?
    let modifiers: EventModifiers

    @ViewBuilder
    func body(content: Content) -> some View {
        if let shortcut {
            content.keyboardShortcut(shortcut, modifiers: modifiers)
        } else {
            content
        }
    }
}

extension View {
    func optionalShortcut(_ shortcut: KeyEquivalent?, modifiers: EventModifiers) -> some View {
        modifier(OptionalKeyboardShortcut(shortcut: shortcut, modifiers: modifiers))
    }
}

struct ActionButton: View {
    let title: String
    var symbol: String? = nil
    var kind: ActionButtonKind = .secondary
    var size: ActionButtonSize = .regular
    var isLoading: Bool = false
    var isDisabled: Bool = false
    var shortcut: KeyEquivalent? = nil
    var shortcutModifiers: EventModifiers = .command
    let action: () -> Void

    @State private var hovering = false
    @FocusState private var focused: Bool

    private var disabled: Bool { isDisabled || isLoading }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                        .scaleEffect(0.68)
                        .frame(width: size.iconSize + 2, height: size.iconSize)
                } else if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: size.iconSize, weight: .semibold))
                }
                Text(title)
                    .font(size.font)
                    .lineLimit(1)
            }
            .foregroundStyle(foreground)
            .padding(.horizontal, size.horizontalPadding)
            .frame(height: size.height)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(background)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(borderColor, lineWidth: 1)
            )
            .opacity(isDisabled ? 0.48 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .focused($focused)
        .optionalShortcut(shortcut, modifiers: shortcutModifiers)
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(ESColor.accent, lineWidth: focused && !disabled ? 2 : 0)
                .padding(-2)
        )
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
    }

    private var foreground: Color {
        switch kind {
        case .primary: return ESColor.textOnAccent
        case .secondary: return ESColor.textPrimary
        case .ghost: return ESColor.textSecondary
        case .danger: return Color.white
        case .dangerSoft: return ESColor.red
        case .darkGhost: return ESColor.sidebarText
        }
    }

    private var background: Color {
        switch kind {
        case .primary: return hovering ? ESColor.accentHover : ESColor.accent
        case .secondary: return hovering ? ESColor.surfaceMuted : ESColor.surfaceElevated
        case .ghost: return hovering ? ESColor.surfaceMuted : Color.clear
        case .danger: return hovering ? ESColor.red.opacity(0.86) : ESColor.red
        case .dangerSoft: return hovering ? ESColor.red.opacity(0.18) : ESColor.redSoft
        case .darkGhost: return hovering ? ESColor.sidebarActive : ESColor.sidebarHover
        }
    }

    private var borderColor: Color {
        switch kind {
        case .primary, .danger: return Color.clear
        case .secondary: return hovering ? ESColor.borderStrong : ESColor.border
        case .ghost: return Color.clear
        case .dangerSoft: return ESColor.red.opacity(0.28)
        case .darkGhost: return ESColor.sidebarBorder
        }
    }
}

struct IconButton: View {
    let symbol: String
    var help: String
    var tint: Color = ESColor.textSecondary
    var size: CGFloat = 28
    var isDisabled: Bool = false
    let action: () -> Void

    @State private var hovering = false
    @FocusState private var focused: Bool

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(hovering ? ESColor.textPrimary : tint)
                .frame(width: size, height: size)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(hovering ? ESColor.surfaceMuted : Color.clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .focused($focused)
        .help(help)
        .accessibilityLabel(help)
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(ESColor.accent, lineWidth: focused ? 2 : 0)
                .padding(-2)
        )
        .opacity(isDisabled ? 0.4 : 1)
        .onHover { hovering = $0 }
    }
}

// MARK: - 搜索框

struct SearchField: View {
    let placeholder: String
    @Binding var text: String
    var onSubmit: (() -> Void)? = nil
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(focused ? ESColor.accent : ESColor.textTertiary)
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .font(ESFont.body(13))
                .foregroundStyle(ESColor.textPrimary)
                .focused($focused)
                .onSubmit { onSubmit?() }
                .accessibilityLabel(placeholder)
            if !text.isEmpty {
                Button(action: { text = "" }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(ESColor.textTertiary)
                }
                .buttonStyle(.plain)
                .help("清空搜索")
                .accessibilityLabel("清空搜索")
            }
        }
        .padding(.horizontal, 11)
        .frame(height: 36)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(ESColor.surfaceElevated)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(focused ? ESColor.accent : ESColor.border, lineWidth: focused ? 1.5 : 1)
        )
        .onTapGesture { focused = true }
    }
}

// MARK: - 空状态与加载

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var actionSymbol: String? = nil
    var action: (() -> Void)? = nil
    var compact: Bool = false

    var body: some View {
        VStack(spacing: compact ? 8 : 12) {
            Image(systemName: symbol)
                .font(.system(size: compact ? 20 : 26, weight: .medium))
                .foregroundStyle(ESColor.textTertiary)
                .frame(width: compact ? 40 : 52, height: compact ? 40 : 52)
                .background(Circle().fill(ESColor.surfaceMuted))
            Text(title)
                .font(ESFont.medium(compact ? 13 : 15))
                .foregroundStyle(ESColor.textPrimary)
            Text(message)
                .font(ESFont.body(compact ? 11.5 : 12.5))
                .foregroundStyle(ESColor.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle, let action {
                ActionButton(title: actionTitle, symbol: actionSymbol, kind: .secondary, size: compact ? .small : .regular, action: action)
                    .padding(.top, 2)
            }
        }
        .padding(compact ? 16 : 26)
        .frame(maxWidth: .infinity)
    }
}

struct LoadingView: View {
    let phase: String

    private let steps = [
        "读取登录 shell 的 PATH",
        "检查 Homebrew 软件与后台服务",
        "梳理 nvm / fnm、Node 版本与全局包",
        "发现 PATH 中的隐藏命令"
    ]

    var body: some View {
        VStack(spacing: 24) {
            BrandMark(size: 58)
            VStack(spacing: 8) {
                Text("正在扫描隐藏环境")
                    .font(ESFont.title(22))
                    .foregroundStyle(ESColor.textPrimary)
                Text(phase.isEmpty ? "准备扫描" : phase)
                    .font(ESFont.mono(12, weight: .medium))
                    .foregroundStyle(ESColor.accent)
                    .animation(.easeOut(duration: 0.18), value: phase)
            }
            ProgressView()
                .progressViewStyle(.linear)
                .tint(ESColor.accent)
                .frame(width: 240)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(steps, id: \.self) { step in
                    HStack(spacing: 8) {
                        Circle()
                            .fill(step == phase ? ESColor.accent : ESColor.borderStrong)
                            .frame(width: 5, height: 5)
                        Text(step)
                            .font(ESFont.caption(11.5, weight: step == phase ? .semibold : .regular))
                            .foregroundStyle(step == phase ? ESColor.textPrimary : ESColor.textTertiary)
                    }
                }
            }
            Text("只读扫描本机环境，不会修改任何配置。")
                .font(ESFont.caption(11))
                .foregroundStyle(ESColor.textTertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ESColor.canvas)
    }
}

// MARK: - 品牌标记

struct BrandMark: View {
    var size: CGFloat = 32

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
                .fill(ESColor.sidebarAccent)
            Canvas { context, canvasSize in
                let w = canvasSize.width
                let h = canvasSize.height
                let ink = Color(hex: 0x08231C)
                let barHeights: [(CGFloat, CGFloat)] = [(0.30, 0.17), (0.50, 0.25), (0.70, 0.14)]
                for item in barHeights {
                    let rect = CGRect(x: 0.16 * w, y: item.0 * h - 0.036 * h, width: item.1 * w, height: 0.072 * h)
                    context.fill(Path(roundedRect: rect, cornerRadius: 0.036 * h), with: .color(ink))
                }
                let center = CGPoint(x: 0.665 * w, y: 0.43 * h)
                let radius = 0.16 * w
                let ring = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
                context.stroke(ring, with: .color(ink), lineWidth: 0.072 * w)
                var handle = Path()
                handle.move(to: CGPoint(x: center.x + radius * 0.72, y: center.y + radius * 0.72))
                handle.addLine(to: CGPoint(x: 0.855 * w, y: 0.725 * h))
                context.stroke(handle, with: .color(ink), style: StrokeStyle(lineWidth: 0.078 * w, lineCap: .round))
                let dotRadius = 0.048 * w
                let dot = Path(ellipseIn: CGRect(x: center.x - dotRadius, y: center.y - dotRadius, width: dotRadius * 2, height: dotRadius * 2))
                context.fill(dot, with: .color(ink))
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - 浮层

struct ToastView: View {
    let toast: ToastMessage
    var onClose: () -> Void

    var body: some View {
        let colors: (Color, Color) = {
            switch toast.style {
            case .success: return (ESColor.green, ESColor.greenSoft)
            case .error: return (ESColor.red, ESColor.redSoft)
            case .info: return (ESColor.blue, ESColor.blueSoft)
            }
        }()
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: toast.style.symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(colors.0)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 3) {
                Text(toast.title)
                    .font(ESFont.medium(12.5))
                    .foregroundStyle(ESColor.textPrimary)
                if let message = toast.message, !message.isEmpty {
                    Text(message)
                        .font(ESFont.body(11.5))
                        .foregroundStyle(ESColor.textSecondary)
                        .lineSpacing(2)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 4)
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(ESColor.textTertiary)
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
            .help("关闭提示")
            .accessibilityLabel("关闭提示")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(maxWidth: 420, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(ESColor.surfaceElevated)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(colors.0.opacity(0.35), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.18), radius: 22, x: 0, y: 10)
        .accessibilityElement(children: .combine)
    }
}

struct ConfirmOverlay: View {
    let pending: PendingAction
    let isPerforming: Bool
    let onCancel: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        ZStack {
            ESColor.overlay.opacity(0.42)
                .ignoresSafeArea()
                .onTapGesture { if !isPerforming { onCancel() } }
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top, spacing: 12) {
                    IconTile(
                        symbol: pending.symbol,
                        color: pending.isDestructive ? ESColor.red : ESColor.accent,
                        background: pending.isDestructive ? ESColor.redSoft : ESColor.accentSoft,
                        size: 38
                    )
                    VStack(alignment: .leading, spacing: 7) {
                        Text(pending.title)
                            .font(ESFont.title(17))
                            .foregroundStyle(ESColor.textPrimary)
                        Text(pending.message)
                            .font(ESFont.body(12.5))
                            .foregroundStyle(ESColor.textSecondary)
                            .lineSpacing(4)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                    }
                }
                HStack(spacing: 10) {
                    Spacer(minLength: 0)
                    ActionButton(
                        title: "取消",
                        kind: .secondary,
                        isDisabled: isPerforming,
                        shortcut: .escape,
                        shortcutModifiers: [],
                        action: onCancel
                    )
                    ActionButton(
                        title: pending.confirmTitle,
                        symbol: pending.isDestructive ? "stop.fill" : nil,
                        kind: pending.isDestructive ? .danger : .primary,
                        isLoading: isPerforming,
                        shortcut: .return,
                        shortcutModifiers: [],
                        action: onConfirm
                    )
                }
            }
            .padding(24)
            .frame(width: 500)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(ESColor.surfaceElevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(ESColor.border, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.24), radius: 34, x: 0, y: 16)
            .onExitCommand { if !isPerforming { onCancel() } }
        }
        .transition(.opacity)
    }
}

// MARK: - 窗口配置

struct WindowConfigurator: NSViewRepresentable {
    final class Coordinator {
        var configured = false
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { configure(view.window, coordinator: context.coordinator) }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { configure(nsView.window, coordinator: context.coordinator) }
    }

    private func configure(_ window: NSWindow?, coordinator: Coordinator) {
        guard let window, !coordinator.configured else { return }
        coordinator.configured = true
        window.title = "EnvSight"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.styleMask.insert(.fullSizeContentView)
        window.titlebarSeparatorStyle = .none
        window.isMovableByWindowBackground = true
        window.tabbingMode = .disallowed
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 1120, height: 720)
    }
}
