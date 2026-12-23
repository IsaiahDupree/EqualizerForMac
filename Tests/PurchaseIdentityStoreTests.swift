import Foundation
import Testing
@testable import SonanceEQ

struct PurchaseIdentityStoreTests {
    @Test func restartPreservesOnlyTheAnonymousLookupKey() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = PurchaseIdentityStore(directory: root, storeSigned: true)
        let key = "$RCAnonymousID:" + UUID().uuidString.lowercased().replacingOccurrences(of: "-", with: "")
        #expect(store.load() == nil)
        try store.remember(key)
        #expect(PurchaseIdentityStore(directory: root, storeSigned: true).load() == key)
        #expect(PurchaseIdentityStore(directory: root, storeSigned: false).load() == nil)
        let files = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
        #expect(files.count == 1)
        let file = try #require(files.first)
        #expect(try String(contentsOf: file, encoding: .utf8) == key)
        #expect(try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int == 0o600)
        try store.remember(UUID().uuidString)
        #expect(store.load() == key)
        try Data(key.dropLast().utf8).write(to: file)
        #expect(store.load() == nil)
        try store.remember(key)
        #expect(store.load() == key)
    }
}
