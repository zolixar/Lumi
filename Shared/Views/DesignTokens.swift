import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// MARK: - Appearance Preference

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system
    case dark
    case light

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: "System"
        case .dark: "Dark"
        case .light: "Light"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .dark: .dark
        case .light: .light
        }
    }
}

// MARK: - Soft-Tactile Graphite Design System Tokens

enum DS {
    // MARK: Surface, Ink & Semantic Colors

    enum Colors {
        // Explicit Dark surfaces
        static let groundDark     = Color(hex: 0x1F1F23)
        static let raisedDark     = Color(hex: 0x2B2B30)
        static let sheetDark      = Color(hex: 0x2C2C30)
        static let wellDark       = Color(hex: 0x3A3A40)
        static let wellHoverDark  = Color(hex: 0x45454C)

        // Explicit Light surfaces
        static let groundLight    = Color(hex: 0xF2F2F7)
        static let raisedLight    = Color(hex: 0xFFFFFF)
        static let sheetLight     = Color(hex: 0xFFFFFF)
        static let wellLight      = Color(hex: 0xE4E4E9)
        static let wellHoverLight = Color(hex: 0xD8D8DF)

        // Always-dark recessed showcase wells (remain dark in both themes)
        static let showcaseTop    = Color(hex: 0x1C1C1F)
        static let showcaseBottom = Color(hex: 0x151517)
        static let showcaseRim    = Color.white.opacity(0.08)

        // Explicit Ink
        static let inkDark        = Color(hex: 0xF3F4F6)
        static let inkMutedDark   = Color(hex: 0xA1A3AC)
        static let inkFaintDark   = Color(hex: 0x71737C)

        static let inkLight       = Color(hex: 0x1C1C1E)
        static let inkMutedLight  = Color(hex: 0x55565E)
        static let inkFaintLight  = Color(hex: 0x84848B)

        // Adaptive Surfaces
        static let ground         = Color.adaptive(dark: 0x1F1F23, light: 0xF2F2F7)
        static let raised         = Color.adaptive(dark: 0x2B2B30, light: 0xFFFFFF)
        static let sheet          = Color.adaptive(dark: 0x2C2C30, light: 0xFFFFFF)
        static let well           = Color.adaptive(dark: 0x3A3A40, light: 0xE4E4E9)
        static let wellHover      = Color.adaptive(dark: 0x45454C, light: 0xD8D8DF)

        // Adaptive Ink
        static let ink            = Color.adaptive(dark: 0xF3F4F6, light: 0x1C1C1E)
        static let inkMuted       = Color.adaptive(dark: 0xA1A3AC, light: 0x55565E)
        static let inkFaint       = Color.adaptive(dark: 0x71737C, light: 0x84848B)

        // Adaptive Hairlines & Scrim
        static let hair           = Color.adaptive(dark: 0xFFFFFF, darkAlpha: 0.08, light: 0x000000, lightAlpha: 0.09)
        static let hairSoft       = Color.adaptive(dark: 0xFFFFFF, darkAlpha: 0.05, light: 0x000000, lightAlpha: 0.055)
        static let scrim          = Color.adaptive(dark: 0x0F0F12, darkAlpha: 0.72, light: 0x0F0F12, lightAlpha: 0.45)

        // Semantic Status & Action Accents
        static let green          = Color(hex: 0x22C55E)
        static let greenHover     = Color(hex: 0x1EB455)
        static let greenActive    = Color(hex: 0x1AA34D)
        static let iosGreen       = Color(hex: 0x30D158)
        static let greenLift      = Color.adaptive(dark: 0x6EE7A0, light: 0x15803D)
        static let greenTint      = Color.adaptive(dark: 0x22C55E, darkAlpha: 0.14, light: 0x22C55E, lightAlpha: 0.16)

        static let amber          = Color(hex: 0xFF9F0A)
        static let orange         = Color(hex: 0xFF9230)
        static let amberText      = Color.adaptive(dark: 0xFF9230, light: 0xC2410C)
        static let amberTint      = Color.adaptive(dark: 0xFF9F0A, darkAlpha: 0.15, light: 0xFF9230, lightAlpha: 0.14)

        static let red            = Color(hex: 0xFF453A)
        static let destructive    = Color(hex: 0xFF5A52)
        static let redTint        = Color.adaptive(dark: 0xFF5A52, darkAlpha: 0.14, light: 0xEF4444, lightAlpha: 0.12)
        static let gold           = Color(hex: 0xF5B301)

