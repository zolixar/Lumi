import SwiftUI

/// A recessed capsule filled up to its value, with its name and number inside. Grey, or in the colour of the light it dims.
struct LuminousSlider: View {
    var title: String
    var icon: String
    /// The colour of the light, where the slider stands for it.
    var lightColour: Color?
    var range: ClosedRange<Int>
    @Binding var value: Int
    var valueLabel: ((Int) -> String)?

    @State private var detent = 0
    @State private var isDragging = false
    @Environment(\.self) private var environment
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    #if os(macOS)
    private let height: CGFloat = 34, padding: CGFloat = 12
    @FocusState private var isFocused: Bool
    #else
    private let height: CGFloat = 48, padding: CGFloat = 16
    #endif

    private var fraction: Double {
        let span = Double(range.upperBound - range.lowerBound)
        guard span > 0 else { return 0 }
        return min(max(Double(value - range.lowerBound) / span, 0), 1)
    }

    private var step: Int { max(1, (range.upperBound - range.lowerBound) / 10) }

    var body: some View {
        slider
            .sensoryFeedback(.selection, trigger: detent)
            .accessibilityElement()
            .accessibilityLabel(title)
            .accessibilityValue(valueLabel?(value) ?? "\(value) percent")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: change(by: step)
                case .decrement: change(by: -step)
                @unknown default: break
                }
            }
        #if os(macOS)
            .focusable()
            .focused($isFocused)
            .focusEffectDisabled()
            .overlay(Capsule().strokeBorder(DS.Colors.ink.opacity(0.65), lineWidth: 2).padding(-3).opacity(isFocused ? 1 : 0))
            .onKeyPress(.leftArrow) { change(by: -1); return .handled }
            .onKeyPress(.rightArrow) { change(by: 1); return .handled }
        #endif
    }

    private var slider: some View {
        label
            .foregroundStyle(DS.Colors.ink)
            .background {
                // The groove: a little darker at its upper lip.
                Capsule().fill(DS.Colors.tint)
                Capsule().fill(LinearGradient(colors: [DS.Colors.tint, DS.Colors.tint.opacity(0)], startPoint: .top, endPoint: .center))
            }
            .overlay {
                GeometryReader { proxy in
                    let width = proxy.size.width
                    // The thumb always has room, so the slider can be told from a field at its lowest value.
                    let filled = max(20, width * fraction)
                    label
                        .foregroundStyle(fillLabel)
                        .frame(width: width, height: proxy.size.height)
                        .background(fill)
                        // Light on the upper ridge, away from the words.
                        .overlay(alignment: .top) {
                            LinearGradient(colors: [DS.Wall.gleam.opacity(0.5), DS.Wall.gleam.opacity(0)], startPoint: .top, endPoint: .bottom)
                                .frame(height: proxy.size.height * 0.2)
                        }
                        // Pale light hardly differs from the track, so the end of the fill has an edge, and so does the thumb.
                        .overlay(alignment: .leading) { Capsule().strokeBorder(edge).frame(width: filled) }
                        .overlay(alignment: .leading) {
                            Capsule()
                                .fill(DS.Wall.gleam)
                                .strokeBorder(DS.Colors.charcoal.opacity(0.35), lineWidth: 0.5)
                                .shadow(color: DS.Wall.shade.opacity(0.28), radius: 1.5, y: 0.5)
                                .frame(width: 4)
                                .padding(.vertical, 7)
                                .offset(x: filled - 12)
                        }
                        .mask(alignment: .leading) { Capsule().frame(width: filled) }
                        .animation(isDragging || reduceMotion ? nil : DS.Motion.slide, value: filled)
                        .contentShape(Rectangle())
                        .gesture(drag(across: width))
                }
            }
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(isDragging ? DS.Colors.control : edge))
    }

    /// While it can't be used it is a quiet grey, and stays easy to read.
    private var fill: Color { isEnabled ? lightColour ?? DS.Colors.inkMuted : DS.Colors.mat }
    private var fillLabel: Color { isEnabled ? lightColour?.label(in: environment) ?? DS.Colors.onSignal : DS.Colors.ink }
    private var edge: Color { isEnabled ? lightColour?.outline(on: DS.Colors.paper, in: environment) ?? DS.Colors.edge : DS.Colors.edge }

    private func change(by amount: Int) { value = min(max(value + amount, range.lowerBound), range.upperBound) }

    private func drag(across width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { gesture in
                isDragging = true
                let pct = min(max(gesture.location.x / max(width, 1), 0), 1)
                let span = Double(range.upperBound - range.lowerBound)
                let next = range.lowerBound + Int((pct * span).rounded())
                if next != value {
                    value = next
                    let bucket = next == range.lowerBound || next == range.upperBound ? next : (next / 25) * 25
                    if next == bucket, bucket != detent { detent = bucket }
                }
            }
            .onEnded { _ in isDragging = false }
    }

    private var label: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
            Text(title)
            Spacer(minLength: 8)
            Text(valueLabel?(value) ?? "\(value)%")
        }
        .textRole(.secondary, weight: .medium)
        .monospacedDigit()
        .padding(.horizontal, padding)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, minHeight: height)
    }
}

