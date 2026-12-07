import Foundation
import LectoraCore
import XCTest

/// P3 (7 dic 2026): la carpeta de Calibre se lee de sus ajustes en los datos, no en la pantalla.
final class CalibreSettingsTests: XCTestCase {
    func testReadsTheLibraryFromCalibreSettings() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let settings = CalibreSettings.settingsFile(home: home)
        XCTAssertNil(CalibreSettings.libraryFolder(settings: settings), "Sin Calibre no hay carpeta")
        try FileManager.default.createDirectory(at: settings.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"library_path": "/Users/x/Calibre Library"}"#.utf8).write(to: settings)
        XCTAssertEqual(CalibreSettings.libraryFolder(settings: settings)?.path, "/Users/x/Calibre Library")
        try Data(#"{"library_path": ""}"#.utf8).write(to: settings)
        XCTAssertNil(CalibreSettings.libraryFolder(settings: settings))
    }
}
