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
                        TintedIconTile(systemName: "slider.horizontal.3", color: DS.Colors.teal, size: 34, iconSize: 16)
                        Text("Tune pure white")
                            .font(DS.Font.cardTitle(16))
                            .foregroundStyle(DS.Colors.ink)
                    }
                    Text("Many 5050 LED strips run cool or slightly green on white. Tap a reference swatch below, then trim Red, Green, or Blue until the wall matches your eye.")
                        .font(.subheadline)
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
                    channelSlider("Red gain", colour: DS.Colors.red, value: Binding(
                        get: { Int((strip.calibration.red * 100).rounded()) },
                        set: { updateChannel(\.red, percent: $0) }
                    ))
                    channelSlider("Green gain", colour: DS.Colors.green, value: Binding(
                        get: { Int((strip.calibration.green * 100).rounded()) },
                        set: { updateChannel(\.green, percent: $0) }
                    ))
                    channelSlider("Blue gain", colour: DS.Colors.blue, value: Binding(
                        get: { Int((strip.calibration.blue * 100).rounded()) },
                        set: { updateChannel(\.blue, percent: $0) }
                    ))
                }
                .panel()

                Button("Reset to default (100% / 100% / 100%)", role: .destructive) {
                    strip.calibration = .identity
                    Task { await MacLink.shared.syncConfigQuietly() }
                }
                .buttonStyle(DSDestructiveButtonStyle())
                .disabled(strip.calibration.isIdentity)
            }
            .padding(20)
        }
        .background(DS.Colors.ground.ignoresSafeArea())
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
                    .frame(width: 30, height: 30)
                Text(title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(DS.Colors.ink)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(DS.Colors.well, in: RoundedRectangle(cornerRadius: DS.Radius.action, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: DS.Radius.action, style: .continuous)
                    .strokeBorder(active ? DS.Colors.green : DS.Colors.hair, lineWidth: active ? 1.5 : 1)
            }
        }
        .buttonStyle(PressStyle())
    }

    private func channelSlider(_ title: String, colour: Color, value: Binding<Int>) -> some View {
        LuminousSlider(title: title, icon: "slider.horizontal.3", fillColour: colour, range: 40...100, value: value)
    }

    private func updateChannel(_ keyPath: WritableKeyPath<RGBCalibration, Double>, percent: Int) {
        var cal = strip.calibration
        cal[keyPath: keyPath] = Double(min(max(percent, 40), 100)) / 100.0
        strip.calibration = cal
    }
}