        // Categorical & Data-Viz Palette
        static let blue           = Color(hex: 0x3B82F6)
        static let macBlue        = Color(hex: 0x0A84FF)
        static let cyan           = Color(hex: 0x06B6D4)
        static let teal           = Color(hex: 0x14B8A6)
        static let sage           = Color(hex: 0x5FC69A)
        static let catOrange      = Color(hex: 0xF97316)
        static let coral          = Color(hex: 0xF0735F)
        static let purple         = Color(hex: 0xA855F7)
        static let indigo         = Color(hex: 0x6366F1)
        static let pink           = Color(hex: 0xEC4899)
        static let yellow         = Color(hex: 0xEAB308)
        static let slate          = Color(hex: 0x64748B)

        static var showcaseGradient: LinearGradient {
            LinearGradient(
                colors: [showcaseTop, showcaseBottom],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    // MARK: Concentric Radii

    enum Radius {
        static let heatmapCell: CGFloat = 2.73
        static let microIcon: CGFloat   = 6
        static let iconTile: CGFloat    = 10
        static let action: CGFloat      = 14
        static let popover: CGFloat     = 15.5
        static let well: CGFloat        = 20
        static let sheet: CGFloat       = 22
        static let card: CGFloat        = 24
        static let heroCard: CGFloat    = 28
    }

    // MARK: Spacing Scale (4px Base)

    enum Spacing {
        static let sp1: CGFloat = 4
        static let sp2: CGFloat = 8
        static let sp3: CGFloat = 12
        static let sp4: CGFloat = 16
        static let sp5: CGFloat = 20
        static let sp6: CGFloat = 28
    }

    // MARK: Springs & Motion Curves

    enum Motion {
        static let standard = Animation.spring(response: 0.42, dampingFraction: 0.82)
        static let card     = Animation.spring(response: 0.45, dampingFraction: 0.90)
        static let progress = Animation.spring(response: 0.42, dampingFraction: 0.78)
        static let micro    = Animation.easeInOut(duration: 0.2)
    }

    // MARK: Typography Helpers

    enum Font {
        static func hero(_ size: CGFloat = 42) -> SwiftUI.Font {
            .system(size: size, weight: .bold, design: .rounded)
        }

        static func screenTitle(_ size: CGFloat = 28) -> SwiftUI.Font {
            .system(size: size, weight: .bold, design: .rounded)
        }

        static func metric(_ size: CGFloat = 34) -> SwiftUI.Font {
            .system(size: size, weight: .bold, design: .rounded).monospacedDigit()
        }

        static func cardTitle(_ size: CGFloat = 16) -> SwiftUI.Font {
            .system(size: size, weight: .semibold, design: .rounded)
        }

        static func rowLabel(_ size: CGFloat = 14) -> SwiftUI.Font {
            .system(size: size, weight: .semibold, design: .rounded)
        }

        static func rowMetric(_ size: CGFloat = 12) -> SwiftUI.Font {
            .system(size: size, weight: .semibold, design: .rounded).monospacedDigit()
        }

        static func wordmark(_ size: CGFloat = 15) -> SwiftUI.Font {
            .system(size: size, weight: .bold, design: .monospaced)
        }

        static let eyebrow: SwiftUI.Font = .system(size: 11, weight: .semibold)
        static let sectionHeader: SwiftUI.Font = .system(size: 10.5, weight: .bold, design: .rounded)
        static let microPill: SwiftUI.Font = .system(size: 10.5, weight: .heavy, design: .rounded)
    }
}

// MARK: - Color Hex & Adaptive Initializers

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }

    static func adaptive(dark: UInt32, darkAlpha: Double = 1.0, light: UInt32, lightAlpha: Double = 1.0) -> Color {
        #if canImport(UIKit)
        Color(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            let alpha = traits.userInterfaceStyle == .dark ? darkAlpha : lightAlpha
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: alpha
            )
        })
        #elseif canImport(AppKit)
        Color(NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let hex = isDark ? dark : light
            let alpha = isDark ? darkAlpha : lightAlpha
            return NSColor(
                srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: alpha
            )
        })
        #else
        Color(hex: dark, opacity: darkAlpha)
        #endif
    }

    /// WCAG sRGB relative luminance estimate (0...1) for choosing crisp ink over arbitrary LED fills.
    func isPerceptuallyLight(in environment: EnvironmentValues) -> Bool {
        let resolved = self.resolve(in: environment)
        func linearize(_ channel: Float) -> Double {
            let c = Double(min(max(channel, 0), 1))
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        let luminance = 0.2126 * linearize(resolved.red)
            + 0.7152 * linearize(resolved.green)
            + 0.0722 * linearize(resolved.blue)
        return luminance > 0.52
    }
}

