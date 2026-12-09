import Foundation

/// Una fuente donde se buscan libros.
public protocol BookSearching: Sendable {
    var source: BookOffer.Source { get }
    func search(_ query: String) async throws -> [BookOffer]
}

/// Busca en todas las fuentes a la vez y junta lo que respondan.
///
/// Si una fuente falla, las demás siguen: el resultado trae lo que sí llegó y, aparte, qué fuentes no respondieron para
/// decirlo en palabras (nunca una pantalla vacía sin explicación).
public struct BookFinder: Sendable {
    public struct Outcome: Sendable {
        public var offers: [BookOffer]
        /// Fuentes que no respondieron, con su razón.
        public var failures: [(source: BookOffer.Source, error: AcquireError)]

        /// «Project Gutenberg no respondió. Intenta de nuevo en un rato.», una línea por fuente.
        public var failureLines: [String] { failures.map { $0.error.errorDescription ?? "" } }
    }

    public let sources: [any BookSearching]

    public init(sources: [any BookSearching]) { self.sources = sources }

    /// Una búsqueda de menos de 2 letras no se manda: las fuentes devolverían miles de libros que no piden nada.
    public static func isSearchable(_ query: String) -> Bool {
        query.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2
    }

    public func search(_ query: String) async -> Outcome {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Self.isSearchable(text) else { return Outcome(offers: [], failures: []) }
        let results = await withTaskGroup(of: (Int, BookOffer.Source, Result<[BookOffer], Error>).self) { group in
            for (index, source) in sources.enumerated() {
                group.addTask {
                    do { return (index, source.source, .success(try await source.search(text))) }
                    catch { return (index, source.source, .failure(error)) }
                }
            }
            var all: [(Int, BookOffer.Source, Result<[BookOffer], Error>)] = []
            for await item in group { all.append(item) }
            return all.sorted { $0.0 < $1.0 }
        }
        var lists: [[BookOffer]] = []
        var failures: [(source: BookOffer.Source, error: AcquireError)] = []
        for (_, source, result) in results {
            switch result {
            case .success(let offers): lists.append(offers)
            case .failure(let error): failures.append((source, Self.words(for: error, source: source)))
            }
        }
        return Outcome(offers: Self.interleave(lists), failures: failures)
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
