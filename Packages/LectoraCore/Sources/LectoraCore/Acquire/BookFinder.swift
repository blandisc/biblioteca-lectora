import Foundation

/// Una página de resultados de una fuente.
public struct SearchPage: Sendable {
    public var offers: [BookOffer]
    /// Cuántos dice la fuente que hay en total, si lo dice.
    public var total: Int?
    public var hasMore: Bool

    public init(offers: [BookOffer], total: Int? = nil, hasMore: Bool = false) {
        self.offers = offers; self.total = total; self.hasMore = hasMore
    }
}

/// Una fuente donde se buscan libros.
public protocol BookSearching: Sendable {
    var source: BookOffer.Source { get }
    /// Lo que filtra ella misma; lo demás lo filtra `BookFinder` sobre lo que llega.
    var filterSupport: FilterSupport { get }
    func search(_ query: String) async throws -> [BookOffer]
    func search(_ query: String, filters: SearchFilters, page: Int) async throws -> SearchPage
}

public extension BookSearching {
    var filterSupport: FilterSupport { [] }

    /// Una fuente que no pagina ni filtra: una sola página, con todo lo que trae.
    func search(_ query: String, filters: SearchFilters, page: Int) async throws -> SearchPage {
        guard page == 1 else { return SearchPage(offers: []) }
        let offers = try await search(query)
        return SearchPage(offers: offers, total: offers.count)
    }
}

/// El mismo libro tal como lo ofrecen varias fuentes: una fila con la mejor edición y, debajo, las demás.
public struct OfferGroup: Identifiable, Sendable {
    /// La que se baja al tocar «Añadir»: la libre antes que la no autorizada, y entre iguales la más ligera.
    public let best: BookOffer
    public let editions: [BookOffer]
    public var id: String { best.id }
    public var others: [BookOffer] { editions.filter { $0.id != best.id } }

    public static func group(_ offers: [BookOffer]) -> [OfferGroup] {
        var order: [String] = []
        var buckets: [String: [BookOffer]] = [:]
        for offer in offers {
            // Sin autor no se puede afirmar que dos libros sean el mismo: cada uno va solo.
            let key = offer.authors.isEmpty ? "solo:" + offer.id : offer.editionKey
            if buckets[key] == nil { order.append(key) }
            buckets[key, default: []].append(offer)
        }
        return order.compactMap { key in
            guard let list = buckets[key], let best = list.min(by: { preference($0) < preference($1) }) else { return nil }
            return OfferGroup(best: best, editions: list)
        }
    }

    private static func preference(_ offer: BookOffer) -> (Int, Int64) {
        (offer.source.isFree ? 0 : 1, offer.sizeBytes ?? .max)
    }
}

/// Busca en todas las fuentes a la vez y junta lo que respondan.
///
/// Si una fuente falla, las demás siguen: el resultado trae lo que sí llegó y, aparte, qué fuentes no respondieron para
/// decirlo en palabras (nunca una pantalla vacía sin explicación).
public struct BookFinder: Sendable {
    public struct Outcome: Sendable {
        public var query = ""
        public var filters = SearchFilters()
        public var offers: [BookOffer]
        /// Fuentes que no respondieron, con su razón.
        public var failures: [(source: BookOffer.Source, error: AcquireError)]
        /// Cuántos dice cada fuente que hay.
        public var totals: [BookOffer.Source: Int] = [:]
        /// La próxima página de cada fuente que tiene más.
        public var next: [BookOffer.Source: Int] = [:]
        /// Lo que cada fuente contestó bien (para saber de cuáles hay punto verde).
        public var answered: Set<BookOffer.Source> = []
        /// Las fuentes que todavía no contestan: la pantalla enseña lo que ya llegó y dice en cuáles sigue buscando
        /// (13 dic 2026: antes se esperaba a la más lenta para enseñar algo).
        public var pending: Set<BookOffer.Source> = []

