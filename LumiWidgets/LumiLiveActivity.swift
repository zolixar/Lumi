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
                .activityBackgroundTint(DS.Colors.night)
                .activitySystemActionForegroundColor(DS.Wall.gleam)
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(state.primaryColour.color)
                            .frame(width: 13, height: 13)
                        Text(state.title)
                            .textRole(.heading)
                            .foregroundStyle(DS.Colors.ink)
                            .lineLimit(1)
                    }
                    .padding(.leading, 4)
                    .onLitWall()
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Group {
                        if let end = state.timerEnd {
                            Text(timerInterval: Date.now...max(Date.now, end), countsDown: true)
                                .textRole(.secondary, weight: .semibold)
                                .monospacedDigit()
                                .foregroundStyle(DS.Colors.ink)
                                .multilineTextAlignment(.trailing)
                                .padding(.trailing, 4)
                        } else {
                            StatusLabel(text: "Live", isActive: true)
                        }
                    }
                    .onLitWall()
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 10) {
                        wall(state)
                            .frame(height: 36)
                            .pictureTile(radius: DS.Radius.row)
                        HStack {
                            Text(state.subtitle)
                                .textRole(.caption)
                                .foregroundStyle(DS.Colors.inkMutedOnGlass)
                                .lineLimit(1)
                            Spacer()
                            stopAction(for: state.kind)
                        }
                    }
                    // The island is black in both themes, so its words are always light.
                    .onLitWall()
                }
            } compactLeading: {
                Image(systemName: icon(for: state.kind))
                    .foregroundStyle(DS.Wall.gleam)
            } compactTrailing: {
                if let end = state.timerEnd {
                    Text(timerInterval: Date.now...max(Date.now, end), countsDown: true)
                        .textRole(.caption, weight: .semibold)
                        .monospacedDigit()
                        .foregroundStyle(DS.Wall.gleam)
                        .frame(maxWidth: 48)
                } else {
                    Circle()
                        .fill(state.primaryColour.color)
                        .frame(width: 10, height: 10)
                }
            } minimal: {
                Image(systemName: icon(for: state.kind))
                    .foregroundStyle(DS.Wall.gleam)
            }
        }
    }

    private func lockScreenView(_ state: LumiActivityAttributes.ContentState) -> some View {
        ZStack {
            // The light falls in from the side, faint enough for the words to stay clear on the night.
            DS.Colors.night
            LinearGradient(colors: [state.primaryColour.color.opacity(0.26), state.secondaryColour.color.opacity(0.1), DS.Colors.night.opacity(0)],
                           startPoint: .leading, endPoint: .trailing)
            HStack(spacing: 12) {
                Image(systemName: icon(for: state.kind))
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.title)
                        .textRole(.heading)
                    if let end = state.timerEnd {
                        Text("Fading off in \(Text(timerInterval: Date.now...max(Date.now, end), countsDown: true))")
                            .textRole(.caption)
                            .monospacedDigit()
                            .foregroundStyle(DS.Colors.inkMutedOnGlass)
                    } else {
                        Text(state.subtitle)
                            .textRole(.caption)
                            .foregroundStyle(DS.Colors.inkMutedOnGlass)
                    }
                }
                Spacer()
                stopAction(for: state.kind)
            }
            .foregroundStyle(DS.Colors.ink)
            .padding(14)
        }
        .onLitWall()
    }

    private func wall(_ state: LumiActivityAttributes.ContentState) -> LookSample {
        var sample = LookSample(colours: [state.primaryColour, state.secondaryColour, state.primaryColour], ledCount: 6)
        sample.isLabelled = false
        return sample
    }

    @ViewBuilder
    private func stopAction(for kind: LumiActivityAttributes.Kind) -> some View {
        switch kind {
        case .movie:
            Button(intent: SetMovieIntent(false)) {
                Text("Stop")
            }
            .buttonStyle(SecondaryButtonStyle(size: .compact))
        case .sleepTimer:
            Button(intent: CancelWidgetSleepTimerIntent()) {
                Text("Cancel")
            }
            .buttonStyle(SecondaryButtonStyle(size: .compact))
        case .scene:
            Button(intent: SetLightsIntent(false)) {
                Text("Turn off")
            }
            .buttonStyle(SecondaryButtonStyle(size: .compact))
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
