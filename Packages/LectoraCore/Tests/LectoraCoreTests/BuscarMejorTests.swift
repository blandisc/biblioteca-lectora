import XCTest
@testable import LectoraCore

/// Mejoras a la búsqueda de datos: Google en tu idioma, tomos de manga, guías y estuches,
/// peticiones a la vez, respuestas guardadas y portadas que sí sirven. Sin red.
final class BuscarMejorTests: XCTestCase {
    private struct FakeFetcher: MetadataFetching {
        var responses: [String: FetchResult]
        func get(_ url: URL) async -> FetchResult {
            responses.first { url.absoluteString.contains($0.key) }?.value ?? .notFound
        }
    }

    /// Guarda las URL pedidas.
    private final class Recorder: MetadataFetching, @unchecked Sendable {
        private let lock = NSLock()
        private(set) var urls: [URL] = []
        let answer: (URL) -> FetchResult
        init(_ answer: @escaping (URL) -> FetchResult) { self.answer = answer }
        func get(_ url: URL) async -> FetchResult {
            lock.lock(); urls.append(url); lock.unlock()
            return answer(url)
        }
    }

    private func feed(_ entries: [(id: String, title: String, language: String)]) -> Data {
        let body = entries.map { entry in """
          <entry>
            <id>http://www.google.com/books/feeds/volumes/\(entry.id)</id>
            <dc:creator>Julio Cortázar</dc:creator>
            <dc:language>\(entry.language)</dc:language>
            <dc:title>\(entry.title)</dc:title>
          </entry>
        """ }.joined()
        return Data("""
        <?xml version="1.0" encoding="UTF-8"?>
        <feed xmlns="http://www.w3.org/2005/Atom" xmlns:dc="http://purl.org/dc/terms">\(body)</feed>
        """.utf8)
    }

    // MARK: 1. Google en tu idioma

    func testGoogleFeedAsksInTheBooksLanguage() {
        let spanish = GoogleFeed.searchURL(isbn: nil, title: "Rayuela", author: "Julio Cortázar", language: "spa").absoluteString
        XCTAssertTrue(spanish.contains("lr=lang_es"), spanish)
        XCTAssertTrue(GoogleFeed.searchURL(isbn: nil, title: "Rayuela", author: nil, language: "es").absoluteString.contains("lr=lang_es"))
        XCTAssertFalse(GoogleFeed.searchURL(isbn: nil, title: "Rayuela", author: nil).absoluteString.contains("lr="))
    }

    func testGoogleFeedDropsOtherLanguages() {
        let data = feed([("A", "Hopscotch", "en"), ("B", "Gra w klasy", "pl"), ("C", "Rayuela", "es")])
        XCTAssertEqual(GoogleFeed.candidates(from: data, language: "spa").map(\.title), ["Rayuela"])
        XCTAssertEqual(GoogleFeed.candidates(from: data).count, 3, "Sin idioma conocido, todas")
    }

    func testServiceSendsTheLanguageToGoogle() async {
        let recorder = Recorder { _ in .notFound }
        _ = await MetadataService(fetcher: recorder).lookup(Book(title: "Rayuela", authors: ["Julio Cortázar"], language: "es"))
        XCTAssertTrue(recorder.urls.contains { $0.absoluteString.contains("books/feeds/volumes") && $0.absoluteString.contains("lr=lang_es") })
    }

    // MARK: 2. Open Library: idioma de tres letras

    func testOpenLibraryAcceptsThreeLetterLanguage() {
        let url = OpenLibrary.searchURL(query: "rayuela cortazar", language: "spa").absoluteString
        XCTAssertTrue(url.contains("lang=es"), url)
        XCTAssertTrue(url.contains("editions.isbn") && url.contains("editions.publisher") && url.contains("editions.language"))
    }

    // MARK: 3. Tomos de manga y cómics

    func testVolumeNumberIsRead() {
        XCTAssertEqual(TextMatch.volume(in: "One Piece tomo 10")?.title, "One Piece")
        XCTAssertEqual(TextMatch.volume(in: "One Piece tomo 10")?.number, 10)
        XCTAssertEqual(TextMatch.volume(in: "Berserk, Vol. 3")?.number, 3)
        XCTAssertEqual(TextMatch.volume(in: "Dune (Dune, #1)")?.number, 1)
        XCTAssertNil(TextMatch.volume(in: "Cien años de soledad"))
        XCTAssertNil(TextMatch.volume(in: "1984"))
    }

