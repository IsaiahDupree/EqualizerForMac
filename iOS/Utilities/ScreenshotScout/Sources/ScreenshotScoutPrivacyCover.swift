import SwiftUI

private struct ScreenshotScoutPrivacyCover: ViewModifier {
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
                            Text("Screenshot Scout is private")
                                .font(.headline)
                        }
                        .foregroundStyle(.secondary)
                    }
                    .ignoresSafeArea()
                    .accessibilityLabel("Screenshot Scout is private while the app is inactive")
                }
            }
    }
}

extension View {
    func protectsScreenshotScoutContent() -> some View {
        modifier(ScreenshotScoutPrivacyCover())
    }
}
