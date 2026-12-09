import Foundation
import Observation

struct SavedUserPreset: Codable, Identifiable {
    var id = UUID()
    var file: PresetFile
}

enum UserPresetError: LocalizedError {
    case invalid, unavailable, tooMany
    var errorDescription: String? {
        switch self {
        case .invalid: return "Choose a valid Sonance EQ preset and a name of 1–100 characters."
        case .unavailable: return "The saved preset library couldn’t be opened. It was left unchanged."
        case .tooMany: return "The preset library can hold up to 256 presets."
        }
    }
}

@MainActor @Observable
final class UserPresetLibrary {
    private(set) var entries: [SavedUserPreset] = []
    private(set) var unavailable = false
    private let url: URL

    init(url: URL = URL.applicationSupportDirectory.appending(path: "SonanceEQ/user-presets.json")) {
        self.url = url
        do {
            let data = try Data(contentsOf: url)
            let saved = try JSONDecoder().decode([SavedUserPreset].self, from: data)
            guard saved.count <= 256 else { throw UserPresetError.invalid }
            for entry in saved { try Self.validate(entry.file) }
            entries = saved
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            entries = []
        } catch {
            unavailable = true
        }
    }

    static func validate(_ file: PresetFile) throws {
        let name = file.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard file.app == "SonanceEQ", file.version == 1, (1...100).contains(name.count),
              (-24...12).contains(file.preampDb), file.bands.count <= EQEngine.maxBands,
              (file.sideBands?.count ?? 0) <= EQEngine.maxBands else { throw UserPresetError.invalid }
        for band in file.bands + (file.sideBands ?? []) {
            guard (20...20_000).contains(band.frequency), (-24...24).contains(band.gain),
                  (0.1...18).contains(band.q), band.slopeDbPerOct.isFinite,
                  !band.type.supportsSlope || FilterDesigner.slopes.contains(band.slopeDbPerOct)
            else { throw UserPresetError.invalid }
        }
    }

    static func decode(_ data: Data) throws -> [PresetFile] {
        guard data.count <= 4 * 1024 * 1024 else { throw UserPresetError.invalid }
        let decoder = JSONDecoder()
        let files: [PresetFile]
        if let collection = try? decoder.decode(PresetCollection.self, from: data),
           collection.app == "SonanceEQ", collection.version == 1 {
            files = collection.presets
        } else {
            files = [try decoder.decode(PresetFile.self, from: data)]
        }
        guard !files.isEmpty, files.count <= 256 else { throw UserPresetError.invalid }
        for file in files { try validate(file) }
        return files
    }

    @discardableResult
    func add(_ files: [PresetFile]) throws -> Int {
        guard !unavailable else { throw UserPresetError.unavailable }
        guard !files.isEmpty, files.count <= 256 else { throw UserPresetError.invalid }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        func tuning(_ file: PresetFile) throws -> Data {
            var copy = file
            copy.name = ""
            return try encoder.encode(copy)
        }
        var updated = entries
        for var file in files {
            try Self.validate(file)
            let base = file.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let data = try tuning(file)
            file.name = base
            var suffix = 2
            while let existing = updated.first(where: { $0.file.name.localizedCaseInsensitiveCompare(file.name) == .orderedSame }) {
                if try tuning(existing.file) == data { break }
                let annotation = " (\(suffix))"
                file.name = String(base.prefix(100 - annotation.count)) + annotation
                suffix += 1
            }
            if !updated.contains(where: { $0.file.name.localizedCaseInsensitiveCompare(file.name) == .orderedSame }) {
                guard updated.count < 256 else { throw UserPresetError.tooMany }
                updated.append(SavedUserPreset(file: file))
            }
        }
        let added = updated.count - entries.count
        if added > 0 { try commit(updated) }
        return added
    }

    func delete(_ id: UUID) throws { try commit(entries.filter { $0.id != id }) }

    private func commit(_ updated: [SavedUserPreset]) throws {
        guard !unavailable else { throw UserPresetError.unavailable }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(updated).write(to: url, options: .atomic)
        entries = updated
    }
}
