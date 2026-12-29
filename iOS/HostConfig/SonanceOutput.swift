import AVFAudio

/// The link always delivers two channels at 48 kHz. Keep that clock through
/// the EQ. AVAudioEngine's main mixer converts to the current device format.
enum SonanceOutput {
    static let sampleRate = 48_000.0
    static let channels = 2
    static var format: AVAudioFormat {
        AVAudioFormat(standardFormatWithSampleRate: sampleRate,
                      channels: AVAudioChannelCount(channels))!
    }

    // Leave the physical output to iOS. A persistent speaker preference can
    // prevent a newly connected headset from becoming the output.
    static let options: AVAudioSession.CategoryOptions = [.mixWithOthers, .allowBluetoothA2DP]

    static func requiresSpeaker(_ ports: [AVAudioSession.Port]) -> Bool {
        ports == [.builtInReceiver]
    }

    static func connect(_ source: AVAudioNode, effect: AVAudioUnit?, to engine: AVAudioEngine) {
        if let effect {
            engine.attach(effect)
            engine.connect(source, to: effect, format: format)
        }
        engine.connect(effect ?? source, to: engine.mainMixerNode, format: format)
    }
}

/// Keep a disappearing headset or car from putting a live stream on the
/// phone speaker. A different external output may take over immediately.
struct SonanceOutputHandoff {
    private var wasListeningExternally = false
    private(set) var waitingForOutput = false

    mutating func observe(_ ports: [AVAudioSession.Port], receiving: Bool) {
        guard !ports.isEmpty else { return }  // transient route negotiation
        let onPhone = ports.contains(.builtInSpeaker) || ports.contains(.builtInReceiver)
        if onPhone {
            if wasListeningExternally { waitingForOutput = true }
            wasListeningExternally = false
        } else {
            waitingForOutput = false
            wasListeningExternally = receiving
        }
    }

    mutating func usePhone() {
        waitingForOutput = false
        wasListeningExternally = false
    }
}
