import Foundation

/// The picker and shortcuts use the original curves and preamp rules.
enum PlayerPreset: Identifiable {
    case graphic(Presets.Item)
    case everyday(SoundStarterPreset)
    case speech(SpeechListening)

    static let all = Presets.all.map(Self.graphic)
        + SoundStarterPreset.allCases.map(Self.everyday)
        + SpeechListening.allCases.map(Self.speech)
    static let shortcuts = all.filter { ["Flat", "Bass Boost", "Vocal"].contains($0.id) }

    var id: String {
        switch self {
        case .graphic(let item): item.name
        case .everyday(let profile): profile.title
        case .speech(let profile): profile.title
        }
    }

    func settings(sampleRate: Double) -> MobileEQSettings {
        switch self {
        case .graphic(let item): .startingPoint(bands: item.bands, sampleRate: sampleRate)
        case .everyday(let profile): profile.makeSettings(sampleRate: sampleRate)
        case .speech(let profile): profile.settings
        }
    }

    var summary: String? {
        switch self {
        case .graphic: nil
        case .everyday(let profile): profile.description
        case .speech(let profile): profile.description
        }
    }
}

/// Display metadata travels with the existing undo point, never with a device correction.
struct PlayerPresetLabel: Codable, Equatable {
    let name: String
    var savedID: UUID?
    var builtIn = false
    var edited = false
}
