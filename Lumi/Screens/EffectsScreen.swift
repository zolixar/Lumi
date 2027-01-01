import SwiftUI

struct EffectsScreen: View {
    enum SectionTab: String, CaseIterable {
        case living = "Living Light"
        case hardware = "Strip Effects"
    }

    @State private var strip = StripController.shared
    @State private var tab: SectionTab = .living
    @State private var isTuning = false
    @Environment(Router.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    private var isReachable: Bool { strip.link == .connected || Lights.isRelayingViaMac }

    private var effectSelection: UInt8? {
        isReachable && strip.light.isOn && strip.light.mode == .effect ? strip.light.effectCode : nil
    }

    private var sceneSelection: AmbientScene? {
        isReachable && strip.light.isOn && strip.light.mode == .scene ? strip.light.scene : nil
    }

    /// The colour of what is playing. Grey while nothing is.
    private var lightColour: Color? {
        if let scene = sceneSelection { return scene.colours[0].color }
        if effectSelection != nil { return strip.light.effect.colours[0].color }
        return nil
    }

    var body: some View {
        RoomScreen(title: "Effects") {
            ScrollView {
                Group {
                    if tab == .living {
                        livingLightGrid
                    } else {
                        EffectList(selection: effectSelection) { effect in Lights.setEffect(effect) }
                            .opacity(Lights.canChange ? 1 : 0.6)
                    }
                }
                .disabled(!Lights.canChange)
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 16)
            }
            .safeAreaBar(edge: .top, spacing: 0) {
                SegmentedControl(
                    options: [
                        .init(value: SectionTab.living, title: "Living Light", icon: "sparkles"),
                        .init(value: SectionTab.hardware, title: "Strip Effects", icon: "waveform.path"),
                    ],
                    selection: $tab
                )
                .padding(.horizontal, 20)
                .padding(.top, 6)
                .padding(.bottom, 10)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                controls
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { router.effectsBarHeight = $0 }
                    .padding(.bottom, TabDock.gap + TabDock.height + TabDock.spacing)
            }
        }
        .onAppear {
            if strip.light.mode == .effect { tab = .hardware }
        }
    }

    /// One line over the scenes. A tap opens the sliders, another puts them away.
    private var controls: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(reduceMotion ? DS.Motion.fade : DS.Motion.slide) { isTuning.toggle() }
            } label: {
                HStack(spacing: 10) {
                    LightDot(colour: lightColour ?? DS.Colors.control, size: 14)
                    Text(playing)
                        .textRole(.secondary, weight: .medium)
                        .foregroundStyle(DS.Colors.ink)
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    if !isTuning, !typeSize.isAccessibilitySize {
                        HStack(spacing: 4) {
                            Image(systemName: "sun.max.fill")
                            Text("\(strip.light.brightness)%")
                            Image(systemName: "hare.fill").padding(.leading, 6)
                            Text("\(strip.light.effectSpeed)%")
                        }
                        .textRole(.caption, weight: .medium)
                        .monospacedDigit()
                        .foregroundStyle(DS.Colors.inkMutedOnGlass)
                        .fixedSize()
                        .transition(.opacity)
                    }
                    Image(systemName: "chevron.up")
                        .font(.system(.footnote, weight: .semibold))
                        .foregroundStyle(DS.Colors.inkMutedOnGlass)
                        .rotationEffect(.degrees(isTuning ? 180 : 0))
                }
                .padding(.horizontal, 18)
                .frame(minHeight: 50)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("Brightness and speed")
            .accessibilityValue("\(playing), brightness \(strip.light.brightness) percent, speed \(strip.light.effectSpeed) percent")
            .accessibilityHint(isTuning ? "Hides the sliders" : "Shows the sliders")

            if isTuning {
                VStack(spacing: 8) {
                    PercentSlider(kind: .brightness,
                                  value: Binding(get: { strip.light.brightness }, set: { Lights.setBrightness($0) }), light: lightColour)
                    PercentSlider(kind: .speed,
                                  value: Binding(get: { strip.light.effectSpeed }, set: { Lights.setEffectSpeed($0) }))
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
                .transition(.opacity)
            }
        }
        .disabled(!Lights.canChange)
        // It covers what is behind it, so its text stops growing before the scenes are out of sight.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .glass(in: RoundedRectangle(cornerRadius: isTuning ? DS.Radius.nav : 25, style: .continuous), backing: DS.Colors.paper.opacity(0.5))
        .frame(maxWidth: 440)
        .padding(.horizontal, 16)
    }

    private var playing: String {
        if let scene = sceneSelection { return scene.name }
        if effectSelection != nil { return strip.light.effect.shortName }
        return "Nothing playing"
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
                        LivingSceneCard(scene: scene, isSelected: isSelected, isDimmed: !Lights.canChange)
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("\(scene.name), \(scene.subtitle)")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }
}

/// Only the scene that is on moves. The others show all their colours at once and stand still.
private struct LivingSceneCard: View {
    var scene: AmbientScene
    var isSelected: Bool
    var isDimmed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .footnote) private var height: CGFloat = 140

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if isSelected, !reduceMotion {
                TimelineView(.animation(minimumInterval: 1 / 12)) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    let colours = [0, 0.9, 1.8, 0.9].map { scene.sample(at: t + $0, speed: 50).colour }
                    LookSample(colours: colours, ledCount: 4)
                }
            } else {
                LookSample(colours: scene.colours, ledCount: 4)
                    .overlay {
                        LinearGradient(colors: scene.colours.map { $0.color.opacity(0.34) }, startPoint: .topLeading, endPoint: .bottomTrailing)
                            .blendMode(.screen)
                            .padding(.top, 24)
                            .mask(LinearGradient(colors: [DS.Wall.shade, DS.Wall.shade.opacity(0)], startPoint: .top, endPoint: .bottom))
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
        .overlay(alignment: .topLeading) {
            if isSelected {
                OnBadge()
                    .padding(.top, 30)
                    .padding(.leading, 10)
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
