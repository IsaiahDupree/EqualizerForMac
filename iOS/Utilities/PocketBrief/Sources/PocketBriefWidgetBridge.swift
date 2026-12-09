import Foundation

struct PocketBriefWidgetSnapshot: Codable {
    let isAvailable: Bool
    let hasDocument: Bool
    let hasBrief: Bool

    private enum CodingKeys: String, CodingKey { case isAvailable, hasDocument, hasBrief }

    init(hasDocument: Bool, hasBrief: Bool, isAvailable: Bool = true) {
        self.isAvailable = isAvailable
        self.hasDocument = hasDocument
        self.hasBrief = hasBrief
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        isAvailable = try values.decodeIfPresent(Bool.self, forKey: .isAvailable) ?? true
        hasDocument = try values.decode(Bool.self, forKey: .hasDocument)
        hasBrief = try values.decode(Bool.self, forKey: .hasBrief)
    }

    static let empty = PocketBriefWidgetSnapshot(hasDocument: false, hasBrief: false)
    static let unavailable = PocketBriefWidgetSnapshot(hasDocument: false, hasBrief: false, isAvailable: false)
}

enum PocketBriefWidgetBridge {
    static let appGroupID = "group.com.isaiahdupree.pocketbrief"
    static let kind = "PocketBriefWidget"
    private static let snapshotKey = "PocketBrief.widgetSnapshot.v1"

    @discardableResult
    static func write(_ snapshot: PocketBriefWidgetSnapshot) -> Bool {
        guard let defaults = UserDefaults(suiteName: appGroupID),
              let data = try? JSONEncoder().encode(snapshot) else { return false }
        defaults.set(data, forKey: snapshotKey)
        return true
    }

    static func read() -> PocketBriefWidgetSnapshot {
        guard let defaults = UserDefaults(suiteName: appGroupID) else { return .unavailable }
        guard let data = defaults.data(forKey: snapshotKey) else { return .empty }
        guard let snapshot = try? JSONDecoder().decode(PocketBriefWidgetSnapshot.self, from: data) else {
            return .unavailable
        }
        return snapshot
    }
}
