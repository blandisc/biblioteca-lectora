import XCTest
@testable import LectoraCore

/// Búsqueda de datos como `identify.py` de Calibre: ISBN primero, unir fuentes, desempate,
/// consultas limpias y Wikidata para huecos. Sin red.
final class BuscarComoCalibreTests: XCTestCase {
    /// Guarda las URL pedidas y responde lo que diga `answer`.
    private final class Recorder: MetadataFetching, @unchecked Sendable {
        private let lock = NSLock()
        private var stored: [URL] = []
        private var agents: [String] = []
        let answer: (URL) -> FetchResult
        init(_ answer: @escaping (URL) -> FetchResult) { self.answer = answer }
        var urls: [URL] { lock.lock(); defer { lock.unlock() }; return stored }
        var userAgents: [String] { lock.lock(); defer { lock.unlock() }; return agents }
        func get(_ url: URL) async -> FetchResult {
            lock.lock(); stored.append(url); lock.unlock()
            return answer(url)
        }
        func quickGet(_ url: URL, userAgent: String, timeout: TimeInterval) async -> FetchResult {
            lock.lock(); agents.append(userAgent); lock.unlock()
            return await get(url)
        }
    }

    private func olDoc(title: String, author: String, isbns: [String], year: Int = 1963, cover: Int? = 1,
                       language: String = "spa") -> [String: Any] {
        var edition: [String: Any] = ["key": "/books/OL1M", "title": title, "language": [language], "isbn": isbns,
                                      "publisher": ["Alfaguara"], "publish_date": ["2019"]]
        if let cover { edition["cover_i"] = cover }
        return ["key": "/works/OL1W", "title": title, "author_name": [author], "first_publish_year": year,
                "edition_count": 40, "isbn": isbns, "editions": ["docs": [edition]]]
    }

    private func json(_ object: Any) -> Data { try! JSONSerialization.data(withJSONObject: object) }

    private func google(title: String, author: String, isbn: String, description: String, date: String = "2005",
                        language: String = "es") -> Data {
        json(["items": [["id": "GB1", "volumeInfo": [
            "title": title, "authors": [author], "publishedDate": date, "description": description, "language": language,
            "industryIdentifiers": [["type": "ISBN_13", "identifier": isbn]],
            "imageLinks": ["thumbnail": "http://books.google.com/books/content?id=GB1&zoom=1"],
        ] as [String: Any]]]])
    }

    // MARK: 1. ISBN primero

    func testISBNChecksumsAndConversion() {
        XCTAssertEqual(ISBN.normalized("0-306-40615-2"), "9780306406157", "ISBN-10 → 13")
        XCTAssertEqual(ISBN.normalized("978-84-376-0494-7"), "9788437604947")
        XCTAssertNil(ISBN.normalized("0-306-40615-3"), "Dígito de control malo")
        XCTAssertNil(ISBN.normalized("9788437604940"))
    }

    func testConfidentISBNSkipsTitleSearch() async {
        let isbn = "9788437604947"
        let recorder = Recorder { url in
            url.absoluteString.contains("isbn=\(isbn)")
                ? .ok(self.json(["docs": [self.olDoc(title: "Rayuela", author: "Julio Cortázar", isbns: [isbn])]])) : .notFound
        }
        let book = Book(title: "Rayuela", authors: ["Julio Cortázar"], language: "es", identifiers: ["isbn": isbn])
        let result = await MetadataService(fetcher: recorder).lookup(book)
        XCTAssertEqual(result.decision, .apply)
        XCTAssertFalse(recorder.urls.contains { $0.host == "openlibrary.org" && $0.absoluteString.contains("q=") }, "Con ISBN seguro no se busca por título")
    }

    func testInvalidISBNIsDropped() async {
        let recorder = Recorder { _ in .notFound }
        _ = await MetadataService(fetcher: recorder).lookup(Book(title: "Rayuela", authors: ["Julio Cortázar"],
                                                                 identifiers: ["isbn": "1125246"]))
        XCTAssertFalse(recorder.urls.contains { $0.absoluteString.contains("isbn=") || $0.absoluteString.contains("isbn:") }, "Un ISBN imposible no se pregunta")
    }

    // MARK: 2. Unir fuentes

