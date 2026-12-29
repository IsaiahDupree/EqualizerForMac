import Observation
import Security
import StoreKit
import SwiftUI
#if canImport(SonanceEQPlayer)
import SonanceEQPlayer
#endif

@MainActor @Observable
final class SonanceAccessStore {
    static let shared = SonanceAccessStore()
    static let proProductID = "com.isaiahdupree.SonanceEQ.pro"
    static let freePeriod: TimeInterval = 7 * 24 * 60 * 60

    private(set) var products: [String: Product] = [:]
    private(set) var firstUseDate: Date
    private(set) var hasPro = false
    private(set) var isLoading = true
    private(set) var isFetchingProducts = false
    var message: String?
    @ObservationIgnored private var updatesTask: Task<Void, Never>?

    init() {
        firstUseDate = Self.loadOrCreateFirstUseDate()
    }
    deinit { updatesTask?.cancel() }

    var freePeriodEndsAt: Date { firstUseDate.addingTimeInterval(Self.freePeriod) }
    var freePeriodActive: Bool { freePeriodEndsAt > .now }

    var hasAccess: Bool {
#if DEBUG
        true
#else
        hasPro || freePeriodActive
#endif
    }

    func load() async {
        guard isLoading else { return }
        await refreshEntitlements()
        isLoading = false
        observeTransactions()
        // Existing customers and trial users should not wait for the product
        // catalog before opening the app. Fetch it separately for the paywall.
        await refreshProducts()
    }

    func refreshProducts() async {
        guard !isFetchingProducts else { return }
        isFetchingProducts = true
        defer { isFetchingProducts = false }
        message = nil
        do {
            let loaded = try await Product.products(for: [Self.proProductID])
            products = Dictionary(uniqueKeysWithValues: loaded.map { ($0.id, $0) })
            if products[Self.proProductID] == nil {
                message = "This purchase isn’t available yet. Please try again."
            }
        } catch {
            message = "The App Store couldn’t load Sonance EQ purchases. Check your connection and try again."
        }
    }

    func unlockPro() async {
        message = nil
        guard let product = products[Self.proProductID] else {
            message = "This purchase isn’t available yet. Try again later."
            return
        }
        do {
            switch try await product.purchase() {
            case .success(let result):
                guard case .verified(let transaction) = result else {
                    message = "The App Store couldn’t verify this transaction."
                    return
                }
                await transaction.finish()
                await refreshEntitlements()
            case .pending:
                message = "The purchase is waiting for approval. Access will update when Apple confirms it."
            case .userCancelled:
                break
            @unknown default:
                message = "The purchase didn’t complete. Try again."
            }
        } catch {
            message = "The purchase couldn’t be completed. Check your connection and try again."
        }
    }

    func restorePurchases() async {
        message = nil
        do {
            try await AppStore.sync()
            await refreshEntitlements()
            if !hasPro { message = "No Sonance EQ purchase was found for this Apple Account." }
        } catch {
            message = "Purchases couldn’t be restored. Try again."
        }
    }

    private func refreshEntitlements() async {
        var pro = false
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  transaction.revocationDate == nil else { continue }
            if transaction.productID == Self.proProductID {
                pro = true
            }
        }
        hasPro = pro
        SonanceSharedAccess.write(trialEnd: freePeriodEndsAt, verifiedPro: pro)
    }

    private func observeTransactions() {
        guard updatesTask == nil else { return }
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                guard case .verified(let transaction) = result else { continue }
                await transaction.finish()
                await self?.refreshEntitlements()
            }
        }
    }

    private static func loadOrCreateFirstUseDate() -> Date {
        let service = Bundle.main.bundleIdentifier ?? "com.isaiahdupree.SonanceEQ.iOS"
        let key = "first-use-v1"
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: CFTypeRef?
        if SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
           let data = result as? Data, data.count == MemoryLayout<Double>.size {
            let seconds = data.withUnsafeBytes { $0.loadUnaligned(as: Double.self) }
            if seconds.isFinite, seconds > 0 { return Date(timeIntervalSince1970: seconds) }
        }

        let now = Date()
        let seconds = now.timeIntervalSince1970
        var insert = query
        insert.removeValue(forKey: kSecReturnData as String)
        insert.removeValue(forKey: kSecMatchLimit as String)
        insert[kSecValueData as String] = withUnsafeBytes(of: seconds) { Data($0) }
        insert[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        if SecItemAdd(insert as CFDictionary, nil) != errSecSuccess {
            let defaultsKey = "sonanceeq.first-use-v1"
            if let saved = UserDefaults.standard.object(forKey: defaultsKey) as? Date { return saved }
            UserDefaults.standard.set(now, forKey: defaultsKey)
        }
        return now
    }
}

