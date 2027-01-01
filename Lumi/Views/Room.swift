import SwiftUI

/// The title shared by the four screens, with a small live picture of the strip and the way to Settings.
struct RoomScreen<Content: View>: View {
    var title: String
    /// Home shows the light itself, right below its title.
    var showsStatus = true
    @ViewBuilder var content: Content
    @Environment(Router.self) private var router

    var body: some View {
        content
            .safeAreaBar(edge: .top, spacing: 0) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .textRole(.hero)
                            .foregroundStyle(DS.Colors.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .accessibilityAddTraits(.isHeader)
                        if showsStatus { LiveStatusRow() }
                    }
                    Spacer(minLength: 8)
                    CircleIconButton(systemName: "gearshape", accessibilityLabel: "Settings") { router.showsSettings = true }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 10)
            }
            .background(DS.Colors.canvasApp.ignoresSafeArea())
    }
}

private struct LiveStatusRow: View {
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
                Text(isLit ? "\(displayedLight.look.name(in: presets.presets)) · \(displayedLight.brightness)%" : "Strip off")
                    .textRole(.secondary)
                    .monospacedDigit()
                    .foregroundStyle(DS.Colors.inkMuted)
            }
        }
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
        .background(DS.Wall.bottom, in: Capsule())
        .overlay(Capsule().strokeBorder(DS.Colors.edge))
        .accessibilityHidden(true)
    }
}

extension View {
    func panel(radius: CGFloat = DS.Radius.media) -> some View {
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
    /// What kind of light it is, under the name.
    var cue: String?
    var isInWidget = false
    var cornerRadius: CGFloat = DS.Radius.media

    var body: some View {
        sample
            .overlay(alignment: .topLeading) {
                HStack(spacing: 5) {
                    if isOn { OnBadge() }
                    if isInWidget {
                        Image(systemName: "square.grid.2x2")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(DS.Colors.ink)
                            .padding(4)
                            .background(DS.Colors.night.opacity(0.72), in: Circle())
                            .accessibilityLabel("In the Remote widget")
                    }
                }
                .padding(.top, 30)
                .padding(.leading, 10)
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 1) {
                    Label(name, systemImage: symbol)
                        .textRole(.heading)
                        .foregroundStyle(DS.Colors.ink)
                    if let cue {
                        Text(cue)
                            .textRole(.caption)
                            .monospacedDigit()
                            .foregroundStyle(DS.Colors.inkMutedOnGlass)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(12)
            }
            .onLitWall()
            .pictureTile(radius: cornerRadius, isChosen: isOn)
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }
}

/// Sunrise and sunset are worked out for a place. Without one, this says which place stands in, and lets you choose yours.
struct SolarCityPrompt: View {
    var action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: "mappin.and.ellipse").accessibilityHidden(true)
                Text("No city set. Sunrise and sunset use the sun in \(SolarLocation.fallback.name) until you choose yours.")
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .textRole(.secondary)
            .foregroundStyle(DS.Colors.ink)
            Button("Set your city", action: action)
                .buttonStyle(SecondaryButtonStyle(size: .compact))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cloudCard(radius: DS.Radius.media)
    }
}

/// Closes a sheet. A page pushed inside one has its back button instead.
private struct DoneButton: ViewModifier {
    var action: () -> Void
    @Environment(\.isPushed) private var isPushed
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        // Sheets don't take on the switches of the screen below.
        content.toggleStyle(InkToggleStyle()).toolbar {
            if !isPushed {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done", systemImage: "xmark") {
                        action()
                        dismiss()
                    }
                    .labelStyle(.iconOnly)
                    .tint(DS.Colors.ink)
                    .accessibilityLabel("Done")
                }
            }
        }
    }
}

extension EnvironmentValues {
    /// True for a page opened from Settings, false for the same page as a sheet of its own.
    @Entry var isPushed = false
}

extension View {
    func doneButton(_ action: @escaping () -> Void = {}) -> some View { modifier(DoneButton(action: action)) }
}

extension Look {
    /// "85%", "Effect · 70%" or "Living light · 85%".
    var cue: String {
        switch mode {
        case .colour: "\(brightness)%"
        case .effect: "\(effect.style.rawValue) · \(brightness)%"
        case .scene: "Living light · \(brightness)%"
        }
    }
}
