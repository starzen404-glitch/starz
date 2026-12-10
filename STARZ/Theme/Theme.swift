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

/// The STARZ design language: deep charcoal surfaces, muted dusty-pink accents.
enum Theme {
    // Surfaces
    static let background = Color(hex: 0x131214)
    static let sidebar = Color(hex: 0x18171A)
    static let surface = Color(hex: 0x1E1C1F)
    static let surfaceRaised = Color(hex: 0x272428)
    static let surfaceHighlight = Color(hex: 0x332F34)
    static let stroke = Color.white.opacity(0.07)
    static let strokeStrong = Color.white.opacity(0.13)

    // Accent
    static let accent = Color(hex: 0xD8909F)
    static let accentLight = Color(hex: 0xEAB3BF)
    static let accentDeep = Color(hex: 0xB46D7E)
    static let accentMuted = Color(hex: 0x4A3338)
    static let onAccent = Color(hex: 0x24161A)

    // Text
    static let textPrimary = Color(hex: 0xF2EDEF)
    static let textSecondary = Color(hex: 0xA79FA4)
    static let textTertiary = Color(hex: 0x6F686D)

    // Status
    static let danger = Color(hex: 0xE2717E)
    static let success = Color(hex: 0x93CDA8)
    static let privateTint = Color(hex: 0xA597E6)

    static let accentGradient = LinearGradient(
        colors: [Color(hex: 0xE7A9B6), Color(hex: 0xD08696)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let progressGradient = LinearGradient(
        colors: [Color(hex: 0xB46D7E), Color(hex: 0xEAB3BF)],
        startPoint: .leading, endPoint: .trailing)
    static let selectionGradient = LinearGradient(
        colors: [Color(hex: 0x5A3C43), Color(hex: 0x3E2D31)],
        startPoint: .leading, endPoint: .trailing)

    // UIKit mirrors
    static let backgroundUI = UIColor(hex: 0x131214)
    static let surfaceUI = UIColor(hex: 0x1E1C1F)
    static let accentUI = UIColor(hex: 0xD8909F)
    static let textPrimaryUI = UIColor(hex: 0xF2EDEF)
}

extension Font {
    /// Compact, slightly bold system typography used throughout STARZ.
    static func starz(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .default)
    }
}

enum Haptics {
    @MainActor static func light() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    @MainActor static func medium() { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
    @MainActor static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
}

enum Appearance {
    @MainActor static func configure() {
        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = Theme.backgroundUI
        nav.shadowColor = .clear
        nav.titleTextAttributes = [
            .foregroundColor: Theme.textPrimaryUI,
            .font: UIFont.systemFont(ofSize: 17, weight: .semibold)
        ]
        nav.largeTitleTextAttributes = [
            .foregroundColor: Theme.textPrimaryUI,
            .font: UIFont.systemFont(ofSize: 32, weight: .bold)
        ]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
        UINavigationBar.appearance().tintColor = Theme.accentUI
        UISwitch.appearance().onTintColor = Theme.accentUI
    }
}
