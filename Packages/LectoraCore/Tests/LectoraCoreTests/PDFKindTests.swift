import XCTest
@testable import LectoraCore

/// DT2 con libros reales del lote 1 de Calibre: una novela con portada y créditos sin texto se abre
/// como documento; un cómic de puras imágenes, como cómic.
final class PDFKindTests: XCTestCase {
    func testNovelWithBlankFrontMatterIsDocument() {
        // «Wintergirls»: casi nada en las primeras páginas, texto en todo lo demás.
        XCTAssertTrue(PDFKind.isDocument(lettersPerSample: [6, 1105, 906, 938, 895, 1041, 795, 900], pageCount: 290))
        // Las muestras no se quedan en el principio.
        XCTAssertGreaterThan(PDFKind.samples(pageCount: 290).last ?? 0, 250)
    }

    func testImageOnlyComicStaysComic() {
        XCTAssertFalse(PDFKind.isDocument(lettersPerSample: [0, 12, 30, 0, 45, 0, 8, 0], pageCount: 48))
    }

    func testLongScannedBookIsDocument() {
        // «Ventaja competitiva»: escaneado sin texto, 278 páginas.
        XCTAssertTrue(PDFKind.isDocument(lettersPerSample: Array(repeating: 0, count: 8), pageCount: 278))
    }

    /// CQ1: pedir cómic mira 12 páginas repartidas una sola vez, nunca página por página.
    func testPanelCheckLooksAtTwelveSpreadPagesOnce() {
        let pages = PDFKind.panelSamplePages(pageCount: 300)
        XCTAssertEqual(pages.count, 12)
        XCTAssertEqual(Set(pages).count, 12)
        XCTAssertFalse(pages.contains(0), "la portada no cuenta")
        XCTAssertTrue(pages.allSatisfy { $0 < 300 })
        XCTAssertEqual(PDFKind.panelSamplePages(pageCount: 5), [1, 2, 3, 4])
    }

    func testComicNeedsPanelsOnHalfTheSamples() {
        XCTAssertTrue(PDFKind.hasPanels(panelsPerSample: [4, 5, 1, 3]))
        XCTAssertFalse(PDFKind.hasPanels(panelsPerSample: [1, 1, 1, 3]))
        XCTAssertFalse(PDFKind.hasPanels(panelsPerSample: []))
    }
}
