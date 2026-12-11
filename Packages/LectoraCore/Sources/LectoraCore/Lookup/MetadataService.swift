import Foundation

/// Busca un libro en internet y decide qué hacer con lo que encuentra.
///
/// Orden de búsqueda (se detiene en cuanto hay un candidato seguro):
/// 1. ISBN válido → la obra que contiene esa edición.
/// 2. Título y autor, pidiendo la edición en el idioma del libro.
/// 3. Solo el título (por si el autor del archivo está mal).
/// Google Books se consulta una vez por libro: con clave, la API; sin clave,
/// el feed antiguo que usa Calibre. Si el libro ya tiene `openlibrary:` (se
/// eligió antes), se va directo a esa obra. Al final, la sinopsis
/// de la obra del mejor candidato.
public struct MetadataService: Sendable {
    public enum Decision: Equatable, Sendable {
        /// Es claramente el mismo libro: se completa solo.
        case apply
        /// Hay candidatos pero no es seguro: a «Por revisar».
        case review
        /// Ninguna fuente lo tiene.
        case notFound
        /// No se pudo preguntar (sin internet o fuentes caídas): se intenta después.
        case unreachable
        /// Lo encontré pero no lo guardé: otro trabajo de toda la biblioteca corre (mover el
        /// Gabinete). Se queda pendiente y se repite en cuanto termine (auditoría 6: decía «sin
        /// conexión» y solo se repetía al volver a abrir la app).
        case busy
    }

    public struct Result: Sendable {
        public var candidates: [MetadataCandidate]
        public var decision: Decision
    }

    private let fetcher: MetadataFetching
    private let googleKey: String?
    private let wikidata: Bool

    /// Wikidata para llenar huecos, apagado: guarda pocos ISBN de ediciones en español, su
    /// servicio SPARQL tarda o corta seguido y un hueco mal llenado es peor que uno vacío.
    public static let wikidataEnabled = false
    /// Cuánto se espera a Wikidata antes de seguir sin él.
    static let wikidataTimeout: TimeInterval = 4

    public init(fetcher: MetadataFetching = HTTPFetcher(), googleKey: String? = nil,
                wikidata: Bool = MetadataService.wikidataEnabled) {
        self.fetcher = fetcher
        self.wikidata = wikidata
        self.googleKey = googleKey.flatMap { $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0 }
    }

    /// Búsqueda automática (al importar) o pedida desde la ficha.
    public func lookup(_ book: Book) async -> Result {
        let isbn = book.identifiers["isbn"].flatMap(ISBN.normalized)
        // «Sin título» no se busca como título: con ISBN se busca por él; sin ISBN, a revisar.
        guard book.title != MetadataCleaner.untitled else {
            return await search(book: book, isbn: isbn, title: "", author: nil)
        }
        // Manga y cómics: «One Piece tomo 10» se busca como «One Piece 10».
        let volume = TextMatch.volume(in: book.title)
        // Sin «(Spanish Edition)», «[ebook]» ni el año entre paréntesis (como Calibre).
        let title = TextMatch.mainTitle(TextMatch.queryTitle(volume?.title ?? SeriesParser.split(book.title)?.title ?? book.title))
        let author = book.authors.first.flatMap(TextMatch.queryAuthor).flatMap { TextMatch.nameParts($0).isEmpty ? nil : $0 }
        return await search(book: book, isbn: isbn, title: title.isEmpty ? book.title : title, author: author,
                            volume: volume?.number)
    }

    /// Búsqueda con otros datos («Buscar con otro título o autor»). El puntaje
    /// se calcula contra lo que escribiste, no contra los datos del archivo.
    public func search(title: String, author: String?, isbn: String?, for book: Book) async -> Result {
        var query = book
        query.title = title
        query.authors = author.map { [$0] } ?? []
        query.identifiers["isbn"] = isbn
        let validISBN = isbn.flatMap(ISBN.normalized)
        let volume = TextMatch.volume(in: title)
        let cleanTitle = TextMatch.queryTitle(volume?.title ?? title)
        return await search(book: query, isbn: validISBN, title: cleanTitle.isEmpty ? title : cleanTitle,
                            author: author.flatMap(TextMatch.queryAuthor), volume: volume?.number)
    }

