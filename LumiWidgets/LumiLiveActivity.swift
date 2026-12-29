#if canImport(ActivityKit) && os(iOS)
import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// Dynamic Island & Lock Screen Live Activity for Movie Mode, Sleep Timers, and Living Light scenes.
struct LumiLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LumiActivityAttributes.self) { context in
            lockScreenView(context.state)
                .activityBackgroundTint(DS.Colors.groundDark)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(state.primaryColour.color)
                            .frame(width: 13, height: 13)
                            .shadow(color: state.primaryColour.color.opacity(0.85), radius: 5)
                        Text(state.title)
                            .font(DS.Font.cardTitle(16))
                            .lineLimit(1)
                    }
                    .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if let end = state.timerEnd {
                        Text(timerInterval: Date.now...max(Date.now, end), countsDown: true)
                            .font(DS.Font.rowMetric(15))
                            .foregroundStyle(DS.Colors.amber)
                            .padding(.trailing, 4)
                    } else {
                        Text("LIVE")
                            .font(DS.Font.microPill)
                            .tracking(0.6)
                            .foregroundStyle(DS.Colors.greenLift)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(DS.Colors.green.opacity(0.18), in: Capsule())
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 10) {
                        LookSample(colours: [state.primaryColour, state.secondaryColour, state.primaryColour], ledCount: 6)
                            .frame(height: 36)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(.white.opacity(0.10), lineWidth: 1)
                            }
                        HStack {
                            Text(state.subtitle)
                                .font(.caption)
                                .foregroundStyle(DS.Colors.inkMutedDark)
                                .lineLimit(1)
                            Spacer()
                            stopAction(for: state.kind)
                        }
                    }
                }
            } compactLeading: {
                Image(systemName: icon(for: state.kind))
                    .foregroundStyle(state.kind == .sleepTimer ? DS.Colors.amber : state.primaryColour.color)
            } compactTrailing: {
                if let end = state.timerEnd {
                    Text(timerInterval: Date.now...max(Date.now, end), countsDown: true)
                        .font(DS.Font.rowMetric(12))
                        .foregroundStyle(DS.Colors.amber)
                        .frame(maxWidth: 48)
                } else {
                    Circle()
                        .fill(state.primaryColour.color)
                        .frame(width: 10, height: 10)
                        .shadow(color: state.primaryColour.color, radius: 4)
                }
            } minimal: {
                Image(systemName: icon(for: state.kind))
                    .foregroundStyle(state.kind == .sleepTimer ? DS.Colors.amber : state.primaryColour.color)
            }
        }
    }

    private func lockScreenView(_ state: LumiActivityAttributes.ContentState) -> some View {
        ZStack {
            LookSample(colours: [state.primaryColour, state.secondaryColour, state.primaryColour], ledCount: 6)
                .overlay(DS.Colors.groundDark.opacity(0.48))
            HStack(spacing: 12) {
                Image(systemName: icon(for: state.kind))
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(Color(hex: 0x2B2B30, opacity: 0.75), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(.white.opacity(0.14), lineWidth: 1)
                    }
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.title)
                        .font(DS.Font.cardTitle(18))
                        .tracking(-0.3)
                    if let end = state.timerEnd {
                        Text("Fading off in \(Text(timerInterval: Date.now...max(Date.now, end), countsDown: true))")
                            .font(DS.Font.rowMetric(12.5))
                            .foregroundStyle(.white.opacity(0.84))
                    } else {
                        Text(state.subtitle)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.84))
                    }
                }
                Spacer()
                stopAction(for: state.kind)
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.45), radius: 4)
            .padding(14)
        }
    }

    @ViewBuilder
    private func stopAction(for kind: LumiActivityAttributes.Kind) -> some View {
        switch kind {
        case .movie:
            Button(intent: SetMovieIntent(false)) {
                pillButtonLabel("Stop")
            }
            .buttonStyle(.plain)
        case .sleepTimer:
            Button(intent: CancelWidgetSleepTimerIntent()) {
                pillButtonLabel("Cancel")
            }
            .buttonStyle(.plain)
        case .scene:
            Button(intent: SetLightsIntent(false)) {
                pillButtonLabel("Turn off")
            }
            .buttonStyle(.plain)
        }
    }

    private func pillButtonLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(DS.Colors.wellDark.opacity(0.88), in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 1))
    }

    private func icon(for kind: LumiActivityAttributes.Kind) -> String {
        switch kind {
        case .movie: "tv.fill"
        case .sleepTimer: "moon.zzz.fill"
        case .scene: "sparkles"
        }
    }
}
#endif
