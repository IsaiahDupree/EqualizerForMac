import SwiftUI
import UniformTypeIdentifiers

struct PresetLibraryView: View {
    let library: PresetLibrary
    let session: EqualizerSession
    @Environment(\.dismiss) private var dismiss

    @State private var search = ""
    private func matches(_ name: String) -> Bool {
        search.isEmpty || name.localizedCaseInsensitiveContains(search)
    }

    @State private var naming = false
    @State private var renaming: UUID?
    @State private var name = ""
    @State private var importingFiles = false
    @State private var readingFiles = false
    @State private var exporting = false
    @State private var document: PresetDocument?
    @State private var exportName = ""
    @State private var message: String?
    @State private var confirmation: PresetChange?

    var body: some View {
        NavigationStack {
            List {
                if search.isEmpty {
                    Button("Save Current EQ", systemImage: "bookmark") { promptForName() }
                        .accessibilityIdentifier("saveCurrentPreset")
                        .disabled(library.unavailable)
                }
                if let message {
                    Text(message).font(.footnote).foregroundStyle(.secondary)
                }
                if readingFiles { ProgressView("Importing presets…") }

                let saved = library.entries.filter { matches($0.file.name) }
                if library.unavailable {
                    Text(PresetError.libraryUnavailable.localizedDescription)
                } else if !saved.isEmpty {
                    Section("Saved") {
                        ForEach(saved) { entry in presetRow(entry) }
                    }
                }
                Section("Built-in") {
                    ForEach(PlayerPreset.all.filter { matches($0.id) }) { preset in
                        Button {
                            session.applyPreset(preset)
                            dismiss()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(preset.id).font(.body.weight(.medium))
                                    if let summary = preset.summary {
                                        Text(summary).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                if session.displayedPreset.builtIn && session.displayedPreset.name == preset.id {
                                    Image(systemName: "checkmark").foregroundStyle(EqualizerEditor.accent)
                                }
                            }
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("preset-\(preset.id)")
                    }
                    if !search.isEmpty && !PlayerPreset.all.contains(where: { matches($0.id) })
                        && !library.entries.contains(where: { matches($0.file.name) }) {
                        Text("No matching presets").foregroundStyle(.secondary)
                    }
                }
            }
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search presets")
            .navigationTitle("Presets")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu("Manage presets", systemImage: "ellipsis") {
                        Button("Import Presets", systemImage: "square.and.arrow.down") { importingFiles = true }
                            .disabled(readingFiles)
                        Button("Export Library", systemImage: "square.and.arrow.up") {
                            export(PresetCollection(presets: library.entries.map(\.file)), name: "Sonance Presets")
                        }
                        .disabled(library.entries.isEmpty)
                    }
                    .disabled(library.unavailable)
                }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .alert(renaming == nil ? "Save Preset" : "Rename Preset", isPresented: $naming) {
            TextField("Preset name", text: $name)
                .accessibilityIdentifier("presetName")
            Button("Cancel", role: .cancel) {}
            Button("Save", action: saveName)
        }
        .confirmationDialog("Change saved preset", isPresented: Binding(
            get: { confirmation != nil },
            set: { if !$0 { confirmation = nil } }
        ), titleVisibility: .visible, presenting: confirmation) { change in
            switch change {
            case .replace(let entry):
                Button("Replace with Current EQ") {
                    perform { try library.replace(entry.id, with: session.snapshot.settings) }
                }
            case .delete(let entry):
                Button("Delete Preset", role: .destructive) {
                    perform { try library.delete(entry.id) }
                }
            }
        } message: { change in
            Text(change.preset.file.name)
        }
        .fileImporter(isPresented: $importingFiles, allowedContentTypes: [.json, .plainText], allowsMultipleSelection: true,
                      onCompletion: importFiles)
        .fileExporter(isPresented: $exporting, document: document, contentType: .json,
                      defaultFilename: exportName) { result in
            if case .failure(let error) = result { message = error.localizedDescription }
        }
    }

    private func presetRow(_ entry: SavedPreset) -> some View {
        HStack(spacing: 10) {
            Button {
                perform {
                    let settings = try MobileEQSettings(preset: entry.file)
                    session.applyStartingSettings(settings, name: entry.file.name, savedID: entry.id)
                    dismiss()
                }
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(entry.file.name).font(.body.weight(.medium)).foregroundStyle(.primary)
                    Text("\(entry.file.bands.filter(\.enabled).count) active · \(entry.file.preampDb.formatted(.number.precision(.fractionLength(1)))) dB preamp")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("savedPreset-\(entry.file.name)")
            if session.displayedPreset.savedID == entry.id {
                Image(systemName: "checkmark").foregroundStyle(EqualizerEditor.accent)
            }
            Menu {
                Button("Rename") { promptForName(entry) }
                Button("Replace with Current EQ") { confirmation = .replace(entry) }
                Button("Export Preset") { export(entry.file, name: entry.file.name + ".sonanceeq") }
                Button("Delete Preset", role: .destructive) { confirmation = .delete(entry) }
            } label: {
                Image(systemName: "ellipsis.circle").frame(width: 44, height: 44)
            }
            .accessibilityLabel("Actions for \(entry.file.name)")
        }
    }

    private func promptForName(_ entry: SavedPreset? = nil) {
        renaming = entry?.id
        name = entry?.file.name ?? ""
        naming = true
    }

    private func saveName() {
        perform {
            if let renaming {
                try library.rename(renaming, to: name)
            } else {
                try library.save(session.snapshot.settings, name: name)
            }
        }
    }

    private func importFiles(_ selection: Result<[URL], Error>) {
        perform {
            let urls = try selection.get()
            guard !urls.isEmpty else { return }
            readingFiles = true
            Task { @MainActor in
                let batch = await Task.detached(priority: .userInitiated) { PresetImport.read(urls) }.value
                readingFiles = false
                perform {
                    let added = try library.append(batch.files)
                    let kept = batch.files.count - added
                    var report = ["Saved \(added) \(added == 1 ? "preset" : "presets")."]
                    if kept > 0 { report.append("\(kept) already in the library.") }
                    report.append(contentsOf: batch.problems)
                    report.append(contentsOf: batch.notices)
                    message = report.joined(separator: "\n")
                }
            }
        }
    }

    private func export<T: Encodable>(_ value: T, name: String) {
        perform {
            document = PresetDocument(data: try PresetLibrary.encoder().encode(value))
            exportName = name.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
            exporting = true
        }
    }

    private func perform(_ action: () throws -> Void) {
        message = nil
        do { try action() } catch { message = error.localizedDescription }
    }
}

private enum PresetChange {
    case replace(SavedPreset), delete(SavedPreset)

    var preset: SavedPreset {
        switch self {
        case .replace(let entry), .delete(let entry): return entry
        }
    }
}

private struct PresetDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw PresetError.invalidFile }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