    func testSameISBNMergesOpenLibraryAndGoogle() {
        let isbn = "9788437604947"
        let ol = OpenLibrary.candidates(from: json(["docs": [olDoc(title: "Rayuela", author: "Julio Cortázar", isbns: [isbn])]]))
        let long = String(repeating: "Una novela de Julio Cortázar sobre Horacio Oliveira en París y en Buenos Aires. ", count: 3)
        let gb = GoogleBooks.candidates(from: google(title: "Rayuela (edición conmemorativa)", author: "Julio Cortázar",
                                                     isbn: isbn, description: long))
        let book = Book(title: "Rayuela", authors: ["Julio Cortázar"], language: "es")
        let merged = MetadataMatcher.mergeSources(ol + gb, for: book)
        XCTAssertEqual(merged.count, 1)
        let one = merged[0]
        XCTAssertEqual(one.source, .openLibraryAndGoogle)
        XCTAssertEqual(one.source.rawValue, "Open Library + Google")
        XCTAssertEqual(one.title, "Rayuela", "El título más corto")
        XCTAssertEqual(one.summary, gb[0].summary, "La sinopsis de Google, en tu idioma")
        XCTAssertEqual(one.published, "1963", "La fecha más antigua")
        XCTAssertEqual(one.identifiers["openlibrary"], "OL1W")
        XCTAssertEqual(one.identifiers["google"], "GB1")
        XCTAssertEqual(one.covers.first, ol[0].coverURL, "Portadas de Open Library primero")
        XCTAssertTrue(one.covers.count >= 2, "Y las de Google después")
    }

    func testMergeRulesAuthorsAndLanguageOfSummary() {
        let english = String(repeating: "A long novel about a man who walks around Paris and Buenos Aires with friends. ", count: 4)
        let spanish = "Una novela sobre un hombre que camina por París y Buenos Aires con sus amigos y piensa en la vida."
        let a = MetadataCandidate(id: "ol:/works/OL2W", source: .openLibrary, title: "Fundación", authors: ["Isaac Asimov"],
                                  published: "1951", summary: spanish, workKey: "/works/OL2W")
        let b = MetadataCandidate(id: "gb:X", source: .googleBooks, title: "Fundación", authors: ["Isaac Asimov", "Otro"],
                                  published: "1982", summary: english)
        let book = Book(title: "Fundación", authors: ["Asimov, Isaac"], language: "es")
        let merged = MetadataMatcher.mergeSources([b, a], for: book)
        XCTAssertEqual(merged.count, 1, "Sin ISBN: título y apellido")
        XCTAssertEqual(merged[0].authors.count, 2, "La lista más larga")
        XCTAssertEqual(merged[0].summary, spanish, "La más larga, pero en tu idioma")
        XCTAssertEqual(merged[0].published, "1951")
        XCTAssertEqual(merged[0].id, a.id, "Open Library manda")
    }

    func testDifferentISBNsStaySeparate() {
        let a = MetadataCandidate(id: "ol:1", source: .openLibrary, title: "Dune", authors: ["Frank Herbert"], isbn: "9788497596824",
                                  knownISBNs: ["9788497596824"])
        let b = MetadataCandidate(id: "gb:1", source: .googleBooks, title: "Dune", authors: ["Frank Herbert"], isbn: "9780441013593",
                                  knownISBNs: ["9780441013593"])
        XCTAssertEqual(MetadataMatcher.mergeSources([a, b], for: Book(title: "Dune")).count, 2)
    }

    // MARK: 3. Desempate

    func testTieBreakerPrefersCoverAndCompleteness() {
        let bare = MetadataCandidate(id: "a", source: .openLibrary, title: "Rayuela", confidence: 0.92)
        let full = MetadataCandidate(id: "b", source: .openLibrary, title: "Rayuela", publisher: "Alfaguara", published: "1963",
                                     language: "es", coverURL: URL(string: "https://x/c.jpg"), confidence: 0.89)
        let book = Book(title: "Rayuela", language: "es")
        XCTAssertEqual(MetadataMatcher.tieBroken([bare, full], for: book).map(\.id), ["b", "a"])
    }

    func testTieBreakerNeverBeatsClearlyHigherConfidence() {
        let sure = MetadataCandidate(id: "a", source: .openLibrary, title: "Rayuela", confidence: 0.95)
        let pretty = MetadataCandidate(id: "b", source: .openLibrary, title: "Rayuela", publisher: "X", published: "1963",
                                       language: "es", coverURL: URL(string: "https://x/c.jpg"), confidence: 0.85)
        XCTAssertEqual(MetadataMatcher.tieBroken([sure, pretty], for: Book(title: "Rayuela")).map(\.id), ["a", "b"])
    }

