import LectoraCore
import XCTest
@testable import Gabinete

/// Las descargas de «Buscar libros»: lo que no necesita internet se comprueba aquí; el recorrido completo, en
/// BuscarLibrosEnVivoTests.
@MainActor
final class DescargasDeLibrosTests: XCTestCase {
    private func offer(size: Int64?) -> BookOffer {
        BookOffer(id: "t:1", source: .gutenberg, title: "Libro", authors: ["Autora"], sizeBytes: size, reference: "1")
    }

    func testAHugeBookSaysThereIsNoRoomBeforeDownloadingAnything() {
        XCTAssertNotNil(BookFetcher.shared.missingSpace(for: offer(size: 900_000_000_000_000)))
        XCTAssertNil(BookFetcher.shared.missingSpace(for: offer(size: 1_000_000)))
        XCTAssertNil(BookFetcher.shared.missingSpace(for: offer(size: nil)), "Sin saber el peso no se inventa un problema")
    }

    func testTheQuestionSaysTheWeightAndWhyItAsks() {
        let library = LibraryStore.shared
        let heavy = OfferDownloads.Confirmation(offer: offer(size: 70_000_000), library: library, size: 70_000_000, onData: false)
        XCTAssertTrue(heavy.message.contains("70"))
        XCTAssertTrue(heavy.message.contains("tarda"))
        let onData = OfferDownloads.Confirmation(offer: offer(size: 30_000_000), library: library, size: 30_000_000, onData: true)
        XCTAssertTrue(onData.message.contains("datos móviles"))
    }

    func testCancellingLeavesTheBookReadyToTryAgain() {
        let downloads = OfferDownloads()
        let book = offer(size: 1)
        downloads.cancel(book)
        XCTAssertNil(downloads.state(of: book))
        XCTAssertEqual(downloads.active, 0)
        XCTAssertNil(downloads.summaryLine)
    }

    func testRecentSearchesKeepTheNewestWithoutRepeats() {
        FindRecents.clear()
        defer { FindRecents.clear() }
        _ = FindRecents.add("quijote", count: 10)
        _ = FindRecents.add("cervantes", count: 5)
        let items = FindRecents.add("Quijote", count: 12)
        XCTAssertEqual(items.map(\.text), ["Quijote", "cervantes"])
        XCTAssertEqual(items.first?.count, 12)
        FindRecents.clear()
        XCTAssertTrue(FindRecents.load().isEmpty)
    }

    func testTheOwnedBookIsRecognisedByTitleAndAuthorWhenItHasNoISBN() {
        let mine = BookOffer(id: "", source: .gutenberg, title: "Don Quijote de la Mancha", authors: ["Miguel de Cervantes Saavedra"], reference: "")
        let theirs = BookOffer(id: "x", source: .internetArchive, title: "Don Quijote de la Mancha: edición ilustrada", authors: ["Cervantes Saavedra, Miguel de"].map(AuthorName.tidy), reference: "x")
        XCTAssertEqual(mine.editionKey, theirs.editionKey)
    }
}
