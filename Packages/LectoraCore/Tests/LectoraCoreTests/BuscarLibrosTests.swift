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

    // MARK: Z-Library (solo la versión personal), con respuestas escritas a mano

    private let session = ZLibrarySession(userID: "42", userKey: "k3y", domain: "https://z-lib.gd")

    private func client(_ responses: [(Int, String)], session: ZLibrarySession? = nil,
                        onSession: @escaping @Sendable (ZLibrarySession) -> Void = { _ in }) -> (ZLibraryClient, FakeTransport) {
        let transport = FakeTransport(responses)
        return (ZLibraryClient(session: session ?? self.session, transport: transport,
                               mirrors: ["https://z-lib.gd", "https://z-lib.gl", "https://zlib.bz"], onSession: onSession), transport)
    }

    private func form(_ request: URLRequest) -> String { String(decoding: request.httpBody ?? Data(), as: UTF8.self) }

    func testZLibraryLoginSendsTheFormAndKeepsOnlyTheSession() async throws {
        let transport = FakeTransport([(200, #"{"success":1,"user":{"id":42,"remix_userkey":"k3y"}}"#)])
        let result = try await ZLibraryClient.login(email: " yo@correo.mx ", password: "p&ss word", transport: transport,
                                                    mirrors: ["https://z-lib.gd"])
        XCTAssertEqual(result, ZLibrarySession(userID: "42", userKey: "k3y", domain: "https://z-lib.gd"))
        let request = try XCTUnwrap(transport.requests.first)
        XCTAssertEqual(request.url?.absoluteString, "https://z-lib.gd/eapi/user/login")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(form(request), "email=yo%40correo.mx&password=p%26ss%20word")
        XCTAssertEqual(request.value(forHTTPHeaderField: "source"), "android")
        XCTAssertNil(request.value(forHTTPHeaderField: "remix-userkey"))
    }

    func testZLibraryWrongPasswordIsSaidInWords() async {
        let transport = FakeTransport([(200, #"{"success":0,"error":"Incorrect email or password"}"#)])
        do {
            _ = try await ZLibraryClient.login(email: "a@b.c", password: "x", transport: transport, mirrors: ["https://z-lib.gd"])
            XCTFail("debía rechazarlo")
        } catch {
            XCTAssertEqual(error as? AcquireError, .badLogin)
        }
    }

    func testZLibrarySearchReadsBooksWhateverTheTypes() async throws {
        let body = """
        {"success":1,"books":[
          {"id":115,"hash":"e9f","title":"Dune","author":"Frank Herbert; Otro","year":"1965","language":"spanish","extension":"epub","filesize":2100000,"cover":"https://covers.example/dune.jpg"},
          {"id":"7","hash":"aa","title":"Dune 2","author":"Frank Herbert","year":0,"extension":"PDF","filesizeString":"3.5 MB","cover":"/covers/2.jpg"},
          {"id":9,"hash":"bb","title":"Solo mobi","extension":"mobi"},
          {"id":10,"title":"Sin hash","extension":"epub"}]}
        """
        let (zlib, transport) = client([(200, body)])
        let offers = try await zlib.search("dune & más")
        XCTAssertEqual(offers.map(\.id), ["zlibrary:115:e9f", "zlibrary:7:aa"])
        XCTAssertEqual(offers[0].authors, ["Frank Herbert", "Otro"])
        XCTAssertEqual(offers[0].year, 1965)
        XCTAssertEqual(offers[0].sizeBytes, 2_100_000)
        XCTAssertEqual(offers[1].format, .pdf)
        XCTAssertEqual(offers[1].sizeBytes, 3_500_000)
        XCTAssertNil(offers[1].year)
        XCTAssertEqual(offers[1].coverURL?.absoluteString, "https://z-lib.gd/covers/2.jpg")
        let request = try XCTUnwrap(transport.requests.first)
        XCTAssertEqual(request.url?.path, "/eapi/book/search")
        XCTAssertEqual(form(request), "message=dune%20%26%20m%C3%A1s&page=1&limit=20&extensions%5B%5D=epub&extensions%5B%5D=pdf")
        XCTAssertEqual(request.value(forHTTPHeaderField: "remix-userid"), "42")
        XCTAssertEqual(request.value(forHTTPHeaderField: "remix-userkey"), "k3y")
        XCTAssertEqual(request.value(forHTTPHeaderField: "source"), "android")
    }

    func testZLibraryTriesAnotherMirrorAndRemembersIt() async throws {
        final class Box: @unchecked Sendable { var saved: ZLibrarySession? }
        let box = Box()
        let (zlib, transport) = client([(513, ""), (200, "<html><title>Just a moment</title></html>"), (200, #"{"success":1,"books":[]}"#)],
                                       onSession: { box.saved = $0 })
        _ = try await zlib.search("dune")
        XCTAssertEqual(transport.requests.map { $0.url?.host }, ["z-lib.gd", "z-lib.gl", "zlib.bz"])
        XCTAssertEqual(box.saved?.domain, "https://zlib.bz")
    }

    func testZLibraryWithEveryMirrorClosedSaysItIsDown() async {
        let (zlib, _) = client([(513, ""), (517, ""), (200, "<html></html>")])
        do {
            _ = try await zlib.search("dune")
            XCTFail("debía fallar")
        } catch {
            XCTAssertEqual(error as? AcquireError, .mirrorDown)
        }
    }

    func testZLibraryExpiredSessionAndSpentQuotaAreDifferentMessages() async {
        let (expired, _) = client([(400, #"{"success":0,"error":"Invalid credentials"}"#)])
        do { _ = try await expired.search("dune"); XCTFail() } catch { XCTAssertEqual(error as? AcquireError, .notSignedIn) }
        let (spent, _) = client([(200, #"{"success":0,"error":"Daily limit reached"}"#)])
        do { _ = try await spent.search("dune"); XCTFail() } catch { XCTAssertEqual(error as? AcquireError, .quotaSpent) }
    }

    func testZLibraryNeverSendsTheSessionToAnUnknownHost() async {
        let strange = ZLibrarySession(userID: "42", userKey: "k3y", domain: "https://z-lib.gd.evil.example")
        let (zlib, transport) = client([(200, #"{"success":1,"books":[]}"#)], session: strange)
        _ = try? await zlib.search("dune")
        XCTAssertEqual(transport.requests.map { $0.url?.host }, ["z-lib.gd"])
        XCTAssertTrue(ZLibraryMirrors.allows(URL(string: "https://dl.z-lib.gd/x")!))
        XCTAssertFalse(ZLibraryMirrors.allows(URL(string: "http://z-lib.gd")!))
        XCTAssertFalse(ZLibraryMirrors.allows(URL(string: "https://z-lib.gd.evil.example")!))
        XCTAssertFalse(ZLibraryMirrors.allows(URL(string: "https://evil.example/z-lib.gd")!))
        XCTAssertFalse(ZLibraryMirrors.allows(URL(string: "https://z-lib.gd:8443")!))
    }

    func testZLibraryFileLinkAndWhoGetsTheSessionWhenDownloading() async throws {
        let (zlib, transport) = client([(200, #"{"success":1,"file":{"downloadLink":"https://cdn.example/file/dune.epub?sig=1"}}"#),
                                        (200, #"{"success":1,"file":{"downloadLink":"/dl/dune.epub"}}"#)])
        let book = BookOffer(id: "zlibrary:115:e9f", source: .zlibrary, title: "Dune", format: .epub, reference: "115:e9f")
        let cdn = try await zlib.fileLink(for: book)
        XCTAssertEqual(transport.requests.first?.url?.path, "/eapi/book/115/e9f/file")
        XCTAssertEqual(transport.requests.first?.httpMethod, "GET")
        XCTAssertEqual(cdn.host, "cdn.example")
        let own = try await zlib.fileLink(for: book)
        XCTAssertEqual(own.absoluteString, "https://z-lib.gd/dl/dune.epub")
        // A la red de entrega no se le manda la sesión; al espejo mismo, sí.
        let toCDN = await zlib.downloadHeaders(for: cdn)
        XCTAssertNil(toCDN["Cookie"])
        let toMirror = await zlib.downloadHeaders(for: own)
        XCTAssertEqual(toMirror["Cookie"], "remix_userid=42; remix_userkey=k3y")
    }

    func testZLibraryDownloadsLeftIsNilWhenUnknown() async {
        let (known, _) = client([(200, #"{"success":1,"user":{"downloads_today":2,"downloads_limit":10}}"#)])
        let (unknown, _) = client([(200, #"{"success":1,"user":{"downloads_today":0}}"#)])
        let a = await known.remainingDownloads()
        let b = await unknown.remainingDownloads()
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
        // Z-Library sin cuenta: lo que se puede saber es si algún espejo contesta como la API (y no con el filtro anti-bots).
        do {
            let found = try await ZLibraryClient(session: nil).search("dune")
            print("LIVE zlibrary sin sesión:", found.count, "resultados;", found.prefix(3).map { "\($0.title) [\($0.format?.label ?? "?") \($0.sizeBytes ?? 0)]" })
        } catch {
            print("LIVE zlibrary sin sesión:", error.localizedDescription)
        }
        print("LIVE gutenberg:", gutenberg.prefix(3).map(\.title), "archive:", found.prefix(3).map(\.title), resolved.fileURL as Any)
    }
}
