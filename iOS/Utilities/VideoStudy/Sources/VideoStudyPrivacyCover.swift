import SwiftUI
import UIKit

struct VideoStudyPrivacyCover: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .privacySensitive()
            .overlay {
                if scenePhase != .active {
                    ZStack {
                        Color(uiColor: .systemBackground)
                            .ignoresSafeArea()
                        Label("Study details hidden", systemImage: "lock.fill")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Private Video Study details are hidden while the app is inactive")
                }
            }
    }
}

extension View {
    func protectsVideoStudyContent() -> some View {
        modifier(VideoStudyPrivacyCover())
    }
}
