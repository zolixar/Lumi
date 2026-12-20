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
                .activityBackgroundTint(Color.skirting)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(state.primaryColour.color)
                            .frame(width: 14, height: 14)
                            .shadow(color: state.primaryColour.color.opacity(0.9), radius: 5)
                        Text(state.title)
                            .font(.headline)
                            .lineLimit(1)
                    }
                    .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if let end = state.timerEnd {
                        Text(timerInterval: Date.now...max(Date.now, end), countsDown: true)
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(Color.accent)
                            .padding(.trailing, 4)
                    } else {
                        Text("LIVE")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(state.primaryColour.color.opacity(0.28), in: Capsule())
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 10) {
                        LookSample(colours: [state.primaryColour, state.secondaryColour, state.primaryColour], ledCount: 6)
                            .frame(height: 36)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        HStack {
                            Text(state.subtitle)
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.8))
                                .lineLimit(1)
                            Spacer()
                            stopAction(for: state.kind)
                        }
                    }
                }
            } compactLeading: {
                Image(systemName: icon(for: state.kind))
                    .foregroundStyle(state.primaryColour.color)
            } compactTrailing: {
                if let end = state.timerEnd {
                    Text(timerInterval: Date.now...max(Date.now, end), countsDown: true)
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(Color.accent)
                        .frame(maxWidth: 48)
                } else {
                    Circle()
                        .fill(state.primaryColour.color)
                        .frame(width: 10, height: 10)
                        .shadow(color: state.primaryColour.color, radius: 4)
                }
            } minimal: {
                Image(systemName: icon(for: state.kind))
                    .foregroundStyle(state.primaryColour.color)
            }
        }
    }

    private func lockScreenView(_ state: LumiActivityAttributes.ContentState) -> some View {
        ZStack {
            LookSample(colours: [state.primaryColour, state.secondaryColour, state.primaryColour], ledCount: 6)
                .overlay(Color.skirting.opacity(0.42))
            HStack(spacing: 12) {
                Image(systemName: icon(for: state.kind))
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(.black.opacity(0.32), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.title)
                        .font(.system(size: 20, weight: .semibold).width(.condensed))
                    if let end = state.timerEnd {
                        Text("Fading off in \(Text(timerInterval: Date.now...max(Date.now, end), countsDown: true))")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.86))
                    } else {
                        Text(state.subtitle)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.86))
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
                Text("Stop")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.white.opacity(0.22), in: Capsule())
            }
            .buttonStyle(.plain)
        case .sleepTimer:
            Button(intent: CancelWidgetSleepTimerIntent()) {
                Text("Cancel")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.white.opacity(0.22), in: Capsule())
            }
            .buttonStyle(.plain)
        case .scene:
            Button(intent: SetLightsIntent(false)) {
                Text("Turn off")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.white.opacity(0.22), in: Capsule())
            }
            .buttonStyle(.plain)
        }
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