struct PercentSlider: View {
    enum Kind { case brightness, speed, intensity, floor }
    var kind: Kind
    @Binding var value: Int
    /// The colour of the light this slider dims. The others are grey.
    var light: Color? = nil

    private var title: String {
        switch kind {
        case .brightness: "Brightness"
        case .speed: "Speed"
        case .intensity: "Colour intensity"
        case .floor: "Dark scene floor"
        }
    }

    private var icon: String {
        switch kind {
        case .brightness: "sun.max.fill"
        case .speed: "hare.fill"
        case .intensity: "drop.fill"
        case .floor: "moon.fill"
        }
    }

    private var range: ClosedRange<Int> {
        switch kind {
        case .brightness: 1...100
        case .speed, .intensity: 0...100
        case .floor: 0...25
        }
    }

    var body: some View {
        LuminousSlider(title: title, icon: icon, lightColour: light, range: range, value: $value) { v in
            kind == .floor && v == 0 ? "Off" : "\(v)%"
        }
    }
}

/// White light from 1800 K candlelight to 8500 K cool ice. It starts at the warmth of the colour that is on,
/// and steps back while that colour isn't a white.
struct KelvinSlider: View {
    /// nil while no colour is on.
    var colour: RGB?
    var onCommit: (RGB) -> Void

    /// What was last chosen here. Several temperatures give nearly the same colour, so it can't be read back exactly.
    @State private var chosen: Double?
    private let range = RGB.kelvinRange

    init(colour: RGB?, onCommit: @escaping (RGB) -> Void) {
        self.colour = colour
        self.onCommit = onCommit
    }

    /// nil while the colour isn't a white.
    private var kelvin: Double? {
        guard let colour else { return nil }
        if let chosen, RGB(kelvin: chosen) == colour { return chosen }
        return colour.approximateKelvin
    }

    private var shown: Double { kelvin ?? chosen ?? 3200 }
    private var isActive: Bool { kelvin != nil }

    private var stops: [Color] {
        [1800, 2700, 3800, 5200, 6800, 8500].map { RGB(kelvin: $0).color }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("White warmth", systemImage: "thermometer.sun.fill")
                    .textRole(.secondary, weight: .medium)
                    .foregroundStyle(DS.Colors.ink)
                Spacer()
                Chip(text: isActive ? "\(String(Int(shown.rounded())))K · \(warmthName)" : "Not a white")
            }

            GeometryReader { proxy in
                let width = max(proxy.size.width, 1)
                let fraction = (shown - range.lowerBound) / (range.upperBound - range.lowerBound)
                let knobX = min(max(fraction * width, 22), width - 22)

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(LinearGradient(colors: stops, startPoint: .leading, endPoint: .trailing))
                        .overlay {
                            Capsule().fill(LinearGradient(colors: [DS.Wall.shade.opacity(0.1), DS.Wall.shade.opacity(0)], startPoint: .top, endPoint: .center))
                        }
                        .overlay(Capsule().strokeBorder(DS.Colors.control))

                    Circle()
                        .fill(isActive ? RGB(kelvin: shown).color : DS.Colors.paper)
                        .overlay(Circle().strokeBorder(DS.Wall.gleam, lineWidth: 3))
                        .overlay(Circle().strokeBorder(DS.Colors.control, lineWidth: 1))
                        .shadow(color: DS.Wall.shade.opacity(0.22), radius: 4, y: 2)
                        .frame(width: 34, height: 34)
                        .position(x: knobX, y: proxy.size.height / 2)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { gesture in
                            let pct = min(max(gesture.location.x / width, 0), 1)
                            choose(range.lowerBound + pct * (range.upperBound - range.lowerBound))
                        }
                )
            }
            .frame(height: 44)
            .opacity(isActive ? 1 : 0.45)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("White warmth")
        .accessibilityValue(isActive ? "\(Int(shown.rounded())) kelvin, \(warmthName)" : "The colour isn’t a white")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: choose(shown + 300)
            case .decrement: choose(shown - 300)
            @unknown default: break
            }
        }
    }

    private func choose(_ kelvin: Double) {
        let kelvin = min(max(kelvin, range.lowerBound), range.upperBound)
        chosen = kelvin
        onCommit(RGB(kelvin: kelvin))
    }

    private var warmthName: String {
        switch shown {
        case ..<2300: "Candlelight"
        case ..<3100: "Warm"
        case ..<4400: "Soft"
        case ..<6000: "Neutral"
        case ..<7400: "Daylight"
        default: "Cool ice"
        }
    }
}