    func testVolumeSearchIncludesTheNumberAndMoreResults() async {
        let recorder = Recorder { _ in .notFound }
        _ = await MetadataService(fetcher: recorder).lookup(Book(title: "One Piece tomo 10", authors: ["Eiichiro Oda"], language: "es"))
        let openLibrary = recorder.urls.filter { $0.absoluteString.contains("openlibrary.org/search.json") }
        XCTAssertFalse(openLibrary.isEmpty)
        for url in openLibrary {
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            XCTAssertEqual(items.first { $0.name == "q" }?.value?.hasPrefix("One Piece 10"), true, url.absoluteString)
            XCTAssertEqual(items.first { $0.name == "limit" }?.value, "20")
        }
        // Un libro normal sigue con 8.
        let plain = Recorder { _ in .notFound }
        _ = await MetadataService(fetcher: plain).lookup(Book(title: "Rayuela", authors: ["Julio Cortázar"], language: "es"))
        XCTAssertTrue(plain.urls.contains { $0.absoluteString.contains("limit=8") })
    }

    // MARK: 4 y 5. Guías, estudios y estuches

    private func candidate(_ title: String, by author: String, editions: Int = 1) -> MetadataCandidate {
        MetadataCandidate(id: "ol:" + title, source: .openLibrary, title: title, authors: [author],
                          workKey: "/works/" + title, workTitle: title, editionCount: editions)
    }

    func testStudyGuideRanksBelowTheNovel() {
        let book = Book(title: "Rayuela", authors: ["Julio Cortázar"], language: "es")
        let guide = candidate("Rayuela, Julio Cortázar", by: "Hilde Gnutzmann", editions: 3)
        let novel = candidate("Rayuela", by: "Julio Cortázar", editions: 129)
        let ranked = MetadataMatcher.rank([guide, novel], for: book)
        XCTAssertEqual(ranked.first?.authors, ["Julio Cortázar"])
        XCTAssertTrue(MetadataMatcher.match(guide, for: book).notes.contains(.notTheBook))
        for title in ["Rayuela: guía de lectura", "Estudio de Rayuela", "Rayuela (SparkNotes Study Guide)", "Resumen de Rayuela"] {
            XCTAssertTrue(MetadataMatcher.match(candidate(title, by: "Otro Autor"), for: book).notes.contains(.notTheBook), title)
        }
        XCTAssertFalse(MetadataMatcher.match(novel, for: book).notes.contains(.notTheBook))
    }

    func testOmnibusEditionsAreNotTheBook() {
        let book = Book(title: "Dune", authors: ["Frank Herbert"], language: "es")
        for title in ["Dune (estuche)", "Dune: obras completas", "Dune pack", "Dune boxed set", "Dune box set",
                      "Dune trilogía completa", "Dune colección completa", "Dune / El mesías de Dune"] {
            XCTAssertTrue(MetadataMatcher.match(candidate(title, by: "Frank Herbert"), for: book).notes.contains(.notTheBook), title)
        }
        XCTAssertFalse(MetadataMatcher.match(candidate("Dune", by: "Frank Herbert"), for: book).notes.contains(.notTheBook))
    }

    // MARK: 6a. A la vez, pero siempre el mismo resultado

