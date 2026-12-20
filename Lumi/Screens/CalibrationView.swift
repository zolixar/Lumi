import SwiftUI

/// Live 3-channel white-balance tuner to neutralize green/blue casts common on 5050 RGB strips.
struct CalibrationView: View {
    @State private var strip = StripController.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Tune pure white")
                        .font(.headline)
                    Text("Many 5050 LED strips run cool or slightly green on white. Tap a reference swatch below, then trim Red, Green, or Blue until the wall matches your eye.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 10) {
                        referenceButton("Pure white", rgb: Swatch.white.rgb)
                        referenceButton("Soft white", rgb: Swatch.softWhite.rgb)
                        referenceButton("Warm white", rgb: Swatch.warmWhite.rgb)
                    }
                    .padding(.top, 4)
                }
                .panel()

                VStack(spacing: 14) {
                    channelSlider("Red gain", colour: RGB(255, 65, 65).color, value: Binding(
                        get: { Int((strip.calibration.red * 100).rounded()) },
                        set: { updateChannel(\.red, percent: $0) }
                    ))
                    channelSlider("Green gain", colour: RGB(55, 220, 105).color, value: Binding(
                        get: { Int((strip.calibration.green * 100).rounded()) },
                        set: { updateChannel(\.green, percent: $0) }
                    ))
                    channelSlider("Blue gain", colour: RGB(70, 145, 255).color, value: Binding(
                        get: { Int((strip.calibration.blue * 100).rounded()) },
                        set: { updateChannel(\.blue, percent: $0) }
                    ))
                }
                .panel()

                Button("Reset to default (100% / 100% / 100%)", role: .destructive) {
                    strip.calibration = .identity
                    Task { await MacLink.shared.syncConfigQuietly() }
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity)
                .disabled(strip.calibration.isIdentity)
            }
            .padding(20)
        }
        .background(Color.skirting)
        .navigationTitle("White balance")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    Task { await MacLink.shared.syncConfigQuietly() }
                    dismiss()
                }
            }
        }
    }

    private func referenceButton(_ title: String, rgb: RGB) -> some View {
        Button {
            Lights.setColour(rgb, animated: false)
        } label: {
            VStack(spacing: 6) {
                LEDChip(colour: rgb.color, isSelected: strip.light.colour == rgb)
                    .frame(width: 30, height: 30)
                Text(title).font(.caption.weight(.medium))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(Color.skirting.opacity(0.6), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(PressStyle())
        .foregroundStyle(.white)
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
