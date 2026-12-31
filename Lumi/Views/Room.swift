import SwiftUI

/// The title shared by the four screens after Home, with a small live picture of the strip.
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
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .textRole(.hero)
                        .foregroundStyle(DS.Colors.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .accessibilityAddTraits(.isHeader)

                    liveStatusRow
                }
                Spacer(minLength: 8)
                trailing
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 12)
            .overlay(alignment: .bottom) {
                Rectangle().fill(DS.Colors.hairline).frame(height: 0.5)
            }

            content
        }
        .background(DS.Colors.canvas.ignoresSafeArea())
    }

    @ViewBuilder
    private var liveStatusRow: some View {
        if let note {
            HStack(spacing: 6) {
                StatusDot(isActive: mac.isMovieOn || Lights.isRelayingViaMac)
                Text(note)
                    .textRole(.secondary)
                    .foregroundStyle(DS.Colors.inkMuted)
            }
        } else {
            HStack(spacing: 8) {
                MiniStripIndicator(light: displayedLight, isLit: isLit)
                Text(liveSummary)
                    .textRole(.secondary)
                    .monospacedDigit()
                    .foregroundStyle(DS.Colors.inkMuted)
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
}

/// Five LEDs on a small piece of the dark wall, in the colour of the light.
private struct MiniStripIndicator: View {
    var light: LightState
    var isLit: Bool

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<5, id: \.self) { index in
                let colours = light.look.colours
                Circle()
                    .fill(isLit ? colours[index % colours.count].color : DS.Wall.unlitLens)
                    .frame(width: 5.5, height: 5.5)
            }
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(DS.Wall.top, in: Capsule())
        .overlay(Capsule().strokeBorder(DS.Colors.edge))
        .accessibilityHidden(true)
    }
}

extension RoomScreen where Trailing == EmptyView {
    init(title: String, @ViewBuilder content: () -> Content) {
        self.init(title: title, trailing: { EmptyView() }, content: content)
    }
}

extension View {
    func panel(radius: CGFloat = DS.Radius.panel) -> some View {
        padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .paperCard(radius: radius)
    }
}

/// A mode as a picture of the wall it lights.
struct ModeTile: View {
    var name: String
    var symbol: String
    var sample: LookSample
    var isOn: Bool
    /// Room kept free beside the name, for an overlay button on top of the tile.
    var trailingSpace: CGFloat = 0
    var cornerRadius: CGFloat = DS.Radius.card

    var body: some View {
        sample
            .overlay(alignment: .topLeading) {
                if isOn {
                    OnBadge()
                        .padding(.top, 28)
                        .padding(.leading, 10)
                }
            }
            .overlay(alignment: .bottomLeading) {
                Label(name, systemImage: symbol)
                    .textRole(.heading)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(DS.Colors.ink)
                    .padding(12)
                    .padding(.trailing, trailingSpace)
            }
            .onLitWall()
            .pictureTile(radius: cornerRadius, isChosen: isOn)
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }
}

struct PercentSlider: View {
    enum Kind { case brightness, speed, intensity, floor }
    var kind: Kind
    @Binding var value: Int
    /// The colour of the light this slider dims. The others are grey.
    var light: Color? = nil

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
            lightColour: light,
            range: range,
            value: $value,
            valueLabel: { v in
                if kind == .floor && v == 0 { return "Off" }
                return "\(v)%"
            }
        )
    }
}
