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

        public var hasMore: Bool { !next.isEmpty }
        public var total: Int { max(totals.values.reduce(0, +), offers.count) }
        /// Las fuentes dicen «500» cuando hay más: tope de su búsqueda.
        public var totalIsCapped: Bool { totals.values.contains { $0 >= BookFinder.cap } }

        /// «Project Gutenberg no respondió. Intenta de nuevo en un rato.», una línea por fuente.
        public var failureLines: [String] { failures.map { $0.error.errorDescription ?? "" } }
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

    public func search(_ query: String, filters: SearchFilters = SearchFilters()) async -> Outcome {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var outcome = Outcome(query: text, filters: filters, offers: [], failures: [])
        guard Self.isSearchable(text) else { return outcome }
        let pages = Dictionary(uniqueKeysWithValues: sources.map { ($0.source, 1) })
        await fill(&outcome, pages: pages)
        return outcome
    }

    /// La página que sigue de cada fuente que tiene más, agregada al final.
    public func more(_ outcome: Outcome) async -> Outcome {
        var outcome = outcome
        guard outcome.hasMore else { return outcome }
        await fill(&outcome, pages: outcome.next)
        return outcome
    }

    private func fill(_ outcome: inout Outcome, pages: [BookOffer.Source: Int]) async {
        let query = outcome.query, filters = outcome.filters
        let wanted = sources.enumerated().filter { pages[$0.element.source] != nil }
        let results = await withTaskGroup(of: (Int, BookOffer.Source, Int, Result<SearchPage, Error>).self) { group in
            for (index, searcher) in wanted {
                let page = pages[searcher.source] ?? 1
                group.addTask {
                    do { return (index, searcher.source, page, .success(try await searcher.search(query, filters: filters, page: page))) }
                    catch { return (index, searcher.source, page, .failure(error)) }
                }
            }
            var all: [(Int, BookOffer.Source, Int, Result<SearchPage, Error>)] = []
            for await item in group { all.append(item) }
            return all.sorted { $0.0 < $1.0 }
        }
        var lists: [[BookOffer]] = []
        for (index, source, page, result) in results {
            outcome.failures.removeAll { $0.source == source }
            outcome.next[source] = nil
            switch result {
            case .success(let fetched):
                let native = sources[index].filterSupport
                let kept = fetched.offers.filter { filters.matches($0, native: native) }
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
        for offer in Self.interleave(lists) where seen.insert(offer.id).inserted { outcome.offers.append(offer) }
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