// MARK: - Top-Lit Glass Card Modifier (Section 5.3A & 13.3)

struct TopLitCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    var cornerRadius: CGFloat = DS.Radius.card
    var highlighted: Bool = false
    var accentColor: Color? = nil

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(
                ZStack {
                    shape.fill(scheme == .dark ? DS.Colors.raisedDark : DS.Colors.raisedLight)
                    if scheme == .dark {
                        shape.fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.055), .clear],
                                startPoint: .top,
                                endPoint: UnitPoint(x: 0.5, y: 0.55)
                            )
                        )
                    }
                }
            )
            .overlay(
                shape.strokeBorder(borderGradient, lineWidth: 1)
            )
            .shadow(
                color: scheme == .dark ? .clear : Color(hex: 0x14161C, opacity: 0.06),
                radius: scheme == .dark ? 0 : 10,
                x: 0,
                y: scheme == .dark ? 0 : 4
            )
    }

    private var borderGradient: LinearGradient {
        if let accentColor {
            return LinearGradient(
                stops: [
                    .init(color: accentColor.opacity(0.55), location: 0),
                    .init(color: accentColor.opacity(0.18), location: 0.55),
                    .init(color: accentColor.opacity(0.35), location: 1),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        if highlighted {
            let base = scheme == .dark ? DS.Colors.green : Color(hex: 0x16A34A)
            return LinearGradient(
                stops: [
                    .init(color: base.opacity(0.45), location: 0),
                    .init(color: base.opacity(scheme == .dark ? 0.14 : 0.18), location: 0.55),
                    .init(color: base.opacity(scheme == .dark ? 0.30 : 0.32), location: 1),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        return LinearGradient(
            colors: scheme == .dark
                ? [Color.white.opacity(0.11), Color.white.opacity(0.02)]
                : [Color(hex: 0x14161C, opacity: 0.06), Color(hex: 0x14161C, opacity: 0.13)],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

// MARK: - Liquid-Glass Conic Widget Rim (Section 5.3B & 10.1)

struct LiquidGlassRimModifier: ViewModifier {
    var cornerRadius: CGFloat = DS.Radius.well
    var opacityScale: Double = 1.0

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content.overlay(
            shape.strokeBorder(
                AngularGradient(
                    stops: [
                        .init(color: .white.opacity(0.44 * opacityScale), location: 0.00),
                        .init(color: .white.opacity(0.06 * opacityScale), location: 0.25),
                        .init(color: .white.opacity(0.37 * opacityScale), location: 0.50),
                        .init(color: .white.opacity(0.06 * opacityScale), location: 0.75),
                        .init(color: .white.opacity(0.44 * opacityScale), location: 1.00),
                    ],
                    center: .center,
                    angle: .degrees(-90)
                ),
                lineWidth: 1
            )
        )
    }
}

extension View {
    func topLitCard(radius: CGFloat = DS.Radius.card, highlighted: Bool = false, accent: Color? = nil) -> some View {
        modifier(TopLitCardModifier(cornerRadius: radius, highlighted: highlighted, accentColor: accent))
    }

    func liquidGlassRim(radius: CGFloat = DS.Radius.well, intensity: Double = 1.0) -> some View {
        modifier(LiquidGlassRimModifier(cornerRadius: radius, opacityScale: intensity))
    }
}

// MARK: - Reusable Soft-Tactile Primitives

/// Tinted category icon tile (30–38px continuous rounded square with 15% tint bg and full-hue symbol).
struct TintedIconTile: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.self) private var environment
    var systemName: String
    var color: Color
    var size: CGFloat = 32
    var iconSize: CGFloat = 15
    var cornerRadius: CGFloat = DS.Radius.iconTile

    private var readableColor: Color {
        if scheme == .light && color.isPerceptuallyLight(in: environment) {
            return color.mix(with: DS.Colors.slate, by: 0.48)
        }
        return color
    }

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: iconSize, weight: .semibold))
            .foregroundStyle(readableColor)
            .frame(width: size, height: size)
            .background(
                readableColor.opacity(scheme == .dark ? 0.16 : 0.14),
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
    }
}

/// Section eyebrow header (11pt uppercase, +0.13em tracking, inkFaint).
struct DSEyebrow: View {
    var title: String

    var body: some View {
        Text(title.uppercased())
            .font(DS.Font.eyebrow)
            .tracking(1.3)
            .foregroundStyle(DS.Colors.inkFaint)
    }
}

/// Micro pill badge (DO ALL / PRO / LIVE / FADE).
struct DSPillBadge: View {
    enum Tone {
        case neutral
        case green
        case amber
        case red
        case cyan
    }

    var text: String
    var icon: String? = nil
    var tone: Tone = .neutral

    var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .bold))
            }
            Text(text)
                .font(DS.Font.microPill)
                .tracking(0.6)
        }
        .foregroundStyle(foregroundColor)
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(backgroundColor, in: Capsule())
    }

    private var foregroundColor: Color {
        switch tone {
        case .neutral: DS.Colors.inkMuted
        case .green: DS.Colors.greenLift
        case .amber: DS.Colors.amberText
        case .red: DS.Colors.destructive
        case .cyan: DS.Colors.cyan
        }
    }

    private var backgroundColor: Color {
        switch tone {
        case .neutral: DS.Colors.well
        case .green: DS.Colors.greenTint
        case .amber: DS.Colors.amberTint
        case .red: DS.Colors.redTint
        case .cyan: DS.Colors.cyan.opacity(0.16)
        }
    }
}

