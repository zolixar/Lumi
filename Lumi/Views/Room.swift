import SwiftUI

/// Every screen is the same room: the strip runs across the top, lit as it is now, and content sits below.
struct RoomScreen<Trailing: View, Content: View>: View {
    var title: String
    @ViewBuilder var trailing: Trailing
    @ViewBuilder var content: Content
    @State private var strip = StripController.shared
    @State private var mac = MacLink.shared

    private var displayedLight: LightState {
        if mac.isMovieOn, let live = mac.liveColour {
            return LightState(isOn: true, colour: live, brightness: mac.movieSettings.brightness ?? 100)
        }
        return strip.light
    }

    private var isLit: Bool {
        strip.link == .connected || mac.isMovieOn || Lights.isRelayingViaMac
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 38, weight: .semibold).width(.condensed))
                        .accessibilityAddTraits(.isHeader)
                    if let note {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(noteDotColour)
                                .frame(width: 7, height: 7)
                                .shadow(color: noteDotColour.opacity(0.75), radius: 3)
                            Text(note).font(.subheadline)
                        }
                    }
                }
                Spacer()
                trailing
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.35), radius: 6)
            .padding(.horizontal, 20)
            .padding(.top, 44)
            .padding(.bottom, 14)
            .background {
                GeometryReader { proxy in
                    WallView(light: displayedLight, isLive: isLit, tapeY: proxy.safeAreaInsets.top + 18)
                        .ignoresSafeArea(edges: .top)
                }
            }
            content
        }
        .background(Color.skirting.ignoresSafeArea())
    }

    /// Says why controls are unavailable or relayed. The Home screen has the full explanation.
    private var note: String? {
        if mac.isMovieOn { return "Movie mode is on" }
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
        if mac.isMovieOn || Lights.isRelayingViaMac { return .cyan }
        return switch strip.link {
        case .connected: .green
        case .searching: .orange
        default: .red
        }
    }
}

extension RoomScreen where Trailing == EmptyView {
    init(title: String, @ViewBuilder content: () -> Content) {
        self.init(title: title, trailing: { EmptyView() }, content: content)
    }
}

extension View {
    func panel() -> some View {
        padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.panel)
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(Color.panelStroke, lineWidth: 1)
                    }
            )
    }
}

/// A mode as a tile: its light on the wall, with its name below and a crisp inner glass rim.
struct ModeTile: View {
    var name: String
    var symbol: String
    var sample: LookSample
    var isOn: Bool
    /// Room kept free beside the name, for a button on top of the tile.
    var trailingSpace: CGFloat = 0

    var body: some View {
        sample
            .overlay(alignment: .bottomLeading) {
                Label(name, systemImage: symbol)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.6), radius: 4)
                    .padding(12)
                    .padding(.trailing, trailingSpace)
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(.white.opacity(isOn ? 0.35 : 0.1), lineWidth: 1)
            }
            .overlay {
                if isOn {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(.white, lineWidth: 2.5)
                        .padding(-4)
                        .shadow(color: .white.opacity(0.35), radius: 6)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }
}

/// Presses in slightly, like the rocker switch.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.965 : 1)
            .animation(.snappy(duration: 0.14), value: configuration.isPressed)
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
            fillColour: tint ?? Color.accent,
            range: range,
            value: $value,
            valueLabel: { v in
                if kind == .floor && v == 0 { return "Off" }
                return "\(v)%"
            }
        )
    }
}
