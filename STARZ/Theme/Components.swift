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

struct StarLogo: View {
    var size: CGFloat = 40
    var animated: Bool = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var glow = false

    var body: some View {
        ZStack {
            StarShape()
                .fill(Theme.accent.opacity(0.45))
                .frame(width: size, height: size)
                .blur(radius: size * 0.25)
                .opacity(glow ? 0.95 : 0.35)
            StarShape()
                .fill(Theme.accentGradient)
                .frame(width: size, height: size)
                .scaleEffect(glow ? 1.0 : 0.93)
        }
        .frame(width: size * 1.2, height: size * 1.2)
        .onAppear {
            guard animated, !reduceMotion else { glow = true; return }
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) { glow = true }
        }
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
            VStack(spacing: 4 * scale) {
                StarLogo(size: 40 * scale)
                    .padding(.bottom, 2 * scale)
                Text("STARZ")
                    .font(.system(size: 36 * scale, weight: .semibold))
                    .tracking(2.6 * scale)
                    .foregroundStyle(Theme.textPrimary)
                Text(subtitle)
                    .font(.starz(15 * scale, .regular))
                    .foregroundStyle(Theme.textSecondary)
            }
        case .inline:
            HStack(spacing: 10) {
                StarLogo(size: 30, animated: false)
                VStack(alignment: .leading, spacing: 1) {
                    Text("STARZ")
                        .font(.system(size: 24, weight: .semibold))
                        .tracking(2)
                        .foregroundStyle(Theme.textPrimary)
                    Text(subtitle)
                        .font(.starz(13, .regular))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
    }
}

// MARK: - Button styles

struct PrimaryPillButtonStyle: ButtonStyle {
    var height: CGFloat = 52

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.starz(16, .semibold))
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(Capsule().fill(Theme.accentGradient))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5))
            .shadow(color: Theme.accent.opacity(configuration.isPressed ? 0.08 : 0.22), radius: 16, y: 6)
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct SecondaryPillButtonStyle: ButtonStyle {
    var height: CGFloat = 52

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.starz(16, .medium))
            .foregroundStyle(Theme.textPrimary)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(Capsule().fill(configuration.isPressed ? Theme.surfaceRaised : Theme.surface))
            .overlay(Capsule().strokeBorder(Theme.strokeStrong, lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Subtle press feedback for cards and tiles.
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Round icon button used in toolbars.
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
                .font(.system(size: iconSize, weight: .regular))
                .foregroundStyle(enabled ? iconColor : Theme.textTertiary.opacity(0.6))
                .frame(width: size, height: size)
                .contentShape(Rectangle())
        }
        .buttonStyle(ToolbarIconStyle())
        .disabled(!enabled)
    }
}

struct ToolbarIconStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Circle().fill(configuration.isPressed ? Theme.surfaceHighlight : Color.clear))
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Cards

struct CardBackground: ViewModifier {
    var radius: CGFloat = 16
    var fill: Color = Theme.surface

    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Theme.stroke, lineWidth: 1))
    }
}

extension View {
    func starzCard(radius: CGFloat = 16, fill: Color = Theme.surface) -> some View {
        modifier(CardBackground(radius: radius, fill: fill))
    }

    /// Dark grouped list styling consistent with the rest of the app.
    func starzList() -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .listRowSeparatorTint(Theme.stroke)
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
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
            }
            Text(title)
                .font(.starz(18, .semibold))
                .foregroundStyle(Theme.textPrimary)
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.starz(15, .medium))
                    .foregroundStyle(Theme.accent)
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
            ZStack {
                Circle().fill(Theme.surface).frame(width: 76, height: 76)
                    .overlay(Circle().strokeBorder(Theme.stroke))
                Image(systemName: icon)
                    .font(.system(size: 28, weight: .regular))
                    .foregroundStyle(Theme.accent)
            }
            Text(title)
                .font(.starz(17, .semibold))
                .foregroundStyle(Theme.textPrimary)
            if !message.isEmpty {
                Text(message)
                    .font(.starz(14, .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 320)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }
}

/// Settings-style row label with a tinted icon tile.
struct SettingsRowLabel: View {
    let icon: String
    let title: String
    var value: String? = nil
    var iconTint: Color = Theme.accent

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(iconTint)
                .frame(width: 30, height: 30)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(iconTint.opacity(0.14)))
            Text(title)
                .font(.starz(16, .medium))
                .foregroundStyle(Theme.textPrimary)
            if let value {
                Spacer()
                Text(value)
                    .font(.starz(15, .regular))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }
}

// MARK: - Progress

/// Thin page-loading bar with a travelling highlight.
struct LoadingBar: View {
    var progress: Double
    var isLoading: Bool
    @State private var sweep = false

