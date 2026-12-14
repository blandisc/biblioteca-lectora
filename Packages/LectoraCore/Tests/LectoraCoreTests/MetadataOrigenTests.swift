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

    /// Ni el convertidor del archivo ni el cargo pegado al nombre son autor (14 dic 2026).
    func testConverterAndJobTitleAreNotAuthors() {
        XCTAssertEqual(MetadataCleaner.cleanAuthors(["Zamzar"]), [])
        XCTAssertEqual(MetadataCleaner.cleanAuthors(["calibre", "Charles T. Munger"]), ["Charles T. Munger"])
        XCTAssertEqual(MetadataCleaner.cleanAuthors(["K. David Harrison Assistant Professor Of Linguistics Swarthmore College"]),
                       ["K. David Harrison"])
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

    // Los detalles que quedaban (14 dic 2026): mayúsculas, códigos, roles, idioma, fechas e ISBN.

    func testTitleCaseFollowsLanguage() {
        XCTAssertEqual(MetadataCleaner.cleanTitle("LOS BORGIA", language: "es"), "Los borgia")
        XCTAssertEqual(MetadataCleaner.cleanTitle("a general introduction to the great books", language: "en"),
                       "A General Introduction to the Great Books")
        XCTAssertEqual(MetadataCleaner.cleanTitle("SPQR", language: "en"), "SPQR")
    }

    func testStoreCodeIsNotATitle() {
        XCTAssertEqual(MetadataCleaner.cleanTitle("B07QT9QR41 (NF)"), "")
        XCTAssertEqual(MetadataCleaner.cleanTitle("0465004836 text.qxd:0465004836 Codevilla"), "")
        XCTAssertEqual(MetadataCleaner.clean(Book(title: "B07QT9QR41 (NF)", authors: ["Gene Kim"])).title, MetadataCleaner.untitled)
    }

    func testTitleWithoutRepeatsNorTranslator() {
        XCTAssertEqual(MetadataCleaner.cleanTitle("Lean Software Development: An Agile Toolkit: An Agile Toolkit"),
                       "Lean Software Development: An Agile Toolkit")
        XCTAssertEqual(MetadataCleaner.cleanTitle("Value Stream Mapping: How to Visualize Work and Align: How to Visualize Wo"),
                       "Value Stream Mapping: How to Visualize Work and Align")
        XCTAssertEqual(MetadataCleaner.cleanTitle("Slide:ology: The Art of Presentations"), "Slide:ology: The Art of Presentations")
        XCTAssertEqual(MetadataCleaner.cleanTitle("Woke, Inc."), "Woke, Inc.")
        XCTAssertEqual(MetadataCleaner.cleanTitle("El corazón de las tinieblas [T. Sergio Pitol]"), "El corazón de las tinieblas")
        XCTAssertEqual(MetadataCleaner.cleanTitle("Libros de sangre [Volúmenes I, II y III]"), "Libros de sangre [Volúmenes I, II y III]")
    }

    func testAuthorsWithoutRolesAndWellCased() {
        XCTAssertEqual(MetadataCleaner.cleanAuthors(["Jocelyn K. Glei (editor)"]), ["Jocelyn K. Glei"])
        XCTAssertEqual(MetadataCleaner.cleanAuthors(["Antonio Castro Leal (ed. lit.)"]), ["Antonio Castro Leal"])
        XCTAssertEqual(MetadataCleaner.cleanAuthors(["Fausto (tr. H. Cortes) [12894] (r1.4) [epu"]), ["Fausto"])
        XCTAssertEqual(MetadataCleaner.cleanAuthors(["Peter Senge", "Et Al"]), ["Peter Senge"])
        XCTAssertEqual(MetadataCleaner.cleanAuthors(["PhD Gay Hendricks", "Nicole Forsgren Phd"]), ["Gay Hendricks", "Nicole Forsgren"])
        XCTAssertEqual(MetadataCleaner.cleanAuthors(["Gavin Wood Ph. D.", "Dr Aziz Gazipura PsyD"]), ["Gavin Wood", "Aziz Gazipura"])
        XCTAssertEqual(MetadataCleaner.cleanAuthors(["Jung", "C. G.", "Hull", "R. F.C."]), ["C. G. Jung", "R. F. C. Hull"])
        XCTAssertEqual(MetadataCleaner.cleanAuthors(["Hutchins", "1899-1977", "ed"]), ["Hutchins"])
        XCTAssertEqual(MetadataCleaner.cleanAuthors(["CAMILLA TOWNSEND", "cole nussbaumer knaflic", "qntm", "AA. VV."]),
                       ["Camilla Townsend", "Cole Nussbaumer Knaflic", "qntm", "AA. VV."])
    }

    func testLanguageCodeAndGuess() {
        XCTAssertNil(MetadataCleaner.cleanLanguage("und"))
        XCTAssertEqual(MetadataCleaner.cleanLanguage("spa"), "es")
        var book = Book(title: "Cien años de soledad", authors: ["Gabriel García Márquez"])
        book.summary = "Muchos años después, frente al pelotón de fusilamiento, el coronel Aureliano Buendía había de recordar aquella tarde remota en que su padre lo llevó a conocer el hielo."
        #if canImport(NaturalLanguage)
        XCTAssertEqual(MetadataCleaner.clean(book).language, "es")
        #endif
        book.language = "und"
        book.summary = nil
        XCTAssertNil(MetadataCleaner.clean(book).language, "Un título corto no basta para adivinar")
    }

    func testImpossibleDatesAreDropped() {
        XCTAssertNil(MetadataCleaner.cleanDate("0101"))
        XCTAssertNil(MetadataCleaner.cleanDate("2057-12-17"))
        XCTAssertEqual(MetadataCleaner.cleanDate("1486"), "1486")
    }

    func testISBNIsValidatedAndThirteen() {
        XCTAssertEqual(MetadataCleaner.normalizedISBN("978-0-385-52146-8"), "9780385521468")
        XCTAssertEqual(MetadataCleaner.normalizedISBN("007177341X"), "9780071773416")
        XCTAssertEqual(MetadataCleaner.normalizedISBN("84-406-3874-4"), "9788440638748")
        XCTAssertNil(MetadataCleaner.normalizedISBN("1125246"))
        XCTAssertNil(MetadataCleaner.normalizedISBN("9780385521469"))
        var book = Book(title: "X y Z", authors: ["A B"])
        book.identifiers["isbn"] = "1125246"
        XCTAssertNil(MetadataCleaner.clean(book).identifiers["isbn"])
    }
}
