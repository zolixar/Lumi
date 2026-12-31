import SwiftUI

/// Chooses a colour (with Kelvin warmth), a Living Light organic scene, or a built-in strip effect.
/// Optionally offers a one-tap strip of saved Modes at the top (handy inside Automations).
struct LookPicker: View {
    @Binding var look: Look
    var showModeQuickPick: Bool = false

    @State private var presets = PresetStore.shared
    @State private var kelvin: Double = 3200
    @Environment(\.self) private var environment

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if showModeQuickPick, !presets.presets.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    GroupLabel(title: "From your modes")
                        .padding(.horizontal, 2)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(presets.presets) { preset in
                                let matches = preset.look.matches(look)
                                Button {
                                    look = preset.look
                                } label: {
                                    HStack(spacing: 6) {
                                        LightDot(colour: preset.look.colours[0].color)
                                        Image(systemName: preset.symbol)
                                        Text(preset.name)
                                    }
                                }
                                .buttonStyle(ChoiceButtonStyle(isChosen: matches))
                            }
                        }
                    }
                }
            }

            HStack(spacing: 10) {
                SegmentedControl(
                    options: [
                        .init(value: LightState.Mode.colour, title: "Colour"),
                        .init(value: LightState.Mode.scene, title: "Living"),
                        .init(value: LightState.Mode.effect, title: "Effect"),
                    ],
                    selection: $look.mode
                )

                if look.mode == .colour {
                    ColorPicker("Exact colour", selection: Binding(
                        get: { look.colour.color },
                        set: { look.colour = RGB($0, in: environment) }
                    ), supportsOpacity: false)
                    .labelsHidden()
                    .padding(6)
                    .background(DS.Colors.paper, in: Circle())
                    .overlay(Circle().strokeBorder(DS.Colors.edge))
                }
            }

            switch look.mode {
            case .colour:
                VStack(spacing: 16) {
                    ColourGrid(selection: look.colour) { look.colour = $0 }
                    KelvinSlider(kelvin: $kelvin) { look.colour = $0 }
                    PercentSlider(kind: .brightness, value: $look.brightness, light: look.colour.color)
                }
                .panel()

            case .scene:
                VStack(spacing: 10) {
                    PercentSlider(kind: .brightness, value: $look.brightness, light: look.scene.colours[0].color)
                    PercentSlider(kind: .speed, value: $look.effectSpeed)
                }
                .panel()

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(AmbientScene.allCases) { scene in
                        let selected = look.scene == scene
                        Button {
                            look.scene = scene
                            look.colour = scene.colours[0]
                        } label: {
                            HStack(spacing: 8) {
                                LightDot(colour: scene.colours[0].color)
                                Image(systemName: scene.symbol)
                                    .foregroundStyle(DS.Colors.ink)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(scene.name)
                                        .textRole(.secondary, weight: .medium)
                                        .foregroundStyle(DS.Colors.ink)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.7)
                                    Text(scene.subtitle)
                                        .textRole(.caption)
                                        .foregroundStyle(DS.Colors.inkMuted)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(11)
                            .paperCard()
                            .overlay {
                                RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)
                                    .strokeBorder(DS.Colors.signal, lineWidth: 2.5)
                                    .opacity(selected ? 1 : 0)
                            }
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }

            case .effect:
                VStack(spacing: 10) {
                    PercentSlider(kind: .brightness, value: $look.brightness, light: look.effect.colours[0].color)
                    PercentSlider(kind: .speed, value: $look.effectSpeed)
                }
                .panel()

                EffectList(selection: look.effectCode) { look.effectCode = $0.code }
            }
        }
    }
}

/// Edits a look on its own page, with a sample of the result and quick Mode pickers.
struct LookPage: View {
    var title: String
    @Binding var look: Look

    private var sample: LookSample {
        var sample = LookSample(look, ledCount: 7)
        sample.isLabelled = false
        return sample
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                sample
                    .frame(height: 112)
                    .pictureTile()

                LookPicker(look: $look, showModeQuickPick: true)
                TryButton(look: look)
            }
            .padding(20)
        }
        .onCanvas()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct TryButton: View {
    var look: Look

    var body: some View {
        Button {
            Lights.apply(look)
        } label: {
            Label("Try it on the strip", systemImage: "light.strip.2")
        }
        .buttonStyle(SecondaryButtonStyle(fillsWidth: true))
        .disabled(!Lights.canChange)
    }
}
