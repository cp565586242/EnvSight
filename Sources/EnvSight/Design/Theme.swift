import SwiftUI
import AppKit
import EnvSightCore

// MARK: - 颜色系统（语义 token，自适应浅色/深色）

private func adaptiveNSColor(light: UInt32, dark: UInt32) -> NSColor {
    NSColor(name: nil) { appearance in
        let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return NSColor(hex: isDark ? dark : light)
    }
}

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        let r = CGFloat((hex >> 16) & 0xFF) / 255
        let g = CGFloat((hex >> 8) & 0xFF) / 255
        let b = CGFloat(hex & 0xFF) / 255
        self.init(srgbRed: r, green: g, blue: b, alpha: alpha)
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(nsColor: NSColor(hex: hex, alpha: CGFloat(opacity)))
    }

    static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: adaptiveNSColor(light: light, dark: dark))
    }
}

enum ESColor {
    // 画布与层次
    static let canvas = Color.adaptive(light: 0xF3F1EB, dark: 0x0C1210)
    static let surface = Color.adaptive(light: 0xFBFAF6, dark: 0x131B18)
    static let surfaceMuted = Color.adaptive(light: 0xF0EEE7, dark: 0x1B2521)
    static let surfaceElevated = Color.adaptive(light: 0xFFFFFF, dark: 0x1E2A25)
    static let border = Color.adaptive(light: 0xE1DDD2, dark: 0x28352F)
    static let borderStrong = Color.adaptive(light: 0xCBC6B8, dark: 0x394A42)
    static let hairline = Color.adaptive(light: 0xE9E5DB, dark: 0x202C27)

    // 文本
    static let textPrimary = Color.adaptive(light: 0x17211D, dark: 0xEDF4F0)
    static let textSecondary = Color.adaptive(light: 0x5A6761, dark: 0xA0B0A8)
    static let textTertiary = Color.adaptive(light: 0x88918B, dark: 0x74857D)
    static let textOnAccent = Color.adaptive(light: 0xFFFFFF, dark: 0x062019)

    // 强调与状态
    static let accent = Color.adaptive(light: 0x0B7A66, dark: 0x4CDBB9)
    static let accentHover = Color.adaptive(light: 0x096655, dark: 0x6CE5C8)
    static let accentSoft = Color.adaptive(light: 0xE0F0EA, dark: 0x14372E)
    static let accentBorder = Color.adaptive(light: 0xB9DDD2, dark: 0x245648)
    static let amber = Color.adaptive(light: 0xA96510, dark: 0xF0B45C)
    static let amberSoft = Color.adaptive(light: 0xF8EAD4, dark: 0x382A16)
    static let red = Color.adaptive(light: 0xBE3E2A, dark: 0xFF8C75)
    static let redSoft = Color.adaptive(light: 0xF9E3DE, dark: 0x3A211B)
    static let green = Color.adaptive(light: 0x1B7F5B, dark: 0x55D6A0)
    static let greenSoft = Color.adaptive(light: 0xDFF2E9, dark: 0x133829)
    static let blue = Color.adaptive(light: 0x2D63A8, dark: 0x7FB4F5)
    static let blueSoft = Color.adaptive(light: 0xE2ECF9, dark: 0x182B45)

    // 侧边栏（固定深色森林底）
    static let sidebar = Color.adaptive(light: 0x0F1B17, dark: 0x090E0C)
    static let sidebarText = Color(hex: 0xF2F6F2)
    static let sidebarMuted = Color(hex: 0x91A39A)
    static let sidebarLabel = Color(hex: 0x6F837A)
    static let sidebarAccent = Color(hex: 0x4CDBB9)
    static let sidebarAccentContrast = Color(hex: 0x07231C)
    static let sidebarHover = Color(hex: 0xFFFFFF, opacity: 0.06)
    static let sidebarActive = Color(hex: 0xFFFFFF, opacity: 0.11)
    static let sidebarBorder = Color(hex: 0xFFFFFF, opacity: 0.08)

    static let overlay = Color.adaptive(light: 0x0F1B17, dark: 0x000000)
    static let shadow = Color.black.opacity(0.06)

