import SwiftUI
import UniformTypeIdentifiers

/// StoreKit lives in the app target. Read its current verified entitlement
/// again when a picker or an asynchronous import returns.
public struct PresetAccess {
    let unlocked: @MainActor () -> Bool
    let upgrade: @MainActor () -> AnyView

    public init(unlocked: @escaping @MainActor () -> Bool, upgrade: @escaping @MainActor () -> AnyView) {
        self.unlocked = unlocked
        self.upgrade = upgrade
    }
}

extension EnvironmentValues {
    @Entry public var sonancePresetAccess: PresetAccess?
}

struct PresetUpgrade: ViewModifier {
    @Environment(\.sonancePresetAccess) private var access
    @Binding var presented: Bool

    func body(content: Content) -> some View {
        content.sheet(isPresented: $presented) {
            NavigationStack {
                access?.upgrade()
                    .navigationTitle("Sonance EQ Pro")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { presented = false }
                                .accessibilityIdentifier("closePresetUpgrade")
                        }
                    }
            }
            .onChange(of: access?.unlocked()) { _, pro in if pro == true { presented = false } }
        }
    }
}

extension SonancePlayerView {
    @MainActor public static func presetBrowser() -> some View {
        let session = EqualizerSession.shared
        return PresetLibraryView(library: session.presets, session: session)
    }
}

struct PresetLibraryView: View {
    let library: PresetLibrary
    let session: EqualizerSession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.sonancePresetAccess) private var access
    @State private var upgrading = false
    @State private var chooseExport = false
    private var pro: Bool { access?.unlocked() == true }

    private func requirePro() -> Bool {
        if pro { return true }
        upgrading = true
        return false
    }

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
                    presetActions
                }
                if let message {
                    Text(message).font(.footnote).foregroundStyle(.secondary)
                }
                if readingFiles { ProgressView("Importing presets…") }

                let saved = library.entries.filter { matches($0.file.name) }
                if library.unavailable {
                    Text(PresetError.libraryUnavailable.localizedDescription)
                } else if !saved.isEmpty {
                    Section("My presets · \(saved.count)") {
                        ForEach(saved.reversed()) { entry in presetRow(entry) }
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
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .modifier(PresetUpgrade(presented: $upgrading))
        .confirmationDialog("Export presets", isPresented: $chooseExport, titleVisibility: .visible) {
            Button("Export Current EQ") {
                let settings = session.displayedSettings
                let name = session.displayedPreset.name
                export(PresetFile(name: name, preampDb: settings.preamp, bands: settings.bands,
                                  sideBands: settings.sideBands, midSideEnabled: settings.midSideEnabled,
                                  linearPhaseEnabled: settings.linearPhaseEnabled), name: name + ".sonanceeq")
            }
            Button("Export Library (\(library.entries.count))") {
                export(PresetCollection(presets: library.entries.map(\.file)), name: "Sonance Presets")
            }
            .disabled(library.entries.isEmpty || library.unavailable)
            Button("Cancel", role: .cancel) {}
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
                    guard requirePro() else { return }
                    perform {
                        try library.replace(entry.id, with: session.displayedSettings)
                        message = "Updated \(entry.file.name)."
                    }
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
            switch result {
            case .success(let url): message = "Exported \(url.lastPathComponent)."
            case .failure(let error): message = error.localizedDescription
            }
        }
    }

    private var presetActions: some View {
        let preset = session.displayedPreset
        let settings = session.displayedSettings
        return Section {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Current EQ").font(.caption).foregroundStyle(.secondary)
                        Text(preset.name + (preset.edited ? " · Edited" : ""))
                            .font(.headline).lineLimit(2)
                        Text("\(settings.bands.filter(\.enabled).count) bands · \(settings.preamp.formatted(.number.precision(.fractionLength(1)))) dB preamp")
                            .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if !pro {
                        Button { upgrading = true } label: {
                            Label("Pro", systemImage: "lock.fill").font(.caption.bold())
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .background(EqualizerEditor.accent.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("presetPro")
                    }
                }
                HStack(spacing: 8) {
                    action("Save", "bookmark.fill", "saveCurrentPreset") { promptForName() }
                        .disabled(library.unavailable)
                    action("Import", "square.and.arrow.down", "importPresets") { importingFiles = true }
                        .disabled(library.unavailable || readingFiles)
                    action("Export", "square.and.arrow.up", "exportPresets") { chooseExport = true }
                }
            }
            .padding(.vertical, 4)
        } footer: {
            Text(pro ? "Import Sonance EQ JSON or AutoEq text. Export the current EQ or your saved library." :
                  "Tap a preset to load it. Pro unlocks saving, importing and exporting.")
        }
    }

    private func action(_ title: String, _ icon: String, _ id: String, perform: @escaping () -> Void) -> some View {
        Button {
            if requirePro() { perform() }
        } label: {
            VStack(spacing: 5) {
                Image(systemName: icon).font(.body.weight(.medium))
                Text(title).font(.caption.weight(.semibold))
            }
            .frame(maxWidth: .infinity, minHeight: 62)
            .background(EqualizerEditor.accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(pro ? title : "\(title), requires Pro")
        .accessibilityIdentifier(id)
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
                Button("Replace with Current EQ") { if requirePro() { confirmation = .replace(entry) } }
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
                guard requirePro() else { return }
                try library.save(session.displayedSettings, name: name)
                message = "Saved \(name) to My presets."
            }
        }
    }

    private func importFiles(_ selection: Result<[URL], Error>) {
        guard requirePro() else { return }
        perform {
            let urls = try selection.get()
            guard !urls.isEmpty else { return }
            readingFiles = true
            Task { @MainActor in
                let batch = await Task.detached(priority: .userInitiated) { PresetImport.read(urls) }.value
                readingFiles = false
                guard requirePro() else { return }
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
        guard requirePro() else { return }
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
