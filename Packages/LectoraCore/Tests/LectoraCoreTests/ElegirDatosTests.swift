import XCTest
@testable import LectoraCore

/// Fer, 10 dic 2026: como en Calibre, de los datos de internet eliges qué entra y qué se queda.
final class ElegirDatosTests: XCTestCase {
    func testUncheckedFieldsStayAsYouHadThem() {
        var book = Book(title: "Rayuela", authors: ["Julio Cortázar"])
        book.publisher = "Alfaguara"; book.published = "1963"; book.summary = "La mía."
        let candidate = MetadataCandidate(id: "x", source: .openLibrary, title: "Rayuela", authors: ["Julio Cortazar"],
                                          publisher: "Cátedra", published: "2008", summary: "Una novela que se lee en dos órdenes y más cosas.",
                                          isbn: "9788437604572", language: "spa")
        let all = MetadataMatcher.replace(book, with: candidate, keeping: [])
        XCTAssertEqual(all.publisher, "Cátedra")
        let some = MetadataMatcher.replace(book, with: candidate, keeping: [.publisher, .published, .summary])
        XCTAssertEqual(some.publisher, "Alfaguara")
        XCTAssertEqual(some.published, "1963")
        XCTAssertEqual(some.summary, "La mía.")
        XCTAssertEqual(some.identifiers["isbn"], "9788437604572", "Lo marcado sí entra")
        XCTAssertEqual(some.authors, ["Julio Cortázar"], "Tu acento se respeta")
    }
}