/// Circular navigation utility button (Section 9.1: 36x36px, bg: well, ink glyph, hairline rim).
struct DSCircleIconButton: View {
    var systemName: String
    var accessibilityLabel: String
    var size: CGFloat = 36
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(DS.Colors.ink)
                .frame(width: size, height: size)
                .background(DS.Colors.well, in: Circle())
                .overlay(Circle().strokeBorder(DS.Colors.hair, lineWidth: 1))
        }
        .buttonStyle(DSPressButtonStyle())
        .accessibilityLabel(accessibilityLabel)
    }
}

/// Tactile press animation matching the design system's spring curve.
struct DSPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.965 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(DS.Motion.standard, value: configuration.isPressed)
    }
}

/// Primary brand emerald CTA button (Section 7.1: #22C55E fill, radius 14, bold white text).
struct DSPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .bold, design: .rounded))
            .foregroundStyle(isEnabled ? Color.white : DS.Colors.inkFaint)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 46)
            .padding(.horizontal, 16)
            .background(
                isEnabled
                    ? (configuration.isPressed ? DS.Colors.greenActive : DS.Colors.green)
                    : DS.Colors.well,
                in: RoundedRectangle(cornerRadius: DS.Radius.action, style: .continuous)
            )
            .scaleEffect(configuration.isPressed && isEnabled ? 0.98 : 1)
            .animation(DS.Motion.standard, value: configuration.isPressed)
    }
}

/// Recessed / quiet secondary button (Section 7.1: well fill, radius 14, bold ink text).
struct DSRecessedButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold, design: .rounded))
            .foregroundStyle(isEnabled ? DS.Colors.ink : DS.Colors.inkFaint)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
            .padding(.horizontal, 14)
            .background(
                configuration.isPressed ? DS.Colors.wellHover : DS.Colors.well,
                in: RoundedRectangle(cornerRadius: DS.Radius.action, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.action, style: .continuous)
                    .strokeBorder(DS.Colors.hair, lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed && isEnabled ? 0.98 : 1)
            .animation(DS.Motion.standard, value: configuration.isPressed)
    }
}

/// Destructive soft-tinted button (Section 7.1: rgba(255,90,82,0.14) bg, #FF5A52 bold text).
struct DSDestructiveButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold, design: .rounded))
            .foregroundStyle(isEnabled ? DS.Colors.destructive : DS.Colors.inkFaint)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
            .padding(.horizontal, 14)
            .background(
                isEnabled ? DS.Colors.redTint.opacity(configuration.isPressed ? 1.4 : 1) : DS.Colors.well,
                in: RoundedRectangle(cornerRadius: DS.Radius.action, style: .continuous)
            )
            .scaleEffect(configuration.isPressed && isEnabled ? 0.98 : 1)
            .animation(DS.Motion.standard, value: configuration.isPressed)
    }
}

/// Custom pill segmented control (Section 7.4: capsule track + spring-animated elevated active pill).
struct DSPillSegmentedControl<Selection: Hashable>: View {
    @Environment(\.colorScheme) private var scheme
    @Namespace private var pillSpace

