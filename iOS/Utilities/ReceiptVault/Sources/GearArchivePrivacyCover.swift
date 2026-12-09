import SwiftUI

private struct GearArchivePrivacyCover: ViewModifier {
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
                            Text("Gear Archive is private")
                                .font(.headline)
                        }
                        .foregroundStyle(.secondary)
                    }
                    .ignoresSafeArea()
                    .accessibilityLabel("Gear Archive is private while the app is inactive")
                }
            }
    }
}

extension View {
    func protectsGearArchiveContent() -> some View {
        modifier(GearArchivePrivacyCover())
    }
}
