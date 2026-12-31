import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// The Cloudlight design system for Lumi (UI_DESIGN_SYSTEM.md, section 14.6). Colours are RGBA hex, the same values as its tokens.css.
// The interface is paper, cloud and charcoal. Colour belongs to the light, to data and to soft washes on cards.

// MARK: - Appearance Preference

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    /// Until someone chooses.
    static let standard = AppearanceMode.light

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: "System"
        case .dark: "Dark"
        case .light: "Light"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .dark: .dark
        case .light: .light
        }
    }
}

// MARK: - Tokens

enum DS {
    enum Colors {
        // Surfaces
        static let canvas = Color(light: 0xFFFFFFFF, dark: 0x121318FF)
        /// Behind every screen of the app, so white cards lift off it.
        static let canvasApp = Color(light: 0xF4F6FAFF, dark: 0x121318FF)
        static let paper = Color(light: 0xFFFFFFFF, dark: 0x1B1D24FF)
        static let cloud = Color(light: 0xEBF0F8FF, dark: 0x232630FF)
        static let surface = Color(light: 0xF3F6FAFF, dark: 0x262934FF)
        static let mat = Color(light: 0xE2E8F2FF, dark: 0x2C303DFF)
        static let charcoal = Color(rgba: 0x1F2025FF)
        static let night = Color(rgba: 0x131726FF)
        static let nightCard = Color(rgba: 0x1C2136FF)

        // Ink. With Increase Contrast, muted text becomes ink and lines become the control line.
        static let ink = Color(light: 0x1F2025FF, dark: 0xF4F6FAFF)
        static let inkMuted = Color(light: 0x5B5E66FF, dark: 0x9FA4B2FF, highContrast: (light: 0x1F2025FF, dark: 0xF4F6FAFF))
        /// For copy of 24 points and more only.
        static let inkBody = Color(light: 0x747679FF, dark: 0xFFFFFF99, highContrast: (light: 0x1F2025FF, dark: 0xF4F6FAFF))
        static let inkMutedOnGlass = Color(light: 0x3A3C44FF, dark: 0xD5D9E4FF, highContrast: (light: 0x1F2025FF, dark: 0xF4F6FAFF))
        static let alert = Color(light: 0xB03810FF, dark: 0xFF8A6BFF)

        // Controls
        static let signal = Color(light: 0x1F2025FF, dark: 0xEBF0F8FF)
        static let onSignal = Color(light: 0xEBF0F8FF, dark: 0x1F2025FF)
        static let tint = Color(light: 0x1F20250F, dark: 0xFFFFFF14)
        static let selection = Color(light: 0x1F20251F, dark: 0xFFFFFF21)
        static let control = Color(light: 0x797E8AFF, dark: 0x7C8291FF)
        /// The chosen part of a segmented control: paper, lifted in the dark, where plain paper would look like a hole in the track.
        static let thumb = Color(light: 0xFFFFFFFF, dark: 0x3B3F4DFF)

        // Lines
        static let hairline = Color(light: 0x1F202514, dark: 0xFFFFFF1A, highContrast: (light: 0x797E8AFF, dark: 0x7C8291FF))
        static let frame = Color(light: 0x1F20251C, dark: 0xFFFFFF24, highContrast: (light: 0x797E8AFF, dark: 0x7C8291FF))
        static let edge = Color(light: 0x1F20250F, dark: 0xFFFFFF17, highContrast: (light: 0x797E8AFF, dark: 0x7C8291FF))
        /// Cloud cards have no border, unless Increase Contrast asks for one.
        static let cloudEdge = Color(light: 0x00000000, dark: 0x00000000, highContrast: (light: 0x797E8AFF, dark: 0x7C8291FF))

        // Signals, for data, status and soft washes only. Each has a text twin that can be read on paper and cloud.
        static let sigRecovery = Color(rgba: 0x31CE01FF)
        static let sigRecoveryText = Color(light: 0x1C7D00FF, dark: 0x5CE034FF)
        static let sigStrain = Color(rgba: 0xF46C41FF)
        static let sigStrainText = Color(light: 0xB03810FF, dark: 0xFF8A6BFF)
        static let sigCoral = Color(rgba: 0xFFAB94FF)
        static let sigSleep = Color(rgba: 0x415EEEFF)
        static let sigSleepText = Color(light: 0x324FD9FF, dark: 0x8AA0FFFF)
        static let sigAI = Color(rgba: 0xB9A6FFFF)
        static let sigAIText = Color(light: 0x5D42C7FF, dark: 0xC7B8FFFF)
        static let sigRecords = Color(rgba: 0x83E3DEFF)
        static let sigRecordsText = Color(light: 0x0F7670FF, dark: 0x83E3DEFF)
        static let sigStress = Color(rgba: 0x7DDCFFFF)
        static let sigStressText = Color(light: 0x0B6B94FF, dark: 0x7DDCFFFF)
        static let sigCycle = Color(rgba: 0xFF96C2FF)
        static let sigCycleText = Color(light: 0xB02664FF, dark: 0xFF96C2FF)
        static let sigGold = Color(rgba: 0xFFCA00FF)
        static let sigGoldText = Color(light: 0x856400FF, dark: 0xFFD84DFF)
        static let sigMint = Color(rgba: 0x3FFFC2FF)

