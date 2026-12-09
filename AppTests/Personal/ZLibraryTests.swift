#if GABINETE_PERSONAL
import LectoraCore
import XCTest
@testable import Gabinete

private extension NSLock {
    /// Una lista que se puede tocar desde varias tareas a la vez.
    final class Guarded<Value>: @unchecked Sendable where Value: Sendable {
        private let lock = NSLock()
        private var stored: Value
        init(_ value: Value) { stored = value }
        var value: Value { lock.withLock { stored } }
        func append<Element>(_ element: Element) where Value == [Element] { lock.withLock { stored.append(element) } }
    }
}

/// Un transporte que contesta según la dirección y la ruta, sin tocar la red, y apunta cada petición.
private final class Routes: HTTPTransport, @unchecked Sendable {
    private let log = NSLock.Guarded<[URLRequest]>([])
    let handler: @Sendable (URLRequest) -> (Int, String)

    init(_ handler: @escaping @Sendable (URLRequest) -> (Int, String)) { self.handler = handler }

    var requests: [URLRequest] { log.value }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        log.append(request)
        let (status, body) = handler(request)
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        return (Data(body.utf8), response)
    }
}

/// El conector de Z-Library (solo la edición personal), con respuestas escritas a mano: nunca contra el servicio.
final class ZLibraryTests: XCTestCase {
    private let session = ZLibrarySession(userID: "42", userKey: "k3y", domain: "https://z-lib.gd")
    private let seed = ["z-lib.gd", "z-lib.gl", "zlib.bz"]
    private let okSearch = #"{"success":1,"books":[],"pagination":{"limit":25,"current":1,"next":null,"total_items":0}}"#

    private func memory() -> ZLibraryMemoryStore {
        ZLibraryMemoryStore(defaults: UserDefaults(suiteName: "gabinete-zlib-\(UUID().uuidString)")!)
    }

    private func client(_ transport: HTTPTransport, session: ZLibrarySession?? = .some(nil),
                        onSession: @escaping @Sendable (ZLibrarySession) -> Void = { _ in }) -> ZLibraryClient {
        ZLibraryClient(session: session ?? self.session, transport: transport, memory: memory(), seed: seed,
                       refreshesDirectory: false, onSession: onSession)
    }

    private func form(_ request: URLRequest) -> String { String(decoding: request.httpBody ?? Data(), as: UTF8.self) }

    private func diagnosis(of error: Error) -> Diagnosis? {
        guard case AcquireError.diagnosed(let diagnosis) = error else { return nil }
        return diagnosis
    }

    // MARK: Entrar

