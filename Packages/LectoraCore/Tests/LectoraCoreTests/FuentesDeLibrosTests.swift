import XCTest
@testable import LectoraCore

/// «Buscar libros»: lo que llega de cada fuente se lee, se limpia y se ordena igual para todas. Las respuestas son las
/// reales (`FuentesGrabadas`): si una fuente cambia su servicio, estas pruebas lo dicen antes que quien busca.
final class FuentesDeLibrosTests: XCTestCase {
    // MARK: Respuestas reales

    func testReadsTheRealGutenbergCatalog() throws {
        let page = try XCTUnwrap(GutenbergSearch.parsePage(FuentesGrabadas.gutenbergOPDS))
        XCTAssertEqual(page.offers.count, 3)
        let first = page.offers[0]
        XCTAssertEqual(first.source, .gutenberg)
        XCTAssertEqual(first.language, "es", "El «(Spanish)» del título es el idioma, no parte del título")
        XCTAssertFalse(first.title.contains("(Spanish)"))
        XCTAssertNotNil(first.fileURL)
    }

    func testReadsTheRealInternetArchiveSearch() throws {
        let page = try XCTUnwrap(InternetArchiveSearch.parsePage(FuentesGrabadas.internetArchiveSearch))
        XCTAssertEqual(page.docs, 3)
        XCTAssertEqual(page.offers.count, 3)
        XCTAssertGreaterThan(page.total ?? 0, 100)
        XCTAssertEqual(page.offers[0].source, .internetArchive)
    }

    func testPicksTheRealInternetArchiveFileAndSynopsis() throws {
        let file = try XCTUnwrap(InternetArchiveSearch.bestFile(in: FuentesGrabadas.internetArchiveMetadata))
        XCTAssertEqual(file.format, .epub)
        XCTAssertTrue(file.name.hasSuffix(".epub"))
        XCTAssertGreaterThan(file.size ?? 0, 5_000)
    }

    // MARK: Una fuente que cambió no es una fuente vacía

