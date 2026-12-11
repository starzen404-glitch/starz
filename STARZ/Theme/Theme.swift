import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: alpha)
    }
}

/// One colour scheme: a neutral ramp tinted toward the theme, plus one accent.
struct Palette {
    var background: UInt32
    var sidebar: UInt32
    var surface: UInt32
    var raised: UInt32
    var highlight: UInt32
    var line: UInt32       // hairline colour, used at low opacity
    var text: UInt32
    var text2: UInt32
    var text3: UInt32
    var accent: UInt32
    var onAccent: UInt32
    var danger: UInt32 = 0xE0717A
    var success: UInt32 = 0x7FC8A0

    static func named(_ name: ThemeName) -> Palette {
        switch name {
        case .arctic:
            return Palette(background: 0x080C12, sidebar: 0x0B1119, surface: 0x0F1620, raised: 0x141D29, highlight: 0x1B2633,
                           line: 0x8FA9C4, text: 0xD5E0EA, text2: 0x8696A8, text3: 0x546273, accent: 0x6BC3DE, onAccent: 0x06141B)
        case .matrix:
            return Palette(background: 0x060A08, sidebar: 0x09100C, surface: 0x0D1611, raised: 0x121D17, highlight: 0x18261E,
                           line: 0x8FC4A4, text: 0xCFE6D7, text2: 0x7F9A89, text3: 0x4E6457, accent: 0x5FD38D, onAccent: 0x04140A)
        case .nebula:
            return Palette(background: 0x0A0911, sidebar: 0x0E0C18, surface: 0x13111F, raised: 0x1A1729, highlight: 0x221E34,
                           line: 0xA59CC8, text: 0xDCD8EC, text2: 0x8F89A8, text3: 0x5C5772, accent: 0xA08CF0, onAccent: 0x120C24)
        case .titanium:
            return Palette(background: 0x0C0D0F, sidebar: 0x101113, surface: 0x15171A, raised: 0x1B1E22, highlight: 0x23262B,
                           line: 0xB4BAC2, text: 0xE2E5E8, text2: 0x969CA4, text3: 0x60656C, accent: 0xB9C4CF, onAccent: 0x101317)
        case .crimson:
            return Palette(background: 0x0E090A, sidebar: 0x130C0E, surface: 0x191113, raised: 0x21171A, highlight: 0x2B1E22,
                           line: 0xC4A0A6, text: 0xEADADD, text2: 0xA48D92, text3: 0x6E5A5E, accent: 0xE0596C, onAccent: 0x1C0709)
        case .pink:
            return Palette(background: 0x131214, sidebar: 0x18171A, surface: 0x1E1C1F, raised: 0x272428, highlight: 0x332F34,
                           line: 0xFFFFFF, text: 0xF2EDEF, text2: 0xA79FA4, text3: 0x6F686D, accent: 0xD8909F, onAccent: 0x24161A,
                           danger: 0xE2717E, success: 0x93CDA8)
        }
    }

    /// Accent swatches offered on top of any theme.
    static let accents: [UInt32] = [0x6BC3DE, 0x5B8DEF, 0x4FC7B0, 0x5FD38D, 0xE3B05C, 0xE0596C, 0xD8909F, 0xA08CF0]
}

/// The STARZ design language: a quiet night console. Neutral surfaces, hairlines, one accent.
/// Values come from the theme, accent, font and density the user picked (see `Theme.apply`).
enum Theme {
    private(set) static var palette = Palette.named(.arctic)
    private(set) static var fontStyle: FontStyle = .futuristic
    private(set) static var fontScale: CGFloat = 1
    /// Multiplies control sizes (toolbar buttons, rows, address bar).
    private(set) static var density: CGFloat = ControlDensity.compact.scale

    static func apply(_ settings: AppSettings) {
        var p = Palette.named(settings.theme)
        if let custom = settings.accentHex {
            p.accent = UInt32(custom)
            p.onAccent = Self.isLight(p.accent) ? 0x0A0D12 : 0xF4F6F8
        }
        palette = p
        fontStyle = settings.fontStyle
        fontScale = CGFloat(min(1.3, max(0.85, settings.fontScale)))
        density = settings.controlDensity.scale
    }

    private static func isLight(_ hex: UInt32) -> Bool {
        let r = Double((hex >> 16) & 0xFF), g = Double((hex >> 8) & 0xFF), b = Double(hex & 0xFF)
        return 0.299 * r + 0.587 * g + 0.114 * b > 140
    }

    // Surfaces
    static var background: Color { Color(hex: palette.background) }
    static var sidebar: Color { Color(hex: palette.sidebar) }
    static var surface: Color { Color(hex: palette.surface) }
    static var surfaceRaised: Color { Color(hex: palette.raised) }
    static var surfaceHighlight: Color { Color(hex: palette.highlight) }
    static var stroke: Color { Color(hex: palette.line, opacity: 0.09) }
    static var strokeStrong: Color { Color(hex: palette.line, opacity: 0.18) }

