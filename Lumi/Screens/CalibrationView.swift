import SwiftUI

/// Live 3-channel white-balance tuner to neutralize green/blue casts common on 5050 RGB strips.
struct CalibrationView: View {
    @State private var strip = StripController.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        RowIcon(systemName: "slider.horizontal.3")
                        Text("Tune pure white")
                            .textRole(.heading)
                            .foregroundStyle(DS.Colors.ink)
                    }
                    Text("Many 5050 LED strips run cool or slightly green on white. Tap a reference swatch below, then trim Red, Green, or Blue until the wall matches your eye.")
                        .textRole(.secondary)
                        .foregroundStyle(DS.Colors.inkMuted)
                    HStack(spacing: 10) {
                        referenceButton("Pure white", rgb: Swatch.white.rgb)
                        referenceButton("Soft white", rgb: Swatch.softWhite.rgb)
                        referenceButton("Warm white", rgb: Swatch.warmWhite.rgb)
                    }
                    .padding(.top, 4)
                }
                .panel()

                VStack(spacing: 12) {
                    channelSlider("Red gain", colour: RGB(255, 0, 0), value: Binding(
                        get: { Int((strip.calibration.red * 100).rounded()) },
                        set: { updateChannel(\.red, percent: $0) }
                    ))
                    channelSlider("Green gain", colour: RGB(0, 255, 0), value: Binding(
                        get: { Int((strip.calibration.green * 100).rounded()) },
                        set: { updateChannel(\.green, percent: $0) }
                    ))
                    channelSlider("Blue gain", colour: RGB(0, 0, 255), value: Binding(
                        get: { Int((strip.calibration.blue * 100).rounded()) },
                        set: { updateChannel(\.blue, percent: $0) }
                    ))
                }
                .panel()

                Button("Reset to default (100% / 100% / 100%)", role: .destructive) {
                    strip.calibration = .identity
                    Task { await MacLink.shared.syncConfigQuietly() }
                }
                .buttonStyle(SecondaryButtonStyle(fillsWidth: true, isDestructive: true))
                .disabled(strip.calibration.isIdentity)
            }
            .padding(20)
        }
        .onCanvas()
        .navigationTitle("White balance")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    Task { await MacLink.shared.syncConfigQuietly() }
                    dismiss()
                }
                .fontWeight(.semibold)
            }
        }
    }

    private func referenceButton(_ title: String, rgb: RGB) -> some View {
        let active = strip.light.colour == rgb
        return Button {
            Lights.setColour(rgb, animated: false)
        } label: {
            VStack(spacing: 7) {
                LEDChip(colour: rgb.color, isSelected: active)
                    .frame(width: 34, height: 34)
                Text(title)
                    .textRole(.caption, weight: .medium)
                    .foregroundStyle(DS.Colors.ink)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(DS.Colors.tint, in: RoundedRectangle(cornerRadius: DS.Radius.row, style: .continuous))
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private func channelSlider(_ title: String, colour: RGB, value: Binding<Int>) -> some View {
        LuminousSlider(title: title, icon: "slider.horizontal.3", lightColour: colour.color, range: 40...100, value: value)
    }

    private func updateChannel(_ keyPath: WritableKeyPath<RGBCalibration, Double>, percent: Int) {
        var cal = strip.calibration
        cal[keyPath: keyPath] = Double(min(max(percent, 40), 100)) / 100.0
        strip.calibration = cal
    }
}
