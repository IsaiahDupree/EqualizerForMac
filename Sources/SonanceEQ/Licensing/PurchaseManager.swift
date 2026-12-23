import Foundation
import OSLog
import RevenueCat

/// Owns licensing state: configures RevenueCat (when a real key is present) or a **mock store**
/// (until then), tracks the Pro entitlement, runs purchase/restore, and records the conversion
/// funnel via `PurchaseEventTracker`.
///
/// **Mock store (M3 development):** while `LicenseConfig.isUnconfigured`, this never touches the network.
/// It persists a single "purchased" flag in `UserDefaults`, so the whole paywall → buy → unlock → relaunch
/// → gating flow works end-to-end with no Apple registration. Default is **locked** so the paywall and
/// feature gates are visible/testable. `mockRelock()` re-locks for re-testing. When a real RevenueCat
/// public key is filled into `LicenseConfig`, `start()` switches to the live `.revenueCat` path unchanged.
@MainActor
@Observable
final class PurchaseManager {
    enum Store { case mock, revenueCat }

    /// Outcome the **mock** store should simulate for the next purchase. The default (`.success`)
    /// keeps shipping behaviour unchanged; `.cancelled` / `.failure` let the cancel and failure code
    /// paths (and their tracked events) be exercised without StoreKit. Mock-store only.
    enum MockOutcome: Equatable, Sendable {
        case success
        case cancelled
        case failure(String)
    }

    private(set) var isPro = false {
        didSet {
            if oldValue != isPro { onProChange?() }
        }
    }
    var onProChange: (() -> Void)?
    private(set) var isConfigured = false      // true once the live RevenueCat SDK is configured
    private(set) var store: Store = .mock
    var lastError: String?
    private(set) var isProcessing = false
    private var latestCustomerInfoDate: Date?
    private var entitlementRevision = 0

    /// Mock-store purchase outcome (see `MockOutcome`). Ignored by the live RevenueCat store.
    var mockOutcome: MockOutcome = .success

    let tracker: PurchaseEventTracker

    private let defaults: UserDefaults
    private let mockKey = "mockProUnlocked"
    private let log = Logger(subsystem: kSubsystem, category: "Purchases")
    // `nonisolated(unsafe)` so the nonisolated `deinit` can cancel it; a `Task?` is safe to cancel
    // from any thread, and it's only assigned once (on the main actor, in `start()`).
    nonisolated(unsafe) private var customerInfoTask: Task<Void, Never>?

    /// The `.revenueCat` store's backend. Defaults to the real SDK; tests inject a fake (see
    /// `PurchaseProviding`) to drive `purchasePro()` / `restore()` / `refresh()` through the live
    /// branches without network or Apple registration.
    private let purchaseProvider: PurchaseProviding

    /// - Parameter startAsConfiguredRevenueCatStore: test-only seam. `start()` is the only production
    ///   caller that flips `store` to `.revenueCat`, and it does so via the real, process-global
    ///   `Purchases.configure(...)` — not safe to invoke repeatedly from unit tests. Passing `true` here
    ///   instead begins the manager already on the `.revenueCat` store (paired with a fake
    ///   `purchaseProvider`), so tests can exercise those branches directly without ever calling `start()`.
    init(defaults: UserDefaults = .standard,
         tracker: PurchaseEventTracker? = nil,
         purchaseProvider: PurchaseProviding = RevenueCatProvider(),
         startAsConfiguredRevenueCatStore: Bool = false) {
        self.defaults = defaults
        self.tracker = tracker ?? PurchaseEventTracker(defaults: defaults)
        self.purchaseProvider = purchaseProvider
        if startAsConfiguredRevenueCatStore {
            self.store = .revenueCat
            self.isConfigured = true
        }
    }

    deinit { customerInfoTask?.cancel() }

    /// Human-readable store tag for tracked events.
    private var storeName: String { store == .mock ? "mock" : "revenueCat" }

    /// Call once at launch.
    func start() {
        guard !LicenseConfig.isUnconfigured else {
            store = .mock
            isPro = defaults.bool(forKey: mockKey)
            log.notice("RevenueCat not configured — MOCK store (Pro \(self.isPro ? "unlocked" : "locked", privacy: .public)).")
            return
        }
        store = .revenueCat
        Purchases.logLevel = .warn
        // An anonymous identity is only a lookup key. Never persist Pro access.
        let identity = PurchaseIdentityStore()
        let sdk = Purchases.configure(withAPIKey: LicenseConfig.revenueCatPublicAPIKey,
                                      appUserID: identity.load())
        if sdk.isAnonymous {
            do { try identity.remember(sdk.appUserID) }
            catch { log.error("Could not retain the anonymous purchase identity. Restore may be needed.") }
        }
        isConfigured = true
        tracker.record(.configured, store: storeName)
        // Listen for every entitlement change RevenueCat surfaces — app-initiated or not (renewals,
        // refunds, Ask-to-Buy, other-device purchases, dashboard grants all arrive here).
        let provider = purchaseProvider
        customerInfoTask = Task { @MainActor [weak self] in
            for await info in provider.customerInfoStream {
                self?.apply(info)
            }
        }
        Task { await refresh() }
    }

