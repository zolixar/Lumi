import SwiftUI

/// Tactile Soft-Tactile Graphite slider with concentric 14pt radius, recessed well track (#3A3A40 / #E4E4E9),
/// guaranteed 1.5% minimum accent sliver even at 0%, spring physics, and luminance-aware dual-layer text legibility.
struct LuminousSlider: View {
    var title: String
    var icon: String
    var fillColour: Color
    var range: ClosedRange<Int>
    @Binding var value: Int
    var valueLabel: ((Int) -> String)?

    @State private var detent = 0
    @State private var isDragging = false
    @Environment(\.self) private var environment

    private var fraction: Double {
        let span = Double(range.upperBound - range.lowerBound)
        guard span > 0 else { return 0 }
        return min(max(Double(value - range.lowerBound) / span, 0), 1)
    }

    private var fillInk: Color {
        fillColour.isPerceptuallyLight(in: environment) ? DS.Colors.inkLight : Color.white
    }

    var body: some View {
        GeometryReader { proxy in
            let width = max(proxy.size.width, 1)
            // Always preserve at least a 1.5% colored sliver cap so accent identity stays visible even at 0%.
            let minSliver = max(8, width * 0.015)
            let fillWidth = max(minSliver, width * fraction)
            let shape = RoundedRectangle(cornerRadius: DS.Radius.action, style: .continuous)

            ZStack(alignment: .leading) {
                // Recessed well track (#3A3A40 dark / #E4E4E9 light)
                shape.fill(DS.Colors.well)

                // Colored active fill with subtle vertical sheen
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [fillColour.mix(with: .white, by: 0.10), fillColour],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: fillWidth)
                    .animation(isDragging ? nil : DS.Motion.progress, value: fillWidth)

                // Base label layer over unfilled well
                labelRow
                    .foregroundStyle(DS.Colors.ink)

                // Luminance-aware label layer clipped strictly to the active fill
                labelRow
                    .foregroundStyle(fillInk)
                    .mask(alignment: .leading) {
                        Rectangle()
                            .frame(width: fillWidth)
                            .animation(isDragging ? nil : DS.Motion.progress, value: fillWidth)
                    }
            }
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(
                    isDragging ? fillColour.opacity(0.6) : DS.Colors.hair,
                    lineWidth: 1
                )
            }
            .scaleEffect(isDragging ? 1.012 : 1)
            .animation(DS.Motion.standard, value: isDragging)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        isDragging = true
                        let pct = min(max(gesture.location.x / width, 0), 1)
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
            )
        }
        .frame(height: 46)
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

    private var labelRow: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
            Text(title)
                .font(DS.Font.rowLabel(14))
            Spacer()
            Text(valueLabel?(value) ?? "\(value)%")
                .font(DS.Font.rowMetric(13.5))
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 14)
    }
}

/// Smooth blackbody white-temperature slider from 1800K Candlelight to 8500K Cool Ice.
struct KelvinSlider: View {
    @Binding var kelvin: Double
    var onCommit: (RGB) -> Void

    @State private var isDragging = false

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
                    .font(DS.Font.rowLabel(14))
                    .foregroundStyle(DS.Colors.ink)
                Spacer()
                Text("\(String(Int(kelvin.rounded())))K · \(warmthName)")
                    .font(DS.Font.rowMetric(12.5))
                    .foregroundStyle(DS.Colors.inkMuted)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(DS.Colors.well, in: Capsule())
            }

            GeometryReader { proxy in
                let width = max(proxy.size.width, 1)
                let knobX = min(max(fraction * width, 18), width - 18)

                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: DS.Radius.action, style: .continuous)
                        .fill(LinearGradient(colors: stops, startPoint: .leading, endPoint: .trailing))
                        .overlay {
                            RoundedRectangle(cornerRadius: DS.Radius.action, style: .continuous)
                                .strokeBorder(DS.Colors.hair, lineWidth: 1)
                        }

                    Circle()
                        .fill(RGB(kelvin: kelvin).color)
                        .frame(width: 28, height: 28)
                        .overlay { Circle().strokeBorder(.white, lineWidth: 3) }
                        .shadow(color: .black.opacity(0.35), radius: 5, y: 2)
                        .position(x: knobX, y: proxy.size.height / 2)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { gesture in
                            isDragging = true
                            let pct = min(max(gesture.location.x / width, 0), 1)
                            kelvin = range.lowerBound + pct * (range.upperBound - range.lowerBound)
                            onCommit(RGB(kelvin: kelvin))
                        }
                        .onEnded { _ in isDragging = false }
                )
            }
            .frame(height: 40)
            .scaleEffect(isDragging ? 1.012 : 1)
            .animation(DS.Motion.standard, value: isDragging)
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