        /// The icon of a control that is on. Control Centre puts it on white, in light and dark.
        static let onControlCentre = Color(rgba: 0x1F2025FF)

        // The label on a slider filled with the colour of the light. One of the two always reaches 4.5:1.
        static let onPaleLight = Color(rgba: 0x000000FF)
        static let onDeepLight = Color(rgba: 0xFFFFFFFF)
    }

    enum Gradients {
        static let heroSky = LinearGradient(
            colors: [Color(light: 0xD2E5FFFF, dark: 0x1A2645FF), Color(light: 0xFFF9EEFF, dark: 0x121318FF)],
            startPoint: .top, endPoint: .bottom
        )

        static let night = LinearGradient(colors: [Wall.top, Wall.bottom], startPoint: .top, endPoint: .bottom)

        static func flat(_ color: Color) -> LinearGradient { LinearGradient(colors: [color], startPoint: .top, endPoint: .bottom) }

        /// A soft colour rising from the lower edge of a cloud card. The words above stay on plain cloud.
        static func bentoWash(_ signal: Color) -> LinearGradient {
            LinearGradient(
                stops: [
                    .init(color: signal.opacity(0), location: 0.42),
                    .init(color: signal.opacity(0.20), location: 0.88),
                    .init(color: signal.opacity(0.40), location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
        }
    }

    /// The wall behind the strip. It is a picture of light in a dark room, so it is the same night indigo in both themes.
    /// What lies on it uses the dark values of `Colors`, see `onLitWall()`.
    enum Wall {
        static let top = Color(rgba: 0x1B2240FF)
        static let bottom = Color(rgba: 0x131726FF)
        static let tape = Color(rgba: 0xE4E3DCFF)
        static let copper = Color(rgba: 0xC0844AFF)
        static let housing = Color(rgba: 0xFFFFFFFF)
        static let unlitLens = Color(rgba: 0x8F8F8FFF)
        static let gleam = Color(rgba: 0xFFFFFFFF)
        static let shade = Color(rgba: 0x000000FF)
    }

    enum Radius {
        static let tile: CGFloat = 8
        static let row: CGFloat = 12
        static let media: CGFloat = 18
        static let card: CGFloat = 24
        static let nav: CGFloat = 32
    }

    enum Motion {
        /// Presses, and anything that answers a touch.
        static let press = Animation.timingCurve(0.23, 1, 0.32, 1, duration: 0.16)
        /// A selection sliding to its new place.
        static let slide = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.30)
        static let ring = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.52)
        /// Used instead of the others with Reduce Motion.
        static let fade = Animation.easeOut(duration: 0.18)
    }
}

// MARK: - Type

/// The system font at Dynamic Type sizes. Titles are set tighter.
enum TextRole {
    case hero, metric, title, heading, row, body, secondary, caption

    var font: Font {
        switch self {
        // The weight is set apart from the style, because widgets drop it from `.system(_:weight:)`.
        case .hero: .largeTitle.weight(.semibold)
        // A large number, such as a time or a countdown.
        case .metric: .title.weight(.semibold).monospacedDigit()
        case .title: .title2.weight(.semibold)
        case .heading: .headline.weight(.semibold)
        case .row: .body.weight(.medium)
        case .body: .body
        case .secondary: .subheadline
        case .caption: .footnote
        }
    }

    var tracking: CGFloat {
        switch self {
        case .hero: -0.9
        case .metric: -0.6
        case .title: -0.4
        case .heading: -0.2
        default: 0
        }
    }
}

extension View {
    func textRole(_ role: TextRole, weight: Font.Weight? = nil) -> some View {
        font(weight.map { role.font.weight($0) } ?? role.font).tracking(role.tracking)
    }
}

/// The name above a group of rows, or of a group inside a card.
struct GroupLabel: View {
    var title: String

    var body: some View {
        Text(title)
            .textRole(.caption, weight: .semibold)
            .foregroundStyle(DS.Colors.inkMuted)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Surfaces

private struct Glass<S: InsettableShape>: ViewModifier {
    let shape: S
    let interactive: Bool
    let backing: Color?

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26, macOS 26, *) {
            // Clear glass can't carry text over a bright light, so a panel has a layer of its own colour in it.
            content.glassEffect(.regular.tint(backing).interactive(interactive), in: shape)
        } else {
            // The shadow belongs to the glass. On `content` it would also fall from the words.
            content
                .background { shape.fill(.regularMaterial).shadow(color: DS.Wall.shade.opacity(0.14), radius: 12, y: 4) }
                .overlay(shape.strokeBorder(DS.Wall.gleam.opacity(0.36), lineWidth: 0.5))
        }
    }
}

private struct CloudCard: ViewModifier {
    let wash: Color?
    let radius: CGFloat
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background {
                shape.fill(DS.Colors.cloud)
                if let wash, !reduceTransparency, contrast == .standard { shape.fill(DS.Gradients.bentoWash(wash)) }
            }
            .overlay(shape.strokeBorder(DS.Colors.cloudEdge))
    }
}

