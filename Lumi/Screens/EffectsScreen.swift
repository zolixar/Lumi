import SwiftUI

struct EffectsScreen: View {
    enum SectionTab: String, CaseIterable {
        case living = "Living Light"
        case hardware = "Strip Effects"
    }

    @State private var strip = StripController.shared
    @State private var tab: SectionTab = .living
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var effectSelection: UInt8? {
        (strip.link == .connected || Lights.isRelayingViaMac) && strip.light.isOn && strip.light.mode == .effect
            ? strip.light.effectCode : nil
    }

    private var sceneSelection: AmbientScene? {
        (strip.link == .connected || Lights.isRelayingViaMac) && strip.light.isOn && strip.light.mode == .scene
            ? strip.light.scene : nil
    }

    private var activeTint: Color {
        if let scene = sceneSelection { return scene.colours[0].color }
        if effectSelection != nil { return strip.light.effect.colours[0].color }
        return .accent
    }

    var body: some View {
        RoomScreen(title: "Effects") {
            VStack(spacing: 0) {
                Picker("Type", selection: $tab) {
                    ForEach(SectionTab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 6)

                ScrollView {
                    if tab == .living {
                        livingLightGrid
                            .disabled(!Lights.canChange)
                            .opacity(Lights.canChange ? 1 : 0.45)
                            .padding(20)
                    } else {
                        EffectList(selection: effectSelection) { effect in Lights.setEffect(effect) }
                            .disabled(!Lights.canChange)
                            .opacity(Lights.canChange ? 1 : 0.45)
                            .padding(20)
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(dockTitle)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.9))
                        PercentSlider(
                            kind: .brightness,
                            value: Binding(get: { strip.light.brightness }, set: { Lights.setBrightness($0) }),
                            tint: activeTint
                        )
                        PercentSlider(
                            kind: .speed,
                            value: Binding(get: { strip.light.effectSpeed }, set: { Lights.setEffectSpeed($0) }),
                            tint: .accent
                        )
                    }
                    .disabled(!Lights.canChange)
                    .opacity(Lights.canChange ? 1 : 0.45)
                    .panel()
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                    .padding(.top, 6)
                    .background(
                        LinearGradient(colors: [.clear, Color.skirting.opacity(0.92), Color.skirting],
                                       startPoint: .top, endPoint: .bottom)
                            .ignoresSafeArea(edges: .bottom)
                    )
                }
            }
        }
        .onAppear {
            if strip.light.mode == .effect { tab = .hardware }
        }
    }

    private var dockTitle: String {
        if let scene = sceneSelection { return scene.name }
        if effectSelection != nil { return strip.light.effect.name }
        return "Brightness and speed"
    }

    private var livingLightGrid: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Organic, software-streamed scenes that gently animate your strip beyond its built-in patterns.")
                .font(.footnote)
                .foregroundStyle(.secondary)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible())], spacing: 14) {
                ForEach(AmbientScene.allCases) { scene in
                    let isSelected = sceneSelection == scene
                    Button { Lights.setScene(scene) } label: {
                        LivingSceneCard(scene: scene, isSelected: isSelected, reduceMotion: reduceMotion)
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("\(scene.name), \(scene.subtitle)")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }
}

private struct LivingSceneCard: View {
    var scene: AmbientScene
    var isSelected: Bool
    var reduceMotion: Bool

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if reduceMotion {
                LookSample(colours: scene.colours, ledCount: 4)
            } else {
                TimelineView(.animation(minimumInterval: 1 / 20)) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    let s0 = scene.sample(at: t, speed: 50)
                    let s1 = scene.sample(at: t + 0.9, speed: 50)
                    let s2 = scene.sample(at: t + 1.8, speed: 50)
                    LookSample(colours: [s0.colour, s1.colour, s2.colour, s1.colour], ledCount: 4)
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Image(systemName: scene.symbol)
                        .font(.subheadline.weight(.semibold))
                    Text(scene.name)
                        .font(.headline)
                        .lineLimit(1)
                }
                Text(scene.subtitle)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.82))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.65), radius: 4)
            .padding(12)
        }
        .frame(height: 134)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(.white.opacity(isSelected ? 0.35 : 0.1), lineWidth: 1)
        }
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(.white, lineWidth: 2.5)
                    .padding(-4)
                    .shadow(color: scene.colours[0].color.opacity(0.6), radius: 8)
            }
        }
    }
}
