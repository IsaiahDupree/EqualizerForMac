import SwiftUI
import WidgetKit

private struct TrackStudyWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: TrackStudyWidgetSnapshot
}

private struct TrackStudyWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> TrackStudyWidgetEntry {
        TrackStudyWidgetEntry(date: .now, snapshot: .empty)
    }

    func getSnapshot(in context: Context, completion: @escaping (TrackStudyWidgetEntry) -> Void) {
        completion(TrackStudyWidgetEntry(date: .now, snapshot: TrackStudyWidgetBridge.read()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TrackStudyWidgetEntry>) -> Void) {
        let entry = TrackStudyWidgetEntry(date: .now, snapshot: TrackStudyWidgetBridge.read())
        completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(60 * 60))))
    }
}

struct TrackStudyWidget: Widget {
    let kind = TrackStudyWidgetBridge.kind

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TrackStudyWidgetProvider()) { entry in
            TrackStudyWidgetView(snapshot: entry.snapshot)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Track Study")
        .description("Return to local music practice without showing track names on the Home Screen.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct TrackStudyWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let snapshot: TrackStudyWidgetSnapshot

    private var message: String {
        guard snapshot.isAvailable else { return "Open Track Study to check the local library." }
        guard snapshot.hasTrack else { return "Import an audio file to start a practice shelf." }
        if snapshot.markerCount == 0, snapshot.loopCount == 0 {
            return snapshot.hasAnalysis ? "Your selected track is analyzed and ready." : "Your selected track is ready for practice."
        }
        let markers = "\(snapshot.markerCount) practice point\(snapshot.markerCount == 1 ? "" : "s")"
        let loops = "\(snapshot.loopCount) saved loop\(snapshot.loopCount == 1 ? "" : "s")"
        return [snapshot.markerCount > 0 ? markers : nil, snapshot.loopCount > 0 ? loops : nil]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: family == .systemSmall ? 8 : 12) {
            Label("Track Study", systemImage: "music.note.list")
                .font(.headline)
                .lineLimit(1)
            Spacer(minLength: 0)
            Text(message)
                .font(family == .systemSmall ? .caption : .subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(3)
            Spacer(minLength: 0)
            Link(destination: URL(string: "trackstudy://practice")!) {
                Label(snapshot.hasTrack ? "Open practice" : "Open library", systemImage: "arrow.up.right.square")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

@main
struct TrackStudyWidgetBundle: WidgetBundle {
    var body: some Widget {
        TrackStudyWidget()
    }
}
