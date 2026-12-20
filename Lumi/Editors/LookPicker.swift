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
        VStack(alignment: .leading, spacing: 20) {
            if showModeQuickPick, !presets.presets.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("From your modes")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(presets.presets) { preset in
                                let matches = preset.look.matches(look)
                                Button {
                                    withAnimation(.snappy(duration: 0.16)) { look = preset.look }
                                } label: {
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(preset.look.colours[0].color)
                                            .frame(width: 10, height: 10)
                                        Image(systemName: preset.symbol).font(.caption)
                                        Text(preset.name).font(.subheadline.weight(.medium))
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(matches ? Color.accent.opacity(0.25) : Color.panel,
                                                in: Capsule())
                                    .overlay {
                                        Capsule().strokeBorder(matches ? Color.accent : Color.panelStroke, lineWidth: 1)
                                    }
                                    .foregroundStyle(.white)
                                }
                                .buttonStyle(PressStyle())
                            }
                        }
                    }
                }
            }

            HStack(spacing: 12) {
                Picker("Light", selection: $look.mode) {
                    Text("Colour").tag(LightState.Mode.colour)
                    Text("Living").tag(LightState.Mode.scene)
                    Text("Effect").tag(LightState.Mode.effect)
                }
                .pickerStyle(.segmented)

                if look.mode == .colour {
                    ColorPicker("Exact colour", selection: Binding(
                        get: { look.colour.color },
                        set: { look.colour = RGB($0, in: environment) }
                    ), supportsOpacity: false)
                    .labelsHidden()
                }
            }

            switch look.mode {
            case .colour:
                ColourGrid(selection: look.colour) { look.colour = $0 }
                KelvinSlider(kelvin: $kelvin) { look.colour = $0 }
                PercentSlider(kind: .brightness, value: $look.brightness, tint: look.colour.color)

            case .scene:
                PercentSlider(kind: .brightness, value: $look.brightness, tint: look.scene.colours[0].color)
                PercentSlider(kind: .speed, value: $look.effectSpeed, tint: look.scene.colours.last?.color ?? .accent)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(AmbientScene.allCases) { scene in
                        let selected = look.scene == scene
                        Button {
                            look.scene = scene
                            look.colour = scene.colours[0]
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: scene.symbol)
                                    .foregroundStyle(scene.colours[0].color)
                                    .font(.headline)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(scene.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                                    Text(scene.subtitle).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(12)
                            .background(selected ? scene.colours[0].color.opacity(0.22) : Color.panel,
                                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(selected ? scene.colours[0].color : Color.panelStroke, lineWidth: selected ? 1.8 : 1)
                            }
                            .foregroundStyle(.white)
                        }
                        .buttonStyle(PressStyle())
                    }
                }

            case .effect:
                PercentSlider(kind: .brightness, value: $look.brightness, tint: look.effect.colours[0].color)
                PercentSlider(kind: .speed, value: $look.effectSpeed)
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
            VStack(spacing: 20) {
                LookSample(look, ledCount: 7)
                    .frame(height: 112)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(.white.opacity(0.14), lineWidth: 1)
                    }
                LookPicker(look: $look, showModeQuickPick: true)
                TryButton(look: look)
            }
            .padding(20)
        }
        .background(Color.skirting)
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
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
        }
        .buttonStyle(.bordered)
        .tint(.accent)
        .disabled(!Lights.canChange)
    }
}
