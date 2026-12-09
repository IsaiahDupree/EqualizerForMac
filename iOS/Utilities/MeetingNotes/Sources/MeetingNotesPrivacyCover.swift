import SwiftUI
import UIKit

struct MeetingNotesPrivacyCover: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .privacySensitive()
            .overlay {
                if scenePhase != .active {
                    ZStack {
                        Color(uiColor: .systemBackground)
                            .ignoresSafeArea()
                        Label("Private meeting details hidden", systemImage: "lock.fill")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Private ConsentTape details are hidden while the app is inactive")
                }
            }
    }
}

extension View {
    func protectsMeetingNotesContent() -> some View {
        modifier(MeetingNotesPrivacyCover())
    }
}
