import Foundation

/// Project Gutenberg: libros de dominio público, con EPUB. Se busca en su catálogo OPDS (un feed Atom que ellos publican
/// para lectores de libros), sin llave ni cuenta.
public struct GutenbergSearch: BookSearching {
    public var source: BookOffer.Source { .gutenberg }
    let transport: HTTPTransport

    public init(transport: HTTPTransport = URLSession.shared) { self.transport = transport }

    public func search(_ query: String) async throws -> [BookOffer] {
        var components = URLComponents(string: "https://www.gutenberg.org/ebooks/search.opds/")!
        components.queryItems = [URLQueryItem(name: "query", value: query)]
        var request = URLRequest(url: components.url!)
        request.setValue("Gabinete", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 20
        let (data, response) = try await transport.send(request)
        guard (200..<300).contains(response.statusCode) else { throw AcquireError.sourceDown(source.title) }
        return Self.parse(data)
    }

    /// Nombres de idioma que Gutenberg pone entre paréntesis al final del título («Don Quijote (Spanish)»).
    static let languages: [String: String] = [
        "Spanish": "spa", "French": "fra", "German": "deu", "Italian": "ita", "Portuguese": "por",
        "Latin": "lat", "Dutch": "nld", "Catalan": "cat", "Greek": "ell", "Finnish": "fin",
    ]

    static func parse(_ data: Data) -> [BookOffer] {
        let reader = FeedReader()
        let parser = XMLParser(data: data)
        parser.delegate = reader
        parser.parse()
        return reader.entries.compactMap { entry -> BookOffer? in
            // Solo las entradas de libros: «…/ebooks/2000.opds». Las de autores o de temas no se ofrecen.
            guard let number = Self.bookNumber(from: entry.id) else { return nil }
            var title = entry.title.trimmingCharacters(in: .whitespacesAndNewlines)
            var language: String?
            if let open = title.lastIndex(of: "("), title.hasSuffix(")") {
                let name = String(title[title.index(after: open)..<title.index(before: title.endIndex)])
                if let code = Self.languages[name] {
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
        private var current: Entry?
        private var text = ""

        func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                    qualifiedName: String?, attributes: [String: String]) {
            if name == "entry" { current = Entry() }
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
