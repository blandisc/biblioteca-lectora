import Foundation

/// Internet Archive: libros de acceso abierto que se pueden bajar sin cuenta ni préstamo. No incluye los de préstamo
/// (`inlibrary`) ni los que piden permiso especial (`printdisabled`). Lo sube gente de todo el mundo; qué tan libre es cada
/// uno lo decide quien lo subió, por eso la pantalla lo llama «de acceso abierto» y no «de dominio público».
public struct InternetArchiveSearch: BookSearching {
    public var source: BookOffer.Source { .internetArchive }
    let transport: HTTPTransport

    public init(transport: HTTPTransport = URLSession.shared) { self.transport = transport }

    /// Idioma y años los filtra el propio Archive; el formato ya va en la consulta (solo EPUB).
    public var filterSupport: FilterSupport { [.language, .years] }

    public func search(_ query: String) async throws -> [BookOffer] {
        try await search(query, filters: SearchFilters(), page: 1).offers
    }

    static let pageSize = 25
    /// Hasta aquí se sigue la paginación (200 libros).
    static let maxResults = 200

    public func search(_ query: String, filters: SearchFilters, page: Int) async throws -> SearchPage {
        let words = Self.safe(query)
        guard !words.isEmpty else { return SearchPage(offers: []) }
        var q = "(title:(\(words)) OR creator:(\(words))) AND mediatype:texts AND format:EPUB"
            + " AND NOT collection:inlibrary AND NOT collection:printdisabled"
        if let language = filters.language { q += " AND " + Self.languageClause(language) }
        if filters.yearFrom != nil || filters.yearTo != nil {
            q += " AND year:[\(filters.yearFrom ?? 0) TO \(filters.yearTo ?? 9999)]"
        }
        var components = URLComponents(string: "https://archive.org/advancedsearch.php")!
        components.queryItems = [URLQueryItem(name: "q", value: q), URLQueryItem(name: "rows", value: String(Self.pageSize)),
                                 URLQueryItem(name: "page", value: String(max(page, 1))),
                                 URLQueryItem(name: "output", value: "json"),
                                 URLQueryItem(name: "sort[]", value: filters.order == .newest ? "date desc" : "downloads desc")]
            + ["identifier", "title", "creator", "year", "language"].map { URLQueryItem(name: "fl[]", value: $0) }
        var request = URLRequest(url: components.url!)
        request.setValue("Gabinete", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 20
        let (data, response) = try await transport.send(request)
        guard (200..<300).contains(response.statusCode) else { throw AcquireError.sourceDown(source.title) }
        guard let parsed = Self.parsePage(data) else { throw AcquireError.unexpected(source.title) }
        let seen = (max(page, 1) - 1) * Self.pageSize + parsed.docs
        return SearchPage(offers: parsed.offers, total: parsed.total,
                          hasMore: parsed.docs == Self.pageSize && seen < min(parsed.total ?? 0, Self.maxResults))
    }

    /// El Archive escribe el idioma de tres formas («spa», «Spanish», «es»): se piden las tres.
    static func languageClause(_ code: String) -> String {
        var names = [code]
        if let three = Locale.LanguageCode(code).identifier(.alpha3) { names.append(three) }
        if let english = BookLanguage.englishName(for: code) ?? Locale(identifier: "en").localizedString(forLanguageCode: code) {
            names.append(english)
        }
        return "language:(" + names.joined(separator: " OR ") + ")"
    }

    /// Sin los signos con que el buscador del Archive arma sus consultas: lo que escribes se busca tal cual.
    static func safe(_ query: String) -> String {
        let blocked = CharacterSet(charactersIn: "+-&|!(){}[]^\"~*?:\\/")
        return query.components(separatedBy: blocked).joined(separator: " ").split(separator: " ").joined(separator: " ")
    }

    static func parse(_ data: Data) -> [BookOffer] { parsePage(data)?.offers ?? [] }

    /// Los libros de una página, cuántos hay en total y cuántos documentos llegaron; `nil` si la respuesta no es lo que
    /// el Archive suele dar (cambió su servicio): no se confunde con «sin resultados».
    static func parsePage(_ data: Data) -> (offers: [BookOffer], total: Int?, docs: Int)? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let response = root["response"] as? [String: Any],
              let docs = response["docs"] as? [[String: Any]] else { return nil }
        let offers = docs.compactMap { doc -> BookOffer? in
            guard let identifier = doc["identifier"] as? String, !identifier.isEmpty,
                  let title = Self.first(doc["title"]), !title.isEmpty, !Self.isSpam(title) else { return nil }
            let authors = Self.list(doc["creator"]).map(Self.tidyAuthor)
            let year = (doc["year"] as? Int) ?? Self.first(doc["year"]).flatMap { Int($0.prefix(4)) }
            return BookOffer(
                id: "internetArchive:\(identifier)", source: .internetArchive, title: title, authors: authors,
                year: year, language: Self.first(doc["language"]), format: .epub,
                coverURL: URL(string: "https://archive.org/services/img/\(identifier)"),
                reference: identifier)
        }
        return (offers, response["numFound"] as? Int, docs.count)
    }