    func testTieBreakerOrder() {
        let book = Book(title: "Rayuela", language: "es", identifiers: ["isbn": "9788437604947"])
        let isbn = MetadataCandidate(id: "isbn", source: .openLibrary, title: "Rayuela", confidence: 0.9, knownISBNs: ["9788437604947"])
        let cover = MetadataCandidate(id: "cover", source: .openLibrary, title: "Rayuela", coverURL: URL(string: "https://x/c.jpg"),
                                      confidence: 0.9)
        XCTAssertTrue(MetadataMatcher.goesFirst(isbn, cover, for: book), "Tu ISBN antes que la portada")
        let english = MetadataCandidate(id: "en", source: .openLibrary, title: "Rayuela", language: "en", confidence: 0.9)
        let spanish = MetadataCandidate(id: "es", source: .openLibrary, title: "Rayuela", language: "es", confidence: 0.9)
        XCTAssertFalse(MetadataMatcher.goesFirst(english, spanish, for: Book(title: "Rayuela", language: "es")),
                       "Otro idioma conocido va después")
        let exact = MetadataCandidate(id: "ex", source: .openLibrary, title: "Rayuela", confidence: 0.9)
        let other = MetadataCandidate(id: "ot", source: .openLibrary, title: "Rayuela novela", confidence: 0.9)
        XCTAssertTrue(MetadataMatcher.goesFirst(exact, other, for: Book(title: "Rayuela")), "El título exacto")
        let short = MetadataCandidate(id: "s", source: .openLibrary, title: "Rayuela", summary: String(repeating: "a", count: 100))
        let tenMore = MetadataCandidate(id: "l", source: .openLibrary, title: "Rayuela", summary: String(repeating: "a", count: 110))
        let barely = MetadataCandidate(id: "b", source: .openLibrary, title: "Rayuela", summary: String(repeating: "a", count: 105))
        XCTAssertTrue(MetadataMatcher.goesFirst(tenMore, short, for: Book(title: "Rayuela")), "10 % más larga gana")
        XCTAssertFalse(MetadataMatcher.goesFirst(barely, short, for: Book(title: "Rayuela")), "5 % no basta")
    }

    // MARK: 4. Consultas limpias

    func testQueryTitleDropsBracketNoise() {
        XCTAssertEqual(TextMatch.queryTitle("Rayuela (2010)"), "Rayuela")
        XCTAssertEqual(TextMatch.queryTitle("Rayuela (Spanish Edition)"), "Rayuela")
        XCTAssertEqual(TextMatch.queryTitle("Rayuela (Edición española)"), "Rayuela")
        XCTAssertEqual(TextMatch.queryTitle("Rayuela [ebook]"), "Rayuela")
        XCTAssertEqual(TextMatch.queryTitle("Rayuela (Paperback)"), "Rayuela")
        XCTAssertEqual(TextMatch.queryTitle("Rayuela (edición conmemorativa)"), "Rayuela")
        XCTAssertEqual(TextMatch.queryTitle("1,000 años de soledad"), "1000 años de soledad")
        XCTAssertEqual(TextMatch.queryTitle("Dune (Dune, #1)"), "Dune (Dune, #1)", "La serie se queda")
    }

    func testStopWordsOnlyInFuzzyQueries() {
        XCTAssertEqual(TextMatch.fuzzyQuery("Cien años de soledad"), "Cien años soledad")
        XCTAssertEqual(TextMatch.fuzzyQuery("The Lord of the Rings"), "Lord of Rings")
        XCTAssertEqual(TextMatch.fuzzyQuery("El"), "El", "Si no queda nada, se deja")
        let feed = GoogleFeed.searchURL(isbn: nil, title: "La casa de los espíritus", author: nil).absoluteString
        XCTAssertFalse(feed.contains("intitle:la"), feed)
        XCTAssertTrue(feed.contains("intitle:casa"))
        XCTAssertTrue(GoogleFeed.searchURL(isbn: "9788437604947", title: "", author: nil).absoluteString.contains("isbn:9788437604947"),
                      "La exacta queda igual")
    }

