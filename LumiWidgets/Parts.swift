import SwiftUI
import WidgetKit

extension Snapshot {
    /// For the widget gallery.
    static let sample = Snapshot(light: LightState(isOn: true, colour: RGB(255, 70, 30), brightness: 70),
                                 automations: [Automation(startLook: Preset.builtIns[3].look)])

    /// Stands for movie mode, whose real colours change all the time.
    static let picture = [RGB(40, 90, 255), RGB(0, 190, 220), RGB(255, 120, 40), RGB(230, 30, 90)]

    /// The wall as it is lit now.
    func sample(ledCount: Int) -> LookSample {
        isMovieOn ? LookSample(colours: Self.picture, ledCount: ledCount)
            : light.isOn ? LookSample(light.look, ledCount: ledCount) : .off(ledCount: ledCount)
    }
}

extension LookSample {
    static func tile(_ look: Look) -> LookSample {
        var sample = LookSample(look)
        sample.isCompact = true
        return sample
    }
}

/// The wall switch, small. It hangs on the lit wall, so it is dark in both themes.
struct Rocker: View {
    var isOn: Bool
    @Environment(\.widgetRenderingMode) private var rendering

    private var isFull: Bool { rendering == .fullColor }

    var body: some View {
        VStack(spacing: 0) {
            half(isPressedIn: isOn) {
                VStack(spacing: 4) {
                    if isFull {
                        Circle()
                            .fill(isOn ? DS.Colors.sigRecovery : DS.Colors.control)
                            .frame(width: 4, height: 4)
                    }
                    Capsule().frame(width: 2.5, height: 9)
                }
            }
            half(isPressedIn: !isOn) { Circle().strokeBorder(lineWidth: 2.2).frame(width: 10, height: 10) }
        }
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.row - 5, style: .continuous))
        .padding(5)
        .background {
            RoundedRectangle(cornerRadius: DS.Radius.row, style: .continuous)
                .fill(isFull ? DS.Colors.paper : DS.Colors.selection)
                .strokeBorder(DS.Colors.edge)
        }
        .frame(width: 46, height: 68)
        .widgetAccentable()
    }

    private func half(isPressedIn: Bool, @ViewBuilder mark: () -> some View) -> some View {
        Rectangle()
            .fill(isFull ? (isPressedIn ? DS.Colors.canvasApp : DS.Colors.mat) : DS.Colors.ink.opacity(isPressedIn ? 0.45 : 0.1))
            .overlay { mark().foregroundStyle(isPressedIn || !isFull ? DS.Colors.ink : DS.Colors.inkMuted) }
    }
}

struct SteadyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label }
}

/// A mode or effect as a picture of the wall it lights.
struct Tile: View {
    var name: String
    var symbol: String
    var sample: LookSample
    var isOn: Bool
    @Environment(\.widgetRenderingMode) private var rendering

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // Tinted Home Screens flatten pictures to one colour, which would hide the name.
            if rendering == .fullColor { sample } else { DS.Colors.ink.opacity(isOn ? 0.35 : 0.12) }
            Label(name, systemImage: symbol)
                .textRole(.secondary, weight: .semibold)
                .foregroundStyle(DS.Colors.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .padding(9)
        }
        .onLitWall()
        .pictureTile(radius: DS.Radius.row, isChosen: isOn)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Colours in full. Each one sets the strip.
struct ColourRow: View {
    var swatches: [Swatch]
    var snapshot: Snapshot

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(swatches.enumerated()), id: \.offset) { _, swatch in
                Button(intent: SetSwatchIntent(swatch.rgb)) {
                    Self.chip(swatch.rgb)
                        .resizable()
                        // Tinted Home Screens would otherwise make every colour the same.
                        .widgetAccentedRenderingMode(.fullColor)
                        .scaledToFit()
                        .padding(isOn(swatch) ? 5 : 3)
                        .overlay {
                            Circle()
                                .strokeBorder(DS.Colors.ink, lineWidth: 2.2)
                                .scaledToFit()
                                .opacity(isOn(swatch) ? 1 : 0)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(.rect)
                }
                .accessibilityLabel(swatch.name)
                .accessibilityAddTraits(isOn(swatch) ? .isSelected : [])
            }
        }
        .buttonStyle(SteadyStyle())
    }

    private func isOn(_ swatch: Swatch) -> Bool {
        snapshot.light.isOn && !snapshot.isMovieOn && snapshot.light.mode == .colour && snapshot.light.colour == swatch.rgb
    }

    private static func chip(_ rgb: RGB) -> Image {
        Image(size: CGSize(width: 40, height: 40)) { context in
            let disc = Path(ellipseIn: CGRect(x: 0.5, y: 0.5, width: 39, height: 39))
            context.fill(disc, with: .color(rgb.color))
            context.stroke(disc, with: .color(DS.Colors.control.opacity(0.6)), lineWidth: 1)
        }
    }
}

/// Brightness as a row of glass ticks in the colour of the light, with one tap to any of five levels.
struct LevelBar: View {
    var snapshot: Snapshot
    var height: CGFloat = 44
    /// Each lies within its own fifth of the bar.
    private static let levels = [10, 25, 50, 75, 100]
    @Environment(\.self) private var environment

    /// Ink where the colour is too dark for the wall, which it also lights a little.
    private var fill: Color {
        guard snapshot.light.isOn, !snapshot.isMovieOn else { return DS.Colors.ink }
        let light = snapshot.light.look.colours[0].color
        return light.standsOut(from: DS.Wall.bottom.mix(with: light, by: 0.3), in: environment) ? light : DS.Colors.ink
    }

    private var level: Int { snapshot.light.isOn && !snapshot.isMovieOn ? snapshot.light.brightness : 0 }

    var body: some View {
        SegmentedEnergyBar(progress: Double(level) / 100, segments: 20, fill: fill, height: height)
            .widgetAccentable()
            .accessibilityHidden(true)
            .overlay {
                HStack(spacing: 0) {
                    ForEach(Self.levels, id: \.self) { level in
                        Button(intent: SetLevelIntent(level)) { Color.clear.contentShape(.rect) }
                            .accessibilityLabel("\(level) percent")
                            .accessibilityAddTraits(self.level == level ? .isSelected : [])
                    }
                }
            }
            .buttonStyle(SteadyStyle())
            .disabled(snapshot.isMovieOn)
            .opacity(snapshot.isMovieOn ? 0.4 : 1)
    }
}
