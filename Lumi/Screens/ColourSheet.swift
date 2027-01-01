import SwiftUI

/// Every colour, white warmth, brightness, an exact picker, and Save as Mode.
struct ColourSheet: View {
    @State private var strip = StripController.shared
    @State private var savingPreset: Preset?
    @Environment(\.self) private var environment

    private var isLit: Bool { Lights.isShowingLight && strip.light.isOn }

    /// While an effect or scene plays, no colour is chosen.
    private var colour: RGB? { isLit && strip.light.mode == .colour ? strip.light.colour : nil }

    /// What the brightness slider dims: the colour, or the first one of the effect or scene.
    private var lightColour: Color? { isLit ? strip.light.look.colours[0].color : nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    ColourGrid(selection: colour) { Lights.setColour($0, animated: false) }
                        .panel()

                    VStack(spacing: 16) {
                        KelvinSlider(colour: colour) { Lights.setColour($0, animated: false) }
                        PercentSlider(
                            kind: .brightness,
                            value: Binding(get: { strip.light.brightness }, set: { Lights.setBrightness($0) }),
                            light: lightColour
                        )
                    }
                    .panel()

                    ExactColourRow(colour: strip.light.colour.color) { picked in
                        Lights.setColour(RGB(picked, in: environment), animated: false)
                    }

                    Button("Save as a mode") {
                        savingPreset = Preset(name: "", symbol: Preset.symbols[0], look: strip.light.look)
                    }
                    .buttonStyle(PrimaryButtonStyle(fillsWidth: true))
                    .padding(.top, 4)
                }
                .padding(20)
                .disabled(!Lights.canChange)
                .opacity(Lights.canChange ? 1 : 0.6)
            }
            .onAppCanvas()
            .navigationTitle("Colours and warmth")
            .navigationBarTitleDisplayMode(.inline)
            .doneButton()
            .sheet(item: $savingPreset) { PresetEditor(preset: $0, isNew: true) }
        }
        .presentationDetents([.height(600), .large])
    }
}

/// The system's colour picker as a row of its own.
struct ExactColourRow: View {
    var colour: Color
    var onPick: (Color) -> Void

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: "eyedropper")
            ColorPicker("Exact colour", selection: Binding(get: { colour }, set: onPick), supportsOpacity: false)
                .textRole(.row)
                .foregroundStyle(DS.Colors.ink)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .paperCard()
    }
}
