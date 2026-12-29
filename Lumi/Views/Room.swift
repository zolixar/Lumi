import SwiftUI

/// Soft-Tactile Graphite navigation chrome shared by secondary tabs, paired with a live LED strip indicator.
struct RoomScreen<Trailing: View, Content: View>: View {
    var title: String
    @ViewBuilder var trailing: Trailing
    @ViewBuilder var content: Content
    @State private var strip = StripController.shared
    @State private var mac = MacLink.shared
    @State private var presets = PresetStore.shared

    private var displayedLight: LightState {
        if mac.isMovieOn, let live = mac.liveColour {
            return LightState(isOn: true, colour: live, brightness: mac.movieSettings.brightness ?? 100)
        }
        return strip.light
    }

    private var isLit: Bool {
        (strip.link == .connected || mac.isMovieOn || Lights.isRelayingViaMac) && displayedLight.isOn
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .font(DS.Font.screenTitle(30))
                            .tracking(-0.8)
                            .foregroundStyle(DS.Colors.ink)
                            .accessibilityAddTraits(.isHeader)

                        liveStatusRow
                    }
                    Spacer(minLength: 8)
                    trailing
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 12)
            .background(DS.Colors.ground)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(DS.Colors.hairSoft)
                    .frame(height: 1)
            }

            content
        }
        .background(DS.Colors.ground.ignoresSafeArea())
    }

    @ViewBuilder
    private var liveStatusRow: some View {
        if let note {
            HStack(spacing: 6) {
                Circle()
                    .fill(noteDotColour)
                    .frame(width: 7, height: 7)
                Text(note)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(DS.Colors.inkMuted)
            }
        } else {
            HStack(spacing: 8) {
                MiniStripIndicator(light: displayedLight, isLit: isLit)
                Text(liveSummary)
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(DS.Colors.inkMuted)
                    .lineLimit(1)
            }
        }
    }

    private var liveSummary: String {
        guard isLit else { return "Strip off" }
        let name = presets.presets.first { $0.look.matches(displayedLight.look) }?.name ?? displayedLight.look.name
        return "\(name) · \(displayedLight.brightness)%"
    }

    /// Explains why controls are unavailable or relayed. The Home screen has the full explanation.
    private var note: String? {
        if mac.isMovieOn { return "Movie mode is live on Mac" }
        if Lights.isRelayingViaMac { return "Connected via your Mac" }
        return switch strip.link {
        case .connected: nil
        case .searching: "Looking for your strip"
        case .notFound: "Can’t find your strip"
        case .disconnected: "Strip disconnected"
        case .bluetoothOff: "Bluetooth is off"
        case .notAllowed: "Bluetooth isn’t allowed"
        }
    }

    private var noteDotColour: Color {
        if mac.isMovieOn || Lights.isRelayingViaMac { return DS.Colors.cyan }
        return switch strip.link {
        case .connected: DS.Colors.green
        case .searching: DS.Colors.amber
        default: DS.Colors.red
        }
    }
}

/// Compact always-dark live 5-emitter LED pill showing current colour/glow without breaking Graphite light/dark chrome.
private struct MiniStripIndicator: View {
    var light: LightState
    var isLit: Bool

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<5, id: \.self) { index in
                let colours = light.look.colours
                let c = colours[index % colours.count].color
                Circle()
                    .fill(isLit ? c : Color(white: 0.42))
                    .frame(width: 5.5, height: 5.5)
                    .shadow(color: isLit ? c.opacity(0.9) : .clear, radius: 3)
            }
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(DS.Colors.showcaseGradient, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.10), lineWidth: 0.75))
        .accessibilityHidden(true)
    }
}

extension RoomScreen where Trailing == EmptyView {
    init(title: String, @ViewBuilder content: () -> Content) {
        self.init(title: title, trailing: { EmptyView() }, content: content)
    }
}

extension View {
    func panel(radius: CGFloat = DS.Radius.card, highlighted: Bool = false) -> some View {
        padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .topLitCard(radius: radius, highlighted: highlighted)
    }
}

/// A mode as a live always-dark showcase tile with concentric geometry, specular liquid-glass rim, and emerald active state.
struct ModeTile: View {
    var name: String
    var symbol: String
    var sample: LookSample
    var isOn: Bool
    /// Room kept free beside the name, for an overlay button on top of the tile.
    var trailingSpace: CGFloat = 0
    var cornerRadius: CGFloat = DS.Radius.well

    var body: some View {
        sample
            .overlay(alignment: .topLeading) {
                if isOn {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(DS.Colors.green)
                            .frame(width: 6, height: 6)
                        Text("ON")
                            .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                            .tracking(0.6)
                    }
                    .foregroundStyle(DS.Colors.greenLift)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color(hex: 0x151517, opacity: 0.78), in: Capsule())
                    .overlay(Capsule().strokeBorder(DS.Colors.green.opacity(0.45), lineWidth: 1))
                    .padding(.top, 28)
                    .padding(.leading, 10)
                }
            }
            .overlay(alignment: .bottomLeading) {
                Label(name, systemImage: symbol)
                    .font(DS.Font.cardTitle(15))
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.6), radius: 4)
                    .padding(12)
                    .padding(.trailing, trailingSpace)
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .liquidGlassRim(radius: cornerRadius, intensity: isOn ? 0.5 : 0.75)
            .overlay {
                if isOn {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(DS.Colors.green, lineWidth: 2)
                        .shadow(color: DS.Colors.green.opacity(0.45), radius: 8)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }
}

/// Presses in softly with the design system's spring response.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.965 : 1)
            .animation(DS.Motion.standard, value: configuration.isPressed)
    }
}

struct PercentSlider: View {
    enum Kind { case brightness, speed, intensity, floor }
    var kind: Kind
    @Binding var value: Int
    var tint: Color? = nil

    private var title: String {
        switch kind {
        case .brightness: "Brightness"
        case .speed: "Speed"
        case .intensity: "Colour intensity"
        case .floor: "Dark scene floor"
        }
    }

    private var icon: String {
        switch kind {
        case .brightness: "sun.max.fill"
        case .speed: "hare.fill"
        case .intensity: "drop.fill"
        case .floor: "moon.fill"
        }
    }

    private var range: ClosedRange<Int> {
        switch kind {
        case .brightness: 1...100
        case .speed, .intensity: 0...100
        case .floor: 0...25
        }
    }

    var body: some View {
        LuminousSlider(
            title: title,
            icon: icon,
            fillColour: tint ?? DS.Colors.green,
            range: range,
            value: $value,
            valueLabel: { v in
                if kind == .floor && v == 0 { return "Off" }
                return "\(v)%"
            }
        )
    }
}