extension View {
    /// For what floats: the dock, round buttons and labels over the light. Never behind a list or a page of text.
    func glass<S: InsettableShape>(in shape: S, interactive: Bool = false, backing: Color? = nil) -> some View {
        modifier(Glass(shape: shape, interactive: interactive, backing: backing))
    }

    /// For what is read or set: a sheet of paper lifted off the canvas.
    func paperCard(radius: CGFloat = DS.Radius.media) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background { shape.fill(DS.Colors.paper).shadow(color: DS.Colors.charcoal.opacity(0.07), radius: 10, y: 4) }
            .overlay(shape.strokeBorder(DS.Colors.edge, lineWidth: 0.5))
    }

    /// A quiet tile without a border or shadow, with an optional soft colour at its lower edge.
    func cloudCard(wash: Color? = nil, radius: CGFloat = DS.Radius.card) -> some View {
        modifier(CloudCard(wash: wash, radius: radius))
    }

    /// A list, form or page on the canvas instead of the system's background.
    func onAppCanvas() -> some View {
        scrollContentBackground(.hidden).background(DS.Colors.canvasApp)
    }

    /// A frosted label on the lit wall, which can be bright and dark at once.
    func wallChip() -> some View {
        lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .glass(in: Capsule(), backing: DS.Colors.night.opacity(0.62))
    }

    /// Text and controls on the lit wall. The wall is dark in both themes, so they always use the dark values.
    func onLitWall() -> some View { environment(\.colorScheme, .dark) }
}

/// Marks the chosen one of several pictures: it draws back a little, inside a ring.
private struct ChosenRing: ViewModifier {
    let isChosen: Bool
    let radius: CGFloat
    private let gap: CGFloat = 5

    func body(content: Content) -> some View {
        let inset = isChosen ? gap : 0
        let inner = RoundedRectangle(cornerRadius: max(radius - inset, 4), style: .continuous)
        content
            .clipShape(inner)
            .overlay(inner.strokeBorder(DS.Colors.edge))
            .padding(inset)
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(DS.Colors.signal, lineWidth: 2.5)
                    .opacity(isChosen ? 1 : 0)
            }
            .motion(DS.Motion.press, value: isChosen)
    }
}

extension View {
    func pictureTile(radius: CGFloat = DS.Radius.media, isChosen: Bool = false) -> some View {
        modifier(ChosenRing(isChosen: isChosen, radius: radius))
    }
}

// MARK: - Motion

private struct Motion<V: Equatable>: ViewModifier {
    let animation: Animation
    let value: V
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View { content.animation(reduceMotion ? nil : animation, value: value) }
}

extension View {
    /// Animates a change that moves something. With Reduce Motion it happens at once.
    func motion(_ animation: Animation, value: some Equatable) -> some View {
        modifier(Motion(animation: animation, value: value))
    }
}

// MARK: - Buttons

enum CapsuleSize {
    case regular
    /// Inside a card. It looks small but can be touched in 44 points.
    case compact
}

/// One per screen: the filled capsule.
struct PrimaryButtonStyle: ButtonStyle {
    var size = CapsuleSize.regular
    var fillsWidth = false

    func makeBody(configuration: Configuration) -> some View {
        Capsuled(configuration: configuration, label: DS.Colors.onSignal, fill: DS.Colors.signal,
                 hover: DS.Colors.signal.mix(with: DS.Colors.control, by: 0.18), size: size, fillsWidth: fillsWidth)
    }
}

/// Everything beside it.
struct SecondaryButtonStyle: ButtonStyle {
    var size = CapsuleSize.regular
    var fillsWidth = false
    /// For what can't be undone.
    var isDestructive = false

    func makeBody(configuration: Configuration) -> some View {
        Capsuled(configuration: configuration, label: isDestructive ? DS.Colors.alert : DS.Colors.ink, fill: DS.Colors.tint,
                 hover: DS.Colors.selection, size: size, fillsWidth: fillsWidth)
    }
}

private struct Capsuled: View {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false
    let configuration: ButtonStyleConfiguration
    let label: Color
    let fill: Color
    let hover: Color
    let size: CapsuleSize
    let fillsWidth: Bool

    #if os(macOS)
    private var height: CGFloat { size == .regular ? 32 : 28 }
    private let reach: CGFloat = 0
    #else
    private var height: CGFloat { size == .regular ? 44 : 32 }
    private var reach: CGFloat { size == .regular ? 0 : 6 }
    #endif

    var body: some View {
        configuration.label
            .font((size == .regular ? Font.body : .subheadline).weight(.medium))
            .foregroundStyle(label)
            .padding(.horizontal, size == .regular ? 20 : 14)
            .padding(.vertical, 4)
            .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: height)
            .background(isHovered && isEnabled ? hover : fill, in: Capsule())
            .contentShape(Rectangle().inset(by: -reach))
            .opacity(!isEnabled ? 0.5 : configuration.isPressed && reduceMotion ? 0.82 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(DS.Motion.press, value: configuration.isPressed)
            .animation(.easeOut(duration: 0.15), value: isHovered)
            .onHover { isHovered = $0 }
    }
}

