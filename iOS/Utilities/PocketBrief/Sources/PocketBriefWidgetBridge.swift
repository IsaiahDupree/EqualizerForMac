import Foundation

struct PocketBriefWidgetSnapshot: Codable {
    let hasDocument: Bool
    let hasBrief: Bool

    static let empty = PocketBriefWidgetSnapshot(hasDocument: false, hasBrief: false)
}

enum PocketBriefWidgetBridge {
    static let appGroupID = "group.com.isaiahdupree.pocketbrief"
    static let kind = "PocketBriefWidget"
    private static let snapshotKey = "PocketBrief.widgetSnapshot.v1"

    static func write(_ snapshot: PocketBriefWidgetSnapshot) {
        guard let defaults = UserDefaults(suiteName: appGroupID),
              let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: snapshotKey)
    }

    static func read() -> PocketBriefWidgetSnapshot {
        guard let defaults = UserDefaults(suiteName: appGroupID),
              let data = defaults.data(forKey: snapshotKey),
              let snapshot = try? JSONDecoder().decode(PocketBriefWidgetSnapshot.self, from: data) else {
            return .empty
        }
        return snapshot
    }
}
