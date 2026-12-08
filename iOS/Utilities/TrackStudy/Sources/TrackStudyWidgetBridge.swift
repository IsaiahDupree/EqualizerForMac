import Foundation

struct TrackStudyWidgetSnapshot: Codable {
    let hasTrack: Bool
    let markerCount: Int
    let loopCount: Int
    let hasAnalysis: Bool
    let isAvailable: Bool

    static let empty = TrackStudyWidgetSnapshot(
        hasTrack: false,
        markerCount: 0,
        loopCount: 0,
        hasAnalysis: false,
        isAvailable: false
    )
}

enum TrackStudyWidgetBridge {
    static let appGroupID = "group.com.isaiahdupree.trackstudy"
    static let kind = "TrackStudyWidget"
    private static let snapshotKey = "TrackStudy.widgetSnapshot.v1"

    static func write(_ snapshot: TrackStudyWidgetSnapshot) {
        guard let defaults = UserDefaults(suiteName: appGroupID),
              let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: snapshotKey)
    }

    static func read() -> TrackStudyWidgetSnapshot {
        guard let defaults = UserDefaults(suiteName: appGroupID),
              let data = defaults.data(forKey: snapshotKey),
              let snapshot = try? JSONDecoder().decode(TrackStudyWidgetSnapshot.self, from: data) else {
            return .empty
        }
        return snapshot
    }
}