    // Accent
    static var accent: Color { Color(hex: palette.accent) }
    static var accentLight: Color { Color(hex: palette.accent).opacity(0.8) }
    static var accentMuted: Color { Color(hex: palette.accent, opacity: 0.16) }
    static var onAccent: Color { Color(hex: palette.onAccent) }

    // Text
    static var textPrimary: Color { Color(hex: palette.text) }
    static var textSecondary: Color { Color(hex: palette.text2) }
    static var textTertiary: Color { Color(hex: palette.text3) }

    // Status
    static var danger: Color { Color(hex: palette.danger) }
    static var success: Color { Color(hex: palette.success) }
    static var privateTint: Color { Color(hex: 0xA597E6) }

    /// Flat fills kept under their old names; STARZ no longer uses hue gradients.
    static var accentGradient: Color { accent }
    static var progressGradient: Color { accent }
    static var selectionGradient: Color { surfaceHighlight }

    // UIKit mirrors
    static var backgroundUI: UIColor { UIColor(hex: palette.background) }
    static var surfaceUI: UIColor { UIColor(hex: palette.surface) }
    static var accentUI: UIColor { UIColor(hex: palette.accent) }
    static var textPrimaryUI: UIColor { UIColor(hex: palette.text) }
}

extension Font {
    /// The interface font in the user's chosen style and size.
    static func starz(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font {
        let s = size * Theme.fontScale
        let strong = [Font.Weight.semibold, .bold, .heavy, .black].contains(weight)
        switch Theme.fontStyle {
        case .system: return .system(size: s, weight: weight)
        case .sfMono: return .system(size: s * 0.92, weight: weight, design: .monospaced)
        case .orbitron: return .custom(orbitron(weight), fixedSize: s * 0.84)
        case .rajdhani: return .custom(rajdhani(weight), fixedSize: s * 1.1)
        case .shareTechMono: return .custom("ShareTechMono-Regular", fixedSize: s * 0.96)
        case .futuristic:
            return strong ? .custom(orbitron(weight), fixedSize: s * 0.84) : .custom(rajdhani(weight), fixedSize: s * 1.1)
        }
    }

    /// Counts, sizes and other figures: monospaced, so columns of numbers line up.
    static func starzMono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        let s = size * Theme.fontScale
        switch Theme.fontStyle {
        case .system, .sfMono: return .system(size: s * 0.92, weight: weight, design: .monospaced)
        default: return .custom("ShareTechMono-Regular", fixedSize: s)
        }
    }

    private static func orbitron(_ weight: Font.Weight) -> String {
        switch weight {
        case .bold, .heavy, .black: return "Orbitron-Bold"
        case .semibold: return "Orbitron-SemiBold"
        case .medium: return "Orbitron-Medium"
        default: return "Orbitron-Regular"
        }
    }

    private static func rajdhani(_ weight: Font.Weight) -> String {
        switch weight {
        case .bold, .heavy, .black: return "Rajdhani-Bold"
        case .semibold: return "Rajdhani-SemiBold"
        case .medium: return "Rajdhani-Medium"
        default: return "Rajdhani-Regular"
        }
    }
}

enum Haptics {
    @MainActor static func light() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    @MainActor static func medium() { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
    @MainActor static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
}

enum Appearance {
    /// UIKit bars and switches. New bars pick this up; SwiftUI views redraw from `Theme` directly.
    @MainActor static func configure() {
        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = Theme.backgroundUI
        nav.shadowColor = UIColor(hex: Theme.palette.line, alpha: 0.09)
        nav.titleTextAttributes = [
            .foregroundColor: Theme.textPrimaryUI,
            .font: uiFont(15, .semibold)
        ]
        nav.largeTitleTextAttributes = [
            .foregroundColor: Theme.textPrimaryUI,
            .font: uiFont(28, .semibold)
        ]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
        UINavigationBar.appearance().tintColor = Theme.accentUI
        UISwitch.appearance().onTintColor = Theme.accentUI
    }

    private static func uiFont(_ size: CGFloat, _ weight: UIFont.Weight) -> UIFont {
        let s = size * Theme.fontScale
        switch Theme.fontStyle {
        case .futuristic, .orbitron: return UIFont(name: "Orbitron-SemiBold", size: s * 0.84) ?? .systemFont(ofSize: s, weight: weight)
        case .rajdhani: return UIFont(name: "Rajdhani-SemiBold", size: s * 1.1) ?? .systemFont(ofSize: s, weight: weight)
        case .shareTechMono: return UIFont(name: "ShareTechMono-Regular", size: s) ?? .systemFont(ofSize: s, weight: weight)
        case .sfMono: return .monospacedSystemFont(ofSize: s, weight: weight)
        case .system: return .systemFont(ofSize: s, weight: weight)
        }
    }
}
