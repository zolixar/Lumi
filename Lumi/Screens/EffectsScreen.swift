import SwiftUI

struct EffectsScreen: View {
    enum SectionTab: String, CaseIterable {
        case living = "Living Light"
        case hardware = "Strip Effects"
    }

    @State private var strip = StripController.shared
    @State private var tab: SectionTab = .living
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    private var effectSelection: UInt8? {
        (strip.link == .connected || Lights.isRelayingViaMac) && strip.light.isOn && strip.light.mode == .effect
            ? strip.light.effectCode : nil
    }

    private var sceneSelection: AmbientScene? {
        (strip.link == .connected || Lights.isRelayingViaMac) && strip.light.isOn && strip.light.mode == .scene
            ? strip.light.scene : nil
    }

    /// The colour of what is playing. Grey while nothing is.
    private var lightColour: Color? {
        if let scene = sceneSelection { return scene.colours[0].color }
        if effectSelection != nil { return strip.light.effect.colours[0].color }
        return nil
    }

    private var isAnimatingActive: Bool {
        sceneSelection != nil || effectSelection != nil
    }

    var body: some View {
        RoomScreen(title: "Effects") {
            VStack(spacing: 0) {
                SegmentedControl(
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
                            .opacity(Lights.canChange ? 1 : 0.6)
                            .padding(20)
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) { dock }
            }
        }
        .onAppear {
            if strip.light.mode == .effect { tab = .hardware }
        }
    }

    /// Floats over the scenes, so the light can be tuned while they scroll.
    private var dock: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(dockTitle)
                    .textRole(.heading)
                    .foregroundStyle(DS.Colors.ink)
                Spacer()
                if isAnimatingActive {
                    StatusLabel(text: "Active", isActive: true)
                }
            }
            PercentSlider(
                kind: .brightness,
                value: Binding(get: { strip.light.brightness }, set: { Lights.setBrightness($0) }),
                light: lightColour
            )
            PercentSlider(
                kind: .speed,
                value: Binding(get: { strip.light.effectSpeed }, set: { Lights.setEffectSpeed($0) })
            )
        }
        .disabled(!Lights.canChange)
        .opacity(Lights.canChange ? 1 : 0.6)
        // It covers what is behind it, so its text stops growing before the scenes are out of sight.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(16)
        .glass(in: RoundedRectangle(cornerRadius: DS.Radius.bar, style: .continuous), carriesText: true)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private var dockTitle: String {
        if let scene = sceneSelection { return scene.name }
        if effectSelection != nil { return strip.light.effect.name }
        return "Brightness & speed"
    }

    private var livingLightGrid: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Organic, software-streamed scenes that gently animate your strip beyond its built-in patterns.")
                .textRole(.caption)
                .foregroundStyle(DS.Colors.inkMuted)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: 14) {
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
    @ScaledMetric(relativeTo: .footnote) private var height: CGFloat = 136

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
                    Text(scene.name).lineLimit(1).minimumScaleFactor(0.8)
                }
                .textRole(.heading)
                .foregroundStyle(DS.Colors.ink)
                Text(scene.subtitle)
                    .textRole(.caption)
                    .foregroundStyle(DS.Colors.inkMutedOnGlass)
                    .multilineTextAlignment(.leading)
            }
            .padding(12)
        }
        .overlay(alignment: .topTrailing) {
            if isSelected {
                OnBadge()
                    .padding(.top, 28)
                    .padding(.trailing, 10)
            }
        }
        .frame(height: height)
        .overlay {
            if isDimmed { DS.Wall.shade.opacity(0.4) }
        }
        .saturation(isDimmed ? 0.45 : 1)
        .onLitWall()
        .pictureTile(isChosen: isSelected)
    }
}