    /// El Archive deja subir cualquier cosa: hay «libros» que son anuncios («(1) New Message!»). No son libros.
    static func isSpam(_ title: String) -> Bool {
        title.range(of: #"new message!?$|you have \d+ (new )?message"#, options: [.regularExpression, .caseInsensitive]) != nil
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
        resolved.summary = Self.summary(in: data) ?? offer.summary
        var encoded = URLComponents()
        encoded.scheme = "https"; encoded.host = "archive.org"
        encoded.percentEncodedPath = "/download/\(offer.reference)/" + (file.name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? file.name)
        resolved.fileURL = encoded.url
        return resolved
    }

    /// El archivo que conviene bajar: un EPUB (o, si no hay, un PDF) **sin DRM** y el más ligero que sea un libro. El Archive
    /// publica a veces dos o tres EPUB del mismo libro (el escaneo con imágenes pesa decenas de MB; el de texto, uno);
    /// los `_lcp` están cifrados (DRM de préstamo) y Gabinete no los lee.
    static func bestFile(in data: Data) -> (name: String, format: BookOffer.Format, size: Int64?)? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let files = root["files"] as? [[String: Any]] else { return nil }
        for format in [BookOffer.Format.epub, .pdf] {
            let matches = files.compactMap { file -> (String, Int64?)? in
                guard let name = file["name"] as? String, name.lowercased().hasSuffix("." + format.rawValue),
                      !name.lowercased().contains("_lcp"),
                      (file["source"] as? String) != "derivative" || format == .epub else { return nil }
                let size = (file["size"] as? String).flatMap(Int64.init) ?? (file["size"] as? Int64)
                // Menos de 5 KB no es un libro: es un envoltorio vacío.
                if let size, size < 5_000 { return nil }
                return (name, size)
            }
            // El más ligero; si no dicen su peso, al final.
            if let best = matches.min(by: { ($0.1 ?? .max) < ($1.1 ?? .max) }) { return (best.0, format, best.1) }
        }
        return nil
    }

    /// La sinopsis del libro (viene con HTML y saltos): texto limpio de hasta ~600 letras.
    static func summary(in data: Data) -> String? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let metadata = root["metadata"] as? [String: Any],
              let raw = Self.first(metadata["description"]) else { return nil }
        let text = raw.replacingOccurrences(of: "<br\\s*/?>|</p>|</div>|</li>|</h\\d>", with: "\n", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&amp;", with: "&").replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'").replacingOccurrences(of: "&nbsp;", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count >= 20 else { return nil }
        return text.count > 600 ? String(text.prefix(600)).trimmingCharacters(in: .whitespaces) + "…" : text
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
    static func tidyAuthor(_ raw: String) -> String { AuthorName.tidy(raw) }
}
