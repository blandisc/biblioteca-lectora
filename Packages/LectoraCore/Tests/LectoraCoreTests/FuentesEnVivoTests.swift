import XCTest
@testable import LectoraCore

/// Las fuentes libres de «Buscar libros» contra internet de verdad. Solo corren con `GABINETE_EN_VIVO=1` (las corre el
/// flujo semanal `fuentes-de-libros.yml`): si Project Gutenberg o el Internet Archive cambian su servicio, esto avisa
/// antes que una persona buscando un libro. Para regrabar `FuentesGrabadas`, ver docs/buscar-libros.md.
final class FuentesEnVivoTests: XCTestCase {
    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["GABINETE_EN_VIVO"] == "1", "Solo con GABINETE_EN_VIVO=1")
    }

    func testGutenbergStillAnswersInTheShapeWeRead() async throws {
        let page = try await GutenbergSearch().search("quijote", filters: SearchFilters(language: "es"), page: 1)
        XCTAssertFalse(page.offers.isEmpty, "Gutenberg no devolvió libros en español para «quijote»")
        XCTAssertTrue(page.offers.allSatisfy { $0.fileURL != nil && $0.language == "es" })
    }

    func testInternetArchiveStillAnswersInTheShapeWeRead() async throws {
        let archive = InternetArchiveSearch()
        let page = try await archive.search("don quijote", filters: SearchFilters(language: "es"), page: 1)
        XCTAssertFalse(page.offers.isEmpty, "El Internet Archive no devolvió libros para «don quijote»")
        XCTAssertGreaterThan(page.total ?? 0, 0)
        let resolved = try await archive.resolve(try XCTUnwrap(page.offers.first))
        XCTAssertNotNil(resolved.fileURL)
        XCTAssertNotNil(resolved.sizeBytes)
    }

    func testPagingReallyGivesDifferentBooks() async throws {
        let one = try await GutenbergSearch().search("dickens", filters: SearchFilters(), page: 1)
        let two = try await GutenbergSearch().search("dickens", filters: SearchFilters(), page: 2)
        XCTAssertTrue(one.hasMore)
        XCTAssertTrue(Set(one.offers.map(\.id)).isDisjoint(with: two.offers.map(\.id)))
    }
}
