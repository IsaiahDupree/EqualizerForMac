import AppIntents
import Foundation

struct SearchPersonalInventoryIntent: AppIntent {
    static var title: LocalizedStringResource = "Find Saved Inventory Items"
    static var description = IntentDescription("Search saved inventory fields on this device and return matching item names and categories.")

    @Parameter(title: "Search terms", requestValueDialog: "What item details should I search for?")
    var searchTerms: String

    static var parameterSummary: some ParameterSummary {
        Summary("Find \(\.$searchTerms) in Personal Inventory")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let query = searchTerms.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            return .result(dialog: "Say what item details you want to find.")
        }
        guard query.count <= 120 else {
            return .result(dialog: "Use a shorter search phrase.")
        }

        let store = InventoryStore.shared
        guard store.canSearchWithIntent else {
            return .result(dialog: "I couldn't read the saved inventory. Open Personal Inventory to review the library status.")
        }
        let matches = store.findIntentMatches(for: query)
        guard !matches.isEmpty else {
            return .result(dialog: "No saved inventory items matched \(query).")
        }

        let itemNames = matches.map { item in
            item.category.isEmpty ? item.name : "\(item.name), \(item.category)"
        }
        let heading = matches.count == 1 ? "Found one saved item:" : "Found \(matches.count) saved items:"
        return .result(dialog: "\(heading) \(itemNames.joined(separator: "; ")).")
    }
}

struct PersonalInventoryShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: SearchPersonalInventoryIntent(),
            phrases: [
                "Find an item in \(.applicationName)",
                "Search my inventory in \(.applicationName)"
            ],
            shortTitle: "Find Inventory Items",
            systemImageName: "magnifyingglass"
        )
    }
}