/// One of several choices. The chosen one has a ring.
struct ChoiceButtonStyle: ButtonStyle {
    var isChosen: Bool
    var fillsWidth = false

    func makeBody(configuration: Configuration) -> some View {
        Choice(configuration: configuration, isChosen: isChosen, fillsWidth: fillsWidth)
    }

    private struct Choice: View {
        let configuration: Configuration
        let isChosen: Bool
        let fillsWidth: Bool
        @State private var isHovered = false
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        #if os(macOS)
        private let height: CGFloat = 32, ring: CGFloat = 2
        private let font = Font.system(.body, weight: .medium)
        #else
        private let height: CGFloat = 44, ring: CGFloat = 2.5
        private let font = Font.system(.subheadline, weight: .medium)
        #endif

        var body: some View {
            configuration.label
                .font(font)
                .foregroundStyle(DS.Colors.ink)
                .padding(.horizontal, 13)
                .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: height, alignment: .leading)
                .background(isChosen || isHovered ? DS.Colors.selection : DS.Colors.tint, in: Capsule())
                .overlay(Capsule().strokeBorder(DS.Colors.signal, lineWidth: ring).opacity(isChosen ? 1 : 0))
                .contentShape(Capsule())
                .opacity(configuration.isPressed && reduceMotion ? 0.8 : 1)
                .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
                .animation(DS.Motion.press, value: configuration.isPressed)
                .animation(.easeOut(duration: 0.15), value: isHovered)
                .onHover { isHovered = $0 }
                .accessibilityAddTraits(isChosen ? .isSelected : [])
        }
    }
}

/// For cards, tiles and rows that bring their own look: they only give way when pressed.
struct PressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed && reduceMotion ? 0.8 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(DS.Motion.press, value: configuration.isPressed)
    }
}

/// A round glass button with an icon, at the end of a screen's title.
struct CircleIconButton: View {
    var systemName: String
    var accessibilityLabel: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(DS.Colors.ink)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
                .glass(in: Circle(), interactive: true)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(accessibilityLabel)
    }
}

// MARK: - Switch

/// The system switch keeps a white knob, which disappears on a white track in the dark. This one swaps both.
/// It is a button, so the keyboard reaches it on the Mac.
struct InkToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: { InkSwitchRow(configuration: configuration) }
            .buttonStyle(.plain)
            .accessibilityRepresentation {
                Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch)
            }
    }
}

private struct InkSwitchRow: View {
    let configuration: ToggleStyleConfiguration
    @Environment(\.labelsVisibility) private var labelsVisibility
    @Environment(\.isEnabled) private var isEnabled

    #if os(macOS)
    private let track = CGSize(width: 44, height: 26)
    #else
    private let track = CGSize(width: 51, height: 31)
    #endif

    var body: some View {
        HStack(spacing: 12) {
            if labelsVisibility != .hidden {
                configuration.label.frame(maxWidth: .infinity, alignment: .leading)
            }
            Capsule()
                .fill(configuration.isOn ? DS.Colors.signal : DS.Colors.control)
                .frame(width: track.width, height: track.height)
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Circle().fill(DS.Colors.onSignal).padding(3)
                }
                .motion(DS.Motion.press, value: configuration.isOn)
                .opacity(isEnabled ? 1 : 0.6)
        }
        .contentShape(Rectangle().inset(by: -7))
    }
}

// MARK: - Segmented Control

/// Two to four views of the same thing. The chosen part slides.
struct SegmentedControl<Selection: Hashable>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Namespace private var space

    struct Option: Identifiable {
        let value: Selection
        let title: String
        var icon: String? = nil
        var id: Selection { value }
    }

    var options: [Option]
    @Binding var selection: Selection

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let isChosen = selection == option.value
                Button {
                    withAnimation(reduceMotion ? nil : DS.Motion.slide) { selection = option.value }
                } label: {
                    HStack(spacing: 6) {
                        // Very large words need the whole width.
                        if let icon = option.icon, !typeSize.isAccessibilitySize {
                            Image(systemName: icon).accessibilityHidden(true)
                        }
                        Text(option.title)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .font(Self.font)
                    .foregroundStyle(isChosen ? DS.Colors.ink : DS.Colors.inkMuted)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .frame(maxWidth: .infinity, minHeight: Self.height)
                    .background {
                        if isChosen {
                            Capsule()
                                .fill(DS.Colors.thumb)
                                .shadow(color: DS.Colors.charcoal.opacity(0.14), radius: 2, y: 1)
                                .matchedGeometryEffect(id: "chosen", in: space)
                        }
                    }
                    .contentShape(Rectangle().inset(by: -4))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
        .padding(3)
        .background(DS.Colors.tint, in: Capsule())
    }

    #if os(macOS)
    private static var height: CGFloat { 26 }
    private static var font: Font { .system(.body, weight: .medium) }
    #else
    private static var height: CGFloat { 38 }
    private static var font: Font { .system(.subheadline, weight: .medium) }
    #endif
}

// MARK: - Fields