    func testParallelStepsAreDeterministic() async {
        let ol = Data(#"{"docs":[{"key":"/works/OL1W","title":"Rayuela","author_name":["Julio Cortázar"],"edition_count":129}]}"#.utf8)
        let google = feed([("G1", "Rayuela", "es")])
        let fetcher = FakeFetcher(responses: ["openlibrary.org/search.json": .ok(ol), "books/feeds": .ok(google)])
        let book = Book(title: "Rayuela", authors: ["Julio Cortázar"], language: "es", identifiers: ["isbn": "9788420471839"])
        var orders: Set<[String]> = []
        for _ in 0..<5 {
            orders.insert(await MetadataService(fetcher: fetcher).lookup(book).candidates.map(\.id))
        }
        XCTAssertEqual(orders.count, 1)
    }

    // MARK: 6b. Respuestas guardadas

    private func tempCache(maxBytes: Int = 20 * 1024 * 1024) -> ResponseCache {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("cache-" + UUID().uuidString)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return ResponseCache(directory: dir, maxBytes: maxBytes)
    }

    func testCacheSavesTextAndExpires() {
        let cache = tempCache()
        let url = URL(string: "https://openlibrary.org/search.json?q=rayuela")!
        cache.write(Data(#"{"docs":[{"t":1}]}"#.utf8), for: url)
        XCTAssertEqual(cache.read(url), Data(#"{"docs":[{"t":1}]}"#.utf8))
        XCTAssertNil(cache.read(url, now: Date().addingTimeInterval(31 * 24 * 3600)), "A los 30 días ya no sirve")
        XCTAssertNil(cache.read(url), "Y se borra")
        let image = URL(string: "https://covers.openlibrary.org/b/id/1-L.jpg")!
        cache.write(Data([0xFF, 0xD8, 0xFF, 0xE0]), for: image)
        XCTAssertNil(cache.read(image), "Las imágenes no se guardan")
    }

    func testCacheEvictsTheOldestFirst() throws {
        let cache = tempCache(maxBytes: 250)
        let old = URL(string: "https://openlibrary.org/a")!, new = URL(string: "https://openlibrary.org/b")!
        let body = Data(("{\"x\":\"" + String(repeating: "a", count: 150) + "\"}").utf8)
        cache.write(body, for: old)
        let oldFile = cache.directory.appendingPathComponent(ResponseCache.key(old))
        try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(-3600)], ofItemAtPath: oldFile.path)
        cache.write(body, for: new)
        XCTAssertNil(cache.read(old))
        XCTAssertNotNil(cache.read(new))
    }

    func testFetcherAnswersFromTheCacheWithoutNetwork() async {
        let cache = tempCache()
        let url = URL(string: "https://lectora.invalid/search.json?q=x")!
        cache.write(Data(#"{"docs":[{"t":1}]}"#.utf8), for: url)
        let result = await HTTPFetcher(retries: 0, cache: cache).get(url)
        XCTAssertEqual(result.data, Data(#"{"docs":[{"t":1}]}"#.utf8))
    }

    // MARK: 6c. Portadas

    private func png(width: Int, height: Int, padding: Int) -> Data {
        var bytes: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52]
        for value in [width, height] { bytes += [UInt8(value >> 24 & 0xFF), UInt8(value >> 16 & 0xFF), UInt8(value >> 8 & 0xFF), UInt8(value & 0xFF)] }
        return Data(bytes + [UInt8](repeating: 0, count: padding))
    }

    func testGoodCoverStartsAt500() {
        XCTAssertEqual(CoverCheck.evaluate(png(width: 200, height: 300, padding: 30_000)), .small, "300 px ya no basta")
        XCTAssertEqual(CoverCheck.evaluate(png(width: 320, height: 499, padding: 30_000)), .small)
        XCTAssertEqual(CoverCheck.evaluate(png(width: 320, height: 500, padding: 30_000)), .good)
    }

    func testGooglePlaceholderIsRejected() {
        XCTAssertEqual(CoverCheck.evaluate(png(width: 575, height: 750, padding: 6_000)), .unusable, "Aviso liso de Google")
        XCTAssertEqual(CoverCheck.evaluate(png(width: 128, height: 200, padding: 2_500)), .unusable)
        XCTAssertEqual(CoverCheck.evaluate(png(width: 128, height: 170, padding: 1_269 - 24)), .unusable, "El de 1269 bytes")
        XCTAssertEqual(CoverCheck.evaluate(png(width: 575, height: 750, padding: 90_000)), .good, "Una portada real de esa medida")
    }

    func testEmptyAndErrorAnswersAreNotKept() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let cache = ResponseCache(directory: dir)
        let url = URL(string: "https://openlibrary.org/search.json?q=nuevo")!
        cache.write(Data(#"{"numFound": 0, "start": 0, "docs": []}"#.utf8), for: url)
        XCTAssertNil(cache.read(url), "«Nada» no se guarda: mañana quizá sí está")
        cache.write(Data(#"{"error": {"code": 429}}"#.utf8), for: url)
        XCTAssertNil(cache.read(url))
        cache.write(Data("<?xml version='1.0'?><feed></feed>".utf8), for: url)
        XCTAssertNil(cache.read(url))
        cache.write(Data(#"{"numFound": 1, "docs": [{"title": "X"}]}"#.utf8), for: url)
        XCTAssertNotNil(cache.read(url))
        try? FileManager.default.removeItem(at: dir)
    }
}
