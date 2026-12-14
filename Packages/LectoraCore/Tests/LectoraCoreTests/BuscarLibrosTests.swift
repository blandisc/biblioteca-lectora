import Foundation
import XCTest
@testable import LectoraCore

/// Buscar libros desde fuera y traerlos: las fuentes libres, la búsqueda juntas, los filtros, las páginas y la revisión
/// del archivo bajado. Z-Library no vive aquí: es de la edición personal y se prueba en `AppTests/Personal`.
final class BuscarLibrosTests: XCTestCase {
    private let gutenbergFeed = """
    <?xml version="1.0" encoding="utf-8"?>
    <feed xmlns="http://www.w3.org/2005/Atom"><title>Books: quijote</title>
    <entry><id>https://www.gutenberg.org/ebooks/2000.opds</id><title>Don Quijote (Spanish)</title>
    <content type="text">Miguel de Cervantes Saavedra</content></entry>
    <entry><id>https://www.gutenberg.org/ebooks/996.opds</id><title>Don Quixote</title>
    <content type="text">Miguel de Cervantes Saavedra; Jarvis, Charles</content></entry>
    <entry><id>https://www.gutenberg.org/ebooks/author/505.opds</id><title>Cervantes Saavedra, Miguel de</title>
    <content type="text">12 books</content></entry>
    </feed>
    """

    func testGutenbergReadsBooksAndSkipsAuthors() async throws {
        let transport = FakeTransport([(200, gutenbergFeed)])
        let offers = try await GutenbergSearch(transport: transport).search("quijote")
        XCTAssertEqual(offers.map(\.id), ["gutenberg:2000", "gutenberg:996"])
        let first = try XCTUnwrap(offers.first)
        XCTAssertEqual(first.title, "Don Quijote")
        XCTAssertEqual(first.language, "es")
        XCTAssertEqual(first.format, .epub)
        XCTAssertEqual(first.fileURL?.absoluteString, "https://www.gutenberg.org/ebooks/2000.epub3.images")
        XCTAssertEqual(offers[1].authors, ["Miguel de Cervantes Saavedra", "Jarvis, Charles"])
        XCTAssertEqual(offers[1].language, "eng")
        XCTAssertEqual(transport.requests.first?.url?.query, "query=quijote")
    }

    func testGutenbergKeepsAParenthesisThatIsNotALanguage() {
        let feed = """
        <feed xmlns="http://www.w3.org/2005/Atom"><entry><id>https://www.gutenberg.org/ebooks/7.opds</id>
        <title>Moby Dick (or, The Whale)</title><content>Herman Melville</content></entry></feed>
        """
        XCTAssertEqual(GutenbergSearch.parse(Data(feed.utf8)).first?.title, "Moby Dick (or, The Whale)")
    }

    /// Un libro sin autor trae «684 downloads» donde iría el autor: no es un autor.
    func testGutenbergDoesNotTakeADownloadCountForAnAuthor() {
        let feed = """
        <feed xmlns="http://www.w3.org/2005/Atom"><entry><id>https://www.gutenberg.org/ebooks/9.opds</id>
        <title>La Novela Picaresca (Spanish)</title><content>684 downloads</content></entry></feed>
        """
        XCTAssertEqual(GutenbergSearch.parse(Data(feed.utf8)).first?.authors, [])
    }

    private let archiveJSON = """
    {"response":{"numFound":2,"docs":[
      {"identifier":"quijote1","title":"Don Quijote","creator":"Cervantes Saavedra, Miguel de, 1547-1616","year":1605,"language":["spa"]},
      {"identifier":"quijote2","title":"El Quijote","year":"1958"},
      {"title":"Sin identificador"}]}}
    """

    func testArchiveReadsOffersAndTidiesTheAuthor() async throws {
        let transport = FakeTransport([(200, archiveJSON)])
        let offers = try await InternetArchiveSearch(transport: transport).search("don: quijote (parte 1)")
        XCTAssertEqual(offers.map(\.id), ["internetArchive:quijote1", "internetArchive:quijote2"])
        XCTAssertEqual(offers[0].authors, ["Miguel de Cervantes Saavedra"])
        XCTAssertEqual(offers[0].language, "spa")
        XCTAssertEqual(offers[1].year, 1958)
        // Los signos del buscador no pasan: lo escrito se busca tal cual, y los libros de préstamo se excluyen.
        let query = try XCTUnwrap(URLComponents(url: try XCTUnwrap(transport.requests.first?.url), resolvingAgainstBaseURL: false)?
            .queryItems?.first { $0.name == "q" }?.value)
        XCTAssertTrue(query.contains("title:(don quijote parte 1)"))
        XCTAssertTrue(query.contains("NOT collection:inlibrary"))
    }

