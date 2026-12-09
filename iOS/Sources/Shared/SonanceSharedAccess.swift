import Foundation

/// The app is the sole writer. The audio extension reads a single snapshot off
/// its render thread; it never performs StoreKit or preferences I/O in render.
enum SonanceSharedAccess {
    static let group = "group.com.isaiahdupree.SonanceEQ"
    private static let key = "sonance.access.snapshot.v1"

    static func write(trialEnd: Date, verifiedPro: Bool) {
        UserDefaults(suiteName: group)?.set(["trialEnd": trialEnd.timeIntervalSince1970,
                                             "verifiedPro": verifiedPro], forKey: key)
    }

    static func hasAccess(at date: Date = .now) -> Bool {
        guard let snapshot = UserDefaults(suiteName: group)?.dictionary(forKey: key),
              let end = snapshot["trialEnd"] as? Double, end.isFinite, end > 0,
              let pro = snapshot["verifiedPro"] as? Bool else { return false }
        return pro || date.timeIntervalSince1970 < end
    }
}