    /// Re-read the current entitlement.
    func refresh() async {
        switch store {
        case .mock:
            isPro = defaults.bool(forKey: mockKey)
        case .revenueCat:
            guard isConfigured else { return }
            let revision = entitlementRevision
            do {
                let info = try await purchaseProvider.customerInfo()
                // A purchase/restore/stream update that arrived while this read was pending wins,
                // even if RevenueCat timestamps both responses with the same requestDate.
                if revision == entitlementRevision { apply(info) }
            } catch {
                if revision == entitlementRevision { report(error, "customerInfo") }
            }
        }
    }

    /// Resolve only the approved one-time Pro SKU, never an offering's arbitrary first package.
    static func proPackage(in offering: Offering?) -> Package? {
        offering?.availablePackages.first(where: isAuthorizedProPackage)
    }

    static func isAuthorizedProPackage(_ package: Package) -> Bool {
        package.storeProduct.productIdentifier == LicenseConfig.proProductID
            && package.storeProduct.productType == .nonConsumable
            && !package.storeProduct.localizedPriceString.isEmpty
    }

    func loadProOffering() async throws -> Offering {
        guard store == .revenueCat, isConfigured else { throw ProPurchaseUnavailable() }
        let offerings = try await purchaseProvider.offerings()
        for offering in [offerings.current, offerings.offering(identifier: LicenseConfig.offeringID)].compactMap({ $0 }) {
            if Self.proPackage(in: offering) != nil { return offering }
        }
        throw ProPurchaseUnavailable()
    }

    func loadProPackage() async throws -> Package {
        guard let package = Self.proPackage(in: try await loadProOffering()) else { throw ProPurchaseUnavailable() }
        return package
    }

    /// Pass the same package whose StoreKit price the native paywall displayed.
    @discardableResult
    func purchasePro(package displayedPackage: Package? = nil) async -> Bool {
        guard !isProcessing else { return false }
        isProcessing = true
        defer { isProcessing = false }
        lastError = nil
        var completed = false
        tracker.record(.purchaseStarted, store: storeName)
        switch store {
        case .mock:
            switch mockOutcome {
            case .success:
                defaults.set(true, forKey: mockKey)
                isPro = true
                completed = true
                tracker.record(.purchaseCompleted, store: storeName, detail: LicenseConfig.proProductID)
                log.notice("MOCK purchase completed — Pro unlocked.")
            case .cancelled:
                tracker.record(.purchaseCancelled, store: storeName)
                log.notice("MOCK purchase cancelled.")
            case .failure(let message):
                lastError = message
                tracker.record(.purchaseFailed, store: storeName, detail: message)
                log.error("MOCK purchase failed: \(message, privacy: .public)")
            }
        case .revenueCat:
            do {
                guard isConfigured else { throw ProPurchaseUnavailable() }
                let package: Package
                if let displayedPackage { package = displayedPackage }
                else { package = try await loadProPackage() }
                guard Self.isAuthorizedProPackage(package) else { throw ProPurchaseUnavailable() }
                let result = try await purchaseProvider.purchase(package: package)
                if result.userCancelled {
                    tracker.record(.purchaseCancelled, store: storeName)
                } else {
                    completed = completePurchase(result.customerInfo)
                }
            } catch {
                report(error, "purchase")
                tracker.record(.purchaseFailed, store: storeName, detail: error.localizedDescription)
            }
        }
        return completed
    }

    /// Restore a previous purchase.
    @discardableResult
    func restore() async -> Bool {
        guard !isProcessing else { return false }
        isProcessing = true
        defer { isProcessing = false }
        lastError = nil
        var completed = false
        tracker.record(.restoreStarted, store: storeName)
        switch store {
        case .mock:
            isPro = defaults.bool(forKey: mockKey)
            completed = isPro
            tracker.record(isPro ? .restoreCompleted : .restoreNoEntitlement, store: storeName)
        case .revenueCat:
            do {
                guard isConfigured else { throw ProPurchaseUnavailable() }
                completed = completeRestore(try await purchaseProvider.restorePurchases())
            } catch {
                report(error, "restore")
                tracker.record(.restoreFailed, store: storeName, detail: error.localizedDescription)
            }
        }
        return completed
    }

    /// Both native and hosted callbacks apply their returned verified CustomerInfo immediately.
    @discardableResult
    func completePurchase(_ info: CustomerInfo) -> Bool {
        apply(info)
        let completed = Self.isProActive(in: Set(info.entitlements.active.keys)) && isPro
        completePurchaseOutcome(completed: completed)
        return completed
    }