    func testArchivePicksTheEpubThenThePDF() async throws {
        let files = """
        {"files":[{"name":"a.pdf","size":"900000","source":"original"},{"name":"a.epub","size":"300000","source":"derivative"},
                  {"name":"a b.epub","size":"500000","source":"derivative"}]}
        """
        let offer = BookOffer(id: "internetArchive:a", source: .internetArchive, title: "A", reference: "a")
        let resolved = try await InternetArchiveSearch(transport: FakeTransport([(200, files)])).resolve(offer)
        XCTAssertEqual(resolved.format, .epub)
        // El Archive publica varios EPUB del mismo libro: se baja el más ligero, no el más pesado (había uno de 70 MB).
        XCTAssertEqual(resolved.sizeBytes, 300_000)
        XCTAssertEqual(resolved.fileURL?.absoluteString, "https://archive.org/download/a/a.epub")

        let onlyPDF = #"{"files":[{"name":"a.pdf","size":"900000","source":"original"}]}"#
        let pdf = try await InternetArchiveSearch(transport: FakeTransport([(200, onlyPDF)])).resolve(offer)
        XCTAssertEqual(pdf.format, .pdf)
    }

    func testArchiveWithoutAFileSaysSo() async {
        let offer = BookOffer(id: "internetArchive:a", source: .internetArchive, title: "A", reference: "a")
        do {
            _ = try await InternetArchiveSearch(transport: FakeTransport([(200, #"{"files":[{"name":"a.djvu"}]}"#)])).resolve(offer)
            XCTFail("debía decir que no hay archivo")
        } catch {
            XCTAssertEqual(error as? AcquireError, .nothingToDownload)
        }
    }

    // MARK: La búsqueda junta

    private struct Stub: BookSearching {
        var source: BookOffer.Source
        var result: Result<[BookOffer], Error>
        func search(_ query: String) async throws -> [BookOffer] { try result.get() }
    }

    /// Una fuente con páginas y filtros propios: cada página trae dos libros y dice cuántos hay en total.
    private struct Paged: BookSearching {
        var source: BookOffer.Source = .internetArchive
        var filterSupport: FilterSupport = []
        var pages: Int = 3
        func search(_ query: String) async throws -> [BookOffer] { [] }
        func search(_ query: String, filters: SearchFilters, page: Int) async throws -> SearchPage {
            let offers = (1...2).map { BookOffer(id: "p\(page)-\($0)", source: source, title: "t", language: page == 1 && $0 == 2 ? "fra" : "spa", reference: "r") }
            return SearchPage(offers: offers, total: pages * 2, hasMore: page < pages)
        }
    }

    private func offer(_ id: String, _ source: BookOffer.Source) -> BookOffer {
        BookOffer(id: id, source: source, title: id, reference: id)
    }

    func testOneSourceFailingDoesNotHideTheOthers() async {
        let finder = BookFinder(sources: [
            Stub(source: .gutenberg, result: .failure(URLError(.timedOut))),
            Stub(source: .internetArchive, result: .success([offer("a", .internetArchive), offer("b", .internetArchive)])),
        ])
        let outcome = await finder.search("dune")
        XCTAssertEqual(outcome.offers.map(\.id), ["a", "b"])
        XCTAssertEqual(outcome.failureLines, ["Project Gutenberg no respondió. Intenta de nuevo en un rato."])
    }

    func testResultsTakeTurnsAndNeverRepeat() async {
        let finder = BookFinder(sources: [
            Stub(source: .gutenberg, result: .success([offer("g1", .gutenberg), offer("g2", .gutenberg)])),
            Stub(source: .internetArchive, result: .success([offer("i1", .internetArchive), offer("g1", .internetArchive)])),
        ])
        let outcome = await finder.search("dune")
        XCTAssertEqual(outcome.offers.map(\.id), ["g1", "i1", "g2"])
    }

    func testOfflineIsSaidAsOffline() async {
        let finder = BookFinder(sources: [Stub(source: .gutenberg, result: .failure(URLError(.notConnectedToInternet)))])
        let outcome = await finder.search("dune")
        XCTAssertEqual(outcome.failures.first?.error, .offline)
        XCTAssertTrue(outcome.isOffline)
    }

    /// Sin internet se dice una vez «Sin conexión»; si una fuente sí contestó o falló por otra cosa, no.
    func testOfflineOnlyWhenNoSourceAnswered() async {
        let allOffline = await BookFinder(sources: [
            Stub(source: .gutenberg, result: .failure(URLError(.notConnectedToInternet))),
            Stub(source: .internetArchive, result: .failure(URLError(.dataNotAllowed))),
        ]).search("dune")
        XCTAssertTrue(allOffline.isOffline)
        let oneDown = await BookFinder(sources: [
            Stub(source: .gutenberg, result: .failure(URLError(.notConnectedToInternet))),
            Stub(source: .internetArchive, result: .failure(URLError(.timedOut))),
        ]).search("dune")
        XCTAssertFalse(oneDown.isOffline)
        let oneAnswered = await BookFinder(sources: [
            Stub(source: .gutenberg, result: .failure(URLError(.notConnectedToInternet))),
            Stub(source: .internetArchive, result: .success([offer("a", .internetArchive)])),
        ]).search("dune")
        XCTAssertFalse(oneAnswered.isOffline)
    }

    func testTooShortASearchIsNotSent() async {
        let finder = BookFinder(sources: [Stub(source: .gutenberg, result: .failure(URLError(.timedOut)))])
        let outcome = await finder.search(" a ")
        XCTAssertTrue(outcome.offers.isEmpty)
        XCTAssertTrue(outcome.failures.isEmpty)
    }

    func testFileNameIsSafeAndCarriesTheFormat() {
        var book = BookOffer(id: "x", source: .gutenberg, title: "¿Qué es esto?: parte 1/2", authors: ["A. B."], format: .pdf, reference: "x")
        XCTAssertEqual(book.fileName, "¿Qué es esto parte 1 2 - A. B..pdf")
        book.title = ""
        book.authors = []
        book.format = nil
        XCTAssertEqual(book.fileName, "Libro.epub")
    }

    // MARK: Filtros, páginas y diagnóstico

    func testLanguagesAreUnderstoodWhateverTheSourceCallsThem() {
        for raw in ["spa", "ES", "Spanish", " español "] { XCTAssertEqual(BookLanguage.code(for: raw), "es", raw) }
        XCTAssertEqual(BookLanguage.code(for: "fre"), "fr")
        XCTAssertNil(BookLanguage.code(for: "klingon"))
        XCTAssertEqual(BookLanguage.englishName(for: "es"), "spanish")
        XCTAssertEqual(BookLanguage.label(for: "es"), "Español")
    }

    func testFiltersOnlyHideWhatTheSourceDidNotFilterAndDoesNotKnow() {
        let spanish = BookOffer(id: "a", source: .gutenberg, title: "t", year: 1990, language: "spa", format: .epub, reference: "a")
        let french = BookOffer(id: "b", source: .gutenberg, title: "t", year: 1850, language: "fra", format: .pdf, reference: "b")
        let unknown = BookOffer(id: "c", source: .gutenberg, title: "t", reference: "c")
        let filters = SearchFilters(language: "es", format: .epub, yearFrom: 1900)
        XCTAssertTrue(filters.matches(spanish, native: []))
        XCTAssertFalse(filters.matches(french, native: []))
        XCTAssertTrue(filters.matches(unknown, native: []), "lo que la fuente no dice no se esconde")
        XCTAssertTrue(filters.matches(french, native: [.language, .format, .years]), "lo que la fuente ya filtró no se vuelve a filtrar")
        XCTAssertEqual(filters.activeCount(), 3)
        XCTAssertEqual(filters.activeCount(ignoring: "es"), 2)
    }

    func testTheFinderFiltersWhatASourceCannotAndCountsTheRest() async {
        let finder = BookFinder(sources: [Paged()])
        let outcome = await finder.search("dune", filters: SearchFilters(language: "es"))
        XCTAssertEqual(outcome.offers.map(\.id), ["p1-1"], "el libro en francés se quita")
        XCTAssertEqual(outcome.total, 1)
        XCTAssertTrue(outcome.hasMore)
    }

    func testMoreResultsAddTheNextPageUntilThereIsNone() async {
        let finder = BookFinder(sources: [Paged(filterSupport: [.language])])
        var outcome = await finder.search("dune", filters: SearchFilters())
        XCTAssertEqual(outcome.offers.count, 2)
        XCTAssertEqual(outcome.total, 6)
        outcome = await finder.more(outcome)
        outcome = await finder.more(outcome)
        XCTAssertEqual(outcome.offers.map(\.id), ["p1-1", "p1-2", "p2-1", "p2-2", "p3-1", "p3-2"])
        XCTAssertFalse(outcome.hasMore)
        let again = await finder.more(outcome)
        XCTAssertEqual(again.offers.count, 6, "sin más páginas no se pide nada")
    }

    func testADiagnosedFailureTravelsWithItsAdviceAndReport() async {
        let diagnosis = Diagnosis(source: .gutenberg, cause: .antiBot, headline: "Pide verificar.", advice: ["Espera 5 minutos."],
                                  steps: [.init("Hay internet", .ok)], details: ["a.example · 517"], report: "informe")
        let finder = BookFinder(sources: [Stub(source: .gutenberg, result: .failure(AcquireError.diagnosed(diagnosis)))])
        let outcome = await finder.search("dune")
        XCTAssertEqual(outcome.diagnoses, [diagnosis])
        XCTAssertEqual(outcome.failureLines, ["Pide verificar. Espera 5 minutos."])
        XCTAssertEqual(diagnosis.health, .down)
        XCTAssertFalse(diagnosis.needsSignIn)
        XCTAssertTrue(Diagnosis(source: .gutenberg, cause: .sessionExpired, headline: "").needsSignIn)
    }

    func testAFileThatIsNotABookIsRefusedAndAHashMismatchIsOnlyReported() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("gabinete-revision-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let epub = folder.appendingPathComponent("a.epub"), page = folder.appendingPathComponent("b.epub"), pdf = folder.appendingPathComponent("c.pdf")
        try Data([0x50, 0x4B, 0x03, 0x04, 1, 2, 3]).write(to: epub)
        try Data("<html>Just a moment</html>".utf8).write(to: page)
        try Data("%PDF-1.7 ...".utf8).write(to: pdf)
        let ok = try DownloadedFileCheck.inspect(epub, format: .epub, expectedSHA256: nil)
        XCTAssertTrue(ok.looksLikeBook)
        XCTAssertNil(ok.hashMatches)
        XCTAssertEqual(ok.sha256.count, 64)
        XCTAssertEqual(try DownloadedFileCheck.inspect(epub, format: .epub, expectedSHA256: ok.sha256.uppercased()).hashMatches, true)
        XCTAssertEqual(try DownloadedFileCheck.inspect(epub, format: .epub, expectedSHA256: String(repeating: "0", count: 64)).hashMatches, false)
        XCTAssertFalse(try DownloadedFileCheck.inspect(page, format: .epub, expectedSHA256: nil).looksLikeBook)
        XCTAssertFalse(try DownloadedFileCheck.inspect(epub, format: .pdf, expectedSHA256: nil).looksLikeBook, "un zip no es un PDF")
        XCTAssertTrue(try DownloadedFileCheck.inspect(pdf, format: .pdf, expectedSHA256: nil).looksLikeBook)
        XCTAssertTrue(try DownloadedFileCheck.inspect(pdf, format: nil, expectedSHA256: nil).looksLikeBook)
    }

    /// Contra los servicios de verdad, solo a mano: `LIVE_SEARCH=1 swift test --filter testLive`.
    func testLiveFreeSourcesAnswer() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["LIVE_SEARCH"] == "1", "solo a mano")
        let gutenberg = try await GutenbergSearch().search("quijote")
        XCTAssertFalse(gutenberg.isEmpty)
        let archive = InternetArchiveSearch()
        let found = try await archive.search("quijote")
        XCTAssertFalse(found.isEmpty)
        let resolved = try await archive.resolve(try XCTUnwrap(found.first))
        XCTAssertNotNil(resolved.fileURL)
        print("LIVE gutenberg:", gutenberg.prefix(3).map(\.title), "archive:", found.prefix(3).map(\.title), resolved.fileURL as Any)
    }

    /// Una fuente lenta no detiene a las demás: lo de la rápida sale primero y se dice en cuál se sigue buscando.
    private struct Slow: BookSearching {
        var source: BookOffer.Source
        var delay: Duration
        func search(_ query: String) async throws -> [BookOffer] {
            try await Task.sleep(for: delay)
            return [BookOffer(id: "\(source):x", source: source, title: "Rayuela", reference: "r")]
        }
    }

    /// La lenta no contesta nunca: aun así, lo de la rápida llega.
    func testFirstSourceShowsWithoutWaitingForTheSlowest() async {
        let finder = BookFinder(sources: [Slow(source: .gutenberg, delay: .seconds(600)), Slow(source: .internetArchive, delay: .zero)])
        let (stream, continuation) = AsyncStream.makeStream(of: BookFinder.Outcome.self)
        let running = Task { _ = await finder.search("rayuela") { continuation.yield($0) } }
        var iterator = stream.makeAsyncIterator()
        let first = await iterator.next()
        running.cancel()
        XCTAssertEqual(first?.offers.map(\.source), [.internetArchive])
        XCTAssertEqual(first?.pending, [.gutenberg], "Dice en cuál sigue buscando")
        let both = await BookFinder(sources: [Slow(source: .gutenberg, delay: .zero), Slow(source: .internetArchive, delay: .zero)]).search("rayuela")
        XCTAssertEqual(both.offers.count, 2)
        XCTAssertTrue(both.pending.isEmpty)
    }
}
