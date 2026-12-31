import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// The Monochrome Glass design system for Lumi. Colours are RGBA hex, the same values as its tokens.css.
// The interface is black, white and grey. Colour belongs to the light: swatches, pickers, lit walls and tiles.

// MARK: - Appearance Preference

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system
    case dark
    case light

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

// MARK: - Accent

/// The colour of what is chosen, on, or the main action. Graphite is the design system's own; the others are a choice in Settings.
/// Each one carries its label at 4.5:1 or more, in light and dark. It never colours the light, its swatches or the error text.
enum Accent: String, CaseIterable, Identifiable {
    case graphite, blue, teal, green, orange, pink, purple

    var id: String { rawValue }
    var name: String { rawValue.capitalized }

    var fill: Color {
        switch self {
        case .graphite: Color(light: 0x1D1D1FFF, dark: 0xF5F5F7FF)
        case .blue: Color(light: 0x0A5FD0FF, dark: 0x78B4FFFF)
        case .teal: Color(light: 0x0A6E78FF, dark: 0x5CCFD8FF)
        case .green: Color(light: 0x1C7A3CFF, dark: 0x62D488FF)
        case .orange: Color(light: 0xB04A00FF, dark: 0xFFA45CFF)
        case .pink: Color(light: 0xBE2A70FF, dark: 0xFF8FC0FF)
        case .purple: Color(light: 0x6F42C9FF, dark: 0xBFA2FFFF)
        }
    }

    /// Text and icons on `fill`.
    static let label = Color(light: 0xFFFFFFFF, dark: 0x1D1D1FFF)
}

/// The chosen accent. Views that read `DS.Colors.signal` follow it.
@Observable
final class AccentSetting {
    static let shared = AccentSetting()

    var choice: Accent {
        didSet { Self.store.set(choice.rawValue, forKey: Self.key) }
    }

    private static let key = "accent"
    #if os(macOS)
    private static var store: UserDefaults { .standard }
    #else
    /// Shared with the widgets.
    private static var store: UserDefaults { LumiConfiguration.sharedDefaults ?? .standard }
    #endif

    private static var saved: Accent { store.string(forKey: key).flatMap(Accent.init) ?? .graphite }

    private init() { choice = Self.saved }

    /// For the widgets, whose process can outlive a change made in the app.
    func refresh() {
        let saved = Self.saved
        if saved != choice { choice = saved }
    }
}

// MARK: - Tokens

enum DS {
    enum Colors {
        // Surfaces, from the back to the front
        static let canvas = Color(light: 0xE9E9ECFF, dark: 0x0B0B0CFF)
        static let paper = Color(light: 0xFFFFFFFF, dark: 0x1A1A1CFF)
        static let surface = Color(light: 0xF6F6F7FF, dark: 0x232325FF)
        static let fill = Color(light: 0xEEEEF0FF, dark: 0x2A2A2DFF)
        static let mat = Color(light: 0xE4E4E7FF, dark: 0x2C2C2FFF)

        // Ink. With Increase Contrast, muted text becomes ink and lines become the control line.
        static let ink = Color(light: 0x1D1D1FFF, dark: 0xF5F5F7FF)
        static let inkMuted = Color(light: 0x5C5C61FF, dark: 0xAEAEB4FF, highContrast: (light: 0x1D1D1FFF, dark: 0xF5F5F7FF))
        static let inkMutedOnGlass = Color(light: 0x36363AFF, dark: 0xDCDCE1FF, highContrast: (light: 0x1D1D1FFF, dark: 0xF5F5F7FF))
        static let alert = Color(light: 0xA3231DFF, dark: 0xFF9C94FF)

        // Controls
        /// The accent: ink, unless another one was chosen in Settings.
        static var signal: Color { AccentSetting.shared.choice.fill }
        static var onSignal: Color { Accent.label }
        static let tint = Color(light: 0x1D1D1F0F, dark: 0xFFFFFF14)
        static let selection = Color(light: 0x1D1D1F24, dark: 0xFFFFFF21)
        static let control = Color(light: 0x85858BFF, dark: 0x7C7C82FF)
        /// The chosen part of a segmented control. Paper in the light. In the dark, paper would look like a hole in the track.
        static let segment = Color(light: 0xFFFFFFFF, dark: 0xFFFFFF2E)

        // Lines
        static let hairline = Color(light: 0x1D1D1F1A, dark: 0xFFFFFF1F, highContrast: (light: 0x85858BFF, dark: 0x7C7C82FF))
        static let edge = Color(light: 0x1D1D1F14, dark: 0xFFFFFF1A, highContrast: (light: 0x85858BFF, dark: 0x7C7C82FF))

        /// The icon of a control that is on. Control Centre puts it on white, in light and dark.
        static let onControlCentre = Color(light: 0x1D1D1FFF, dark: 0x1D1D1FFF)

        // The label on a slider filled with the colour of the light. One of the two always reaches 4.5:1.
        static let onPaleLight = Color(light: 0x000000FF, dark: 0x000000FF)
        static let onDeepLight = Color(light: 0xFFFFFFFF, dark: 0xFFFFFFFF)
    }

    /// The wall behind the strip. It is a picture of light in a dark room, so it is the same in both themes.
    /// What lies on it uses the dark values of `Colors`, see `onLitWall()`.
    enum Wall {
        static let top = Color(light: 0x1D1D1FFF, dark: 0x1D1D1FFF)
        static let bottom = Color(light: 0x141416FF, dark: 0x141416FF)
        static let tape = Color(light: 0xE4E3DCFF, dark: 0xE4E3DCFF)
        static let copper = Color(light: 0xC0844AFF, dark: 0xC0844AFF)
        static let housing = Color(light: 0xFFFFFFFF, dark: 0xFFFFFFFF)
        static let unlitLens = Color(light: 0x8F8F8FFF, dark: 0x8F8F8FFF)
        static let gleam = Color(light: 0xFFFFFFFF, dark: 0xFFFFFFFF)
        static let shade = Color(light: 0x000000FF, dark: 0x000000FF)
    }

