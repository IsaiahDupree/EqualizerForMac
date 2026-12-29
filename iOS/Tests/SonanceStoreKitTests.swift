import StoreKitTest
import XCTest
@testable import SonanceEQiOS

@MainActor
final class SonanceStoreKitTests: XCTestCase {
    func testPurchaseAndRefundUpdateProAccess() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SONANCE_STOREKIT_TESTS"] == "1",
                          "Run only in the isolated SonanceEQiOS-StoreKit scheme.")
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "SonanceStoreKit", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: url)
        session.disableDialogs = true
        session.clearTransactions()
        defer { session.clearTransactions(); session.resetToDefaultState() }

        let access = SonanceAccessStore()
        await access.load()
        XCTAssertFalse(access.hasPro)
        XCTAssertNotNil(access.products[SonanceAccessStore.proProductID], access.message ?? "Missing Pro product")
        await access.unlockPro()
        XCTAssertTrue(access.hasPro, access.message ?? "The verified purchase did not unlock Pro.")
        XCTAssertTrue(SonanceSharedAccess.hasAccess(at: .now.addingTimeInterval(30 * 24 * 60 * 60)))

        let reopened = SonanceAccessStore()
        await reopened.load()
        XCTAssertTrue(reopened.hasPro, "A verified purchase must survive a new access store.")
        await reopened.restorePurchases()
        XCTAssertTrue(reopened.hasPro, reopened.message ?? "Restore did not preserve the purchase.")

        let transaction = try XCTUnwrap(session.allTransactions().first)
        try session.refundTransaction(identifier: transaction.identifier)
        for _ in 0..<40 where access.hasPro {
            try await Task.sleep(for: .milliseconds(250))
        }
        XCTAssertFalse(access.hasPro, "A refunded purchase must no longer grant Pro access.")
        XCTAssertFalse(SonanceSharedAccess.hasAccess(at: .now.addingTimeInterval(30 * 24 * 60 * 60)))
    }

    func testTrialUsesOriginalTransactionAndExpiresWithoutPro() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SONANCE_STOREKIT_TESTS"] == "1",
                          "Run in the isolated SonanceEQiOS-StoreKit scheme.")
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "SonanceStoreKit", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: url)
        session.disableDialogs = true
        session.clearTransactions()
        defer { session.clearTransactions(); session.resetToDefaultState() }
        let access = SonanceAccessStore()
        await access.load()
        XCTAssertFalse(access.freePeriodActive)
        XCTAssertNotNil(access.products[SonanceAccessStore.trialProductID], access.message ?? "Missing trial")
        await access.startTrial()
        XCTAssertTrue(access.freePeriodActive, access.message ?? "Trial failed")
        XCTAssertFalse(access.hasPro)
        let reopened = SonanceAccessStore()
        await reopened.load()
        XCTAssertEqual(reopened.firstUseDate, access.firstUseDate)
        XCTAssertTrue(SonanceSharedAccess.hasAccess(at: .now))
        XCTAssertFalse(SonanceSharedAccess.hasAccess(at: .now.addingTimeInterval(8 * 86400)))
    }
}