    func testLoginSendsTheFormToOneAddressAndKeepsOnlyTheSession() async throws {
        let transport = Routes { _ in (200, #"{"success":1,"user":{"id":42,"remix_userkey":"k3y"}}"#) }
        let result = try await ZLibraryClient.login(email: " yo@correo.mx ", password: "p&ss word", transport: transport,
                                                    memory: memory(), seed: seed)
        XCTAssertEqual(result, ZLibrarySession(userID: "42", userKey: "k3y", domain: "https://z-lib.gd"))
        XCTAssertEqual(transport.requests.count, 1, "la contraseña no se manda a tres lugares a la vez")
        let request = try XCTUnwrap(transport.requests.first)
        XCTAssertEqual(request.url?.absoluteString, "https://z-lib.gd/eapi/user/login")
        XCTAssertEqual(form(request), "email=yo%40correo.mx&password=p%26ss%20word")
        XCTAssertEqual(request.value(forHTTPHeaderField: "source"), "android")
        XCTAssertNil(request.value(forHTTPHeaderField: "remix-userkey"))
    }

    func testAWrongPasswordIsDiagnosedAsSuchAndNeverLeaksIntoTheReport() async {
        let transport = Routes { _ in (200, #"{"success":0,"error":"Incorrect email or password"}"#) }
        do {
            _ = try await ZLibraryClient.login(email: "a@b.c", password: "secreto123", transport: transport, memory: memory(), seed: seed)
            XCTFail("debía rechazarlo")
        } catch {
            let found = diagnosis(of: error)
            XCTAssertEqual(found?.cause, .badLogin)
            XCTAssertFalse(found?.report.contains("secreto123") ?? true)
            XCTAssertFalse(found?.report.contains("a@b.c") ?? true)
        }
    }

    // MARK: Buscar sin cuenta

    func testSearchCarriesNoSessionAndReadsTheBooksWhateverTheTypes() async throws {
        let body = """
        {"success":1,"exactBooksCount":120,"pagination":{"limit":25,"current":1,"next":2,"total_items":120},"books":[
          {"id":115,"hash":"e9f","title":"Dune","author":"Frank Herbert; Otro","year":"1965","language":"spanish","extension":"epub","filesize":2100000,"cover":"https://covers.example/dune.jpg","identifier":"978-84-450-7100-7","publisher":"Debolsillo","pages":"688"},
          {"id":"7","hash":"aa","title":"Dune 2","author":"Frank Herbert","year":0,"extension":"PDF","filesizeString":"3.5 MB","cover":"/covers/2.jpg"},
          {"id":9,"hash":"bb","title":"Solo mobi","extension":"mobi"},
          {"id":10,"title":"Sin hash","extension":"epub"}]}
        """
        let transport = Routes { _ in (200, body) }
        let zlib = client(transport, session: .some(session))
        let page = try await zlib.search("dune & más", filters: SearchFilters(), page: 1)
        XCTAssertEqual(page.offers.map(\.id), ["zlibrary:115:e9f", "zlibrary:7:aa"])
        XCTAssertEqual(page.offers[0].authors, ["Frank Herbert", "Otro"])
        XCTAssertEqual(page.offers[0].year, 1965)
        XCTAssertEqual(page.offers[0].isbns, ["9788445071007"])
        XCTAssertEqual(page.offers[0].publisher, "Debolsillo")
        XCTAssertEqual(page.offers[0].pages, 688)
        XCTAssertEqual(page.offers[1].format, .pdf)
        XCTAssertEqual(page.offers[1].sizeBytes, 3_500_000)
        XCTAssertNil(page.offers[1].year)
        XCTAssertEqual(page.total, 120)
        XCTAssertTrue(page.hasMore)
        for request in transport.requests {
            XCTAssertNil(request.value(forHTTPHeaderField: "remix-userkey"), "buscar no lleva tu sesión")
            XCTAssertNil(request.value(forHTTPHeaderField: "Cookie"))
            XCTAssertEqual(request.url?.path, "/eapi/book/search")
        }
    }

    func testSearchFormCarriesTheFilters() {
        let filters = SearchFilters(language: "es", format: .epub, yearFrom: 1990, yearTo: 2000, order: .newest, exactPhrase: true)
        let sent = ZLibraryClient.searchForm("dune", filters: filters, page: 2).map { "\($0.0)=\($0.1)" }
        XCTAssertEqual(sent, ["message=dune", "page=2", "limit=25", "languages[]=spanish", "extensions[]=epub",
                              "yearFrom=1990", "yearTo=2000", "order=date", "e=1"])
        let plain = ZLibraryClient.searchForm("dune", filters: SearchFilters(), page: 1).map { "\($0.0)=\($0.1)" }
        XCTAssertEqual(plain, ["message=dune", "page=1", "limit=25", "extensions[]=epub", "extensions[]=pdf"])
    }

    func testSearchSkipsTheAddressesThatAskForVerificationAndRemembersTheOneThatAnswered() async throws {
        let transport = Routes { request in
            request.url?.host == "z-lib.gl" ? (200, self.okSearch) : (513, "")
        }
        let store = memory()
        let zlib = ZLibraryClient(session: nil, transport: transport, memory: store, seed: seed, refreshesDirectory: false)
        _ = try await zlib.search("dune", filters: SearchFilters(), page: 1)
        XCTAssertEqual(store.snapshot.lastGood, "z-lib.gl")
        XCTAssertTrue(store.snapshot.events.contains { $0.ok })
    }

    func testWhenEveryAddressAsksForVerificationTheDiagnosisSaysSoWithAdvice() async {
        let transport = Routes { _ in (517, "") }
        let zlib = client(transport)
        do {
            _ = try await zlib.search("dune", filters: SearchFilters(), page: 1)
            XCTFail("debía fallar")
        } catch {
            let found = diagnosis(of: error)
            XCTAssertEqual(found?.cause, .antiBot)
            XCTAssertFalse(found?.advice.isEmpty ?? true)
            XCTAssertEqual(found?.health, .down)
            XCTAssertTrue(found?.report.contains("z-lib.gd") ?? false)
        }
    }

    func testNoInternetIsNotBlamedOnTheSite() async {
        struct Offline: HTTPTransport {
            func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) { throw URLError(.notConnectedToInternet) }
        }
        do {
            _ = try await client(Offline()).search("dune", filters: SearchFilters(), page: 1)
            XCTFail("debía fallar")
        } catch {
            XCTAssertEqual(diagnosis(of: error)?.cause, .offline)
        }
    }

    // MARK: Bajar (pide cuenta)

    func testDownloadingWithoutAnAccountAsksForOneAndSendsNothing() async {
        let transport = Routes { _ in (200, "{}") }
        let book = BookOffer(id: "zlibrary:1:h", source: .zlibrary, title: "Dune", format: .epub, reference: "1:h")
        do {
            _ = try await client(transport).fileLink(for: book)
            XCTFail("debía pedir cuenta")
        } catch {
            XCTAssertEqual(diagnosis(of: error)?.cause, .needsAccount)
            XCTAssertTrue(diagnosis(of: error)?.needsSignIn ?? false)
        }
        XCTAssertTrue(transport.requests.isEmpty)
    }

    func testFileLinkAndWhoGetsTheSession() async throws {
        let transport = Routes { request in
            request.url?.path == "/eapi/book/115/e9f/file"
                ? (200, #"{"success":1,"file":{"downloadLink":"https://cdn.example/file/dune.epub?sig=1"}}"#)
                : (200, #"{"success":1,"file":{"downloadLink":"/dl/dune.epub"}}"#)
        }
        let zlib = client(transport, session: .some(session))
        let book = BookOffer(id: "zlibrary:115:e9f", source: .zlibrary, title: "Dune", format: .epub, reference: "115:e9f")
        let cdn = try await zlib.fileLink(for: book)
        let request = try XCTUnwrap(transport.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.value(forHTTPHeaderField: "remix-userid"), "42")
        XCTAssertEqual(request.value(forHTTPHeaderField: "remix-userkey"), "k3y")
        XCTAssertEqual(cdn.host, "cdn.example")
        // A la red de entrega no se le manda la sesión; al espejo mismo, sí.
        let toCDN = await zlib.downloadHeaders(for: cdn)
        XCTAssertNil(toCDN["Cookie"])
        let toMirror = await zlib.downloadHeaders(for: try XCTUnwrap(URL(string: "https://z-lib.gd/dl/dune.epub")))
        XCTAssertEqual(toMirror["Cookie"], "remix_userid=42; remix_userkey=k3y")
    }

    func testTheSessionNeverGoesToAnUnknownHostAndAMovedSessionIsSaved() async throws {
        final class Box: @unchecked Sendable { var saved: ZLibrarySession? }
        let box = Box()
        let strange = ZLibrarySession(userID: "42", userKey: "k3y", domain: "https://z-lib.gd.evil.example")
        let transport = Routes { request in
            request.url?.host == "z-lib.gl" ? (200, #"{"success":1,"file":{"downloadLink":"/dl/a.epub"}}"#) : (513, "")
        }
        let zlib = client(transport, session: .some(strange), onSession: { box.saved = $0 })
        let book = BookOffer(id: "zlibrary:1:h", source: .zlibrary, title: "A", format: .epub, reference: "1:h")
        _ = try await zlib.fileLink(for: book)
        XCTAssertFalse(transport.requests.contains { $0.url?.host?.contains("evil") == true })
        XCTAssertEqual(transport.requests.map { $0.url?.host }, ["z-lib.gd", "z-lib.gl"], "una dirección a la vez")
        XCTAssertEqual(box.saved?.domain, "https://z-lib.gl")
        XCTAssertTrue(ZLibraryMirrors.allows(URL(string: "https://dl.z-lib.gd/x")!))
        XCTAssertFalse(ZLibraryMirrors.allows(URL(string: "http://z-lib.gd")!))
        XCTAssertFalse(ZLibraryMirrors.allows(URL(string: "https://z-lib.gd.evil.example")!))
        XCTAssertFalse(ZLibraryMirrors.allows(URL(string: "https://evil.example/z-lib.gd")!))
        XCTAssertFalse(ZLibraryMirrors.allows(URL(string: "https://z-lib.gd:8443")!))
    }

    func testAnnouncedAddressesNeverReceiveTheSession() async throws {
        let store = memory()
        store.update { $0.announced = ["raro.example"] }
        let zlib = ZLibraryClient(session: session, transport: Routes { _ in (513, "") }, memory: store, seed: seed, refreshesDirectory: false)
        let withSession = await zlib.candidates(authenticated: true), anonymous = await zlib.candidates(authenticated: false)
        XCTAssertFalse(withSession.contains("raro.example"))
        XCTAssertTrue(anonymous.contains("raro.example"))
        XCTAssertFalse(ZLibraryMirrors.isPlausible("1.2.3.4"))
        XCTAssertFalse(ZLibraryMirrors.isPlausible("Raro.Example"))
        XCTAssertTrue(ZLibraryMirrors.isPlausible("raro.example"))
    }

    func testExpiredSessionAndSpentQuotaAreDifferentDiagnoses() async {
        let book = BookOffer(id: "zlibrary:1:h", source: .zlibrary, title: "A", format: .epub, reference: "1:h")
        do { _ = try await client(Routes { _ in (400, #"{"success":0,"error":"Invalid credentials"}"#) }, session: .some(session)).fileLink(for: book); XCTFail() }
        catch { XCTAssertEqual(diagnosis(of: error)?.cause, .sessionExpired) }
        do { _ = try await client(Routes { _ in (200, #"{"success":0,"error":"Daily limit reached"}"#) }, session: .some(session)).fileLink(for: book); XCTFail() }
        catch { XCTAssertEqual(diagnosis(of: error)?.cause, .quotaSpent) }
    }

    func testQuotaIsOnlyKnownWhenTheProfileSaysIt() async {
        let known = client(Routes { _ in (200, #"{"success":1,"user":{"downloads_today":2,"downloads_limit":10}}"#) }, session: .some(session))
        let unknown = client(Routes { _ in (200, #"{"success":1,"user":{"downloads_today":0}}"#) }, session: .some(session))
        let a = await known.quota(), b = await unknown.quota()
        XCTAssertEqual(a, ZLibraryQuota(used: 2, limit: 10))
        XCTAssertEqual(a?.left, 8)
        XCTAssertNil(b)
        let none = await client(Routes { _ in (200, "{}") }).quota()
        XCTAssertNil(none, "sin cuenta no se pregunta")
    }

    func testTheCheckAsksTheDirectoryAndTheProfileAndSaysWhatItFound() async {
        let transport = Routes { request in
            request.url?.path == "/eapi/info/domains"
                ? (200, #"{"success":1,"domains":[{"domain":"z-lib.gd"},{"domain":"1.2.3.4"},{"domain":"nuevo.example"}]}"#)
                : (200, #"{"success":1,"user":{"downloads_today":10,"downloads_limit":10}}"#)
        }
        let store = memory()
        let zlib = ZLibraryClient(session: session, transport: transport, memory: store, seed: seed, refreshesDirectory: false)
        let result = await zlib.check()
        XCTAssertEqual(result.cause, .quotaSpent)
        XCTAssertEqual(store.snapshot.announced, ["z-lib.gd", "nuevo.example"], "solo nombres con pinta de dominio")
    }

    // MARK: Clasificar

    func testClassifyTellsAntiBotBusyAndApiErrorsApart() throws {
        func kind(_ status: Int, _ body: String, type: String? = nil) -> ZLibraryAttempt.Kind {
            let response = HTTPURLResponse(url: URL(string: "https://z-lib.gd")!, statusCode: status, httpVersion: nil,
                                           headerFields: type.map { ["Content-Type": $0] })!
            return ZLibraryClient.classify(response, Data(body.utf8))
        }
        XCTAssertEqual(kind(200, #"{"success":1}"#), .ok)
        XCTAssertEqual(kind(513, ""), .antiBot(513))
        XCTAssertEqual(kind(200, "<html><title>Just a moment</title></html>", type: "text/html"), .antiBot(200))
        XCTAssertEqual(kind(503, ""), .busy(503))
        XCTAssertEqual(kind(200, #"{"success":0,"error":"Please login"}"#), .api("Please login"))
        XCTAssertEqual(kind(200, #"{"hola":1}"#), .shape)
        XCTAssertEqual(kind(404, "nada"), .http(404))
        XCTAssertTrue(ZLibraryClient.isAnswer(.api("Please login")))
        XCTAssertFalse(ZLibraryClient.isAnswer(.api("Access denied")), "«Access denied» es que le hablamos mal, no una respuesta")
        XCTAssertFalse(ZLibraryClient.isAnswer(.antiBot(513)))
    }

    // MARK: La fuente y la edición

    @MainActor func testThePersonalEditionOffersZLibraryThroughTheSeam() {
        XCTAssertTrue(Edition.isPersonal)
        XCTAssertEqual(Edition.personalSources.map(\.source), [.zlibrary])
        XCTAssertEqual(Edition.personalSource(for: .zlibrary)?.source, .zlibrary)
        XCTAssertNil(Edition.personalSource(for: .gutenberg))
        XCTAssertEqual(Edition.searchers().map(\.source), [.gutenberg, .internetArchive, .zlibrary])
    }
}
#endif