    /// Lo que trajo una petición: candidatos y si se pudo preguntar.
    private struct Answer: Sendable {
        var candidates: [MetadataCandidate] = []
        var asked = 0
        var failed = 0
        static let none = Answer()
    }

    private func ask(_ url: URL, parse: @Sendable (Data) -> [MetadataCandidate]) async -> Answer {
        switch await fetcher.get(url) {
        case .ok(let data): return Answer(candidates: parse(data), asked: 1)
        case .notFound: return Answer(asked: 1)
        case .failed: return Answer(asked: 1, failed: 1)
        }
    }

    /// Google: con clave, la API; sin clave, el feed antiguo (como Calibre), en el idioma del libro.
    private func askGoogle(book: Book, isbn: String?, title: String, author: String?) async -> Answer {
        let language = book.language
        if let key = googleKey {
            return await ask(GoogleBooks.searchURL(isbn: isbn, title: title, author: author, language: isbn == nil ? language : nil,
                                                   apiKey: key)) { GoogleBooks.candidates(from: $0) }
        }
        return await ask(GoogleFeed.searchURL(isbn: isbn, title: title, author: author, language: isbn == nil ? language : nil)) {
            GoogleFeed.candidates(from: $0, language: language)
        }
    }

    private func search(book: Book, isbn: String?, title: String, author: String?, volume: Int? = nil) async -> Result {
        var found: [MetadataCandidate] = []
        var asked = 0, failed = 0
        // Se suman en orden fijo (Open Library y luego Google) aunque lleguen a la vez.
        func add(_ answers: Answer...) {
            for answer in answers {
                found += answer.candidates
                asked += answer.asked
                failed += answer.failed
            }
        }
        func settled() -> Bool { MetadataMatcher.shouldAutoApply(MetadataMatcher.rank(found, for: book), for: book) }
        let language = book.language
        // Un tomo se busca con su número y con más resultados: el tomo 10 está entre muchos.
        func numbered(_ title: String) -> String { volume.map { "\(title) \($0)" } ?? title }
        let limit = volume == nil ? 8 : 20
        var askedGoogle = false

        // 0. Ya se eligió antes (openlibrary: en el catálogo): esa obra, directo.
        if let work = book.identifiers["openlibrary"], work.hasPrefix("OL"), work.hasSuffix("W") {
            add(await ask(OpenLibrary.searchURL(query: "key:/works/\(work)", language: language)) {
                OpenLibrary.candidates(from: $0, language: language)
            })
        }
        // 1. ISBN: Open Library y Google a la vez.
        if let isbn, !settled() {
            async let openLibrary = ask(OpenLibrary.searchURL(isbn: isbn)) { OpenLibrary.candidates(from: $0) }
            async let google = askGoogle(book: book, isbn: isbn, title: title, author: author)
            add(await openLibrary, await google)
            askedGoogle = true
        }
        // Pasos 2 y 3 con un título; sin artículos ni «de» (búsqueda aproximada, no exacta).
        func byTitle(_ title: String) async {
            let searchTitle = TextMatch.fuzzyQuery(numbered(title))
            // 2. Título y autor (Google a la vez, si aún no se le preguntó).
            if !settled() {
                let query = ([searchTitle] + (author.map { [$0] } ?? [])).joined(separator: " ")
                let needsGoogle = !askedGoogle
                async let openLibrary = ask(OpenLibrary.searchURL(query: query, language: language, limit: limit)) {
                    OpenLibrary.candidates(from: $0, language: language)
                }
                async let google = needsGoogle ? askGoogle(book: book, isbn: nil, title: title, author: author) : Answer.none
                add(await openLibrary, await google)
                askedGoogle = true
            }
            // 3. Solo el título, por si el autor del archivo está mal.
            if !settled(), author != nil {
                add(await ask(OpenLibrary.searchURL(query: searchTitle, language: language, limit: limit)) {
                    OpenLibrary.candidates(from: $0, language: language)
                })
            }
        }
        let hasTitle = !title.trimmingCharacters(in: .whitespaces).isEmpty
        if hasTitle { await byTitle(title) }
        // Nada con el subtítulo: otra vez solo con el título principal.
        let main = TextMatch.mainTitle(title)
        if hasTitle, found.isEmpty, !main.isEmpty, main != title { await byTitle(main) }
        // Google completa lo que Open Library no tiene (sinopsis en tu idioma, portadas).
        if hasTitle, !askedGoogle { add(await askGoogle(book: book, isbn: nil, title: title, author: author)) }

        var ranked = MetadataMatcher.rank(found, for: book)
        if ranked.isEmpty {
            return Result(candidates: [], decision: asked > 0 && failed == asked ? .unreachable : .notFound)
        }
        ranked = Array(ranked.prefix(6))
        ranked[0] = await withSummary(ranked[0], for: book)
        if wikidata { ranked[0] = await withWikidata(ranked[0], for: book) }
        let decision: Decision = MetadataMatcher.shouldAutoApply(ranked, for: book) ? .apply : .review
        return Result(candidates: ranked, decision: decision)
    }

