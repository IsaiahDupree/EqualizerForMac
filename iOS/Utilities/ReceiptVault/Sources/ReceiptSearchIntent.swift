import AppIntents
import Foundation

struct FindGearReceiptIntent: AppIntent {
    static var title: LocalizedStringResource = "Find Gear Receipts"
    static var description = IntentDescription(
        "Open Gear Archive and search the receipts and gear records you saved on this device."
    )
    static var openAppWhenRun: Bool { true }

    @Parameter(title: "Search receipts for", requestValueDialog: "What gear, serial number, merchant, or receipt detail should I search for?")
    var query: String

    static var parameterSummary: some ParameterSummary {
        Summary("Find receipt records for \(\.$query)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let cleaned = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else {
            return .result(dialog: "Enter a merchant, item, serial number, or note to search in Gear Archive.")
        }
        guard cleaned.count <= 120 else {
            return .result(dialog: "Use a shorter search phrase.")
        }

        let store = ReceiptVaultStore.shared
        if store.storageWarning != nil && store.entries.isEmpty {
            return .result(dialog: "I couldn't read the saved library. Open Gear Archive to review its storage status.")
        }
        store.setPendingSearch(cleaned)
        return .result(dialog: "Opened Gear Archive. Review the matching records on this device.")
    }
}

struct ReceiptSearchShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: FindGearReceiptIntent(),
            phrases: [
                "Find receipts in \(.applicationName)",
                "Search my saved gear receipts in \(.applicationName)"
            ],
            shortTitle: "Find Gear Receipts",
            systemImageName: "receipt"
        )
    }
}