    private func completePurchaseOutcome(completed: Bool) {
        if completed {
            lastError = nil
            tracker.record(.purchaseCompleted, store: storeName, detail: LicenseConfig.proProductID)
        } else {
            lastError = EQText.string("Your purchase completed, but Pro is not active. Try Restore Purchase.")
            tracker.record(.purchaseFailed, store: storeName, detail: lastError)
        }
    }

    @discardableResult
    func completeRestore(_ info: CustomerInfo) -> Bool {
        apply(info)
        return completeRestoreOutcome(completed: Self.isProActive(in: Set(info.entitlements.active.keys)) && isPro)
    }

    private func completeRestoreOutcome(completed: Bool) -> Bool {
        lastError = completed ? nil : EQText.string("No active Pro purchase was found for this Apple Account.")
        tracker.record(completed ? .restoreCompleted : .restoreNoEntitlement, store: storeName)
        return completed
    }

    /// Record that the paywall was presented (the top of the conversion funnel).
    func paywallShown() {
        tracker.record(.paywallShown, store: storeName)
    }

    /// Mock-store only: relock so the paywall + gating can be re-tested.
    func mockRelock() {
        guard store == .mock else { return }
        defaults.set(false, forKey: mockKey)
        isPro = false
    }

    /// Mock-store only: unlock synchronously (used by `--demo` launches / screenshots).
    func mockUnlock() {
        guard store == .mock else { return }
        defaults.set(true, forKey: mockKey)
        isPro = true
    }

    /// Single place that decides what Pro unlocks.
    func canUse(_ feature: ProFeature) -> Bool { isPro }

    // MARK: - Indicators (pure, shared by UI + tests)

    /// What a Pro-gated control should display for `feature` given the current entitlement.
    func indicator(for feature: ProFeature) -> ProIndicator { canUse(feature) ? .unlocked : .locked }

    /// Whether tapping a `feature` control should open the paywall instead of running its action.
    func shouldShowPaywall(for feature: ProFeature) -> Bool { !canUse(feature) }

    // MARK: - Entitlement policy (pure, the actual "is this user paid?" decision)

    /// Pro is unlocked **only** when RevenueCat reports the configured entitlement among the customer's
    /// validated, currently-active entitlements. **Fail-closed:** an empty set (no purchase), a
    /// *different* entitlement, or an inactive/expired/refunded one (which RevenueCat omits from
    /// `.active`) all resolve to locked. RevenueCat does the receipt/transaction validation server-side;
    /// this is the on-device policy that trusts only that validated signal.
    static func isProActive(in activeEntitlementIDs: Set<String>) -> Bool {
        activeEntitlementIDs.contains(LicenseConfig.proEntitlementID)
    }

    /// Apply a validated set of active entitlement ids (from RevenueCat `CustomerInfo.entitlements.active`).
    /// Drives `isPro` through the single policy above — the one gate every Pro feature funnels through.
    func applyActiveEntitlements(_ activeEntitlementIDs: Set<String>) {
        isPro = Self.isProActive(in: activeEntitlementIDs)
    }

    /// Apply a validated active set **and record the lifecycle events** it implies: always a
    /// `customerInfoUpdated`, plus `entitlementGranted` / `entitlementRevoked` when Pro flips. This is
    /// the single funnel every RevenueCat/Apple-originated entitlement change passes through, so the
    /// in-app tracker (and the analytics view) see unlocks/revokes regardless of where they came from.
    func applyAndTrack(_ activeEntitlementIDs: Set<String>) {
        entitlementRevision += 1
        let was = isPro
        applyActiveEntitlements(activeEntitlementIDs)
        tracker.record(.customerInfoUpdated, store: storeName)
        if isPro && !was {
            tracker.record(.entitlementGranted, store: storeName)
        } else if !isPro && was {
            tracker.record(.entitlementRevoked, store: storeName)
        }
    }

    // MARK: - Private

    private func apply(_ info: CustomerInfo) {
        // Ignore older cached reads that finish after a newer purchase/refund callback.
        if let latestCustomerInfoDate, info.requestDate < latestCustomerInfoDate { return }
        latestCustomerInfoDate = info.requestDate
        applyAndTrack(Set(info.entitlements.active.keys))
    }

    private func report(_ error: Error, _ op: String) {
        lastError = error.localizedDescription
        log.error("\(op, privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
    }
}

/// The visual state of a Pro-gated control. The actual SF Symbol for the locked state is
/// `ProIndicator.lockedSymbol`; the unlocked symbol is feature-specific (chosen at the call site).
enum ProIndicator: Equatable {
    case unlocked
    case locked

    /// SF Symbol shown when a feature is locked. One constant so every gate looks identical.
    static let lockedSymbol = "lock.fill"

    /// The symbol to show for a gated control: its natural `unlocked` symbol, or the lock when locked.
    func symbol(unlocked: String) -> String {
        switch self {
        case .unlocked: return unlocked
        case .locked:   return Self.lockedSymbol
        }
    }
}

private struct ProPurchaseUnavailable: LocalizedError {
    var errorDescription: String? { EQText.string("No purchase option is available right now.") }
}
