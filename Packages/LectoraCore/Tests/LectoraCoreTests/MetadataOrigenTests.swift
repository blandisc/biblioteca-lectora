import XCTest
@testable import LectoraCore

/// Lo que se importa llega limpio (revisión de metadatos, 13–14 dic 2026): sinopsis sin HTML, géneros en español,
/// autores al derecho y títulos sin la cola del nombre de archivo de descarga.
final class MetadataOrigenTests: XCTestCase {
    private func cleaned(_ book: Book) -> Book { MetadataCleaner.clean(book) }

    func testSummaryLosesHTML() {
        var book = Book(title: "La biblioteca de la medianoche", authors: ["Matt Haig"])
        book.summary = "<p>«Entre la vida y la muerte hay una <b>biblioteca</b>.»</p><p>Y Nora &amp; sus vidas&nbsp;posibles.</p>"
        let summary = cleaned(book).summary ?? ""
        XCTAssertFalse(MetadataCleaner.hasHTML(summary), summary)
        XCTAssertTrue(summary.contains("Nora & sus vidas posibles"))
        XCTAssertTrue(summary.contains("\n"))
    }

    func testGenresBecomeSpanish() {
        XCTAssertEqual(MetadataCleaner.spanishGenres(["Business & Economics", "General", "Management", "Leadership"]), ["Negocios y economía"])
        XCTAssertEqual(MetadataCleaner.spanishGenres(["Novela", "Relato", "Fantástico"]), ["Cuento", "Fantasía"])
        XCTAssertEqual(MetadataCleaner.spanishGenres(["Science Fiction"]), ["Ciencia ficción"])
        XCTAssertEqual(MetadataCleaner.spanishGenres(["Terror"]), ["Terror"])
        XCTAssertEqual(MetadataCleaner.spanishGenres(["https://archive.org/x", "General"]), [])
        XCTAssertLessThanOrEqual(MetadataCleaner.spanishGenres(["History", "Philosophy", "Psychology", "Religion", "Science"]).count, 3)
    }

    func testInvertedAuthorsWithBar() {
        XCTAssertEqual(MetadataCleaner.cleanAuthors(["Jorgenson| Eric"]), ["Eric Jorgenson"])
        XCTAssertEqual(MetadataCleaner.cleanAuthors(["Marchena Fernández| Juan"]), ["Juan Marchena Fernández"])
        XCTAssertEqual(MetadataCleaner.cleanAuthors(["Pablo Escalante| Luis Jáuregui"]), ["Pablo Escalante", "Luis Jáuregui"])
        XCTAssertEqual(MetadataCleaner.cleanAuthors(["Ana Pérez; Luis Gómez"]), ["Ana Pérez", "Luis Gómez"])
    }

    func testDownloadTrailLeavesTitle() {
        XCTAssertEqual(MetadataCleaner.cleanTitle("The Book of Bill -- Alex Hirsch -- Illustrated 2024 -- Hyperion Avenue -- 1368092209 -- 1485256db2 -- Anna’s Archive"), "The Book of Bill")
        XCTAssertEqual(MetadataCleaner.cleanTitle("The Pyramid Principle Barbara Minto Z-Library"), "The Pyramid Principle Barbara Minto")
        XCTAssertEqual(MetadataCleaner.cleanTitle("Why Greatness Cannot Be Planned_The Myth of the Objective"), "Why Greatness Cannot Be Planned: The Myth of the Objective")
        let one = "Why Men Earn More: The Startling Truth Behind the Pay Gap -- and What Women Can Do About It"
        XCTAssertEqual(MetadataCleaner.cleanTitle(one), one)
    }

    func testSummaryLosesDownloadSiteLines() {
        var book = Book(title: "Una breve estancia en el infierno", authors: ["Steven L. Peck"])
        book.summary = "Downloaded from Z-Library https://z-library.sk"
        XCTAssertNil(cleaned(book).summary)
        book.summary = "Una novela corta y feroz.\nDescargado de z-lib.org\nfenix_81 busca mas libros en taringa.net\nTomado de Anna's Archive · libgen"
        XCTAssertEqual(cleaned(book).summary, "Una novela corta y feroz.")
        XCTAssertEqual(MetadataCleaner.cleanTitle("Dune (Anna’s Archive)"), "Dune")
        XCTAssertFalse(MetadataCleaner.hasSourceMark(cleaned(book)))
    }
}
