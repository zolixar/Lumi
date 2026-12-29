import SwiftUI

struct EffectsScreen: View {
    enum SectionTab: String, CaseIterable {
        case living = "Living Light"
        case hardware = "Strip Effects"
    }

    @State private var strip = StripController.shared
    @State private var tab: SectionTab = .living
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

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
        return DS.Colors.green
    }

    private var isAnimatingActive: Bool {
        sceneSelection != nil || effectSelection != nil
    }

    var body: some View {
        RoomScreen(title: "Effects") {
            VStack(spacing: 0) {
                DSPillSegmentedControl(
                    options: [
                        .init(value: SectionTab.living, title: "Living Light", icon: "sparkles"),
                        .init(value: SectionTab.hardware, title: "Strip Effects", icon: "waveform.path"),
                    ],
                    selection: $tab
                )
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 6)

                ScrollView {
                    if tab == .living {
                        livingLightGrid
                            .disabled(!Lights.canChange)
                            .padding(20)
                    } else {
                        EffectList(selection: effectSelection) { effect in Lights.setEffect(effect) }
                            .disabled(!Lights.canChange)
                            .opacity(Lights.canChange ? 1 : 0.58)
                            .padding(20)
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(dockTitle)
                                .font(DS.Font.cardTitle(15))
                                .foregroundStyle(DS.Colors.ink)
                            Spacer()
                            if isAnimatingActive {
                                DSPillBadge(text: "ACTIVE", tone: .green)
                            }
                        }
                        PercentSlider(
                            kind: .brightness,
                            value: Binding(get: { strip.light.brightness }, set: { Lights.setBrightness($0) }),
                            tint: activeTint
                        )
                        PercentSlider(
                            kind: .speed,
                            value: Binding(get: { strip.light.effectSpeed }, set: { Lights.setEffectSpeed($0) }),
                            tint: DS.Colors.indigo
                        )
                    }
                    .disabled(!Lights.canChange)
                    .opacity(Lights.canChange ? 1 : 0.62)
                    .padding(16)
                    .topLitCard(radius: DS.Radius.card, highlighted: isAnimatingActive)
                    .shadow(
                        color: scheme == .dark ? .black.opacity(0.40) : Color(hex: 0x14161C, opacity: 0.14),
                        radius: 16,
                        y: 6
                    )
                    .padding(.horizontal, 14)
                    .padding(.bottom, 8)
                    .padding(.top, 6)
                    .background(
                        LinearGradient(
                            colors: [.clear, DS.Colors.ground.opacity(0.92), DS.Colors.ground],
                            startPoint: .top,
                            endPoint: .bottom
                        )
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
        return "Brightness & speed"
    }

    private var livingLightGrid: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Organic, software-streamed scenes that gently animate your strip beyond its built-in patterns.")
                .font(.footnote)
                .foregroundStyle(DS.Colors.inkMuted)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible())], spacing: 14) {
                ForEach(AmbientScene.allCases) { scene in
                    let isSelected = sceneSelection == scene
                    Button { Lights.setScene(scene) } label: {
                        LivingSceneCard(scene: scene, isSelected: isSelected, reduceMotion: reduceMotion, isDimmed: !Lights.canChange)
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
    var isDimmed: Bool = false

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
                        .font(.system(size: 13.5, weight: .semibold))
                    Text(scene.name)
                        .font(DS.Font.cardTitle(15))
                        .lineLimit(1)
                }
                Text(scene.subtitle)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.80))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.65), radius: 4)
            .padding(12)
        }
        .overlay(alignment: .topTrailing) {
            if isSelected {
                HStack(spacing: 4) {
                    Circle().fill(DS.Colors.green).frame(width: 6, height: 6)
                    Text("ON")
                        .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                        .tracking(0.6)
                }
                .foregroundStyle(DS.Colors.greenLift)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Color(hex: 0x151517, opacity: 0.78), in: Capsule())
                .overlay(Capsule().strokeBorder(DS.Colors.green.opacity(0.45), lineWidth: 1))
                .padding(.top, 28)
                .padding(.trailing, 10)
            }
        }
        .frame(height: 136)
        .overlay {
            if isDimmed {
                Color(hex: 0x151517, opacity: 0.44)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.well, style: .continuous))
        .saturation(isDimmed ? 0.45 : 1)
        .liquidGlassRim(radius: DS.Radius.well, intensity: isSelected ? 0.45 : 0.75)
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: DS.Radius.well, style: .continuous)
                    .strokeBorder(DS.Colors.green, lineWidth: 2)
                    .shadow(color: DS.Colors.green.opacity(0.45), radius: 8)
            }
        }
    }
}
