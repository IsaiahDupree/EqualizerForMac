import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct UserPresetLibraryView: View {
    @Bindable var app: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var library = UserPresetLibrary()
    @State private var name = ""
    @State private var selection: UUID?
    @State private var message: String?

    private var selected: SavedUserPreset? { library.entries.first { $0.id == selection } }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("My Presets").font(.title2.bold())
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            Text("Save your current EQ or import a preset from iPhone, Mac, or the web library.")
                .foregroundStyle(.secondary)
            HStack {
                TextField("Preset name", text: $name)
                Button("Save Current EQ") {
                    perform {
                        let count = try library.add([app.portablePreset(named: name)])
                        message = count == 0 ? "This preset is already saved." : "Preset saved."
                        if count > 0 { name = "" }
                    }
                }
                .disabled(library.unavailable)
            }
            List(selection: $selection) {
                ForEach(library.entries) { entry in
                    HStack {
                        Text(entry.file.name)
                        Spacer()
                        Text("\(entry.file.bands.count) filters · \(entry.file.preampDb.formatted(.number.precision(.fractionLength(1)))) dB")
                            .font(.caption).foregroundStyle(.secondary)
                    }.tag(entry.id)
                }
            }
            .overlay {
                if library.entries.isEmpty {
                    Text(library.unavailable ? "Saved presets couldn’t be opened." : "No saved presets yet.")
                        .foregroundStyle(.secondary)
                }
            }
            HStack {
                Button("Load") {
                    guard let selected else { return }
                    perform { try app.applyPortablePreset(selected.file); dismiss() }
                }.disabled(selected == nil)
                Button("Delete", role: .destructive) {
                    guard let selected else { return }
                    perform { try library.delete(selected.id); selection = nil; message = "Preset deleted." }
                }.disabled(selected == nil || library.unavailable)
                Spacer()
                Button("Import…") { importFiles() }.disabled(library.unavailable)
                Button("Export Selected…") { if let selected { export([selected.file], collection: false) } }
                    .disabled(selected == nil)
                Button("Export All…") { export(library.entries.map(\.file), collection: true) }
                    .disabled(library.entries.isEmpty)
            }
            if let message { Text(message).font(.caption).foregroundStyle(.secondary) }
        }
        .padding(20)
        .frame(minWidth: 650, minHeight: 420)
        .onAppear { name = app.activePresetName ?? "" }
    }

    private func perform(_ action: () throws -> Void) {
        do { try action() } catch { message = error.localizedDescription }
    }

    private func importFiles() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        perform {
            var files: [PresetFile] = []
            for url in panel.urls {
                guard let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                      size <= 4 * 1024 * 1024 else { throw UserPresetError.invalid }
                files.append(contentsOf: try UserPresetLibrary.decode(Data(contentsOf: url)))
            }
            let count = try library.add(files)
            message = "Imported \(count) preset\(count == 1 ? "" : "s")."
        }
    }

    private func export(_ files: [PresetFile], collection: Bool) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = collection ? "Sonance EQ Presets.sonanceeq.json" : "\(files[0].name).sonanceeq.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        perform {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try collection ? encoder.encode(PresetCollection(presets: files)) : encoder.encode(files[0])
            try data.write(to: url, options: .atomic)
            message = "Preset\(collection ? "s" : "") exported."
        }
    }
}