    func testQueryAuthor() {
        XCTAssertEqual(TextMatch.queryAuthor("Cortázar, Julio"), "Julio Cortázar")
        XCTAssertEqual(TextMatch.queryAuthor("Julio Cortázar"), "Julio Cortázar")
        XCTAssertNil(TextMatch.queryAuthor("Autor desconocido"))
        XCTAssertNil(TextMatch.queryAuthor("Unknown"))
    }

    func testLookupSendsCleanQuery() async {
        let recorder = Recorder { _ in .notFound }
        _ = await MetadataService(fetcher: recorder).lookup(Book(title: "Cien años de soledad (Spanish Edition)",
                                                                 authors: ["García Márquez, Gabriel"]))
        let queries = recorder.urls.compactMap { URLComponents(url: $0, resolvingAgainstBaseURL: false)?
            .queryItems?.first { $0.name == "q" }?.value }
        XCTAssertTrue(queries.contains("Cien años soledad Gabriel García Márquez"), "\(queries)")
        XCTAssertFalse(queries.contains { $0.contains("Edition") })
    }

    func testRetriesWithoutSubtitle() async {
        let recorder = Recorder { url in
            let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "q" }?.value ?? ""
            guard url.host == "openlibrary.org", q == "Sapiens Yuval Noah Harari" else { return .notFound }
            return .ok(self.json(["docs": [self.olDoc(title: "Sapiens", author: "Yuval Noah Harari", isbns: [])]]))
        }
        let result = await MetadataService(fetcher: recorder).search(title: "Sapiens: Una breve historia", author: "Yuval Noah Harari",
                                                                     isbn: nil, for: Book(title: "x"))
        XCTAssertFalse(result.candidates.isEmpty, "Con el subtítulo no hubo nada; sin él, sí")
    }

    // MARK: 5. Wikidata

    func testWikidataIsOffByDefault() {
        XCTAssertFalse(MetadataService.wikidataEnabled)
    }

    func testWikidataHyphenations() {
        let forms = Wikidata.hyphenations("9788437604947")
        XCTAssertEqual(forms.count, 25)
        XCTAssertTrue(forms.contains("978-84-376-0494-7"))
        let url = Wikidata.sparqlURL(isbn: "9788437604947")!.absoluteString
        XCTAssertTrue(url.hasPrefix("https://query.wikidata.org/sparql?format=json"), url)
        XCTAssertTrue(url.contains("P212"))
    }

    private let wikidataAnswer = Data("""
    {"results":{"bindings":[
      {"date":{"value":"1963-06-28T00:00:00Z"},"authorLabel":{"value":"Julio Cortázar"}},
      {"date":{"value":"1984-01-01T00:00:00Z"},"authorLabel":{"value":"Q12345"}}
    ]}}
    """.utf8)

    func testWikidataFacts() {
        XCTAssertEqual(Wikidata.facts(from: wikidataAnswer), Wikidata.Facts(year: "1963", authors: ["Julio Cortázar"]))
        XCTAssertNil(Wikidata.facts(from: Data(#"{"results":{"bindings":[]}}"#.utf8)))
    }

    func testWikidataFillsOnlyGaps() async {
        let recorder = Recorder { url in url.host == "query.wikidata.org" ? .ok(self.wikidataAnswer) : .notFound }
        let service = MetadataService(fetcher: recorder, wikidata: true)
        let gap = MetadataCandidate(id: "a", source: .openLibrary, title: "Rayuela", isbn: "9788437604947")
        let filled = await service.withWikidata(gap, for: Book(title: "Rayuela"))
        XCTAssertEqual(filled.published, "1963")
        XCTAssertEqual(filled.authors, ["Julio Cortázar"])
        XCTAssertEqual(recorder.userAgents, [Wikidata.userAgent])

        let complete = MetadataCandidate(id: "b", source: .openLibrary, title: "Rayuela", authors: ["J. Cortázar"],
                                         published: "1970", isbn: "9788437604947")
        let same = await service.withWikidata(complete, for: Book(title: "Rayuela"))
        XCTAssertEqual(same.published, "1970")
        XCTAssertEqual(recorder.urls.count, 1, "Sin huecos no se pregunta")
    }

    func testWikidataFailureDoesNotBlock() async {
        let service = MetadataService(fetcher: Recorder { _ in .failed }, wikidata: true)
        let gap = MetadataCandidate(id: "a", source: .openLibrary, title: "Rayuela", isbn: "9788437604947")
        let result = await service.withWikidata(gap, for: Book(title: "Rayuela"))
        XCTAssertNil(result.published)
    }
}
