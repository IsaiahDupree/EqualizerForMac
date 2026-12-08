import SwiftUI
import UIKit

struct InventoryPrivacyCover: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .privacySensitive()
            .overlay {
                if scenePhase != .active {
                    ZStack {
                        Color(uiColor: .systemBackground)
                            .ignoresSafeArea()
                        Label("Inventory hidden", systemImage: "lock.fill")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Inventory details hidden while the app is inactive")
                }
            }
    }
}

extension View {
    func protectsPrivateInventoryContent() -> some View {
        modifier(InventoryPrivacyCover())
    }
}