    var body: some View {
        GeometryReader { geo in
            Capsule()
                .fill(Theme.progressGradient)
                .frame(width: max(10, geo.size.width * CGFloat(min(max(progress, 0.05), 1))))
                .overlay {
                    GeometryReader { bar in
                        LinearGradient(colors: [.clear, .white.opacity(0.6), .clear],
                                       startPoint: .leading, endPoint: .trailing)
                            .frame(width: 70)
                            .offset(x: sweep ? bar.size.width : -70)
                    }
                }
                .clipShape(Capsule())
                .shadow(color: Theme.accent.opacity(0.6), radius: 4)
                .animation(.easeOut(duration: 0.3), value: progress)
        }
        .frame(height: 2.5)
        .opacity(isLoading ? 1 : 0)
        .animation(.easeInOut(duration: 0.35), value: isLoading)
        .onAppear {
            withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) { sweep = true }
        }
        .allowsHitTesting(false)
    }
}

/// Rounded progress bar used for downloads. Shows an indeterminate sweep when size is unknown.
struct DownloadProgressBar: View {
    var progress: Double
    var indeterminate: Bool
    var paused: Bool
    @State private var phase: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.surfaceHighlight)
                if indeterminate && !paused {
                    Capsule()
                        .fill(Theme.progressGradient)
                        .frame(width: geo.size.width * 0.3)
                        .offset(x: phase * geo.size.width * 1.3 - geo.size.width * 0.3)
                } else {
                    Capsule()
                        .fill(paused ? AnyShapeStyle(Theme.textTertiary) : AnyShapeStyle(Theme.progressGradient))
                        .frame(width: max(6, geo.size.width * CGFloat(progress)))
                        .overlay {
                            if !paused {
                                GeometryReader { bar in
                                    LinearGradient(colors: [.clear, .white.opacity(0.55), .clear],
                                                   startPoint: .leading, endPoint: .trailing)
                                        .frame(width: 40)
                                        .offset(x: phase * (bar.size.width + 40) - 40)
                                }
                            }
                        }
                        .clipShape(Capsule())
                        .animation(.easeOut(duration: 0.35), value: progress)
                }
            }
        }
        .frame(height: 6)
        .clipShape(Capsule())
        .onAppear {
            withAnimation(.linear(duration: 1.4).repeatForever(autoreverses: false)) { phase = 1 }
        }
    }
}

/// Circular progress ring.
struct ProgressRing: View {
    var progress: Double
    var lineWidth: CGFloat = 3
    @State private var spin = false

    var body: some View {
        ZStack {
            Circle().stroke(Theme.surfaceHighlight, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: CGFloat(max(progress, 0.04)))
                .stroke(Theme.accentGradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.35), value: progress)
        }
    }
}

/// Tab-count glyph: rounded square with the number of open tabs.
struct TabCountIcon: View {
    let count: Int
    var color: Color = Theme.textPrimary

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(color, lineWidth: 1.7)
                .frame(width: 23, height: 23)
            Text(count > 99 ? "∞" : "\(count)")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(color)
                .monospacedDigit()
        }
        .frame(width: 40, height: 40)
        .contentShape(Rectangle())
    }
}

struct CountBadge: View {
    let count: Int
    var body: some View {
        Text("\(count)")
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(Theme.onAccent)
            .monospacedDigit()
            .padding(.horizontal, 6)
            .frame(minWidth: 20, minHeight: 20)
            .background(Capsule().fill(Theme.accent))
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
                HStack(spacing: 10) {
                    Image(systemName: toast.icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                    Text(toast.message)
                        .font(.starz(14, .semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(2)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(Capsule().fill(Theme.surfaceRaised))
                .overlay(Capsule().strokeBorder(Theme.strokeStrong))
                .shadow(color: .black.opacity(0.4), radius: 18, y: 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .id(toast.id)
            }
        }
        .padding(.bottom, bottomPadding)
        .padding(.horizontal, 24)
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: tabs.toast)
        .allowsHitTesting(false)
    }
}

// MARK: - Background

/// Soft pink wave lines behind the large homepage header.
struct WaveLines: View {
    var body: some View {
        Canvas { ctx, size in
            for i in 0..<6 {
                let f = CGFloat(i)
                var p = Path()
                p.move(to: CGPoint(x: -20, y: size.height * 0.42 + f * 5))
                p.addCurve(
                    to: CGPoint(x: size.width + 20, y: size.height * 0.08 + f * 7),
                    control1: CGPoint(x: size.width * 0.32, y: size.height * 1.05 + f * 4),
                    control2: CGPoint(x: size.width * 0.62, y: size.height * 0.2 - f * 3))
                let opacity = 0.32 - Double(i) * 0.045
                ctx.stroke(p,
                           with: .linearGradient(
                            Gradient(colors: [.clear, Theme.accent.opacity(opacity), Theme.accentLight.opacity(opacity), .clear]),
                            startPoint: CGPoint(x: 0, y: 0),
                            endPoint: CGPoint(x: size.width, y: 0)),
                           lineWidth: i == 0 ? 1.4 : 0.8)
            }
        }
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