private struct Field: ViewModifier {
    @FocusState private var isFocused: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: DS.Radius.row, style: .continuous)
        content
            .textFieldStyle(.plain)
            .foregroundStyle(DS.Colors.ink)
            .focused($isFocused)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(minHeight: 44)
            .background(DS.Colors.surface, in: shape)
            .overlay(shape.strokeBorder(isFocused ? DS.Colors.ink : DS.Colors.control))
            .overlay {
                RoundedRectangle(cornerRadius: DS.Radius.row + 4, style: .continuous)
                    .strokeBorder(DS.Colors.ink.opacity(0.2), lineWidth: 4)
                    .padding(-4)
                    .opacity(isFocused ? 1 : 0)
            }
    }
}

extension View {
    func field() -> some View { modifier(Field()) }
}

// MARK: - Rows and Small Parts

/// The icon at the start of a row, in ink, in a column of its own.
struct RowIcon: View {
    var systemName: String
    @ScaledMetric(relativeTo: .body) private var width: CGFloat = RowIcon.width

    #if os(macOS)
    static let width: CGFloat = 22
    #else
    static let width: CGFloat = 28
    #endif

    var body: some View {
        Image(systemName: systemName)
            .font(.system(.body, weight: .medium))
            .foregroundStyle(DS.Colors.ink)
            .frame(width: width)
            .accessibilityHidden(true)
    }
}

/// Between two rows of a card. It starts where the words start.
struct RowDivider: View {
    var isIndented = false
    @ScaledMetric(relativeTo: .body) private var icon: CGFloat = RowIcon.width

    var body: some View {
        Rectangle()
            .fill(DS.Colors.hairline)
            .frame(height: 0.5)
            .padding(.leading, isIndented ? 16 + icon + 12 : 16)
    }
}

/// Filled while something is connected or running, open while it isn't. The words beside it carry the meaning.
struct StatusDot: View {
    var isActive: Bool

    var body: some View {
        Circle()
            .strokeBorder(DS.Colors.ink, lineWidth: isActive ? 4 : 1.5)
            .frame(width: 8, height: 8)
            .background { Circle().fill(DS.Colors.tint).padding(-4).opacity(isActive ? 1 : 0) }
            .padding(.horizontal, 4)
            .accessibilityHidden(true)
    }
}

/// A name with its state at the end of the row, or below it once the text is too large for that.
struct StatusRow<Content: View>: View {
    var icon: String
    var status: String
    var isActive: Bool
    @ViewBuilder var content: Content
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: icon)
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 12))
            layout {
                content.frame(maxWidth: .infinity, alignment: .leading)
                StatusLabel(text: status, isActive: isActive)
            }
        }
    }
}

struct StatusLabel: View {
    var text: String
    var isActive: Bool

    var body: some View {
        HStack(spacing: 6) {
            StatusDot(isActive: isActive)
            Text(text)
                .textRole(.secondary, weight: .medium)
                .foregroundStyle(isActive ? DS.Colors.ink : DS.Colors.inkMuted)
        }
        .fixedSize()
    }
}

/// A fact, not a button.
struct Chip: View {
    var text: String

    var body: some View {
        Text(text)
            .textRole(.caption)
            .monospacedDigit()
            .foregroundStyle(DS.Colors.ink)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(DS.Colors.cloud, in: Capsule())
            .fixedSize()
    }
}

/// Marks a tile that is on.
struct OnBadge: View {
    var body: some View {
        Text("On")
            .font(.system(.caption2, weight: .semibold))
            .foregroundStyle(DS.Colors.onSignal)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(DS.Colors.signal, in: Capsule())
    }
}

/// Something isn't right, but nothing is broken: ink, a triangle and a sentence.
struct WarningNote: View {
    var text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill").accessibilityHidden(true)
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .textRole(.caption)
        .foregroundStyle(DS.Colors.ink)
        .padding(12)
        .paperCard()
    }
}

/// A round sample of a colour of light, flat and in full colour.
struct LightDot: View {
    var colour: Color
    var size: CGFloat = 10
    @Environment(\.self) private var environment

