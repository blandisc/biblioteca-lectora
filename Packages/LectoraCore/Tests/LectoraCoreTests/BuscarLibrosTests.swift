import Foundation
import XCTest
@testable import LectoraCore

/// Buscar libros desde fuera y traerlos: las fuentes libres, la búsqueda juntas y el conector de Z-Library (que solo corre
/// en la Mac, así que aquí se prueba con respuestas escritas a mano, nunca contra el servicio).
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
        XCTAssertEqual(first.language, "spa")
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
        {"files":[{"name":"a.pdf","size":"900","source":"original"},{"name":"a.epub","size":"300","source":"derivative"},
                  {"name":"a b.epub","size":"500","source":"derivative"}]}
        """
        let offer = BookOffer(id: "internetArchive:a", source: .internetArchive, title: "A", reference: "a")
        let resolved = try await InternetArchiveSearch(transport: FakeTransport([(200, files)])).resolve(offer)
        XCTAssertEqual(resolved.format, .epub)
        XCTAssertEqual(resolved.sizeBytes, 500)
        XCTAssertEqual(resolved.fileURL?.absoluteString, "https://archive.org/download/a/a%20b.epub")

        let onlyPDF = #"{"files":[{"name":"a.pdf","size":"900","source":"original"}]}"#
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

    // MARK: Z-Library (solo la Mac, con zlib)

    private struct ScriptedRunner: CommandRunning, @unchecked Sendable {
        var results: [CommandResult]
        let log = Log()
        final class Log: @unchecked Sendable { var calls: [[String]] = [] }
        func run(_ arguments: [String]) async throws -> CommandResult {
            log.calls.append(arguments)
            return results[min(log.calls.count - 1, results.count - 1)]
        }
    }

    private func json(_ text: String, status: Int32 = 0, errors: String = "") -> CommandResult {
        CommandResult(status: status, output: Data(text.utf8), errorOutput: errors)
    }

    func testZLibraryParsesSearchWhateverTheSizeLooksLike() async throws {
        let runner = ScriptedRunner(results: [json("""
        {"books":[{"id":"115:e9f","name":"Dune","authors":["Frank Herbert"],"year":"1965","extension":"EPUB","size":"2.1 MB"},
                  {"id":"7:aa","name":"Dune 2","authors":"Frank Herbert, Otro","year":1969,"extension":"pdf","size":3000000},
                  {"id":"9:bb","name":"Solo mobi","extension":"mobi"},
                  {"id":"sin-hash","name":"Roto","extension":"epub"}],"page":1,"total_pages":3}
        """)])
        let offers = try await ZLibraryCLI(runner: runner).search("dune")
        XCTAssertEqual(offers.map(\.id), ["zlibrary:115:e9f", "zlibrary:7:aa"])
        XCTAssertEqual(offers[0].format, .epub)
        XCTAssertEqual(offers[0].sizeBytes, 2_100_000)
        XCTAssertEqual(offers[0].year, 1965)
        XCTAssertEqual(offers[1].authors, ["Frank Herbert", "Otro"])
        XCTAssertEqual(offers[1].sizeBytes, 3_000_000)
        XCTAssertEqual(runner.log.calls.first, ["search", "dune", "--json", "--count", "20", "--ext", "epub", "--ext", "pdf"])
    }

    func testZLibraryDownloadReturnsTheSavedFileAndNeverTouchesTheBook() async throws {
        let runner = ScriptedRunner(results: [json(#"{"id":"115:e9f","name":"Dune","path":"/tmp/x/Dune.epub","size":1}"#)])
        let book = BookOffer(id: "zlibrary:115:e9f", source: .zlibrary, title: "Dune", format: .epub, reference: "115:e9f")
        let file = try await ZLibraryCLI(runner: runner).download(book, into: URL(fileURLWithPath: "/tmp/x"))
        XCTAssertEqual(file.path, "/tmp/x/Dune.epub")
        // «--no-embed»: zlib no escribe nada dentro del archivo; Gabinete lo limpia con lo suyo al importarlo.
        XCTAssertEqual(runner.log.calls.first, ["download", "115:e9f", "--dir", "/tmp/x", "--json", "--no-embed"])
    }

    func testZLibraryExitCodesAreSaidInWords() async {
        let book = BookOffer(id: "zlibrary:1:a", source: .zlibrary, title: "X", format: .epub, reference: "1:a")
        let cases: [(CommandResult, AcquireError)] = [
            (json("", status: 3), .notSignedIn),
            (json("", status: 4), .mirrorDown),
            (json("", status: 1, errors: "download limit reached for today"), .quotaSpent),
        ]
        for (result, expected) in cases {
            do {
                _ = try await ZLibraryCLI(runner: ScriptedRunner(results: [result])).download(book, into: URL(fileURLWithPath: "/tmp"))
                XCTFail("debía fallar con \(expected)")
            } catch {
                XCTAssertEqual(error as? AcquireError, expected)
            }
        }
    }

    func testZeroQuotaIsNotShownWhenItIsUnknown() async {
        let known = ScriptedRunner(results: [json(#"{"quota_known":true,"daily_remaining":8}"#)])
        let unknown = ScriptedRunner(results: [json(#"{"quota_known":false,"daily_remaining":0}"#)])
        let a = await ZLibraryCLI(runner: known).remainingDownloads()
        let b = await ZLibraryCLI(runner: unknown).remainingDownloads()
        XCTAssertEqual(a, 8)
        XCTAssertNil(b)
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
}
