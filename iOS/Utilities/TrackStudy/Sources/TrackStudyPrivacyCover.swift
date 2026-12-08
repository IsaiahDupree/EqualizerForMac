import SwiftUI
import UIKit

struct TrackStudyPrivacyCover: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .privacySensitive()
            .overlay {
                if scenePhase != .active {
                    ZStack {
                        Color(uiColor: .systemBackground)
                            .ignoresSafeArea()
                        Label("Practice details hidden", systemImage: "lock.fill")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Private Track Study details are hidden while the app is inactive")
                }
            }
    }
}

extension View {
    func protectsTrackStudyContent() -> some View {
        modifier(TrackStudyPrivacyCover())
    }
}
