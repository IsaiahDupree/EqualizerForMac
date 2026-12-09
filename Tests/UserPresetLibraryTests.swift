import Foundation
import XCTest
@testable import SonanceEQ

@MainActor
final class UserPresetLibraryTests: XCTestCase {
    func testSaveReloadDeleteAndPreserveSideAndPhaseVariants() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "library.json")
        let library = UserPresetLibrary(url: url)
        let original = PresetFile(name: "Travel", preampDb: -2,
                                  bands: [EQBand(frequency: 700, gain: 3, q: 1.1, type: .peaking)],
                                  sideBands: [EQBand(frequency: 2500, gain: -4, q: 0.8, type: .peaking)],
                                  midSideEnabled: true, linearPhaseEnabled: true)
        var variant = original
        variant.sideBands?[0].gain = -8
        XCTAssertEqual(try library.add([original, variant]), 2)
        XCTAssertEqual(try library.add([original, variant]), 0)
        let reloaded = UserPresetLibrary(url: url)
        XCTAssertEqual(reloaded.entries.map(\.file.name), ["Travel", "Travel (2)"])
        XCTAssertEqual(reloaded.entries[1].file.sideBands?[0].gain, -8)
        XCTAssertEqual(reloaded.entries[0].file.linearPhaseEnabled, true)
        try reloaded.delete(reloaded.entries[0].id)
        XCTAssertEqual(UserPresetLibrary(url: url).entries.map(\.file.name), ["Travel (2)"])
    }

    func testCorruptLibraryIsNotOverwritten() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "library.json")
        let original = Data("not a preset library".utf8)
        try original.write(to: url)
        let library = UserPresetLibrary(url: url)
        XCTAssertTrue(library.unavailable)
        let preset = PresetFile(name: "Safe", preampDb: 0, bands: [])
        XCTAssertThrowsError(try library.add([preset]))
        XCTAssertEqual(try Data(contentsOf: url), original)
    }

    func testBrowserExportImportsAndInvalidBatchDoesNotWrite() throws {
        let fixture = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "browser-exported-mac-preset", withExtension: "json"))
        let files = try UserPresetLibrary.decode(Data(contentsOf: fixture))
        let first = try XCTUnwrap(files.first)
        XCTAssertEqual(first.sideBands?.first?.frequency, 2500)
        XCTAssertEqual(first.linearPhaseEnabled, true)

        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "library.json")
        let library = UserPresetLibrary(url: url)
        var invalid = first
        invalid.bands[0].type = .highPass
        invalid.bands[0].slopeDbPerOct = 1e100
        XCTAssertThrowsError(try library.add([first, invalid]))
        XCTAssertTrue(library.entries.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        XCTAssertEqual(try library.add(files), 1)
        XCTAssertEqual(UserPresetLibrary(url: url).entries.first?.file.sideBands?.first?.gain, -4)
        let app = AppState()
        try app.applyPortablePreset(try XCTUnwrap(library.entries.first).file)
        XCTAssertEqual(app.bands.first?.frequency, 700)
        XCTAssertEqual(app.sideBands.first?.gain, -4)
        XCTAssertEqual(app.preampDb, -2)
        XCTAssertTrue(app.midSideEnabled)
        XCTAssertTrue(app.linearPhase)
        XCTAssertEqual(app.activePresetName, "Portable Verification")
        app.stop()
    }
}
