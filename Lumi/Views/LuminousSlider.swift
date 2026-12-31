import SwiftUI

/// A capsule filled up to its value, with its name and number inside. Grey, or in the colour of the light it dims.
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var fraction: Double {
        let span = Double(range.upperBound - range.lowerBound)
        guard span > 0 else { return 0 }
        return min(max(Double(value - range.lowerBound) / span, 0), 1)
    }

    var body: some View {
        label
            .foregroundStyle(DS.Colors.ink)
            .background(DS.Colors.tint)
            .overlay {
                GeometryReader { proxy in
                    let width = proxy.size.width
                    // A sliver is always filled, so the slider can be told from a field at its lowest value.
                    let filled = max(10, width * fraction)
                    label
                        .foregroundStyle(lightColour?.label(in: environment) ?? DS.Colors.onSignal)
                        .frame(width: width, height: proxy.size.height)
                        .background(lightColour ?? DS.Colors.inkMuted)
                        .overlay(alignment: .leading) {
                            // Pale light hardly differs from the track, so the end of the fill has a line of its own.
                            Rectangle().fill(DS.Colors.control).frame(width: 1).offset(x: filled - 1)
                        }
                        .mask(alignment: .leading) { Rectangle().frame(width: filled) }
                        .animation(isDragging || reduceMotion ? nil : DS.Motion.slide, value: filled)
                        .contentShape(Rectangle())
                        .gesture(drag(across: width))
                }
            }
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(isDragging ? DS.Colors.control : lightColour?.outline(on: DS.Colors.paper, in: environment) ?? DS.Colors.edge))
            .sensoryFeedback(.selection, trigger: detent)
            .accessibilityElement()
            .accessibilityLabel(title)
            .accessibilityValue(valueLabel?(value) ?? "\(value) percent")
            .accessibilityAdjustableAction { direction in
                let step = max(1, (range.upperBound - range.lowerBound) / 10)
                switch direction {
                case .increment: value = min(range.upperBound, value + step)
                case .decrement: value = max(range.lowerBound, value - step)
                @unknown default: break
                }
            }
    }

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
                    if abs(next - bucket) == 0 && bucket != detent {
                        detent = bucket
                    }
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
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, minHeight: 46)
    }
}

/// White light from 1800 K candlelight to 8500 K cool ice.
struct KelvinSlider: View {
    @Binding var kelvin: Double
    var onCommit: (RGB) -> Void

    private let range: ClosedRange<Double> = 1800...8500

    private var fraction: Double {
        min(max((kelvin - range.lowerBound) / (range.upperBound - range.lowerBound), 0), 1)
    }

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
                Chip(text: "\(String(Int(kelvin.rounded())))K · \(warmthName)")
            }

            GeometryReader { proxy in
                let width = max(proxy.size.width, 1)
                let knobX = min(max(fraction * width, 22), width - 22)

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(LinearGradient(colors: stops, startPoint: .leading, endPoint: .trailing))
                        .overlay(Capsule().strokeBorder(DS.Colors.control))

                    Circle()
                        .fill(RGB(kelvin: kelvin).color)
                        .overlay(Circle().strokeBorder(DS.Colors.ink, lineWidth: 2.5))
                        .frame(width: 32, height: 32)
                        .position(x: knobX, y: proxy.size.height / 2)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { gesture in
                            let pct = min(max(gesture.location.x / width, 0), 1)
                            kelvin = range.lowerBound + pct * (range.upperBound - range.lowerBound)
                            onCommit(RGB(kelvin: kelvin))
                        }
                )
            }
            .frame(height: 44)
        }
    }

    private var warmthName: String {
        switch kelvin {
        case ..<2300: "Candlelight"
        case ..<3100: "Warm"
        case ..<4400: "Soft"
        case ..<6000: "Neutral"
        case ..<7400: "Daylight"
        default: "Cool ice"
        }
    }
}
