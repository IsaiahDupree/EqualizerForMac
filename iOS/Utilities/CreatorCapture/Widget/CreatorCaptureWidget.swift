import SwiftUI
import WidgetKit

private struct CreatorCaptureWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: CreatorCaptureWidgetSnapshot
}

private struct CreatorCaptureWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> CreatorCaptureWidgetEntry {
        CreatorCaptureWidgetEntry(date: .now, snapshot: .empty)
    }

    func getSnapshot(in context: Context, completion: @escaping (CreatorCaptureWidgetEntry) -> Void) {
        completion(CreatorCaptureWidgetEntry(date: .now, snapshot: CreatorCaptureWidgetBridge.read()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CreatorCaptureWidgetEntry>) -> Void) {
        let entry = CreatorCaptureWidgetEntry(date: .now, snapshot: CreatorCaptureWidgetBridge.read())
        completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(60 * 60))))
    }
}

struct CreatorCaptureWidget: Widget {
    let kind = CreatorCaptureWidgetBridge.kind

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: CreatorCaptureWidgetProvider()) { entry in
            CreatorCaptureWidgetView(snapshot: entry.snapshot)
                .containerBackground(.background, for: .widget)
                .widgetURL(URL(string: "creatorcapture://open")!)
        }
        .configurationDisplayName("Creator Capture")
        .description("See your shoot, shot, and media counts without revealing project names or images.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct CreatorCaptureWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let snapshot: CreatorCaptureWidgetSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: family == .systemSmall ? 8 : 12) {
            Label("Creator Capture", systemImage: "camera.macro")
                .font(.headline)
                .lineLimit(1)
            Spacer(minLength: 0)
            if snapshot.isAvailable {
                if family == .systemSmall {
                    smallSummary
                } else {
                    mediumSummary
                }
            } else {
                Text("Open the app to review your library.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }
            Spacer(minLength: 0)
            Label(snapshot.isAvailable ? "Open shoot list" : "Open app", systemImage: "arrow.up.right.square")
                .font(.caption.weight(.semibold))
                .lineLimit(1)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var smallSummary: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(snapshot.projectCount)")
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .contentTransition(.numericText())
            Text("shoots · \(snapshot.shotCount) shots")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text("\(snapshot.mediaCount) media items")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private var mediumSummary: some View {
        HStack(alignment: .center, spacing: 0) {
            count(snapshot.projectCount, label: "shoots", symbol: "folder")
            Spacer(minLength: 8)
            count(snapshot.shotCount, label: "shots", symbol: "list.bullet")
            Spacer(minLength: 8)
            count(snapshot.mediaCount, label: "media", symbol: "photo.on.rectangle")
        }
    }

    private func count(_ value: Int, label: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(value)")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .contentTransition(.numericText())
            Label(label, systemImage: symbol)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}

@main
struct CreatorCaptureWidgetBundle: WidgetBundle {
    var body: some Widget {
        CreatorCaptureWidget()
    }
}