    var body: some View {
        Circle()
            .fill(colour)
            .overlay(Circle().strokeBorder(colour.outline(on: DS.Colors.paper, in: environment)))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

// MARK: - Glass Charts

/// Data item for GlassDonutChart (replaces static 2D donut/pie slices).
struct GlassDonutSlice: Identifiable, Hashable {
    let id: String
    let label: String
    let value: Double
    let formattedValue: String
    let color: Color
    let highlight: Color

    init(id: String? = nil, label: String, value: Double, formattedValue: String, color: Color, highlight: Color? = nil) {
        self.id = id ?? label
        self.label = label
        self.value = max(0, value)
        self.formattedValue = formattedValue
        self.color = color
        self.highlight = highlight ?? color.opacity(0.72)
    }

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
}

/// 6-layer interactive 3D glassy segmented donut chart (replaces flat 2D donut/pie charts).
struct GlassDonutChart: View {
    let slices: [GlassDonutSlice]
    let title: String
    let totalText: String
    var unit: String = ""
    var lineWidth: CGFloat = 24
    var gap: CGFloat = 6
    var nocturnal: Bool = false

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedID: String?
    @State private var appeared = false

    private var isDark: Bool { nocturnal || scheme == .dark }
    private var total: Double { max(slices.reduce(0) { $0 + $1.value }, 0.0001) }

    private var activeSlice: GlassDonutSlice? {
        guard let selectedID else { return nil }
        return slices.first { $0.id == selectedID }
    }

    private struct SegmentRange: Identifiable {
        let slice: GlassDonutSlice
        let start: Double
        let end: Double
        let share: Int
        var id: String { slice.id }
    }

    private func ranges(radius: CGFloat) -> [SegmentRange] {
        let circumference = max(2 * .pi * radius, 1)
        let halfTrim = slices.count > 1 ? Double((lineWidth + gap) / circumference) / 2.0 : 0
        var cursor = 0.0
        return slices.map { slice in
            let fraction = slice.value / total
            let rawStart = cursor
            let rawEnd = cursor + fraction
            cursor = rawEnd
            let mid = (rawStart + rawEnd) / 2.0
            let hasRoom = fraction > halfTrim * 2.0 + 0.002
            let from = slices.count > 1 ? (hasRoom ? rawStart + halfTrim : mid - 0.001) : 0
            let to = slices.count > 1 ? (hasRoom ? rawEnd - halfTrim : mid + 0.001) : min(fraction, 1)
            return SegmentRange(slice: slice, start: from, end: to, share: Int((fraction * 100).rounded()))
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let radius = max((side - lineWidth - 22) / 2, 24)
            let segments = ranges(radius: radius)

            ZStack {
                // Layer 1: Frosted outer glass housing disc
                Circle()
                    .fill(isDark ? DS.Colors.nightCard.opacity(0.84) : Color.white.opacity(0.76))
                    .overlay(Circle().strokeBorder(Color.white.opacity(isDark ? 0.20 : 0.85), lineWidth: 1))
                    .shadow(color: Color.black.opacity(isDark ? 0.45 : 0.12), radius: 14, y: 5)

                // Layer 2: Recessed grooved trough
                Circle()
                    .stroke(
                        LinearGradient(
                            colors: isDark
                                ? [Color(rgba: 0x0B0F1CFF), Color(rgba: 0x262E47FF)]
                                : [Color(rgba: 0xD5DEECFF), Color(rgba: 0xF5F8FDFF)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: lineWidth + 4
                    )
                    .frame(width: radius * 2, height: radius * 2)

                // Layers 3–5: Caustic under-glow, volumetric optical glass arcs & specular bevel rims
                ForEach(segments) { seg in
                    let isSelected = selectedID == seg.id
                    let isDimmed = selectedID != nil && !isSelected
                    let progressEnd = appeared ? seg.end : seg.start

                    ZStack {
                        // Layer 3: Colored caustic under-glow
                        Circle()
                            .trim(from: seg.start, to: progressEnd)
                            .stroke(seg.slice.color, style: StrokeStyle(lineWidth: lineWidth - 2, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .blur(radius: 7)
                            .offset(y: 4)
                            .opacity(isSelected ? 0.62 : 0.36)

                        // Layer 4: Translucent volumetric glass body
                        Circle()
                            .trim(from: seg.start, to: progressEnd)
                            .stroke(
                                LinearGradient(
                                    colors: [seg.slice.highlight, seg.slice.color],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .opacity(0.92)

                        // Layer 5a: Cylindrical top-left glossy bevel highlight
                        Circle()
                            .trim(from: seg.start, to: progressEnd)
                            .stroke(
                                LinearGradient(
                                    colors: [.white.opacity(0.62), .white.opacity(0.08), .black.opacity(0.12), .white.opacity(0.24)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                style: StrokeStyle(lineWidth: lineWidth * 0.54, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))

                        // Layer 5b: Crisp specular outer rim catchlight
                        Circle()
                            .trim(from: seg.start, to: progressEnd)
                            .stroke(
                                LinearGradient(
                                    colors: [.white.opacity(0.82), .white.opacity(0.10), .white.opacity(0.38)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                style: StrokeStyle(lineWidth: 1.5, lineCap: .round)
                            )
                            .frame(width: (radius + lineWidth * 0.30) * 2, height: (radius + lineWidth * 0.30) * 2)
                            .rotationEffect(.degrees(-90))
                    }
                    .frame(width: radius * 2, height: radius * 2)
                    .scaleEffect(isSelected && !reduceMotion ? 1.045 : 1.0)
                    .opacity(isDimmed ? 0.42 : 1.0)
                    .contentShape(Circle().trim(from: seg.start, to: seg.end).stroke(style: StrokeStyle(lineWidth: lineWidth + 10, lineCap: .round)).rotation(.degrees(-90)))
                    .onTapGesture {
                        withAnimation(reduceMotion ? DS.Motion.fade : DS.Motion.slide) {
                            selectedID = (selectedID == seg.id) ? nil : seg.id
                        }
                    }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel("\(seg.slice.label), \(seg.slice.formattedValue), \(seg.share) percent")
                }

                // Layer 6: Frosted center glass medallion hub
                let hubSize = max((radius - lineWidth / 2) * 1.62, 64)
                Circle()
                    .fill(
                        RadialGradient(
                            colors: isDark
                                ? [Color(rgba: 0x262E47FF), Color(rgba: 0x151929FF)]
                                : [.white, Color(rgba: 0xEEF3FAFF)],
                            center: .topLeading,
                            startRadius: 4,
                            endRadius: hubSize
                        )
                    )
                    .overlay(Circle().strokeBorder(Color.white.opacity(isDark ? 0.22 : 0.90), lineWidth: 1))
                    .shadow(color: Color.black.opacity(isDark ? 0.35 : 0.10), radius: 10, y: 4)
                    .frame(width: hubSize, height: hubSize)
                    .overlay {
                        VStack(spacing: 2) {
                            Text(activeSlice?.label ?? title)
                                .font(.caption)
                                .fontWeight(.medium)
                                .foregroundStyle(isDark ? Color(rgba: 0x9FA4B2FF) : DS.Colors.inkMuted)
                                .lineLimit(1)
                            Text(activeSlice?.formattedValue ?? totalText)
                                .textRole(.metric)
                                .foregroundStyle(isDark ? Color(rgba: 0xF4F6FAFF) : DS.Colors.ink)
                                .contentTransition(.numericText())
                            if let active = activeSlice {
                                let pct = Int(((active.value / total) * 100).rounded())
                                Text(unit.isEmpty ? "\(pct)%" : "\(unit) · \(pct)%")
                                    .font(.caption2)
                                    .fontWeight(.medium)
                                    .foregroundStyle(isDark ? Color(rgba: 0x9FA4B2FF) : DS.Colors.inkMuted)
                            } else if !unit.isEmpty {
                                Text(unit)
                                    .font(.caption2)
                                    .fontWeight(.medium)
                                    .foregroundStyle(isDark ? Color(rgba: 0x9FA4B2FF) : DS.Colors.inkMuted)
                            }
                        }
                        .padding(8)
                    }
                    .onTapGesture {
                        withAnimation(reduceMotion ? DS.Motion.fade : DS.Motion.slide) { selectedID = nil }
                    }
            }
            .frame(width: side, height: side)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
        .onAppear {
            if reduceMotion { appeared = true }
            else { withAnimation(DS.Motion.ring) { appeared = true } }
        }
    }
}

/// One value as a ring of coloured glass in a groove, with the number on its hub.
struct GlassRingMedallion: View {
    /// 0...1
    let progress: Double
    let valueText: String
    let label: String
    let color: Color
    var highlight: Color? = nil
    var lineWidth: CGFloat = 14
    /// Always dark, with 24 ticks in the groove, for a dial on the night.
    var nocturnal = false
    /// Off for rings too small to hold a number. The number is then beside the ring.
    var showsValue = true
    var valueRole = TextRole.heading

    @Environment(\.colorScheme) private var scheme
    private var isDark: Bool { nocturnal || scheme == .dark }
    private var end: Double { min(max(progress, 0), 1) }

    var body: some View {
        ZStack {
            // The housing
            Circle()
                .fill(isDark ? DS.Colors.nightCard.opacity(0.84) : DS.Wall.gleam.opacity(0.74))
                .overlay(Circle().strokeBorder(DS.Wall.gleam.opacity(isDark ? 0.24 : 0.88), lineWidth: 1))
                .shadow(color: DS.Wall.shade.opacity(isDark ? 0.42 : 0.10), radius: lineWidth * 0.85, y: lineWidth * 0.3)

            // The groove: darker at its upper lip
            Circle()
                .stroke(LinearGradient(
                    colors: isDark ? [Color(rgba: 0x0B0F1CFF), Color(rgba: 0x262E47FF)] : [Color(rgba: 0xD5DEECFF), Color(rgba: 0xEDF2FAFF)],
                    startPoint: .top, endPoint: .bottom
                ), lineWidth: lineWidth + 3)
                .padding(lineWidth * 0.9)
            if nocturnal { ticks }

            // The colour it casts on the groove
            arc(DS.Gradients.flat(color), width: max(lineWidth - 2, 1))
                .blur(radius: lineWidth * 0.43)
                .offset(y: lineWidth * 0.21)
                .opacity(0.42)

            // The glass, then the light on its ridge
            arc(LinearGradient(colors: [highlight ?? color.mix(with: DS.Wall.gleam, by: 0.3), color], startPoint: .topLeading, endPoint: .bottomTrailing), width: lineWidth)
            arc(LinearGradient(colors: [DS.Wall.gleam.opacity(0.65), DS.Wall.gleam.opacity(0), DS.Wall.gleam.opacity(0.22)], startPoint: .topLeading, endPoint: .bottomTrailing), width: lineWidth * 0.46)

            if showsValue {
                VStack(spacing: 1) {
                    Text(valueText)
                        .textRole(valueRole)
                        .monospacedDigit()
                        .foregroundStyle(isDark ? Color(rgba: 0xF4F6FAFF) : DS.Colors.ink)
                    Text(label)
                        .font(.caption2.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(isDark ? Color(rgba: 0xB4B9C7FF) : DS.Colors.inkMuted)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(lineWidth * 2)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .motion(DS.Motion.ring, value: end)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(valueText)
    }

    private func arc(_ paint: LinearGradient, width: CGFloat) -> some View {
        Circle()
            .trim(from: 0, to: end)
            .rotation(.degrees(-90))
            .stroke(paint, style: StrokeStyle(lineWidth: width, lineCap: .round))
            .padding(lineWidth * 0.9)
            // A round cap would still show a dot at nothing.
            .opacity(end > 0 ? 1 : 0)
    }

    private var ticks: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ForEach(0..<24, id: \.self) { index in
                Capsule()
                    .fill(DS.Wall.gleam.opacity(index % 6 == 0 ? 0.42 : 0.18))
                    .frame(width: 1.5, height: lineWidth * 0.42)
                    .offset(y: -(side / 2 - lineWidth * 0.9))
                    .rotationEffect(.degrees(Double(index) * 15))
                    .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
            }
        }
    }
}

/// A level as a row of glass ticks.
struct SegmentedEnergyBar: View {
    /// 0...1
    let progress: Double
    var segments = 24
    var fill: Color = DS.Colors.sigRecovery
    var height: CGFloat = 20
    var spacing: CGFloat = 3

    private var level: Double { min(max(progress, 0), 1) }
    /// Anything above nothing lights the first tick.
    private var filled: Int { level > 0 ? max(1, Int((level * Double(segments)).rounded())) : 0 }

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(0..<segments, id: \.self) { index in
                Capsule()
                    .fill(index < filled ? fill : DS.Colors.selection)
                    .overlay {
                        if index < filled {
                            Capsule().fill(LinearGradient(colors: [DS.Wall.gleam.opacity(0.5), DS.Wall.gleam.opacity(0), DS.Wall.shade.opacity(0.08)],
                                                          startPoint: .top, endPoint: .bottom))
                        }
                    }
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityValue("\(Int((level * 100).rounded())) percent")
    }
}

// MARK: - Colour

extension Color {
    /// RGBA hex that is the same in both appearances.
    init(rgba: UInt32) {
        self.init(.sRGB, red: Double(rgba >> 24 & 0xFF) / 255, green: Double(rgba >> 16 & 0xFF) / 255,
                  blue: Double(rgba >> 8 & 0xFF) / 255, opacity: Double(rgba & 0xFF) / 255)
    }

    /// RGBA hex for the light and dark appearance, and for Increase Contrast where it differs.
    init(light: UInt32, dark: UInt32, highContrast: (light: UInt32, dark: UInt32)? = nil) {
        #if canImport(UIKit)
        self.init(uiColor: UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            let pair = traits.accessibilityContrast == .high ? highContrast ?? (light, dark) : (light, dark)
            return UIColor(rgba: isDark ? pair.1 : pair.0)
        })
        #elseif canImport(AppKit)
        self.init(nsColor: NSColor(name: nil) { appearance in
            let match = appearance.bestMatch(from: [
                .aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua,
            ])
            let isDark = match == .darkAqua || match == .accessibilityHighContrastDarkAqua
            let isHigh = match == .accessibilityHighContrastAqua || match == .accessibilityHighContrastDarkAqua
            let pair = isHigh ? highContrast ?? (light, dark) : (light, dark)
            return NSColor(rgba: isDark ? pair.1 : pair.0)
        })
        #endif
    }

    /// Relative luminance, as WCAG defines it.
    private func luminance(in environment: EnvironmentValues) -> Double {
        let resolved = resolve(in: environment)
        func linear(_ channel: Float) -> Double { Double(min(max(channel, 0), 1)) }
        return 0.2126 * linear(resolved.linearRed) + 0.7152 * linear(resolved.linearGreen) + 0.0722 * linear(resolved.linearBlue)
    }

    /// The text that reads best on a fill of this colour. Either black or white always reaches 4.5:1.
    func label(in environment: EnvironmentValues) -> Color {
        luminance(in: environment) > 0.179 ? DS.Colors.onPaleLight : DS.Colors.onDeepLight
    }

    /// A faint edge, or a clear one where the colour hardly differs from the surface, such as white on paper.
    func outline(on surface: Color, in environment: EnvironmentValues) -> Color {
        let own = luminance(in: environment) + 0.05, other = surface.luminance(in: environment) + 0.05
        return max(own, other) / min(own, other) < 3 ? DS.Colors.control : DS.Colors.edge
    }
}

#if canImport(UIKit)
private typealias PlatformColor = UIColor
#elseif canImport(AppKit)
private typealias PlatformColor = NSColor
#endif

private extension PlatformColor {
    convenience init(rgba: UInt32) {
        self.init(
            red: CGFloat(rgba >> 24 & 0xFF) / 255,
            green: CGFloat(rgba >> 16 & 0xFF) / 255,
            blue: CGFloat(rgba >> 8 & 0xFF) / 255,
            alpha: CGFloat(rgba & 0xFF) / 255
        )
    }
}