        /// Lo mismo, con las ediciones del mismo libro juntas (una por fuente): en la lista sale una sola fila.
        public var groups: [OfferGroup] { OfferGroup.group(offers) }

        public var hasMore: Bool { !next.isEmpty }
        public var total: Int { max(totals.values.reduce(0, +), offers.count) }
        /// Las fuentes dicen «500» cuando hay más: tope de su búsqueda.
        public var totalIsCapped: Bool { totals.values.contains { $0 >= BookFinder.cap } }

        /// «Project Gutenberg no respondió. Intenta de nuevo en un rato.», una línea por fuente.
        public var failureLines: [String] { failures.map { $0.error.errorDescription ?? "" } }
        /// Ninguna fuente contestó porque no hay internet: la pantalla dice «Sin conexión» con su «Reintentar» en vez de
        /// una lista de avisos, uno por fuente, que dicen lo mismo.
        public var isOffline: Bool {
            offers.isEmpty && !failures.isEmpty && failures.allSatisfy { failure in
                switch failure.error {
                case .offline: true
                case .diagnosed(let diagnosis): diagnosis.cause == .offline
                default: false
                }
            }
        }
        public var diagnoses: [Diagnosis] {
            failures.compactMap { if case .diagnosed(let diagnosis) = $0.error { diagnosis } else { nil } }
        }
    }

    /// Hasta aquí cuentan las fuentes sus resultados (Z-Library no pasa de 500).
    public static let cap = 500

    public let sources: [any BookSearching]

    public init(sources: [any BookSearching]) { self.sources = sources }

    /// Una búsqueda de menos de 2 letras no se manda: las fuentes devolverían miles de libros que no piden nada.
    public static func isSearchable(_ query: String) -> Bool {
        query.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2
    }

    /// `progress` recibe lo que va llegando, fuente por fuente, con `pending` diciendo cuáles faltan: los resultados
    /// salen en cuanto contesta la primera, sin esperar a la más lenta.
    public func search(_ query: String, filters: SearchFilters = SearchFilters(),
                       progress: (@Sendable (Outcome) async -> Void)? = nil) async -> Outcome {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let outcome = Outcome(query: text, filters: filters, offers: [], failures: [])
        guard Self.isSearchable(text) else { return outcome }
        let pages = Dictionary(uniqueKeysWithValues: sources.map { ($0.source, 1) })
        return await fill(outcome, pages: pages, progress: progress)
    }

    /// La página que sigue de cada fuente que tiene más, agregada al final.
    public func more(_ outcome: Outcome) async -> Outcome {
        guard outcome.hasMore else { return outcome }
        return await fill(outcome, pages: outcome.next, progress: nil)
    }

    private typealias Answer = (Int, BookOffer.Source, Int, Result<SearchPage, Error>)

    private func fill(_ base: Outcome, pages: [BookOffer.Source: Int],
                      progress: (@Sendable (Outcome) async -> Void)?) async -> Outcome {
        let query = base.query, filters = base.filters
        let wanted = sources.enumerated().filter { pages[$0.element.source] != nil }
        let waiting = Set(wanted.map(\.element.source))
        return await withTaskGroup(of: Answer.self) { group in
            for (index, searcher) in wanted {
                let page = pages[searcher.source] ?? 1
                group.addTask {
                    do { return (index, searcher.source, page, .success(try await searcher.search(query, filters: filters, page: page))) }
                    catch { return (index, searcher.source, page, .failure(error)) }
                }
            }
            var all: [Answer] = []
            for await item in group {
                all.append(item)
                if let progress, all.count < wanted.count {
                    var partial = merge(base, all)
                    partial.pending = waiting.subtracting(all.map(\.1))
                    await progress(partial)
                }
            }
            return merge(base, all)
        }
    }

