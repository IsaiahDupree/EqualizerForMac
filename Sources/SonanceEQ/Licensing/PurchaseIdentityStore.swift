import Foundation
import Security

/// macOS can acknowledge a preferences write in memory and reject it on disk.
/// Preserve RevenueCat's own anonymous ID across launches. Never create an ID here,
/// store an entitlement or associate a customer with the optional metrics identifier.
struct PurchaseIdentityStore {
    private let file: URL

    init(directory: URL = URL.applicationSupportDirectory.appendingPathComponent("SonanceEQ/Purchases"),
         storeSigned: Bool = PurchaseIdentityStore.isStoreSigned) {
        file = directory.appendingPathComponent(storeSigned ? "store-v1" : "development-v1")
    }

    // Keep a locally signed tester's fallback separate from the App Store copy.
    // This selects a file only. RevenueCat still verifies all purchases.
    static var isStoreSigned: Bool {
        var code: SecCode?
        var requirement: SecRequirement?
        let store = "anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.9]"
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
              SecRequirementCreateWithString(store as CFString, [], &requirement) == errSecSuccess,
              let requirement else { return false }
        return SecCodeCheckValidity(code, [], requirement) == errSecSuccess
    }

    func load() -> String? {
        guard let value = try? String(contentsOf: file, encoding: .utf8),
              Self.isAnonymousID(value) else { return nil }
        return value
    }

    func remember(_ value: String) throws {
        guard Self.isAnonymousID(value), load() != value else { return }
        let directory = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        try Data(value.utf8).write(to: file, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }

    // Accept only the format issued by the pinned SDK. On a miss let the SDK
    // recover its own cached session or create a new anonymous customer.
    private static func isAnonymousID(_ value: String) -> Bool {
        let prefix = "$RCAnonymousID:"
        return value.hasPrefix(prefix) && value.utf8.count == prefix.utf8.count + 32
            && value.dropFirst(prefix.count).allSatisfy { $0.isASCII && $0.isHexDigit }
    }
}
