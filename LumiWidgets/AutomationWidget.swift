import SwiftUI
import WidgetKit

/// What your automations will do next.
struct AutomationWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "automation", provider: Provider()) { AutomationWidgetView(entry: $0) }
            .configurationDisplayName("Next automation")
            .description("See when your lights change next, and to what.")
            .supportedFamilies([.systemSmall, .accessoryRectangular, .accessoryInline])
            .contentMarginsDisabled()
    }

    private struct Provider: TimelineProvider {
        func placeholder(in context: Context) -> SnapshotEntry { SnapshotEntry(date: .now, snapshot: .sample) }

        func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
            completion(SnapshotEntry(date: .now, snapshot: context.isPreview ? .sample : .load()))
        }

        func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
            let snapshot = Snapshot.load()
            let dates = (snapshot.automations ?? []).changeDates(from: .now)
            completion(Timeline(entries: dates.map { SnapshotEntry(date: $0, snapshot: snapshot) }, policy: .atEnd))
        }
    }
}

private struct AutomationWidgetView: View {
    var entry: SnapshotEntry
    @Environment(\.widgetFamily) private var family

    private var next: Automation.Event? { entry.snapshot.automations?.nextEvent(after: entry.date) }

    var body: some View {
        Group {
            switch family {
            case .accessoryInline:
                if let next {
                    Label { Text("\(Text(next.date, style: .time)) \(name(next))") } icon: { Image(systemName: "clock.fill") }
                } else {
                    Label("No automations", systemImage: "clock")
                }
            case .accessoryRectangular:
                VStack(alignment: .leading) {
                    Label(next.map(name) ?? "No automations", systemImage: next?.look == nil ? "lightbulb.slash.fill" : "lightbulb.fill")
                        .font(.headline)
                        .lineLimit(1)
                    if let next { Text("\(day(next)), \(Text(next.date, style: .time))") } else { Text("Add one in Lumi") }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            default:
                VStack(alignment: .leading, spacing: 1) {
                    Spacer(minLength: 0)
                    if let next {
                        Text(day(next))
                            .font(DS.Font.rowLabel(13))
                            .foregroundStyle(.white.opacity(0.82))
                        Text(next.date, style: .time)
                            .font(DS.Font.metric(31))
                            .tracking(-0.7)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text(name(next))
                            .font(DS.Font.rowLabel(13.5))
                            .lineLimit(2)
                    } else {
                        Text("No automations")
                            .font(DS.Font.screenTitle(20))
                            .tracking(-0.4)
                        Text("Tap to add one")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.78))
                    }
                }
                .shadow(color: .black.opacity(0.4), radius: 4)
                .foregroundStyle(.white)
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        }
        .containerBackground(for: .widget) {
            if family == .systemSmall { next?.look.map { LookSample($0) } ?? .off(ledCount: 3) }
        }
        .widgetURL(URL(string: "lumi://automations"))
    }

    private func name(_ event: Automation.Event) -> String { event.look.map(entry.snapshot.name(of:)) ?? "Lights off" }

    private func day(_ event: Automation.Event) -> String {
        let calendar = Calendar.current
        if calendar.isDate(event.date, inSameDayAs: entry.date) { return "Today" }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: entry.date), calendar.isDate(event.date, inSameDayAs: tomorrow) {
            return "Tomorrow"
        }
        return event.date.formatted(.dateTime.weekday(.wide))
    }
}
