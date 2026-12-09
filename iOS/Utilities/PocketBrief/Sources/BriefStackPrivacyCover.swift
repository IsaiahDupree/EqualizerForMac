import SwiftUI

private struct BriefStackPrivacyCover: ViewModifier {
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
                            Text("BriefStack is private")
                                .font(.headline)
                        }
                        .foregroundStyle(.secondary)
                    }
                    .ignoresSafeArea()
                    .accessibilityLabel("BriefStack is private while the app is inactive")
                }
            }
    }
}

extension View {
    func protectsBriefStackContent() -> some View {
        modifier(BriefStackPrivacyCover())
    }
}
