import SwiftUI
import UIKit

struct CreatorPrivacyCover: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .privacySensitive()
            .overlay {
                if scenePhase != .active {
                    ZStack {
                        Color(uiColor: .systemBackground)
                            .ignoresSafeArea()
                        Label("Shoot details hidden", systemImage: "lock.fill")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Private shoot details hidden while the app is inactive")
                }
            }
    }
}

extension View {
    func protectsPrivateCreatorContent() -> some View {
        modifier(CreatorPrivacyCover())
    }
}
