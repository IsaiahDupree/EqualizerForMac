import SwiftUI

private struct SpokenStudyPrivacyCover: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .privacySensitive()
            .overlay {
                if scenePhase != .active {
                    ZStack {
                        Color(uiColor: .systemBackground)
                        VStack(spacing: 10) {
                            Image(systemName: "lock.shield")
                                .font(.largeTitle)
                            Text("Spoken Study is private")
                                .font(.headline)
                        }
                        .foregroundStyle(.secondary)
                    }
                    .ignoresSafeArea()
                    .accessibilityLabel("Spoken Study is private while the app is inactive")
                }
            }
    }
}

extension View {
    func protectsSpokenStudyContent() -> some View {
        modifier(SpokenStudyPrivacyCover())
    }
}
