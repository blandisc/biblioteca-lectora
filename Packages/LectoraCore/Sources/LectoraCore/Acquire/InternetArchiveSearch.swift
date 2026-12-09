import Foundation

/// Internet Archive: libros de acceso abierto que se pueden bajar sin cuenta ni préstamo. No incluye los de préstamo
/// (`inlibrary`) ni los que piden permiso especial (`printdisabled`). Lo sube gente de todo el mundo; qué tan libre es cada
/// uno lo decide quien lo subió, por eso la pantalla lo llama «de acceso abierto» y no «de dominio público».
public struct InternetArchiveSearch: BookSearching {
    public var source: BookOffer.Source { .internetArchive }
    let transport: HTTPTransport

    public init(transport: HTTPTransport = URLSession.shared) { self.transport = transport }

    public func search(_ query: String) async throws -> [BookOffer] {
        let words = Self.safe(query)
        guard !words.isEmpty else { return [] }
        let q = "(title:(\(words)) OR creator:(\(words))) AND mediatype:texts AND format:EPUB"
            + " AND NOT collection:inlibrary AND NOT collection:printdisabled"
        var components = URLComponents(string: "https://archive.org/advancedsearch.php")!
        components.queryItems = [URLQueryItem(name: "q", value: q), URLQueryItem(name: "rows", value: "25"),
                                 URLQueryItem(name: "output", value: "json"), URLQueryItem(name: "sort[]", value: "downloads desc")]
            + ["identifier", "title", "creator", "year", "language"].map { URLQueryItem(name: "fl[]", value: $0) }
        var request = URLRequest(url: components.url!)
        request.setValue("Gabinete", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 20
        let (data, response) = try await transport.send(request)
        guard (200..<300).contains(response.statusCode) else { throw AcquireError.sourceDown(source.title) }
        return Self.parse(data)
    }

    /// Sin los signos con que el buscador del Archive arma sus consultas: lo que escribes se busca tal cual.
    static func safe(_ query: String) -> String {
        let blocked = CharacterSet(charactersIn: "+-&|!(){}[]^\"~*?:\\/")
        return query.components(separatedBy: blocked).joined(separator: " ").split(separator: " ").joined(separator: " ")
    }

    static func parse(_ data: Data) -> [BookOffer] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let docs = (root["response"] as? [String: Any])?["docs"] as? [[String: Any]] else { return [] }
        return docs.compactMap { doc in
            guard let identifier = doc["identifier"] as? String, !identifier.isEmpty,
                  let title = Self.first(doc["title"]), !title.isEmpty else { return nil }
            let authors = Self.list(doc["creator"]).map(Self.tidyAuthor)
            let year = (doc["year"] as? Int) ?? Self.first(doc["year"]).flatMap { Int($0.prefix(4)) }
            return BookOffer(
                id: "internetArchive:\(identifier)", source: .internetArchive, title: title, authors: authors,
                year: year, language: Self.first(doc["language"]), format: .epub,
                coverURL: URL(string: "https://archive.org/services/img/\(identifier)"),
                reference: identifier)
        }
    }

    /// Pide los archivos del libro y devuelve el mismo con el EPUB (o el PDF) y su tamaño, listo para bajar.
    public func resolve(_ offer: BookOffer) async throws -> BookOffer {
        guard offer.source == .internetArchive else { return offer }
        guard let url = URL(string: "https://archive.org/metadata/\(offer.reference)") else { throw AcquireError.nothingToDownload }
        var request = URLRequest(url: url)
        request.setValue("Gabinete", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 20
        let (data, response) = try await transport.send(request)
        guard (200..<300).contains(response.statusCode) else { throw AcquireError.sourceDown(source.title) }
        guard let file = Self.bestFile(in: data) else { throw AcquireError.nothingToDownload }
        var resolved = offer
        resolved.format = file.format
        resolved.sizeBytes = file.size
        var encoded = URLComponents()
        encoded.scheme = "https"; encoded.host = "archive.org"
        encoded.percentEncodedPath = "/download/\(offer.reference)/" + (file.name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? file.name)
        resolved.fileURL = encoded.url
        return resolved
    }

    static func bestFile(in data: Data) -> (name: String, format: BookOffer.Format, size: Int64?)? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let files = root["files"] as? [[String: Any]] else { return nil }
        for format in [BookOffer.Format.epub, .pdf] {
            let matches = files.compactMap { file -> (String, Int64?)? in
                guard let name = file["name"] as? String, name.lowercased().hasSuffix("." + format.rawValue),
                      (file["source"] as? String) != "derivative" || format == .epub else { return nil }
                let size = (file["size"] as? String).flatMap(Int64.init) ?? (file["size"] as? Int64)
                return (name, size)
            }
            if let best = matches.max(by: { ($0.1 ?? 0) < ($1.1 ?? 0) }) { return (best.0, format, best.1) }
        }
        return nil
    }

    static func first(_ value: Any?) -> String? {
        if let text = value as? String { return text }
        if let number = value as? Int { return String(number) }
        return (value as? [Any])?.compactMap { $0 as? String }.first
    }

    static func list(_ value: Any?) -> [String] {
        if let text = value as? String { return [text] }
        return (value as? [Any])?.compactMap { $0 as? String } ?? []
    }

    /// «Cervantes Saavedra, Miguel de, 1547-1616» → «Miguel de Cervantes Saavedra».
    static func tidyAuthor(_ raw: String) -> String {
        var parts = raw.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        if let last = parts.last, last.first?.isNumber == true || last.hasPrefix("-") { parts.removeLast() }
        guard parts.count == 2, !parts[1].isEmpty else { return parts.joined(separator: ", ") }
        return parts[1] + " " + parts[0]
    }
}
