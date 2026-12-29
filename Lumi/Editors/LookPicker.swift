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
                    DSEyebrow(title: "From your modes")
                        .padding(.horizontal, 2)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(presets.presets) { preset in
                                let matches = preset.look.matches(look)
                                Button {
                                    withAnimation(DS.Motion.standard) { look = preset.look }
                                } label: {
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(preset.look.colours[0].color)
                                            .frame(width: 9, height: 9)
                                        Image(systemName: preset.symbol)
                                            .font(.system(size: 11.5, weight: .semibold))
                                        Text(preset.name)
                                            .font(DS.Font.rowLabel(13.5))
                                    }
                                    .foregroundStyle(matches ? DS.Colors.greenLift : DS.Colors.ink)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(matches ? DS.Colors.greenTint : DS.Colors.raised, in: Capsule())
                                    .overlay {
                                        Capsule().strokeBorder(matches ? DS.Colors.green : DS.Colors.hair, lineWidth: 1)
                                    }
                                }
                                .buttonStyle(PressStyle())
                            }
                        }
                    }
                }
            }

            HStack(spacing: 10) {
                DSPillSegmentedControl(
                    options: [
                        .init(value: LightState.Mode.colour, title: "Colour"),
                        .init(value: LightState.Mode.scene, title: "Living"),
                        .init(value: LightState.Mode.effect, title: "Effect"),
                    ],
                    selection: $look.mode,
                    compact: true
                )

                if look.mode == .colour {
                    ColorPicker("Exact colour", selection: Binding(
                        get: { look.colour.color },
                        set: { look.colour = RGB($0, in: environment) }
                    ), supportsOpacity: false)
                    .labelsHidden()
                    .padding(6)
                    .background(DS.Colors.raised, in: Circle())
                    .overlay(Circle().strokeBorder(DS.Colors.hair, lineWidth: 1))
                }
            }

            switch look.mode {
            case .colour:
                VStack(spacing: 16) {
                    ColourGrid(selection: look.colour) { look.colour = $0 }
                    KelvinSlider(kelvin: $kelvin) { look.colour = $0 }
                    PercentSlider(kind: .brightness, value: $look.brightness, tint: look.colour.color)
                }
                .panel()

            case .scene:
                VStack(spacing: 10) {
                    PercentSlider(kind: .brightness, value: $look.brightness, tint: look.scene.colours[0].color)
                    PercentSlider(kind: .speed, value: $look.effectSpeed, tint: look.scene.colours.last?.color ?? DS.Colors.indigo)
                }
                .panel()

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(AmbientScene.allCases) { scene in
                        let selected = look.scene == scene
                        Button {
                            withAnimation(DS.Motion.standard) {
                                look.scene = scene
                                look.colour = scene.colours[0]
                            }
                        } label: {
                            HStack(spacing: 9) {
                                TintedIconTile(
                                    systemName: scene.symbol,
                                    color: scene.colours[0].color,
                                    size: 30,
                                    iconSize: 14,
                                    cornerRadius: 9
                                )
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(scene.name)
                                        .font(DS.Font.rowLabel(13.5))
                                        .foregroundStyle(DS.Colors.ink)
                                        .lineLimit(1)
                                    Text(scene.subtitle)
                                        .font(.caption2)
                                        .foregroundStyle(DS.Colors.inkMuted)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(11)
                            .topLitCard(radius: 16, highlighted: selected)
                        }
                        .buttonStyle(PressStyle())
                    }
                }

            case .effect:
                VStack(spacing: 10) {
                    PercentSlider(kind: .brightness, value: $look.brightness, tint: look.effect.colours[0].color)
                    PercentSlider(kind: .speed, value: $look.effectSpeed, tint: DS.Colors.indigo)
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

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                LookSample(look, ledCount: 7)
                    .frame(height: 112)
                    .clipShape(RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous))
                    .liquidGlassRim(radius: DS.Radius.card, intensity: 0.75)

                LookPicker(look: $look, showModeQuickPick: true)
                TryButton(look: look)
            }
            .padding(20)
        }
        .background(DS.Colors.ground.ignoresSafeArea())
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
        .buttonStyle(DSRecessedButtonStyle())
        .disabled(!Lights.canChange)
    }
}