    /// Llena con Wikidata el año original o el autor que le falten al mejor candidato. Una sola
    /// petición por ISBN-13; si tarda más de `wikidataTimeout`, se sigue sin ella.
    func withWikidata(_ candidate: MetadataCandidate, for book: Book) async -> MetadataCandidate {
        guard candidate.published == nil || candidate.authors.isEmpty,
              let isbn = candidate.isbn.flatMap(ISBN.normalized) ?? book.identifiers["isbn"].flatMap(ISBN.normalized),
              let url = Wikidata.sparqlURL(isbn: isbn) else { return candidate }
        let fetcher = self.fetcher
        let data: Data? = await withTaskGroup(of: Data?.self) { group in
            group.addTask {
                await fetcher.quickGet(url, userAgent: Wikidata.userAgent, timeout: Self.wikidataTimeout).data
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: UInt64(Self.wikidataTimeout * 1_000_000_000))
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
        guard let data, let facts = Wikidata.facts(from: data) else { return candidate }
        var result = candidate
        if result.published == nil { result.published = facts.year }
        if result.authors.isEmpty { result.authors = facts.authors }
        return result
    }

    /// Sinopsis en el idioma del libro: si la que trae el candidato (p. ej. de
    /// Google) no lo es, se prueba con la de la obra en Open Library.
    public func withSummary(_ candidate: MetadataCandidate, for book: Book) async -> MetadataCandidate {
        var pool = [candidate.summary].compactMap { $0 } + candidate.otherSummaries
        if MetadataMatcher.bestSummary(pool, for: book) == nil, let key = candidate.workKey,
           let data = await fetcher.get(OpenLibrary.workURL(key: key)).data,
           let description = OpenLibrary.workDescription(from: data) {
            pool.append(description)
        }
        var result = candidate
        // La mejor en tu idioma; si no hay, la primera (la vista previa la muestra, pero no se aplica sola).
        result.summary = MetadataMatcher.bestSummary(pool, for: book) ?? pool.first
        result.otherSummaries = pool.filter { $0 != result.summary }
        return result
    }

    /// Portadas posibles para elegir: las de las ediciones (en tu idioma y
    /// modernas primero) y las del candidato.
    public func coverOptions(for candidate: MetadataCandidate, language: String? = nil, title: String? = nil,
                             limit: Int = 4) async -> [URL] {
        var urls: [URL] = []
        if let key = candidate.workKey, let data = await fetcher.get(OpenLibrary.editionsURL(workKey: key)).data {
            urls = OpenLibrary.editionCovers(from: data, language: language ?? candidate.language,
                                             title: title ?? candidate.title, limit: limit)
        }
        for url in candidate.covers where !urls.contains(url) { urls.append(url) }
        return urls
    }

    /// Descarga una portada y la devuelve solo si sirve.
    public func coverData(at url: URL) async -> Data? {
        guard let data = await fetcher.get(url).data, CoverCheck.evaluate(data) != .unusable else { return nil }
        return data
    }

    /// La primera portada que sirva (que exista y no sea una miniatura). Con
    /// `language`, antes se buscan las de las ediciones modernas en ese idioma.
    public func cover(for candidate: MetadataCandidate, language: String? = nil, title: String? = nil) async -> Data? {
        let urls = await coverOptions(for: candidate, language: language, title: title)
        var fallback: Data?
        for url in urls.prefix(6) {
            guard let data = await fetcher.get(url).data else { continue }
            switch CoverCheck.evaluate(data) {
            case .good: return data
            case .small: if fallback == nil { fallback = data }
            case .unusable: continue
            }
        }
        return fallback
    }
}

/// ¿Sirve esta imagen como portada? Afinado con el sondeo: en Open Library
/// las grandes miden ~500 px de alto; algunas son miniaturas de 128 px.
public enum CoverCheck {
    public enum Verdict: Equatable { case good, small, unusable }

