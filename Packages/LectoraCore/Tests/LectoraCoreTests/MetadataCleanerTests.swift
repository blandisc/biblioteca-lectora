import XCTest
@testable import LectoraCore

final class MetadataCleanerTests: XCTestCase {
    func testTitlesLoseStoreJunk() {
        XCTAssertEqual(MetadataCleaner.cleanTitle("Rayuela (Spanish Edition)"), "Rayuela")
        XCTAssertEqual(MetadataCleaner.cleanTitle("Dune [epub]"), "Dune")
        XCTAssertEqual(MetadataCleaner.cleanTitle("CIEN AÑOS DE SOLEDAD", language: "es"), "Cien años de soledad")
        XCTAssertEqual(MetadataCleaner.cleanTitle("PRIDE AND PREJUDICE", language: "en"), "Pride and Prejudice")
        XCTAssertEqual(MetadataCleaner.cleanTitle("SPQR"), "SPQR")
        XCTAssertEqual(MetadataCleaner.titleFromFileName("pedro_paramo_v2.epub"), "pedro paramo")
    }

    func testAuthorsAreNormalized() {
        XCTAssertEqual(MetadataCleaner.cleanAuthors(["Cortázar, Julio"]), ["Julio Cortázar"])
        XCTAssertEqual(MetadataCleaner.cleanAuthors(["Isaac Asimov & Robert Silverberg"]), ["Isaac Asimov", "Robert Silverberg"])
        XCTAssertEqual(MetadataCleaner.cleanAuthors(["Unknown", "Borges", "borges"]), ["Borges"])
        XCTAssertEqual(MetadataCleaner.cleanAuthors(["Martin Luther King, Jr."]), ["Martin Luther King, Jr."])
    }

    func testLanguagesAndDates() {
        XCTAssertEqual(MetadataCleaner.cleanLanguage("spa"), "es")
        XCTAssertEqual(MetadataCleaner.cleanLanguage("en-US"), "en")
        XCTAssertEqual(MetadataCleaner.cleanLanguage("Spanish"), "es")
        XCTAssertEqual(MetadataCleaner.cleanDate("1963-06-28T05:00:00+00:00"), "1963-06-28")
        // Medianoche de España guardada en UTC por Calibre: es el 1 de enero.
        XCTAssertEqual(MetadataCleaner.cleanDate("2003-12-31T23:00:00+00:00"), "2004")
        XCTAssertEqual(MetadataCleaner.cleanDate("1952-01-01"), "1952")
        XCTAssertNil(MetadataCleaner.cleanDate("desconocida"))
    }

    func testManualEditsAreRespected() {
        let typed = Book(title: "HHhH", tags: (1...10).map { "t\($0)" }, published: "mayo de 2004")
        let book = MetadataCleaner.clean(typed, manual: true)
        XCTAssertEqual(book.title, "HHhH")
        XCTAssertEqual(book.tags.count, 10)
        XCTAssertEqual(book.published, "mayo de 2004")
    }

    func testCleanBookFallsBackToFileName() {
        let book = MetadataCleaner.clean(Book(title: "  ", identifiers: ["isbn": "978-84-376-0457-2"]), fileName: "la_tregua.epub")
        XCTAssertEqual(book.title, "la tregua")
        XCTAssertEqual(book.identifiers["isbn"], "9788437604572")
    }

    func testRulesMapAuthorsAndTags() {
        let rules = MetadataRules(
            authors: [.init(from: "gabo", to: "Gabriel García Márquez")],
            tags: [.init(from: "Fiction", to: "Ficción"), .init(from: "Libro electrónico", to: "")]
        )
        let book = Book(title: "x", authors: ["Gabo", "Gabriel García Márquez"],
                        tags: ["fiction", "Ficción", "libro electronico", "Cuento"])
        let mapped = rules.apply(to: book)
        XCTAssertEqual(mapped.authors, ["Gabriel García Márquez"], "Sin repetir")
        XCTAssertEqual(mapped.tags, ["Ficción", "Cuento"], "Vacío quita la etiqueta")
        XCTAssertEqual(MetadataRules().apply(to: book), book)
        let empty = MetadataRules(authors: [.init(from: "Gabo", to: "")])
        XCTAssertEqual(empty.apply(to: book).authors, book.authors, "Un autor no se borra")
    }
    /// Las sinopsis de Google Books llegan pegadas y recortadas con « ...» (barrida del Duo, 1 dic 2026).
    func testSummariesReadLikeProse() {
        XCTAssertEqual(MetadataCleaner.readableSummary("posee dos prólogos.La crítica lo ha aclamado como uno de los ..."),
                       "posee dos prólogos. La crítica lo ha aclamado como uno de los…")
        XCTAssertEqual(MetadataCleaner.readableSummary("<p>Uno.</p><p>Dos &amp; tres</p>"), "Uno.\nDos & tres")
        XCTAssertEqual(MetadataCleaner.readableSummary("De J.R.R. Tolkien. Fin."), "De J.R.R. Tolkien. Fin.", "Las iniciales no se tocan")
        XCTAssertEqual(MetadataCleaner.readableSummary("Termina así…"), "Termina así…")
    }

    /// La firma de la página de descarga no es parte del libro: se quita del título, la sinopsis, la editorial y
    /// las etiquetas, y un enlace partido en etiquetas también se va (Fer, 11 dic 2026).
    func testDownloadSiteMarksAreRemoved() {
        XCTAssertEqual(MetadataCleaner.cleanTitle("The Pyramid Principle Barbara Minto Z-Library"), "The Pyramid Principle Barbara Minto")
        XCTAssertEqual(MetadataCleaner.cleanTitle("Dune (z-lib.org)"), "Dune")
        XCTAssertEqual(MetadataCleaner.cleanTitle("Dune - 1lib.sk"), "Dune")
        XCTAssertNil(MetadataCleaner.cleanSummary("Downloaded from Z-Library https://z-library.sk"))
        XCTAssertEqual(MetadataCleaner.cleanSummary("Una novela sobre Liesel.\n\nDownloaded from Z-Library https://z-library.sk"),
                       "Una novela sobre Liesel.")
        XCTAssertEqual(MetadataCleaner.cleanTags(["https:", "archive.org", "details", "laladronadelibro0000zusa", "Novela"]), ["Novela"])
        XCTAssertEqual(MetadataCleaner.cleanTags(["z-lib.org", "https://archive.org/details/x", "Fantasía"]), ["Fantasía"])
        // Sin firma, nada cambia: «Zlibrary» dentro de otra palabra o un título normal.
        XCTAssertEqual(MetadataCleaner.cleanTitle("Rayuela"), "Rayuela")
        let book = MetadataCleaner.clean(Book(title: "Minto Z-Library", authors: ["Barbara Minto"], summary: "Downloaded from Z-Library https://z-library.sk"))
        XCTAssertEqual(book.title, "Minto")
        XCTAssertNil(book.summary)
        XCTAssertFalse(MetadataCleaner.hasSourceMark(book))
        XCTAssertTrue(MetadataCleaner.hasSourceMark(Book(title: "A", tags: ["https:", "archive.org"])))
    }
}

