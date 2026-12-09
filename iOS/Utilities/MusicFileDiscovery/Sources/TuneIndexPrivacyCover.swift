import SwiftUI

private struct TuneIndexPrivacyCover: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .overlay {
                if scenePhase != .active {
                    ZStack {
                        Color(red: 0.06, green: 0.075, blue: 0.12).ignoresSafeArea()
                        VStack(spacing: 10) {
                            Image(systemName: "lock.fill")
                                .font(.system(.title2, weight: .semibold))
                            Text("TuneIndex is private")
                                .font(.system(.headline, design: .rounded, weight: .semibold))
                            Text("Return to the app to view your music catalog.")
                                .font(.system(.subheadline, design: .rounded))
                                .multilineTextAlignment(.center)
                        }
                        .foregroundStyle(.white)
                        .padding(24)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isModal)
                    .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.15), value: scenePhase)
    }
}

extension View {
    func protectsTuneIndexContent() -> some View {
        modifier(TuneIndexPrivacyCover())
    }
}
