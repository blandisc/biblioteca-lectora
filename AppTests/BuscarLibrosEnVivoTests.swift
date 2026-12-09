import LectoraCore
import XCTest
@testable import Gabinete

/// Contra los servicios de verdad, solo a mano: `TEST_RUNNER_LIVE_SEARCH=1 scripts/app-tests.sh`. Sin esa variable se
/// saltan, para que la batería normal no dependa de internet.
@MainActor
final class BuscarLibrosEnVivoTests: XCTestCase {
    /// Busca en Project Gutenberg, baja el primer libro y lo importa a un Gabinete de prueba; la carpeta temporal
    /// queda limpia.
    func testLiveFoundBookIsFetchedAndImported() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["LIVE_SEARCH"] == "1", "solo a mano")
        let offers = try await GutenbergSearch().search("meditaciones del quijote")
        let offer = try XCTUnwrap(offers.first)
        let file = try await BookFetcher.shared.fetch(offer) { _ in }
        XCTAssertEqual(file.pathExtension, "epub")
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("gabinete-pruebas-\(UUID().uuidString)", isDirectory: true)
        let root = folder.appendingPathComponent("Biblioteca", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let library = LibraryStore(root: root)
        library.identifiesAfterImport = false
        let results = await library.importFiles([file])
        guard case .success(.added(let book)) = results.first else { return XCTFail("No entró: \(results)") }
        XCTAssertFalse(book.title.isEmpty)
        BookFetcher.shared.clean(file)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.deletingLastPathComponent().path))
    }
}
