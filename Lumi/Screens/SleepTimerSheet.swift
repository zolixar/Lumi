import SwiftUI

/// Turns the lights off after a while, with a gentle fade. It is used in the dark, so it is always dark itself.
struct SleepTimerSheet: View {
    @State private var customMinutes = 20
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                HStack {
                    Text("Sleep timer")
                        .textRole(.title)
                        .foregroundStyle(DS.Colors.ink)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    CircleIconButton(systemName: "xmark", accessibilityLabel: "Done") { dismiss() }
                }
                if let endsAt = Lights.activeSleepTimerEndsAt {
                    running(until: endsAt)
                } else {
                    choices
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .onLitWall()
        .presentationBackground(DS.Gradients.night)
        .presentationDragIndicator(.hidden)
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(470)])
    }

    private func running(until endsAt: Date) -> some View {
        VStack(spacing: 18) {
            TimelineView(Lights.ticks(to: endsAt)) { context in
                GlassRingMedallion(
                    progress: Lights.sleepTimerFraction(at: context.date),
                    valueText: Lights.countdown(to: endsAt, from: context.date),
                    label: "until off",
                    color: DS.Colors.sigSleep, highlight: DS.Colors.sigAI,
                    lineWidth: 18, nocturnal: true, valueRole: .metric
                )
                .frame(width: 208, height: 208)
            }
            Text("The light fades over the last 2 minutes, then switches off.")
                .textRole(.secondary)
                .foregroundStyle(DS.Colors.inkMutedOnGlass)
                .multilineTextAlignment(.center)
            Button("Cancel sleep timer") {
                Lights.cancelSleepTimer()
                dismiss()
            }
            .buttonStyle(SecondaryButtonStyle(fillsWidth: true))
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var choices: some View {
        Text("The light fades over the last 2 minutes, then switches off.")
            .textRole(.secondary)
            .foregroundStyle(DS.Colors.inkMutedOnGlass)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)

        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            ForEach([15, 30, 45, 60], id: \.self) { mins in
                Button {
                    Lights.startSleepTimer(minutes: mins)
                    dismiss()
                } label: {
                    VStack(spacing: 2) {
                        Text("\(mins)")
                            .textRole(.metric)
                            .foregroundStyle(DS.Colors.ink)
                        Text("minutes")
                            .textRole(.caption)
                            .foregroundStyle(DS.Colors.inkMutedOnGlass)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .nightCard()
                }
                .buttonStyle(PressStyle())
                .accessibilityElement(children: .combine)
            }
        }

        VStack(spacing: 14) {
            Stepper(value: $customMinutes, in: 5...180, step: 5) {
                HStack(spacing: 6) {
                    Text("Custom").foregroundStyle(DS.Colors.inkMutedOnGlass)
                    Text("\(customMinutes) min").monospacedDigit().foregroundStyle(DS.Colors.ink)
                }
                .textRole(.row)
            }
            Button("Start \(customMinutes) minute timer") {
                Lights.startSleepTimer(minutes: customMinutes)
                dismiss()
            }
            .monospacedDigit()
            .buttonStyle(PrimaryButtonStyle(fillsWidth: true))
        }
        .padding(16)
        .nightCard()
    }
}

extension View {
    /// A card on the night.
    func nightCard(radius: CGFloat = DS.Radius.media) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(DS.Colors.nightCard, in: shape)
            .overlay(shape.strokeBorder(DS.Wall.gleam.opacity(0.09)))
    }
}
