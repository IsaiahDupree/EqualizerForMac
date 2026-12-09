import SwiftUI
import WidgetKit

private struct PocketBriefWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: PocketBriefWidgetSnapshot
}

private struct PocketBriefWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> PocketBriefWidgetEntry {
        PocketBriefWidgetEntry(date: .now, snapshot: .empty)
    }

    func getSnapshot(in context: Context, completion: @escaping (PocketBriefWidgetEntry) -> Void) {
        completion(PocketBriefWidgetEntry(date: .now, snapshot: PocketBriefWidgetBridge.read()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PocketBriefWidgetEntry>) -> Void) {
        let entry = PocketBriefWidgetEntry(date: .now, snapshot: PocketBriefWidgetBridge.read())
        completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(60 * 60))))
    }
}

struct PocketBriefWidget: Widget {
    let kind = PocketBriefWidgetBridge.kind

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PocketBriefWidgetProvider()) { entry in
            PocketBriefWidgetView(snapshot: entry.snapshot)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("BriefStack")
        .description("Open your latest document brief without showing its title on the Home or Lock Screen.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct PocketBriefWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let snapshot: PocketBriefWidgetSnapshot

    private var destination: URL {
        if !snapshot.isAvailable {
            return URL(string: "pocketbrief://library")!
        }
        return URL(string: snapshot.hasDocument ? "pocketbrief://latest" : "pocketbrief://import")!
    }

    private var message: String {
        guard snapshot.isAvailable else { return "Open BriefStack to refresh the widget status." }
        guard snapshot.hasDocument else { return "Import a document to get started." }
        return snapshot.hasBrief ? "Your latest brief is ready to review." : "Your latest document is ready for a brief."
    }

    private var actionTitle: String {
        guard snapshot.isAvailable else { return "Open BriefStack" }
        guard snapshot.hasDocument else { return "Import document" }
        return snapshot.hasBrief ? "Review latest" : "Create brief"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: family == .systemSmall ? 8 : 12) {
            Label("BriefStack", systemImage: "doc.text.magnifyingglass")
                .font(.headline)
                .lineLimit(1)
            Spacer(minLength: 0)
            Text(message)
                .font(family == .systemSmall ? .caption : .subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(3)
            Spacer(minLength: 0)
            Link(destination: destination) {
                Label(actionTitle, systemImage: snapshot.hasDocument ? "arrow.up.right.square" : "plus")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

@main
struct PocketBriefWidgetBundle: WidgetBundle {
    var body: some Widget {
        PocketBriefWidget()
    }
}
