import Foundation

/// Project Gutenberg: libros de dominio público, con EPUB. Se busca en su catálogo OPDS (un feed Atom que ellos publican
/// para lectores de libros), sin llave ni cuenta.
public struct GutenbergSearch: BookSearching {
    public var source: BookOffer.Source { .gutenberg }
    let transport: HTTPTransport

    public init(transport: HTTPTransport = URLSession.shared) { self.transport = transport }

    /// El idioma lo filtra el propio catálogo (`l.es`): así un idioma que casi no tiene libros no se pierde entre los
    /// de otro. Formato y años no: todo es EPUB y el catálogo no dice el año.
    public var filterSupport: FilterSupport { [.language] }

    public func search(_ query: String) async throws -> [BookOffer] {
        try await search(query, filters: SearchFilters(), page: 1).offers
    }

    /// Veinticinco entradas por página (`start_index`); lo que sigue lo dice el propio catálogo con su enlace «next».
    public func search(_ query: String, filters: SearchFilters, page: Int) async throws -> SearchPage {
        var components = URLComponents(string: "https://www.gutenberg.org/ebooks/search.opds/")!
        let scoped = filters.language.map { "l.\($0) " + query } ?? query
        components.queryItems = [URLQueryItem(name: "query", value: scoped)]
        if page > 1 { components.queryItems?.append(URLQueryItem(name: "start_index", value: String((page - 1) * Self.pageSize + 1))) }
        var request = URLRequest(url: components.url!)
        request.setValue("Gabinete", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 20
        let (data, response) = try await transport.send(request)
        guard (200..<300).contains(response.statusCode) else { throw AcquireError.sourceDown(source.title) }
        guard let parsed = Self.parsePage(data) else { throw AcquireError.unexpected(source.title) }
        return SearchPage(offers: parsed.offers, total: nil, hasMore: parsed.hasMore && page < Self.maxPages)
    }

    static let pageSize = 25
    /// Hasta aquí se sigue la paginación (200 entradas): más allá ya no es una búsqueda, es hojear el catálogo.
    static let maxPages = 8

    /// Nombres de idioma que Gutenberg pone entre paréntesis al final del título («Don Quijote (Spanish)»).
    /// Todos los idiomas del estándar ISO, por su nombre en inglés (`BookLanguage.code(forEnglishName:)`).
    static func language(named name: String) -> String? { BookLanguage.code(forEnglishName: name) }

    static func parse(_ data: Data) -> [BookOffer] { parsePage(data)?.offers ?? [] }

    /// Los libros de una página y si hay otra; `nil` si lo que llegó no es un catálogo (la fuente cambió o devolvió una
    /// página de error), para no decir «nada» cuando en realidad algo se rompió.
    static func parsePage(_ data: Data) -> (offers: [BookOffer], hasMore: Bool)? {
        let reader = FeedReader()
        let parser = XMLParser(data: data)
        parser.delegate = reader
        let parsed = parser.parse()
        guard reader.sawFeed, parsed || !reader.entries.isEmpty else { return nil }
        let offers = reader.entries.compactMap { entry -> BookOffer? in
            // Solo las entradas de libros: «…/ebooks/2000.opds». Las de autores o de temas no se ofrecen.
            guard let number = Self.bookNumber(from: entry.id) else { return nil }
            var title = entry.title.trimmingCharacters(in: .whitespacesAndNewlines)
            var language: String?
            if let open = title.lastIndex(of: "("), title.hasSuffix(")") {
                let name = String(title[title.index(after: open)..<title.index(before: title.endIndex)])
                if let code = Self.language(named: name) {
                    language = code
                    title = String(title[..<open]).trimmingCharacters(in: .whitespaces)
                }
            }
            guard !title.isEmpty else { return nil }
            // En un libro sin autor, Gutenberg pone ahí «684 downloads»: eso no es un autor.
            let authors = entry.content.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty && !Self.isDownloadCount($0) }
            return BookOffer(
                id: "gutenberg:\(number)", source: .gutenberg, title: title, authors: authors,
                language: language ?? "eng", format: .epub,
                coverURL: URL(string: "https://www.gutenberg.org/cache/epub/\(number)/pg\(number).cover.medium.jpg"),
                fileURL: URL(string: "https://www.gutenberg.org/ebooks/\(number).epub3.images"),
                reference: number)
        }
        return (offers, reader.hasNext)
    }

    static func isDownloadCount(_ text: String) -> Bool {
        text.range(of: #"^[\d.,]+ downloads?$"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    static func bookNumber(from id: String) -> String? {
        let parts = id.split(separator: "/")
        guard id.hasSuffix(".opds"), parts.count >= 2, parts[parts.count - 2] == "ebooks",
              let last = parts.last else { return nil }
        let number = last.dropLast(".opds".count)
        return !number.isEmpty && number.allSatisfy(\.isNumber) ? String(number) : nil
    }

    private final class FeedReader: NSObject, XMLParserDelegate {
        struct Entry { var id = ""; var title = ""; var content = "" }
        var entries: [Entry] = []
        var sawFeed = false
        var hasNext = false
        private var current: Entry?
        private var text = ""

        func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                    qualifiedName: String?, attributes: [String: String]) {
            if name == "feed" { sawFeed = true }
            if name == "entry" { current = Entry() }
            if name == "link", current == nil, attributes["rel"] == "next" { hasNext = true }
            text = ""
        }
        func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }
        func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
            guard current != nil else { return }
            switch name {
            case "id": current?.id = text.trimmingCharacters(in: .whitespacesAndNewlines)
            case "title": current?.title = text
            case "content": current?.content = text
            case "entry": if let entry = current { entries.append(entry) }; current = nil
            default: break
            }
        }
    }
}
