import SwiftUI
import UIKit

struct PrivacySceneCover: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .privacySensitive()
            .overlay {
                if scenePhase != .active {
                    ZStack {
                        Color(uiColor: .systemBackground)
                            .ignoresSafeArea()
                        Label("Private notes hidden", systemImage: "lock.fill")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Private notes hidden while the app is inactive")
                }
            }
    }
}

extension View {
    func protectsPrivateJournalContent() -> some View {
        modifier(PrivacySceneCover())
    }
}