    /// Desde esta altura una portada se ve bien en pantalla; debajo, solo de respaldo.
    public static let goodHeight = 500

    /// La imagen «sin portada» de Google: un PNG gris de 128×170 y 1269 bytes (bajada el
    /// 10 dic 2026 de books.google.com con un id sin portada; la grande devuelve la misma).
    static let googlePlaceholderSize = 1_269
    /// Medidas de los avisos «image not available» de Google (chico, mediano y grande).
    static let googlePlaceholderSizes: [(Int, Int)] = [(128, 170), (128, 200), (575, 750)]

    public static func evaluate(_ data: Data) -> Verdict {
        guard data.count > 2_000, !isGooglePlaceholder(data) else { return .unusable }
        guard let size = ImageSize.read(data) else { return data.count > 15_000 ? .good : .small }
        let ratio = Double(size.width) / Double(size.height)
        // Una portada es vertical; algo cuadrado o apaisado es otra cosa (un logo, un aviso).
        guard size.height >= 120, ratio > 0.45, ratio < 0.9 else { return .unusable }
        return size.height >= goodHeight ? .good : .small
    }

    /// El aviso de Google: sus medidas exactas y un archivo pequeño (una imagen lisa
    /// comprime a casi nada; una portada real de ese tamaño pesa mucho más).
    static func isGooglePlaceholder(_ data: Data) -> Bool {
        guard let size = ImageSize.read(data),
              googlePlaceholderSizes.contains(where: { $0.0 == size.width && $0.1 == size.height }) else { return false }
        if data.count == googlePlaceholderSize { return true }
        let pixels = size.width * size.height
        return data.count < max(4_000, pixels / 40)
    }
}

/// Ancho y alto de un JPEG o PNG leyendo solo la cabecera.
enum ImageSize {
    static func read(_ data: Data) -> (width: Int, height: Int)? {
        let bytes = [UInt8](data.prefix(64 * 1024))
        if bytes.count > 24, bytes.starts(with: [0x89, 0x50, 0x4E, 0x47]) {
            let width = Int(bytes[16]) << 24 | Int(bytes[17]) << 16 | Int(bytes[18]) << 8 | Int(bytes[19])
            let height = Int(bytes[20]) << 24 | Int(bytes[21]) << 16 | Int(bytes[22]) << 8 | Int(bytes[23])
            return (width, height)
        }
        guard bytes.count > 4, bytes[0] == 0xFF, bytes[1] == 0xD8 else { return nil }
        var index = 2
        while index + 9 < bytes.count {
            guard bytes[index] == 0xFF else { index += 1; continue }
            let marker = bytes[index + 1]
            let length = Int(bytes[index + 2]) << 8 | Int(bytes[index + 3])
            // SOF0–SOF15 salvo DHT (C4), JPG (C8) y DAC (CC): ahí vienen las medidas.
            if (0xC0...0xCF).contains(marker), ![0xC4, 0xC8, 0xCC].contains(marker) {
                let height = Int(bytes[index + 5]) << 8 | Int(bytes[index + 6])
                let width = Int(bytes[index + 7]) << 8 | Int(bytes[index + 8])
                return (width, height)
            }
            index += 2 + max(length, 0)
        }
        return nil
    }
}
