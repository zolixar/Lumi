import SwiftUI

/// Tactile luminous pill slider styled to match Lumi's physical dark panels:
/// thick recessed track filled with the active light colour (or accent), live readout, and crisp haptic detents.
struct LuminousSlider: View {
    var title: String
    var icon: String
    var fillColour: Color
    var range: ClosedRange<Int>
    @Binding var value: Int
    var valueLabel: ((Int) -> String)?

    @State private var detent = 0
    @State private var isDragging = false

    private var fraction: Double {
        let span = Double(range.upperBound - range.lowerBound)
        guard span > 0 else { return 0 }
        return min(max(Double(value - range.lowerBound) / span, 0), 1)
    }

    var body: some View {
        GeometryReader { proxy in
            let width = max(proxy.size.width, 1)
            let fillWidth = max(44, width * fraction)

            ZStack(alignment: .leading) {
                // Recessed track well
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.black.opacity(0.32))

                // Luminous filled bar
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [fillColour.mix(with: .white, by: 0.14), fillColour.opacity(0.88)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: fillWidth)
                    .shadow(color: fillColour.opacity(isDragging ? 0.5 : 0.28), radius: isDragging ? 10 : 6)

                // Labels overlay (readable on both dark track & bright fill via subtle shadow)
                HStack(spacing: 8) {
                    Image(systemName: icon)
                        .font(.subheadline.weight(.semibold))
                    Text(title)
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    Text(valueLabel?(value) ?? "\(value)%")
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .contentTransition(.numericText())
                }
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.55), radius: 3, y: 1)
                .padding(.horizontal, 14)
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(.white.opacity(isDragging ? 0.28 : 0.1), lineWidth: 1)
            }
            .scaleEffect(isDragging ? 1.015 : 1)
            .animation(.snappy(duration: 0.16), value: isDragging)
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
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.9))
                Spacer()
                Text("\(String(Int(kelvin.rounded())))K · \(warmthName)")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            GeometryReader { proxy in
                let width = max(proxy.size.width, 1)
                let knobX = min(max(fraction * width, 16), width - 16)

                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(LinearGradient(colors: stops, startPoint: .leading, endPoint: .trailing))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(.white.opacity(0.22), lineWidth: 1)
                        }

                    Circle()
                        .fill(RGB(kelvin: kelvin).color)
                        .frame(width: 28, height: 28)
                        .overlay { Circle().strokeBorder(.white, lineWidth: 3) }
                        .shadow(color: .black.opacity(0.45), radius: 5, y: 2)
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
            .scaleEffect(isDragging ? 1.015 : 1)
            .animation(.snappy(duration: 0.15), value: isDragging)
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