    struct Option: Identifiable {
        let value: Selection
        let title: String
        var icon: String? = nil
        var id: Selection { value }
    }

    var options: [Option]
    @Binding var selection: Selection
    var compact: Bool = false

    var body: some View {
        HStack(spacing: 3) {
            ForEach(options) { option in
                let active = selection == option.value
                Button {
                    withAnimation(DS.Motion.card) { selection = option.value }
                } label: {
                    HStack(spacing: 5) {
                        if let icon = option.icon {
                            Image(systemName: icon)
                                .font(.system(size: compact ? 11 : 12, weight: .semibold))
                        }
                        Text(option.title)
                            .font(.system(size: compact ? 12.5 : 13.5, weight: .semibold, design: .rounded))
                            .lineLimit(1)
                    }
                    .foregroundStyle(active ? DS.Colors.ink : DS.Colors.inkMuted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, compact ? 6 : 8)
                    .padding(.horizontal, compact ? 8 : 10)
                    .background {
                        if active {
                            Capsule()
                                .fill(scheme == .dark ? DS.Colors.well : DS.Colors.raisedLight)
                                .overlay(
                                    Capsule().strokeBorder(DS.Colors.hair, lineWidth: 1)
                                )
                                .shadow(
                                    color: scheme == .dark ? .clear : Color(hex: 0x14161C, opacity: 0.08),
                                    radius: 4,
                                    y: 1
                                )
                                .matchedGeometryEffect(id: "activePill", in: pillSpace)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(
            scheme == .dark ? DS.Colors.raisedDark : DS.Colors.wellLight,
            in: Capsule()
        )
        .overlay(Capsule().strokeBorder(DS.Colors.hair, lineWidth: 1))
    }
}

/// Progress bar with strict 1.5% minimum colored sliver (Section 6.2 #2 & Section 9.2).
struct DSProgressBar: View {
    var fraction: Double
    var color: Color
    var height: CGFloat = 6

    private var clamped: Double { min(max(fraction, 0.015), 1.0) }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(DS.Colors.well)
                Capsule()
                    .fill(color)
                    .frame(width: max(height, proxy.size.width * clamped))
                    .animation(DS.Motion.progress, value: clamped)
            }
        }
        .frame(height: height)
    }
}

#if os(macOS)
/// Signature macOS capsule-knob toggle (Section 7.2 #3 & Section 11: 44x20pt track, 26x16pt wide capsule knob).
struct MacCapsuleToggleStyle: ToggleStyle {
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 10) {
            configuration.label
            Spacer(minLength: 4)
            Button {
                withAnimation(DS.Motion.standard) {
                    configuration.isOn.toggle()
                }
            } label: {
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule()
                        .fill(configuration.isOn ? DS.Colors.green : (scheme == .dark ? DS.Colors.wellDark : DS.Colors.wellLight))
                        .overlay(
                            Capsule().strokeBorder(
                                configuration.isOn ? Color.white.opacity(0.14) : DS.Colors.hair,
                                lineWidth: 1
                            )
                        )
                    Capsule()
                        .fill(configuration.isOn ? Color(hex: 0xE5F7E8) : Color.white)
                        .frame(width: 26, height: 16)
                        .shadow(color: .black.opacity(0.24), radius: 2, y: 1)
                        .padding(2)
                }
                .frame(width: 44, height: 20)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isButton)
            .accessibilityValue(configuration.isOn ? "On" : "Off")
        }
    }
}

/// Standalone label-less macOS capsule-knob switch for headers.
struct MacCapsuleSwitch: View {
    @Binding var isOn: Bool
    var label: String
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button {
            withAnimation(DS.Motion.standard) { isOn.toggle() }
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(isOn ? DS.Colors.green : (scheme == .dark ? DS.Colors.wellDark : Color.white.opacity(0.22)))
                    .overlay(
                        Capsule().strokeBorder(
                            isOn ? Color.white.opacity(0.18) : Color.white.opacity(0.14),
                            lineWidth: 1
                        )
                    )
                Capsule()
                    .fill(isOn ? Color(hex: 0xE5F7E8) : Color.white)
                    .frame(width: 26, height: 16)
                    .shadow(color: .black.opacity(0.30), radius: 2, y: 1)
                    .padding(2)
            }
            .frame(width: 44, height: 20)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "On" : "Off")
    }
}
#endif
