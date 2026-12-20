import SwiftUI
import WidgetKit

@main
struct LumiWidgetBundle: WidgetBundle {
    var body: some Widget {
        LightsWidget()
        RemoteWidget()
        BrightnessWidget()
        ColoursWidget()
        ModeWidget()
        ModesWidget()
        EffectsWidget()
        MovieWidget()
        AutomationWidget()
        #if canImport(ActivityKit) && os(iOS)
        LumiLiveActivity()
        #endif
        Controls().body
    }
}

private struct Controls: WidgetBundle {
    var body: some Widget {
        LightsControl()
        MovieControl()
        ModeControl()
        SleepTimerControl()
    }
}

struct SnapshotEntry: TimelineEntry {
    let date: Date
    let snapshot: Snapshot
    var modes: [Preset] = []

    var problem: String? {
        guard let problem = snapshot.problem, date < problem.ends else { return nil }
        return problem.text
    }

    /// One entry, plus another to clear a problem message once it has been seen.
    static func timeline(_ snapshot: Snapshot, modes: [Preset] = []) -> Timeline<SnapshotEntry> {
        var entries = [SnapshotEntry(date: .now, snapshot: snapshot, modes: modes)]
        if let ends = snapshot.problem?.ends, ends > .now {
            entries.append(SnapshotEntry(date: ends, snapshot: snapshot, modes: modes))
        }
        // The app asks for a reload whenever something changes.
        return Timeline(entries: entries, policy: .never)
    }
}

/// For widgets with nothing to configure.
struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry { SnapshotEntry(date: .now, snapshot: .sample) }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(SnapshotEntry(date: .now, snapshot: context.isPreview ? .sample : .load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        completion(SnapshotEntry.timeline(.load()))
    }
}

extension View {
    /// Shows a new state at once. The system's crossfade could stall, leaving the old text over the new light.
    func changesInstantly() -> some View {
        contentTransition(.identity)
            .transition(.identity)
            .transaction { $0.animation = nil }
    }
}