    // 分类色
    static func category(_ category: ToolCategory) -> Color {
        switch category {
        case .runtime: return .adaptive(light: 0x0E7C68, dark: 0x4FD8B8)
        case .versionManager: return .adaptive(light: 0x2E5EAA, dark: 0x7FB2FF)
        case .packageManager: return .adaptive(light: 0x976214, dark: 0xF0B45C)
        case .ai: return .adaptive(light: 0x8B3F7A, dark: 0xE895D3)
        case .service: return .adaptive(light: 0xB04A2E, dark: 0xFF9678)
        case .database: return .adaptive(light: 0x6A4BA8, dark: 0xB9A0F5)
        case .devTool: return .adaptive(light: 0x4B5B3F, dark: 0xA8C790)
        case .other: return .adaptive(light: 0x5D6660, dark: 0xA7B3AC)
        }
    }

    static func categorySoft(_ category: ToolCategory) -> Color {
        switch category {
        case .runtime: return .adaptive(light: 0xDCEFE9, dark: 0x12332C)
        case .versionManager: return .adaptive(light: 0xDEE8F8, dark: 0x162A45)
        case .packageManager: return .adaptive(light: 0xF6E8D2, dark: 0x3A2B16)
        case .ai: return .adaptive(light: 0xF5E1EF, dark: 0x3A1E34)
        case .service: return .adaptive(light: 0xF8E1D9, dark: 0x3B211A)
        case .database: return .adaptive(light: 0xEAE3F7, dark: 0x2A2140)
        case .devTool: return .adaptive(light: 0xE8EEDF, dark: 0x243021)
        case .other: return .adaptive(light: 0xE6E8E3, dark: 0x222A26)
        }
    }

    /// 深色侧边栏上的分类图标颜色（固定亮色）
    static func categoryOnDark(_ category: ToolCategory) -> Color {
        switch category {
        case .runtime: return Color(hex: 0x5FDCC0)
        case .versionManager: return Color(hex: 0x86B7FF)
        case .packageManager: return Color(hex: 0xF2BC67)
        case .ai: return Color(hex: 0xECA0DC)
        case .service: return Color(hex: 0xFF9E82)
        case .database: return Color(hex: 0xC0A9F7)
        case .devTool: return Color(hex: 0xB2D09B)
        case .other: return Color(hex: 0xB4C0B9)
        }
    }

    static func severity(_ severity: Severity) -> (foreground: Color, background: Color, symbol: String) {
        switch severity {
        case .info: return (blue, blueSoft, "info.circle.fill")
        case .warning: return (amber, amberSoft, "exclamationmark.triangle.fill")
        case .critical: return (red, redSoft, "xmark.octagon.fill")
        }
    }

    static func serviceState(isRunning: Bool, hasIssue: Bool) -> (foreground: Color, background: Color, dot: Color) {
        if hasIssue { return (red, redSoft, red) }
        if isRunning { return (green, greenSoft, green) }
        return (textSecondary, surfaceMuted, textTertiary)
    }

    static func sourceDot(_ source: InstallSource) -> Color {
        switch source {
        case .homebrew: return amber
        case .nvm: return accent
        case .fnm: return accent
        case .nodeBundled: return accent
        case .npmGlobal: return blue
        case .pnpmGlobal: return amber
        case .pipx: return blue
        case .localTool: return textTertiary
        case .manual: return textTertiary
        case .unknown: return textTertiary
        }
    }
}

// MARK: - 字体

enum ESFont {
    static func display(_ size: CGFloat) -> Font { .system(size: size, weight: .bold) }
    static func title(_ size: CGFloat = 22) -> Font { .system(size: size, weight: .semibold) }
    static func section(_ size: CGFloat = 13) -> Font { .system(size: size, weight: .semibold) }
    static func medium(_ size: CGFloat = 13) -> Font { .system(size: size, weight: .medium) }
    static func body(_ size: CGFloat = 13) -> Font { .system(size: size, weight: .regular) }
    static func caption(_ size: CGFloat = 11, weight: Font.Weight = .medium) -> Font { .system(size: size, weight: weight) }
    static func mono(_ size: CGFloat = 12, weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight, design: .monospaced) }
    static func number(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font { .system(size: size, weight: weight, design: .rounded) }
}

enum ESLayout {
    static let pagePadding: CGFloat = 30
    static let pageTopPadding: CGFloat = 34
    static let cardRadius: CGFloat = 14
    static let sidebarWidth: CGFloat = 228
}