struct SonanceAccessGate<Content: View>: View {
    @State private var access = SonanceAccessStore.shared
    @State private var showingPurchaseSheet = false
    @State private var showingPresets = false
    @State private var currentTime = Date.now
    @Environment(\.scenePhase) private var scenePhase
    private let content: (SonanceAccessStore, @escaping () -> Void) -> Content

    init(@ViewBuilder content: @escaping (SonanceAccessStore, @escaping () -> Void) -> Content) {
        self.content = content
    }

    var body: some View {
        gatedContent
            .environment(\.sonancePresetAccess, PresetAccess(
                unlocked: { access.hasPro },
                upgrade: { AnyView(SonancePaywall(access: access, presetUpgrade: true)) }
            ))
            .onChange(of: access.hasPro) { _, pro in
                if pro { showingPurchaseSheet = false }
            }
    }

    @ViewBuilder private var gatedContent: some View {
#if DEBUG
        content(access, { showingPurchaseSheet = true })
            .sheet(isPresented: $showingPurchaseSheet) { SonancePaywall(access: access) }
            .task { await access.load() }
#else
        Group {
            if access.isLoading {
                ProgressView("Loading Sonance EQ…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if access.hasPro || access.freePeriodEndsAt > currentTime {
                content(access, { showingPurchaseSheet = true })
            } else {
                SonancePaywall(access: access, browsePresets: { showingPresets = true })
                    .sheet(isPresented: $showingPresets) { SonancePlayerView.presetBrowser() }
            }
        }
        .task { await access.load() }
        .task(id: access.freePeriodEndsAt) {
            while !Task.isCancelled {
                let remaining = access.freePeriodEndsAt.timeIntervalSinceNow
                guard remaining > 0 else { break }
                try? await Task.sleep(for: .seconds(remaining))
            }
            guard !Task.isCancelled else { return }
            currentTime = .now
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { currentTime = .now }
        }
        .sheet(isPresented: $showingPurchaseSheet) { SonancePaywall(access: access) }
#endif
    }
}

struct SonancePaywall: View {
    @Bindable var access: SonanceAccessStore
    var presetUpgrade = false
    var browsePresets: (() -> Void)?

    private var proProduct: Product? { access.products[SonanceAccessStore.proProductID] }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Image(systemName: presetUpgrade ? "square.stack.3d.up.fill" : "waveform.path")
                    .font(.system(size: 48, weight: .medium))
                    .foregroundStyle(.tint)
                    .padding(22)
                    .background(.tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 24))
                Text(presetUpgrade ? "Keep your sound" : (access.freePeriodActive ? "Upgrade to Sonance EQ Pro" : "Your 7 free days have ended"))
                    .font(.largeTitle.weight(.bold))
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("proTitle")
                Text(presetUpgrade ? "Save your EQ on iPhone and move presets between Sonance EQ on iPhone and Mac." : "Tune each filter, save your favorite curves and take your presets between iPhone and Mac.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
                VStack(alignment: .leading, spacing: 12) {
                    benefit("Save custom filters and headphone profiles")
                    benefit("Import Sonance EQ presets and AutoEq text files")
                    benefit("Export one curve or your entire saved library")
                    benefit("Use Sonance EQ in compatible AUv3 hosts")
                }
                .frame(maxWidth: 420, alignment: .leading)
                if presetUpgrade {
                    Text("You can load built-in and previously saved presets without Pro.")
                        .font(.footnote).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                if let browsePresets {
                    Button("Browse and load presets", action: browsePresets)
                        .buttonStyle(.bordered)
                    Text("Your selection is saved. Audio processing requires Pro after the trial.")
                        .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                Button { Task { await access.unlockPro() } } label: {
                    Text(proProduct.map { "Unlock Sonance EQ · \($0.displayPrice) one time" } ?? "Unlock Sonance EQ")
                        .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.borderedProminent)
                .disabled(proProduct == nil)
                if proProduct == nil {
                    Button(access.isFetchingProducts ? "Checking App Store…" : "Try Again") {
                        Task { await access.refreshProducts() }
                    }
                    .disabled(access.isFetchingProducts)
                    .font(.subheadline)
                }
                Button("Restore Purchases") { Task { await access.restorePurchases() } }
                    .font(.subheadline)
                if let message = access.message {
                    Text(message).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                Text("Unlock all features with a one-time purchase. No subscription.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                HStack(spacing: 18) {
                    Link("Privacy", destination: URL(string: "https://isaiahdupree.github.io/sonance-apps/privacy/")!)
                    Link("Terms", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                }
                .font(.caption)
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .tint(Color(red: 0.12, green: 0.35, blue: 0.83))
    }

    private func benefit(_ title: String) -> some View {
        Label(title, systemImage: "checkmark.circle.fill")
            .font(.subheadline)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
