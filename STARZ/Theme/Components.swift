import SwiftUI

// MARK: - Brand

/// Four-point sparkle used as the STARZ mark.
struct StarShape: Shape {
    var pinch: CGFloat = 0.06

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        let k = r * pinch
        let ne = CGPoint(x: c.x + k, y: c.y - k)
        let se = CGPoint(x: c.x + k, y: c.y + k)
        let sw = CGPoint(x: c.x - k, y: c.y + k)
        let nw = CGPoint(x: c.x - k, y: c.y - k)
        var p = Path()
        p.move(to: CGPoint(x: c.x, y: c.y - r))
        p.addCurve(to: CGPoint(x: c.x + r, y: c.y), control1: ne, control2: ne)
        p.addCurve(to: CGPoint(x: c.x, y: c.y + r), control1: se, control2: se)
        p.addCurve(to: CGPoint(x: c.x - r, y: c.y), control1: sw, control2: sw)
        p.addCurve(to: CGPoint(x: c.x, y: c.y - r), control1: nw, control2: nw)
        p.closeSubpath()
        return p
    }
}

/// The STARZ mark: a flat four-point star in the accent colour.
struct StarLogo: View {
    var size: CGFloat = 40
    var animated: Bool = false // kept for call sites; the mark no longer animates

    var body: some View {
        StarShape()
            .fill(Theme.accent)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

struct BrandMark: View {
    enum Style { case stacked, inline }
    var style: Style = .stacked
    var subtitle: String = "Private Browser"
    var scale: CGFloat = 1

    var body: some View {
        switch style {
        case .stacked:
            VStack(spacing: 8 * scale) {
                StarLogo(size: 28 * scale)
                Text("STARZ")
                    .font(.starz(26 * scale, .semibold))
                    .tracking(4 * scale)
                    .foregroundStyle(Theme.textPrimary)
                Text(subtitle)
                    .font(.starz(13 * scale, .regular))
                    .foregroundStyle(Theme.textSecondary)
            }
        case .inline:
            HStack(spacing: 10) {
                StarLogo(size: 20)
                VStack(alignment: .leading, spacing: 2) {
                    Text("STARZ")
                        .font(.starz(17, .semibold))
                        .tracking(3)
                        .foregroundStyle(Theme.textPrimary)
                    Text(subtitle)
                        .font(.starz(12, .regular))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
    }
}

// MARK: - Console text

/// Small uppercase label used for section heads and buttons, e.g. "COLLECTIONS".
struct ConsoleLabel: View {
    let text: String
    var color: Color = Theme.textSecondary
    var size: CGFloat = 11

    var body: some View {
        Text(text.uppercased())
            .font(.starz(size, .semibold))
            .tracking(1.2)
            .foregroundStyle(color)
            .lineLimit(1)
    }
}

/// The STARZ signature: counts in brackets, e.g. "[ 05 ]".
struct BracketCount: View {
    let count: Int
    var color: Color = Theme.textSecondary
    var size: CGFloat = 12

    var body: some View {
        Text("[ \(count < 10 ? "0" : "")\(count) ]")
            .font(.starzMono(size))
            .foregroundStyle(color)
            .monospacedDigit()
    }
}

// MARK: - Button styles

/// The one lit control on a screen: solid accent, dark text.
struct PrimaryPillButtonStyle: ButtonStyle {
    var height: CGFloat = 44

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.starz(13, .semibold))
            .tracking(1.2)
            .textCase(.uppercase)
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity, minHeight: height * Theme.density)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Theme.accent.opacity(configuration.isPressed ? 0.82 : 1)))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Outlined companion to the primary button.
struct SecondaryPillButtonStyle: ButtonStyle {
    var height: CGFloat = 44

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.starz(13, .semibold))
            .tracking(1.2)
            .textCase(.uppercase)
            .foregroundStyle(Theme.textPrimary)
            .frame(maxWidth: .infinity, minHeight: height * Theme.density)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(configuration.isPressed ? Theme.surfaceHighlight : Theme.surface))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.strokeStrong, lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Press feedback for cards and tiles.
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Square icon button used in toolbars.
struct ToolbarIconButton: View {
    let systemName: String
    var enabled: Bool = true
    var size: CGFloat = 40
    var iconSize: CGFloat = 18
    var iconColor: Color = Theme.textPrimary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: iconSize * 0.9 * Theme.density, weight: .regular))
                .foregroundStyle(enabled ? iconColor : Theme.textTertiary.opacity(0.6))
                .frame(width: size * Theme.density, height: size * Theme.density)
                .contentShape(Rectangle())
        }
        .buttonStyle(ToolbarIconStyle())
        .disabled(!enabled)
    }
}

struct ToolbarIconStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(configuration.isPressed ? Theme.surfaceHighlight : Color.clear))
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: - Cards

struct CardBackground: ViewModifier {
    var radius: CGFloat = 12
    var fill: Color = Theme.surface

    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Theme.stroke, lineWidth: 1))
    }
}

extension View {
    /// Panels use small radii: controls 8, cards 12.
    func starzCard(radius: CGFloat = 12, fill: Color = Theme.surface) -> some View {
        modifier(CardBackground(radius: min(radius, 12), fill: fill))
    }

    /// Grouped list styling consistent with the rest of the app.
    func starzList() -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .listRowSeparatorTint(Theme.stroke)
            .listSectionSpacing(16)
            .environment(\.defaultMinListRowHeight, 40 * Theme.density)
            .font(.starz(15, .regular))
    }
}

