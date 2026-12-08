import Foundation

struct CreatorCaptureWidgetSnapshot: Codable {
    let projectCount: Int
    let shotCount: Int
    let mediaCount: Int
    let isAvailable: Bool

    static let empty = CreatorCaptureWidgetSnapshot(
        projectCount: 0,
        shotCount: 0,
        mediaCount: 0,
        isAvailable: false
    )
}

enum CreatorCaptureWidgetBridge {
    static let appGroupID = "group.com.isaiahdupree.creatorcapture"
    static let kind = "CreatorCaptureWidget"
    private static let snapshotKey = "CreatorCapture.widgetSnapshot.v1"

    static func write(_ snapshot: CreatorCaptureWidgetSnapshot) {
        guard let defaults = UserDefaults(suiteName: appGroupID),
              let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: snapshotKey)
    }

    static func read() -> CreatorCaptureWidgetSnapshot {
        guard let defaults = UserDefaults(suiteName: appGroupID),
              let data = defaults.data(forKey: snapshotKey),
              let snapshot = try? JSONDecoder().decode(CreatorCaptureWidgetSnapshot.self, from: data) else {
            return .empty
        }
        return snapshot
    }
}
