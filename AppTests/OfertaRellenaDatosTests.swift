import LectoraCore
import XCTest
@testable import Gabinete

/// Un libro que entra desde «Buscar libros» no se queda sin autor si la fuente lo sabía (Internet Archive suele
/// entregar un EPUB sin autor y con el título «Título - Autor» sacado del nombre del archivo).
final class OfertaRellenaDatosTests: XCTestCase {
    private let offer = BookOffer(id: "internetArchive:quijote", source: .internetArchive,
                                  title: "El ingenioso hidalgo Don Quijote de la Mancha",
                                  authors: ["Miguel de Cervantes Saavedra"], year: 1876, language: "spa",
                                  reference: "quijote")

    func testFillsAuthorLanguageAndYearWhereTheFileSaysNothing() {
        let merged = ExtractedMetadata(title: "El ingenioso hidalgo Don Quijote de la Mancha").filled(from: offer)
        XCTAssertEqual(merged.authors, ["Miguel de Cervantes Saavedra"])
        XCTAssertEqual(merged.language, "spa")
        XCTAssertEqual(merged.published, "1876")
    }

    func testUsesTheOfferTitleWhenTheFileHasNone() {
        XCTAssertEqual(ExtractedMetadata().filled(from: offer).title, "El ingenioso hidalgo Don Quijote de la Mancha")
    }

    func testDropsTheAuthorGluedToTheTitle() {
        let glued = ExtractedMetadata(title: "El ingenioso hidalgo Don Quijote de la Mancha - Miguel de Cervantes Saavedra")
        XCTAssertEqual(glued.filled(from: offer).title, "El ingenioso hidalgo Don Quijote de la Mancha")
    }

    func testNeverOverridesWhatTheFileSays() {
        let own = ExtractedMetadata(title: "Su propio título", authors: ["Otro Autor"], language: "eng", published: "1900")
        let merged = own.filled(from: offer)
        XCTAssertEqual(merged.title, "Su propio título")
        XCTAssertEqual(merged.authors, ["Otro Autor"])
        XCTAssertEqual(merged.language, "eng")
        XCTAssertEqual(merged.published, "1900")
    }
}
