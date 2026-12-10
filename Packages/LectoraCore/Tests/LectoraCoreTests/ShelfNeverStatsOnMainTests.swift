import XCTest

/// Regla: la estantería se arma sin leer el disco libro por libro en el hilo de la pantalla. Antes
/// preguntaba a iCloud por cada libro cada vez que algo cambiaba: 81 trabones en 90 s en el iPhone
/// y ~2 s por armado con 877 libros; ahora ~0.03 s (4 dic 2026).
final class ShelfNeverStatsOnMainTests: XCTestCase {
    private func source(_ path: String) -> String {
        DesignRulesTests.sources("App").first { $0.path == path }?.lines.joined(separator: "\n") ?? ""
    }

    func testShelfUsesFactsReadInBackground() {
        let model = source("App/Shared/AppModel.swift")
        XCTAssertTrue(model.contains("fileFacts[book.id] ?? .unknown"), "Armar el estante usa lo ya leído, no el disco")
        // AU-2: `OffMain.run` (aparte y se detiene al cancelar) en lugar de `Task.detached`.
        XCTAssertTrue(model.contains("OffMain.run(priority: .utility)"), "Lo de los archivos se lee aparte")
    }

    func testPathsNeverAskTheDisk() {
        let store = source("App/Shared/Library/LibraryStore.swift")
        XCTAssertTrue(store.contains("root.appending(path: $0, directoryHint: .notDirectory)"), "La ruta del libro no pregunta al disco")
        XCTAssertTrue(store.contains("root.appending(path: $0, directoryHint: .isDirectory).appending(path: CalibreLayout.coverFileName"), "Ni la de la portada")
    }
}