    /// Junta a lo que ya había las respuestas que llegaron, en el orden de las fuentes.
    private func merge(_ base: Outcome, _ answers: [Answer]) -> Outcome {
        var outcome = base
        let query = base.query, filters = base.filters
        let results = answers.sorted { $0.0 < $1.0 }
        var lists: [[BookOffer]] = []
        for (index, source, page, result) in results {
            outcome.failures.removeAll { $0.source == source }
            outcome.next[source] = nil
            switch result {
            case .success(let fetched):
                let native = sources[index].filterSupport
                let kept = fetched.offers.map { $0.tidied() }.filter { filters.matches($0, native: native) }
                lists.append(kept)
                outcome.answered.insert(source)
                if let total = fetched.total {
                    // Si Gabinete tuvo que quitar libros (la fuente no filtra sola), cuenta solo los que pasaron.
                    outcome.totals[source] = kept.count == fetched.offers.count ? total : kept.count
                }
                if fetched.hasMore { outcome.next[source] = page + 1 }
            case .failure(let error):
                outcome.failures.append((source, Self.words(for: error, source: source)))
            }
        }
        var seen = Set(outcome.offers.map(\.id))
        let batch = Self.rank(lists, query: query, order: filters.order)
        for offer in batch where seen.insert(offer.id).inserted { outcome.offers.append(offer) }
        outcome.pending = []
        return outcome
    }

    /// Ordena lo que llegó. «Relevancia» es de verdad: el título que es justo lo que escribiste va primero, luego el que
    /// lo empieza o lo contiene entero, luego el autor; a igualdad manda el lugar que le dio su propia fuente.
    /// «Más reciente» pone primero el año más nuevo y al final lo que no dice su año.
    static func rank(_ lists: [[BookOffer]], query: String, order: SearchFilters.Order) -> [BookOffer] {
        let merged = interleave(lists)
        switch order {
        case .newest:
            return merged.enumerated().sorted { a, b in
                switch (a.element.year, b.element.year) {
                case let (x?, y?) where x != y: return x > y
                case (.some, nil): return true
                case (nil, .some): return false
                default: return a.offset < b.offset
                }
            }.map(\.element)
        case .relevance:
            return merged.enumerated().sorted { a, b in
                let x = score(a.element, query: query), y = score(b.element, query: query)
                return x != y ? x > y : a.offset < b.offset
            }.map(\.element)
        }
    }

    /// 0…100: qué tanto es este libro lo que se escribió.
    static func score(_ offer: BookOffer, query: String) -> Int {
        let wanted = Fold.text(query)
        guard !wanted.isEmpty else { return 0 }
        let title = Fold.text(offer.title)
        let words = wanted.split(separator: " ").map(String.init)
        var score = 0
        if title == wanted { score = 100 }
        else if title.hasPrefix(wanted + " ") { score = 80 }
        else if title.contains(wanted) { score = 65 }
        else if words.allSatisfy({ title.contains($0) }) { score = 50 }
        else {
            let hits = words.filter { title.contains($0) }.count
            score = 20 * hits / max(words.count, 1)
        }
        let authors = offer.authors.map(Fold.text).joined(separator: " ")
        if !authors.isEmpty {
            if authors.contains(wanted) { score = max(score, 55) }
            else if words.allSatisfy({ authors.contains($0) }) { score = max(score, 45) }
            else if words.contains(where: { authors.contains($0) }) { score += 5 }
        }
        return score
    }

    /// Una de cada fuente por turno, para que ninguna tape a las demás.
    static func interleave(_ lists: [[BookOffer]]) -> [BookOffer] {
        var out: [BookOffer] = []
        var seen = Set<String>()
        var index = 0
        while lists.contains(where: { index < $0.count }) {
            for list in lists where index < list.count {
                let offer = list[index]
                if seen.insert(offer.id).inserted { out.append(offer) }
            }
            index += 1
        }
        return out
    }

    static func words(for error: Error, source: BookOffer.Source) -> AcquireError {
        if let error = error as? AcquireError { return error }
        if let url = error as? URLError, url.code == .notConnectedToInternet || url.code == .dataNotAllowed { return .offline }
        return .sourceDown(source.title)
    }
}