    func testAChangedFormatIsNotAnEmptySearch() {
        XCTAssertNil(GutenbergSearch.parsePage(Data("<html><body>Maintenance</body></html>".utf8)))
        XCTAssertNil(InternetArchiveSearch.parsePage(Data(#"{"error":"nope"}"#.utf8)))
        XCTAssertNil(InternetArchiveSearch.parsePage(Data("<html></html>".utf8)))
        // Vacío de verdad: catálogo sin libros / respuesta sin documentos.
        XCTAssertEqual(GutenbergSearch.parsePage(Data(#"<?xml version="1.0"?><feed xmlns="http://www.w3.org/2005/Atom"><title>Books</title></feed>"#.utf8))?.offers.count, 0)
        XCTAssertEqual(InternetArchiveSearch.parsePage(Data(#"{"response":{"numFound":0,"docs":[]}}"#.utf8))?.offers.count, 0)
    }

    func testTheCatalogSaysWhenThereIsAnotherPage() throws {
        var xml = String(decoding: FuentesGrabadas.gutenbergOPDS, as: UTF8.self)
        xml = xml.replacingOccurrences(of: "<entry>", with: #"<link rel="next" href="/ebooks/search.opds/?query=a&amp;start_index=26"/><entry>"#, options: [], range: xml.range(of: "<entry>"))
        XCTAssertEqual(GutenbergSearch.parsePage(Data(xml.utf8))?.hasMore, true)
        XCTAssertEqual(GutenbergSearch.parsePage(FuentesGrabadas.gutenbergOPDS)?.hasMore, false)
    }

    // MARK: Autores, títulos, idiomas

    func testAuthorsAreSaidTheSameWayEverywhere() {
        XCTAssertEqual(AuthorName.tidy("Cervantes Saavedra, Miguel de"), "Miguel de Cervantes Saavedra")
        XCTAssertEqual(AuthorName.tidy("Cervantes Saavedra, Miguel de, 1547-1616"), "Miguel de Cervantes Saavedra")
        XCTAssertEqual(AuthorName.tidy("Miguel de Cervantes Saavedra"), "Miguel de Cervantes Saavedra")
        XCTAssertEqual(AuthorName.tidy("Dumas, Alexandre, 1802-1870"), "Alexandre Dumas")
        // Lo que no se puede afirmar se deja tal cual.
        XCTAssertEqual(AuthorName.tidy("Anonymous"), "Anonymous")
        XCTAssertEqual(AuthorName.tidy("Smith, John, Jr."), "Smith, John, Jr.")
        XCTAssertEqual(AuthorName.surnameKey("Cervantes Saavedra, Miguel de"), AuthorName.surnameKey("Miguel de Cervantes Saavedra"))
    }

    func testTitlesLoseTheTitleCaseOfGutenberg() {
        XCTAssertEqual(TitleStyle.tidy("Vida De Lazarillo De Tormes Y De Sus Fortunas", language: "es"),
                       "Vida de Lazarillo de Tormes y de sus Fortunas")
        // Con pocos enlaces en mayúscula puede ser un nombre propio: solo se toca con dos o más.
        XCTAssertEqual(TitleStyle.tidy("Don Quijote De La Mancha", language: "es"), "Don Quijote de la Mancha")
        XCTAssertEqual(TitleStyle.tidy("Casa De Muñecas", language: "es"), "Casa De Muñecas")
        XCTAssertEqual(TitleStyle.tidy("The Old Man And The Sea", language: "en"), "The Old Man And The Sea")
        XCTAssertEqual(TitleStyle.tidy("El Quijote", language: "es"), "El Quijote")
    }

    func testAFileNameUsedAsTitleReadsAsATitle() {
        let offer = BookOffer(id: "a", source: .internetArchive, title: "lazarillo_de_tormes", reference: "a")
        XCTAssertEqual(offer.tidied().title, "Lazarillo de tormes")
    }

    func testEveryLanguageIsKnownNotJustTen() {
        XCTAssertEqual(BookLanguage.code(for: "Hungarian"), "hu")
        XCTAssertEqual(BookLanguage.code(for: "fin"), "fi")
        XCTAssertEqual(BookLanguage.code(for: "spa"), "es")
        XCTAssertEqual(BookLanguage.code(for: "Spanish"), "es")
        XCTAssertEqual(BookLanguage.code(for: "español"), "es")
        XCTAssertNil(BookLanguage.code(for: "Klingon-ish"))
        XCTAssertEqual(GutenbergSearch.language(named: "Finnish"), "fi")
        XCTAssertTrue(BookLanguage.all.count > 50)
        XCTAssertEqual(Array(BookLanguage.all.prefix(BookLanguage.common.count)), BookLanguage.common)
    }

    // MARK: Orden, ediciones, duplicados

    private func offer(_ id: String, _ title: String, _ authors: [String] = [], year: Int? = nil,
                       source: BookOffer.Source = .gutenberg, size: Int64? = nil) -> BookOffer {
        BookOffer(id: id, source: source, title: title, authors: authors, year: year, sizeBytes: size, reference: id)
    }

    func testRelevanceReallyRanksByWhatYouTyped() {
        let ranked = BookFinder.rank([[
            offer("a", "Los trabajos de Persiles y Sigismunda", ["Miguel de Cervantes"]),
            offer("b", "Quijote", ["Alguien"]),
            offer("c", "Don Quijote de la Mancha", ["Miguel de Cervantes"]),
        ]], query: "quijote", order: .relevance)
        XCTAssertEqual(ranked.first?.id, "b", "El título que es justo lo escrito va primero")
        XCTAssertEqual(ranked.last?.id, "a", "El que no menciona lo escrito va al final")
        XCTAssertEqual(BookFinder.score(offer("x", "Otra cosa", ["Miguel de Cervantes"]), query: "cervantes"), 55, "Un autor que es lo escrito cuenta, pero menos que un título")
        XCTAssertGreaterThan(BookFinder.score(offer("t", "Don Quijote de la Mancha", ["Cervantes"]), query: "quijote"),
                             BookFinder.score(offer("s", "Mensaje", ["Julian Quijote"]), query: "quijote"))
    }

    func testNewestPutsTheLatestYearFirstAndUnknownLast() {
        let ranked = BookFinder.rank([[
            offer("old", "A", year: 1900), offer("none", "B"), offer("new", "C", year: 2020),
        ]], query: "a", order: .newest)
        XCTAssertEqual(ranked.map(\.id), ["new", "old", "none"])
    }

    func testTheSameBookFromTwoSourcesIsOneRow() {
        let groups = OfferGroup.group([
            offer("z", "Don Quijote de la Mancha", ["Cervantes Saavedra, Miguel de"].map(AuthorName.tidy), source: .init(id: "z", title: "Z", isFree: false), size: 1_000_000),
            offer("g", "Don Quijote de la Mancha", ["Miguel de Cervantes Saavedra"], size: 900_000),
            offer("o", "Otro libro", ["Otra persona"]),
        ])
        XCTAssertEqual(groups.count, 2)
        XCTAssertEqual(groups[0].best.id, "g", "Lo libre va antes que lo que pide cuenta")
        XCTAssertEqual(groups[0].others.map(\.id), ["z"])
    }

    func testBooksWithoutAuthorAreNeverMergedByTitleAlone() {
        let groups = OfferGroup.group([offer("1", "Poemas"), offer("2", "Poemas")])
        XCTAssertEqual(groups.count, 2)
    }

    func testTheLightestFreeFileWinsAndEncryptedOnesAreNeverPicked() throws {
        let json = #"{"metadata":{},"files":[{"name":"a.epub","size":"70000000","source":"derivative"},{"name":"b.epub","size":"900000","source":"original"},{"name":"c_lcp.epub","size":"1000","source":"derivative"},{"name":"d.pdf","size":"100","source":"original"}]}"#
        let file = try XCTUnwrap(InternetArchiveSearch.bestFile(in: Data(json.utf8)))
        XCTAssertEqual(file.name, "b.epub")
    }

    func testAdsPostedAsBooksAreDropped() {
        XCTAssertTrue(InternetArchiveSearch.isSpam("(1) New Message!"))
        XCTAssertFalse(InternetArchiveSearch.isSpam("Don Quijote (1605)"))
    }

    func testSynopsisComesCleanFromTheCatalogEntry() throws {
        let json = #"{"metadata":{"description":"<p>Una novela <b>enorme</b>&nbsp;sobre un hidalgo.<br/>Segunda línea.</p><p>Tercera</p>"},"files":[]}"#
        let text = try XCTUnwrap(InternetArchiveSearch.summary(in: Data(json.utf8)))
        XCTAssertTrue(text.contains("línea.\nTercera"), "Los párrafos no se pegan")
        XCTAssertFalse(text.contains("<"))
        XCTAssertTrue(text.contains("enorme"))
    }

    // MARK: Paginación de la mezcla

    private struct Fake: BookSearching {
        let source: BookOffer.Source
        var pages: [[BookOffer]]
        var broken = false
        func search(_ query: String) async throws -> [BookOffer] { [] }
        func search(_ query: String, filters: SearchFilters, page: Int) async throws -> SearchPage {
            if broken { throw AcquireError.unexpected(source.title) }
            return SearchPage(offers: pages[min(page, pages.count) - 1], total: nil, hasMore: page < pages.count)
        }
    }

    func testEverySourceThatHasMoreAsksForItsNextPage() async {
        let a = Fake(source: .gutenberg, pages: [[offer("a1", "Uno", ["X"])], [offer("a2", "Dos", ["X"])]])
        let b = Fake(source: .internetArchive, pages: [[offer("b1", "Tres", ["Y"], source: .internetArchive)]])
        let finder = BookFinder(sources: [a, b])
        let first = await finder.search("uno dos tres")
        XCTAssertEqual(first.offers.count, 2)
        XCTAssertTrue(first.hasMore)
        let second = await finder.more(first)
        XCTAssertEqual(second.offers.count, 3)
        XCTAssertFalse(second.hasMore)
    }

    func testAChangedSourceIsReportedNotHiddenAsEmpty() async {
        let ok = Fake(source: .gutenberg, pages: [[offer("a1", "Uno", ["X"])]])
        let bad = Fake(source: .internetArchive, pages: [[]], broken: true)
        let result = await BookFinder(sources: [ok, bad]).search("uno")
        XCTAssertEqual(result.offers.count, 1)
        XCTAssertEqual(result.failures.count, 1)
        XCTAssertTrue(result.failureLines.first?.contains("cambió su servicio") == true)
    }
}

/// Reglas de «Buscar libros» que la persona nota: lo que baja no se corta al cerrar la hoja, y todo se puede cancelar.
final class BuscarLibrosReglasTests: XCTestCase {
    func testDownloadsLiveOutsideTheSheetAndCanBeCancelled() {
        let screen = DesignRulesTests.sources("App/Shared").first { $0.path.hasSuffix("Screens/FindBooksScreen.swift") }?.text ?? ""
        XCTAssertFalse(screen.contains("BookFetcher.shared.fetch"), "La hoja no baja libros: se los pide al centro de descargas (OfferDownloads)")
        XCTAssertTrue(screen.contains("downloads.cancel("), "Toda descarga se puede cancelar desde su fila")
        let center = DesignRulesTests.sources("App/Shared").first { $0.path.hasSuffix("Library/OfferDownloads.swift") }?.text ?? ""
        XCTAssertTrue(center.contains("beginBackgroundTask"), "Salir de la app a media descarga no la mata")
        XCTAssertTrue(center.contains("costQuestion"), "Un libro pesado o con datos móviles se pregunta antes de bajar")
    }

    /// 8 dic 2026 (Fernando): como en Música, Buscar tiene arriba «Tu Gabinete» e «Internet» con el mismo campo; los
    /// filtros viven en la misma pantalla y tocar un libro sube su tarjeta desde abajo (no te manda a otra pantalla).
    func testInternetLivesInsideSearchAndTheBookComesUpFromBelow() {
        let search = DesignRulesTests.sources("App/Shared").first { $0.path.hasSuffix("Screens/SearchScreen.swift") }?.text ?? ""
        XCTAssertTrue(search.contains("SegmentedChoice(options: SearchScope.allCases"), "Buscar elige arriba dónde buscar")
        XCTAssertTrue(search.contains("FindBooksPane("), "Internet se busca dentro de Buscar, no en otra hoja")
        let pane = DesignRulesTests.sources("App/Shared").first { $0.path.hasSuffix("Screens/FindBooksScreen.swift") }?.text ?? ""
        XCTAssertTrue(pane.contains("FindFiltersBar(filters:"), "Los filtros se ven y se cambian en la misma pantalla")
        XCTAssertFalse(pane.contains("navigationDestination"), "Tocar un libro no empuja otra pantalla")
        XCTAssertTrue(pane.contains(".sidePanel(item: $card)"), "El detalle sube desde abajo, sobre la lista")
        let account = DesignRulesTests.sources("App/Shared").first { $0.path.hasSuffix("Personal/ZLibraryAccountScreen.swift") }?.text ?? ""
        XCTAssertTrue(account.contains("ZLibraryMirrors.signUp"), "Quien no tiene cuenta tiene cómo registrarse")
    }

    func testTheListGroupsEditionsAndIgnoresStaleSearches() {
        // Cada fila dice cuántas ediciones más hay y el detalle las enseña: el mismo libro no se ve tres veces.
        let rows = DesignRulesTests.sources("App/Shared").first { $0.path.hasSuffix("Screens/FindBooksScreen.swift") }?.text ?? ""
        XCTAssertTrue(rows.contains("outcome.groups"), "La lista agrupa las ediciones del mismo libro")
        XCTAssertTrue(rows.contains("generation"), "Una búsqueda vieja no pisa a la nueva")
    }
}

/// 8 dic 2026: un libro de internet entra con su título limpio (prueba del flujo buscar → agregar).
final class TituloDeInternetTests: XCTestCase {
    private func cleaned(_ title: String, _ authors: [String], _ language: String? = "spa") -> Book {
        var book = Book(id: UUID(), title: title, authors: authors)
        book.language = language
        return MetadataCleaner.clean(book)
    }

    func testTheAuthorStuckAtTheEndOfTheTitleGoesAway() {
        XCTAssertEqual(cleaned("La Vuelta Al Mundo En 80 Dias Jules Verne", ["Julio Verne"]).title, "La Vuelta al Mundo en 80 Dias")
        XCTAssertEqual(cleaned("Romeo y Julieta Shakespeare", ["William Shakespeare"]).title, "Romeo y Julieta")
        XCTAssertEqual(cleaned("Cartas a Verne", ["Julio Verne"]).title, "Cartas a Verne")
    }

    func testTheBylineBecomesTheAuthor() {
        let book = cleaned("Drácula por bram stoker", ["Koba"])
        XCTAssertEqual(book.title, "Drácula")
        XCTAssertEqual(book.authors, ["Bram Stoker"])
        // Con un autor de verdad, el autor no se toca.
        XCTAssertEqual(cleaned("Drácula por Bram Stoker", ["Bram Stoker"]).authors, ["Bram Stoker"])
        XCTAssertEqual(cleaned("Pedro Páramo", ["Juan Rulfo"]).title, "Pedro Páramo")
    }

    func testSpanishSmallWordsGoLowercase() {
        XCTAssertEqual(cleaned("El Señor de los Anillos", ["J. R. R. Tolkien"]).title, "El Señor de los Anillos")
        XCTAssertEqual(cleaned("Cien Años De Soledad En La Casa", ["Gabriel García Márquez"]).title, "Cien Años de Soledad en la Casa")
        XCTAssertEqual(cleaned("Pride And Prejudice Of The North", ["Jane Austen"], "eng").title, "Pride And Prejudice Of The North")
    }

    func testBookDataFieldsDoNotAutocorrect() {
        XCTAssertTrue(DesignRulesTests.piece("LabeledField").contains(".autocorrectionDisabled()"),
                      "Un título o un autor no se autocorrige al escribirlo")
    }

    func testAuthorsSplitWithCommaToo() {
        XCTAssertEqual(BookFields.authors("Bram Stoker, Alberto Laiseca"), ["Bram Stoker", "Alberto Laiseca"])
        XCTAssertEqual(BookFields.authors("Bram Stoker & Alberto Laiseca"), ["Bram Stoker", "Alberto Laiseca"])
        XCTAssertEqual(BookFields.authors("Stoker, Bram"), ["Stoker, Bram"])
        XCTAssertEqual(BookFields.authors("Bram Stoker"), ["Bram Stoker"])
    }

    /// Una tarjeta que abre a su alto cierra abajo con su margen, no con el aire de pie de una pantalla larga.
    func testCardsThatFitTheirContentCloseWithTheirMargin() throws {
        let app = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../../App/Shared").standardized
        let files = FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil)!.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            guard text.contains(".fitsSheet(content:"), !file.lastPathComponent.hasPrefix("Screen") else { continue }
            XCTAssertFalse(text.contains(".screenContent()"), "\(file.lastPathComponent): usa .screenContent(card: true)")
        }
    }
}
