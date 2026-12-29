import SwiftUI

struct HeadphoneProfileView: View {
    let session: EqualizerSession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.sonancePresetAccess) private var access
    @State private var upgrading = false
    @State private var bassImpact = 0
    @State private var vocalPosition = 0
    @State private var trebleComfort = 0
    @State private var profileName = "My Headphones"
    @State private var message: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Describe the sound you prefer. Sonance builds an editable starting curve from these choices; it does not measure your headphones or identify their model.")
                        .foregroundStyle(.secondary)

                    TextField("Profile name", text: $profileName)
                        .textInputAutocapitalization(.words)
                        .accessibilityIdentifier("headphoneProfileName")

                    preferencePicker("Bass impact", selection: $bassImpact,
                                     options: [(-1, "Less"), (0, "Balanced"), (1, "More")])
                    preferencePicker("Vocal position", selection: $vocalPosition,
                                     options: [(-1, "Relaxed"), (0, "Balanced"), (1, "Forward")])
                    preferencePicker("Treble comfort", selection: $trebleComfort,
                                     options: [(1, "Brighter"), (0, "Balanced"), (-1, "Softer")])

                    VStack(alignment: .leading, spacing: 9) {
                        Text("Suggested Curve")
                            .font(.subheadline.weight(.medium))
                        ResponsePlot(
                            bands: suggestedSettings.bands,
                            sampleRate: 48_000,
                            selection: nil,
                            bypassed: false
                        )
                        .accessibilityLabel("Suggested headphone profile frequency response")
                        .accessibilityIdentifier("headphoneProfilePreview")
                        Text("Suggested preamp: \(suggestedSettings.preamp.formatted(.number.precision(.fractionLength(1)))) dB")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 5)

                    Button("Save Profile to Presets", systemImage: access?.unlocked() == true ? "bookmark" : "lock.fill") {
                        saveProfile()
                    }
                    .accessibilityIdentifier("saveHeadphoneProfile")

                    Button("Apply & Compare in Player", systemImage: "arrow.left.arrow.right") {
                        applyAndCompare()
                    }
                    .accessibilityIdentifier("applyHeadphoneProfile")
                } header: {
                    Text("Headphone Profile Assistant")
                } footer: {
                    Text("The suggestion is a listening preference starting point, not a measured correction for a headphone model. Apply it to Sonance's file player, then use A/B Compare to hear it against your current curve.")
                }
            }
            .navigationTitle("Headphone Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .modifier(PresetUpgrade(presented: $upgrading))
        .alert("Headphone Profile", isPresented: Binding(
            get: { message != nil },
            set: { if !$0 { message = nil } }
        )) {
            Button("OK") { message = nil }
        } message: {
            Text(message ?? "")
        }
    }

    private func preferencePicker(_ title: String, selection: Binding<Int>, options: [(Int, String)]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.weight(.medium))
            Picker(title, selection: selection) {
                ForEach(options.indices, id: \.self) { index in
                    Text(options[index].1).tag(options[index].0)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
        .padding(.vertical, 4)
    }

    private var suggestedSettings: MobileEQSettings {
        let bass = [-3, -2, -1, 0, 0, 0, 0, 0, 0, 0].map { Float($0 * bassImpact) }
        let vocals = [0, 0, 0, 1, 2, 3, 2, 0, 0, 0].map { Float($0 * vocalPosition) }
        let treble = [0, 0, 0, 0, 0, 1, 2, 3, 2, 1].map { Float($0 * trebleComfort) }
        let gains = bass.indices.map { bass[$0] + vocals[$0] + treble[$0] }
        let bands = Presets.graphic(gains: gains)
        let peakDb = FrequencyResponse.curve(bands: bands, sampleRate: 48_000, points: 512)
            .map { $0.db }
            .max() ?? 0
        let preamp = peakDb > 0 ? -Float(ceil(peakDb + 1)) : 0
        return MobileEQSettings(bands: bands, preamp: preamp, bypassed: false)
    }

    private func saveProfile() {
        guard access?.unlocked() == true else { upgrading = true; return }
        do {
            try session.presets.save(suggestedSettings, name: profileName)
            message = "Saved \(try PresetLibrary.validName(profileName)) to your preset library."
        } catch {
            message = error.localizedDescription
        }
    }

    private func applyAndCompare() {
        session.captureReference()
        session.applyStartingSettings(suggestedSettings, name: "Headphone Profile")
        dismiss()
    }
}
