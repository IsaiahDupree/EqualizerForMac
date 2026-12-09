import SwiftUI

private struct ZoneTracePrivacyCover: ViewModifier {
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
                            Text("ZoneTrace is private")
                                .font(.headline)
                        }
                        .foregroundStyle(.secondary)
                    }
                    .ignoresSafeArea()
                    .accessibilityLabel("ZoneTrace is private while the app is inactive")
                }
            }
    }
}

extension View {
    func protectsZoneTraceContent() -> some View {
        modifier(ZoneTracePrivacyCover())
    }
}
