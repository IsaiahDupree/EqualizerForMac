import AVFAudio
import XCTest

final class PhysicalOutputTests: XCTestCase {
    func testAccessoryRoutingAndSpeakerFallback() {
        XCTAssertTrue(SonanceOutput.options.contains(.allowBluetoothA2DP))
        XCTAssertFalse(SonanceOutput.options.contains(.defaultToSpeaker))
        XCTAssertTrue(SonanceOutput.requiresSpeaker([.builtInReceiver]))
        for port: AVAudioSession.Port in [.bluetoothA2DP, .bluetoothLE, .bluetoothHFP,
                                          .headphones, .carAudio, .usbAudio, .HDMI, .airPlay] {
            XCTAssertFalse(SonanceOutput.requiresSpeaker([port]))
            XCTAssertFalse(SonanceOutput.requiresSpeaker([port, .builtInReceiver]))
            var handoff = SonanceOutputHandoff()
            handoff.observe([port], receiving: true)
            handoff.observe([], receiving: false)
            handoff.observe([.builtInSpeaker], receiving: false)
            XCTAssertTrue(handoff.waitingForOutput)
            handoff.observe([.builtInSpeaker], receiving: true)
            XCTAssertTrue(handoff.waitingForOutput)
            handoff.observe([.bluetoothA2DP], receiving: true)
            XCTAssertFalse(handoff.waitingForOutput)
            handoff.observe([.carAudio], receiving: true)
            XCTAssertFalse(handoff.waitingForOutput)
            handoff.observe([.builtInReceiver], receiving: true)
            XCTAssertTrue(handoff.waitingForOutput)
            handoff.usePhone()
            handoff.observe([.builtInSpeaker], receiving: true)
            XCTAssertFalse(handoff.waitingForOutput)
        }
    }

    // Exercise the same stereo graph used by the receiver. Render an exact
    // second through Apple's mixer and count crossings away from its edges.
    func testStereoEQFeedsChangingHardwareFormats() throws {
        for (rate, channels) in [(44100.0, 2), (48000, 1), (48000, 6), (96000, 2)] {
            let engine = AVAudioEngine()
            let output: AVAudioFormat
            if channels == 6 {
                let layout = try XCTUnwrap(AVAudioChannelLayout(layoutTag: kAudioChannelLayoutTag_MPEG_5_1_A))
                output = AVAudioFormat(standardFormatWithSampleRate: rate, channelLayout: layout)
            } else {
                output = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: rate,
                                                     channels: AVAudioChannelCount(channels)))
            }
            XCTAssertEqual(output.channelCount, AVAudioChannelCount(channels))
            try engine.enableManualRenderingMode(.offline, format: output, maximumFrameCount: 1024)
            let source = AVAudioPlayerNode()
            let effect = AVAudioUnitEQ(numberOfBands: 1)
            effect.globalGain = -6
            engine.attach(source)
            SonanceOutput.connect(source, effect: effect, to: engine)
            let input = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: SonanceOutput.format, frameCapacity: 52_800))
            input.frameLength = input.frameCapacity
            let data = try XCTUnwrap(input.floatChannelData)
            for i in 0..<Int(input.frameLength) {
                let sample = Float(0.1 * sin(2 * Double.pi * 1000 * Double(i) / 48000))
                data[0][i] = sample
                data[1][i] = sample
            }
            source.scheduleBuffer(input)
            try engine.start()
            defer { engine.stop() }
            XCTAssertEqual(effect.outputFormat(forBus: 0).sampleRate, 48000)
            XCTAssertEqual(effect.outputFormat(forBus: 0).channelCount, 2)
            source.play()
            let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: output, frameCapacity: 1024))
            var samples = [Float]()
            while samples.count < Int(rate) {
                let length = min(1024, Int(rate) - samples.count)
                let status = try engine.renderOffline(AVAudioFrameCount(length), to: buffer)
                XCTAssertEqual(status, .success)
                guard status == .success, buffer.frameLength > 0 else { return XCTFail("No mixer output") }
                let data = try XCTUnwrap(buffer.floatChannelData)
                samples.append(contentsOf: UnsafeBufferPointer(start: data[0], count: Int(buffer.frameLength)))
            }
            let signal = samples[Int(rate / 10)..<Int(rate * 0.9)]
            let crossings = zip(signal, signal.dropFirst()).filter { $0 <= 0 && $1 > 0 }.count
            print("Rendered at \(rate) Hz, \(channels) ch, peak \(signal.max() ?? 0), tone \(Double(crossings) / 0.8) Hz")
            XCTAssertEqual(Double(crossings) / 0.8, 1000, accuracy: 2, "\(rate) Hz, \(channels) ch")
            if channels == 2 {
                XCTAssertEqual(signal.max() ?? 0, 0.05, accuracy: 0.002, "EQ gain missing at \(rate) Hz")
            }
        }
    }
}