struct SectionTitle: View {
    let title: String
    var icon: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 8) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(Theme.textTertiary)
            }
            ConsoleLabel(text: title)
            Spacer()
            if let actionTitle, let action {
                Button(action: action) {
                    ConsoleLabel(text: actionTitle, color: Theme.accent)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    var message: String = ""

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 24, weight: .light))
                .foregroundStyle(Theme.textTertiary)
                .frame(width: 56, height: 56)
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.stroke))
            Text(title)
                .font(.starz(15, .semibold))
                .foregroundStyle(Theme.textPrimary)
            if !message.isEmpty {
                Text(message)
                    .font(.starz(13, .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 320)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }
}

/// Settings-style row label: a line icon in one column, then the title.
struct SettingsRowLabel: View {
    let icon: String
    let title: String
    var value: String? = nil
    var iconTint: Color = Theme.textSecondary

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(iconTint)
                .frame(width: 20)
            Text(title)
                .font(.starz(15, .medium))
                .foregroundStyle(Theme.textPrimary)
            if let value {
                Spacer()
                Text(value)
                    .font(.starz(14, .regular))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }
}

// MARK: - Progress

/// Thin page-loading bar.
struct LoadingBar: View {
    var progress: Double
    var isLoading: Bool

    var body: some View {
        GeometryReader { geo in
            Rectangle()
                .fill(Theme.accent)
                .frame(width: max(8, geo.size.width * CGFloat(min(max(progress, 0.05), 1))))
                .animation(.easeOut(duration: 0.25), value: progress)
        }
        .frame(height: 2)
        .opacity(isLoading ? 1 : 0)
        .animation(.easeOut(duration: 0.25), value: isLoading)
        .allowsHitTesting(false)
    }
}

/// Download progress. When the size is unknown it shows a short segment moving across.
struct DownloadProgressBar: View {
    var progress: Double
    var indeterminate: Bool
    var paused: Bool
    @State private var phase: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Rectangle().fill(Theme.surfaceHighlight)
                if indeterminate && !paused {
                    Rectangle()
                        .fill(Theme.accent)
                        .frame(width: geo.size.width * 0.25)
                        .offset(x: phase * geo.size.width * 1.25 - geo.size.width * 0.25)
                } else {
                    Rectangle()
                        .fill(paused ? Theme.textTertiary : Theme.accent)
                        .frame(width: max(3, geo.size.width * CGFloat(progress)))
                        .animation(.easeOut(duration: 0.3), value: progress)
                }
            }
        }
        .frame(height: 3)
        .clipShape(RoundedRectangle(cornerRadius: 1.5))
        .onAppear {
            // The moving segment shows activity whose length isn't known.
            withAnimation(.linear(duration: 1.4).repeatForever(autoreverses: false)) { phase = 1 }
        }
    }
}

/// Circular progress ring.
struct ProgressRing: View {
    var progress: Double
    var lineWidth: CGFloat = 2

    var body: some View {
        ZStack {
            Circle().stroke(Theme.surfaceHighlight, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: CGFloat(max(progress, 0.04)))
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.3), value: progress)
        }
    }
}

/// Tab-count glyph: a square with the number of open tabs.
struct TabCountIcon: View {
    let count: Int
    var color: Color = Theme.textPrimary

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .strokeBorder(color, lineWidth: 1.2)
                .frame(width: 21 * Theme.density, height: 21 * Theme.density)
            Text(count > 99 ? "99+" : "\(count)")
                .font(.starzMono(count > 99 ? 8 : 11))
                .foregroundStyle(color)
                .monospacedDigit()
        }
        .frame(width: 40 * Theme.density, height: 40 * Theme.density)
        .contentShape(Rectangle())
    }
}

struct CountBadge: View {
    let count: Int
    var body: some View {
        Text("\(count)")
            .font(.starzMono(10))
            .foregroundStyle(Theme.onAccent)
            .monospacedDigit()
            .padding(.horizontal, 4)
            .frame(minWidth: 16, minHeight: 16)
            .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Theme.accent))
    }
}

// MARK: - Toast

struct ToastOverlay: View {
    @EnvironmentObject private var tabs: TabManager
    var bottomPadding: CGFloat = 80

    var body: some View {
        VStack {
            Spacer()
            if let toast = tabs.toast {
                HStack(spacing: 8) {
                    Image(systemName: toast.icon)
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(Theme.accent)
                    Text(toast.message)
                        .font(.starz(13, .medium))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(2)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.surfaceRaised))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.strokeStrong))
                .transition(.opacity.combined(with: .offset(y: 6)))
                .id(toast.id)
            }
        }
        .padding(.bottom, bottomPadding)
        .padding(.horizontal, 24)
        .animation(.easeOut(duration: 0.2), value: tabs.toast)
        .allowsHitTesting(false)
    }
}

// MARK: - Formatting helpers

enum RelativeTime {
    static func string(from date: Date, now: Date = Date()) -> String {
        let seconds = max(0, now.timeIntervalSince(date))
        switch seconds {
        case ..<60: return "Just now"
        case ..<3600: return "\(Int(seconds / 60)) min ago"
        case ..<86_400: return "\(Int(seconds / 3600)) hr ago"
        case ..<604_800:
            let days = Int(seconds / 86_400)
            return days == 1 ? "Yesterday" : "\(days) days ago"
        default:
            return date.formatted(date: .abbreviated, time: .omitted)
        }
    }
}

enum ByteFormat {
    static func string(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: max(0, bytes), countStyle: .file)
    }

    static func duration(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds > 0 else { return "" }
        let s = Int(seconds.rounded())
        if s < 60 { return "\(s)s left" }
        if s < 3600 { return "\(s / 60)m \(s % 60)s left" }
        return "\(s / 3600)h \((s % 3600) / 60)m left"
    }
}
