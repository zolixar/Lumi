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

/// Compact machined graphite wall rocker switch for widgets.
struct Rocker: View {
    var isOn: Bool
    @Environment(\.widgetRenderingMode) private var rendering

    var body: some View {
        let isFull = rendering == .fullColor
        VStack(spacing: 0) {
            half(pressed: isOn) {
                VStack(spacing: 3) {
                    if isFull {
                        Capsule()
                            .fill(isOn ? DS.Colors.green : Color.white.opacity(0.14))
                            .frame(width: 11, height: 2.5)
                    }
                    Capsule().frame(width: 2.5, height: 9)
                }
            }
            half(pressed: !isOn) { Circle().strokeBorder(lineWidth: 2.2).frame(width: 10, height: 10) }
        }
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .padding(5)
        .background(
            isFull ? DS.Colors.raisedDark : Color.white.opacity(0.18),
            in: RoundedRectangle(cornerRadius: 11, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(.white.opacity(isFull ? 0.16 : 0.25), lineWidth: 1)
        }
        .frame(width: 46, height: 68)
    }

    private func half(pressed: Bool, @ViewBuilder mark: () -> some View) -> some View {
        let isFullColour = rendering == .fullColor
        return Rectangle()
            .fill(isFullColour ? (pressed ? Color(hex: 0x26262B) : Color(hex: 0x45454C)) : .white.opacity(pressed ? 0.45 : 0.1))
            .overlay { mark().foregroundStyle(isFullColour ? Color.white.opacity(pressed ? 0.9 : 0.45) : .white) }
    }
}

struct SteadyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label }
}

/// An always-dark live wall tile with concentric geometry, specular rim, and emerald active stroke.
struct Tile: View {
    var name: String
    var symbol: String
    var sample: LookSample
    var isOn: Bool
    @Environment(\.widgetRenderingMode) private var rendering

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // Tinted Home Screens flatten pictures to one colour, which would hide the name.
            if rendering == .fullColor { sample } else { Color.white.opacity(isOn ? 0.35 : 0.12) }
            Label(name, systemImage: symbol)
                .font(DS.Font.rowLabel(13.5))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .shadow(color: .black.opacity(rendering == .fullColor ? 0.55 : 0), radius: 3)
                .padding(9)
        }
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.action, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: DS.Radius.action, style: .continuous)
                .strokeBorder(
                    isOn
                        ? (rendering == .fullColor ? DS.Colors.green : Color.white)
                        : Color.white.opacity(0.10),
                    lineWidth: isOn ? 2 : 1
                )
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// LEDs that each set the strip to their colour, seated inside a graphite recessed well.
struct ColourRow: View {
    var swatches: [Swatch]
    var snapshot: Snapshot
    @Environment(\.widgetRenderingMode) private var rendering

    var body: some View {
        HStack(spacing: 0) {
            ForEach(swatches) { swatch in
                Button(intent: SetSwatchIntent(swatch.rgb)) {
                    Self.chip(swatch.rgb)
                        .resizable()
                        // Tinted Home Screens would otherwise make every colour the same.
                        .widgetAccentedRenderingMode(.fullColor)
                        .scaledToFit()
                        .padding(3)
                        .overlay {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(rendering == .fullColor ? DS.Colors.green : .white, lineWidth: 2.2)
                                .opacity(isOn(swatch) ? 1 : 0)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(.rect)
                }
                .accessibilityLabel(swatch.name)
                .accessibilityAddTraits(isOn(swatch) ? .isSelected : [])
            }
        }
        .padding(.horizontal, 3)
        .background(
            rendering == .fullColor ? DS.Colors.raisedDark : Color.white.opacity(0.15),
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.white.opacity(0.08), lineWidth: 1)
        }
        .buttonStyle(SteadyStyle())
    }

    private func isOn(_ swatch: Swatch) -> Bool {
        snapshot.light.isOn && !snapshot.isMovieOn && snapshot.light.mode == .colour && snapshot.light.colour == swatch.rgb
    }

    /// One LED package: graphite ceramic tile with a round emitter lens.
    private static func chip(_ rgb: RGB) -> Image {
        Image(size: CGSize(width: 40, height: 40)) { context in
            let box = CGRect(x: 0, y: 0, width: 40, height: 40), lens = Path(ellipseIn: box.insetBy(dx: 5, dy: 5))
            context.fill(Path(roundedRect: box, cornerRadius: 8), with: .color(DS.Colors.wellDark))
            context.fill(lens, with: .color(rgb.color))
            context.stroke(lens, with: .color(.black.opacity(0.22)), lineWidth: 1)
        }
    }
}

/// Brightness as a ramp, one tap to any level.
struct LevelRamp: View {
    var snapshot: Snapshot
    private static let levels = [10, 25, 50, 75, 100]

    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(Array(Self.levels.enumerated()), id: \.element) { index, level in
                Button(intent: SetLevelIntent(level)) {
                    GeometryReader { proxy in
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(.white.opacity(isLit(level) ? 0.95 : 0.22))
                            .frame(height: proxy.size.height * (0.4 + 0.15 * Double(index)))
                            .frame(maxHeight: .infinity, alignment: .bottom)
                            .padding(.horizontal, 2.5)
                    }
                    .contentShape(.rect)
                }
                .accessibilityLabel("\(level) percent")
                .accessibilityAddTraits(isLit(level) ? .isSelected : [])
            }
        }
        .padding(.horizontal, -2.5)
        .buttonStyle(SteadyStyle())
        .disabled(snapshot.isMovieOn)
        .opacity(snapshot.isMovieOn ? 0.4 : 1)
    }

    /// The lowest bar stands for any light at all.
    private func isLit(_ level: Int) -> Bool {
        snapshot.light.isOn && !snapshot.isMovieOn && (snapshot.light.brightness >= level || level == Self.levels[0])
    }
}