    enum Radius {
        static let row: CGFloat = 12
        static let card: CGFloat = 14
        static let list: CGFloat = 16
        static let panel: CGFloat = 18
        static let window: CGFloat = 20
        static let bar: CGFloat = 26
    }

    enum Motion {
        /// Presses, and anything that answers a touch.
        static let press = Animation.timingCurve(0.23, 1, 0.32, 1, duration: 0.16)
        /// A selection sliding to its new place.
        static let slide = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.28)
        /// Used instead of the others with Reduce Motion.
        static let fade = Animation.easeOut(duration: 0.2)
    }
}

// MARK: - Type

/// The system font at Dynamic Type sizes. Titles are set tighter.
enum TextRole {
    case hero, figure, title, heading, row, body, secondary, caption

    var font: Font {
        switch self {
        // The weight is set apart from the style, because widgets drop it from `.system(_:weight:)`.
        case .hero: .largeTitle.weight(.semibold)
        // A large number, such as a time or a countdown.
        case .figure: .title.weight(.semibold).monospacedDigit()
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
        case .hero: -0.8
        case .figure: -0.6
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
    let carriesText: Bool

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26, macOS 26, *) {
            // Clear glass can't carry text over a bright light, so a panel has a layer of paper in it.
            content.glassEffect(.regular.tint(carriesText ? DS.Colors.paper.opacity(0.45) : nil).interactive(interactive), in: shape)
        } else {
            // The shadow belongs to the glass. On `content` it would also fall from the words.
            content
                .background { shape.fill(.regularMaterial).shadow(color: .black.opacity(0.18), radius: 17, y: 8) }
                .overlay(shape.strokeBorder(DS.Colors.edge, lineWidth: 0.5))
        }
    }
}

extension View {
    /// For what floats: bars, menus and buttons over content. Never behind a list or a page of text.
    func glass<S: InsettableShape>(in shape: S, interactive: Bool = false, carriesText: Bool = false) -> some View {
        modifier(Glass(shape: shape, interactive: interactive, carriesText: carriesText))
    }

    /// For what is read: a sheet of paper on the canvas.
    func paperCard(radius: CGFloat = DS.Radius.card) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background { shape.fill(DS.Colors.paper).shadow(color: .black.opacity(0.06), radius: 8, y: 4) }
            .overlay(shape.strokeBorder(DS.Colors.edge))
    }

    /// A list, form or page on the canvas instead of the system's background.
    func onCanvas() -> some View {
        scrollContentBackground(.hidden).background(DS.Colors.canvas)
    }

    /// A label on the lit wall, which can be bright and dark at once.
    func wallChip() -> some View {
        lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(DS.Colors.paper.opacity(0.78), in: Capsule())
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
    func pictureTile(radius: CGFloat = DS.Radius.card, isChosen: Bool = false) -> some View {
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
            .font((size == .regular ? Font.body : .subheadline).weight(.semibold))
            .foregroundStyle(label)
            .padding(.horizontal, size == .regular ? 16 : 13)
            .padding(.vertical, 4)
            .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: height)
            .background(isHovered && isEnabled ? hover : fill, in: Capsule())
            .contentShape(Rectangle().inset(by: -reach))
            .opacity(!isEnabled ? 0.6 : configuration.isPressed && reduceMotion ? 0.8 : 1)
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

/// A round button with an icon, at the end of a screen's title.
struct CircleIconButton: View {
    var systemName: String
    var accessibilityLabel: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(DS.Colors.ink)
                .frame(width: 44, height: 44)
                .background(DS.Colors.tint, in: Circle())
                .contentShape(Circle())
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
                                .fill(DS.Colors.segment)
                                .shadow(color: .black.opacity(0.15), radius: 1, y: 1)
                                .matchedGeometryEffect(id: "chosen", in: space)
                        }
                    }
                    .contentShape(Rectangle().inset(by: -4))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
        .padding(2)
        .background(DS.Colors.tint, in: Capsule())
    }

    #if os(macOS)
    private static var height: CGFloat { 26 }
    private static var font: Font { .system(.body, weight: .medium) }
    #else
    private static var height: CGFloat { 36 }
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
            .background(DS.Colors.fill, in: Capsule())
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

/// The accents in a row.
struct AccentPicker: View {
    private let setting = AccentSetting.shared

    #if os(macOS)
    private let size: CGFloat = 22, target: CGFloat = 28
    #else
    private let size: CGFloat = 32, target: CGFloat = 44
    #endif

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Accent.allCases) { accent in
                let isChosen = setting.choice == accent
                Button { setting.choice = accent } label: {
                    Circle()
                        .fill(accent.fill)
                        .padding(isChosen ? size * 0.17 : 0)
                        .overlay(Circle().strokeBorder(accent.fill, lineWidth: size * 0.08).opacity(isChosen ? 1 : 0))
                        .frame(width: size, height: size)
                        .frame(maxWidth: .infinity, minHeight: target)
                        .contentShape(Rectangle())
                        .motion(DS.Motion.press, value: isChosen)
                }
                .buttonStyle(PressStyle())
                .help(accent.name)
                .accessibilityLabel(accent.name)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Accent colour")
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

// MARK: - Colour

extension Color {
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
