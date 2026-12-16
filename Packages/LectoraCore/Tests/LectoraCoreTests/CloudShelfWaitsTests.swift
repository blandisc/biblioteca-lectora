import LectoraCore
import XCTest

/// Regla: mientras tu biblioteca baja de iCloud, Mesa y Biblioteca enseñan la misma espera: tres
/// libros que aparecen uno por uno y una barra que avanza debajo; con Reducir movimiento todo se
/// queda quieto (CL1, 3 dic 2026; libros en secuencia y sin el «+», 4 dic 2026).
final class CloudShelfWaitsTests: XCTestCase {
    func testMetadataRollbackRespectsRemoteEditAndMissingCloudFile() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("metadata.opf")
        let placeholder = CloudFile.placeholder(for: file)
        try Data().write(to: placeholder)
        XCTAssertThrowsError(try SideFile.replaceMetadata(at: file, with: Data("local".utf8)))
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
        try FileManager.default.removeItem(at: placeholder)
        let remote = Data("otra edición".utf8)
        try remote.write(to: file)
        XCTAssertThrowsError(try SideFile.replaceMetadata(at: file, with: nil) { data in
            guard data == Data("local".utf8) else { throw CocoaError(.fileWriteUnknown) }
        })
        XCTAssertEqual(try Data(contentsOf: file), remote)
        XCTAssertEqual(try SideFile.replaceMetadata(at: file, with: Data("final".utf8)), remote)
    }

    private func text(_ path: String) -> String {
        DesignRulesTests.sources("App").first { $0.path == path }?.lines.joined(separator: "\n") ?? ""
    }

    func testWaitingShowsTheShelfInPlace() {
        let parts = text("App/Shared/Design/Components.swift")
        let empty = parts.components(separatedBy: "struct EmptyState").last ?? ""
        XCTAssertTrue(empty.prefix(2500).contains("case .cloudWaiting: CloudShelfWaiting()"), "Bajando: la espera de los tres libros, no el ícono de la nube")
        let waiting = (parts.components(separatedBy: "struct CloudShelfWaiting").last ?? "").prefix(2500)
        XCTAssertTrue(waiting.contains("if reduceMotion { shown = Self.glyphs.count; return }"), "Con Reducir movimiento nada se mueve")
        for screen in ["App/Shared/Screens/MesaScreen.swift", "App/Shared/Screens/LibraryScreen.swift"] {
            XCTAssertTrue(text(screen).contains("EmptyState(library:"), "\(screen) espera igual que las demás")
        }
    }
}
