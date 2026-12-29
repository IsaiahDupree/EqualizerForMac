import Foundation
import Security

/// The app is the sole writer. The audio extension reads a single snapshot off
/// its render thread; it never performs StoreKit or preferences I/O in render.
enum SonanceSharedAccess {
#if SONANCE_MOBILE
    // Both signed products list the same, dedicated keychain group first.
    // Only the store app grants access. The AU reads it off its render thread.
    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "com.isaiahdupree.SonanceEQ.Mobile.access",
         kSecAttrAccount as String: "entitlement-v1"]
    }

    static var snapshot: Data? {
        get {
            var read = query
            read[kSecReturnData as String] = true
            var result: CFTypeRef?
            guard SecItemCopyMatching(read as CFDictionary, &result) == errSecSuccess else { return nil }
            return result as? Data
        }
        set {
            guard let newValue else {
                SecItemDelete(query as CFDictionary)
                return
            }
            let update = [kSecValueData as String: newValue]
            if SecItemUpdate(query as CFDictionary, update as CFDictionary) == errSecItemNotFound {
                var item = query
                item[kSecValueData as String] = newValue
                item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
                SecItemAdd(item as CFDictionary, nil)
            }
        }
    }

    private struct Access: Codable {
        let trialEnd: Date
        let verifiedPro: Bool
    }

    static func write(trialEnd: Date, verifiedPro: Bool) {
        snapshot = try? JSONEncoder().encode(Access(trialEnd: trialEnd, verifiedPro: verifiedPro))
    }

    static func hasAccess(at date: Date = .now) -> Bool {
        guard let snapshot, let access = try? JSONDecoder().decode(Access.self, from: snapshot) else { return false }
        return access.verifiedPro || date < access.trialEnd
    }
#else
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
#endif
}
