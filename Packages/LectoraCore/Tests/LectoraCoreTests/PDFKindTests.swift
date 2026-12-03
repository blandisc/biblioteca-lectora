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
}
