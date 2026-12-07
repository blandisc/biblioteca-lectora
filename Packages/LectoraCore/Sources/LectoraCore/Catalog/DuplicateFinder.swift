import Foundation

/// Duplicados en toda la biblioteca (CB-3), como el complemento Find Duplicates de Calibre:
/// el mismo título (sin subtítulo ni artículo) con un autor parecido, o el mismo ISBN.
public enum DuplicateFinder {
    /// Una pareja que dijiste que no es el mismo libro: no se vuelve a proponer.
    public struct Pair: Hashable, Codable, Sendable {
        public let first: UUID
        public let second: UUID

        public init(_ a: UUID, _ b: UUID) {
            (first, second) = a.uuidString < b.uuidString ? (a, b) : (b, a)
        }
    }

    /// El título para comparar: sin acentos, sin subtítulo («: …», « (…)»), sin artículo inicial.
    public static func titleKey(_ title: String) -> String {
        var base = title
        for mark in [":", " (", " - ", " — ", "["] {
            if let range = base.range(of: mark), range.lowerBound > base.startIndex { base = String(base[..<range.lowerBound]) }
        }
        var words = CatalogRename.words(base)
        if words.count > 1, ["el", "la", "los", "las", "un", "una", "the", "a", "an"].contains(words[0]) {
            words.removeFirst()
        }
        return words.joined(separator: " ")
    }

    /// Los grupos de posibles duplicados (dos o más libros), sin las parejas descartadas.
    /// Cada título se pliega una vez y una pareja descartada se busca solo entre los vecinos del
    /// grupo, no recorriendo todas las descartadas en cada unión (revisión de rendimiento, 7 dic 2026).
    public static func groups(_ books: [Book], dismissed: Set<Pair> = []) -> [[Book]] {
        var parent = Dictionary(books.map { ($0.id, $0.id) }, uniquingKeysWith: { first, _ in first })
        var members = Dictionary(books.map { ($0.id, [$0.id]) }, uniquingKeysWith: { first, _ in first })
        var apart: [UUID: [UUID]] = [:]
        for pair in dismissed {
            apart[pair.first, default: []].append(pair.second)
            apart[pair.second, default: []].append(pair.first)
        }
        func root(_ id: UUID) -> UUID {
            var id = id
            while let up = parent[id], up != id { id = up }
            return id
        }
        // Un grupo nunca junta una pareja descartada, aunque un tercero se parezca a los dos.
        func join(_ a: Book, _ b: Book) {
            let (left, right) = (root(a.id), root(b.id))
            guard left != right else { return }
            let (small, big) = (members[left]?.count ?? 0) <= (members[right]?.count ?? 0) ? (left, right) : (right, left)
            for id in members[small] ?? [] {
                if apart[id]?.contains(where: { root($0) == big }) == true { return }
            }
            parent[small] = big
            members[big, default: []] += members[small] ?? []
            members[small] = nil
        }
        let titled = books.map { (book: $0, key: titleKey($0.title)) }.filter { !$0.key.isEmpty }
        let byTitle = Dictionary(grouping: titled, by: \.key).mapValues { $0.map(\.book) }
        for bucket in byTitle.values where bucket.count > 1 {
            for (i, a) in bucket.enumerated() {
                for b in bucket[(i + 1)...] where sameAuthors(a, b) && sameVolume(a, b) { join(a, b) }
            }
        }
        let byISBN = Dictionary(grouping: books.filter { $0.identifiers["isbn"] != nil }) { ISBN.normalized($0.identifiers["isbn"] ?? "") ?? "" }
        for (isbn, bucket) in byISBN where !isbn.isEmpty && bucket.count > 1 {
            for (i, a) in bucket.enumerated() {
                for b in bucket[(i + 1)...] { join(a, b) }
            }
        }
        return Dictionary(grouping: books) { root($0.id) }.values
            .filter { $0.count > 1 }
            .map { $0.sorted { ($0.addedAt ?? .distantPast) < ($1.addedAt ?? .distantPast) } }
            .sorted { $0[0].title.localizedStandardCompare($1[0].title) == .orderedAscending }
    }

    /// Otro tomo de la misma serie no es un duplicado: «Dune» y «Dune: tomo diez», o dos libros
    /// con distinto número en la serie.
    static func sameVolume(_ a: Book, _ b: Book) -> Bool {
        if let x = a.seriesIndex, let y = b.seriesIndex, x != y { return false }
        return TextMatch.titleFit(a.title, b.title) != .otherVolume
    }

    /// Algún autor en común (o parecido), o uno de los dos sin autor.
    static func sameAuthors(_ a: Book, _ b: Book) -> Bool {
        guard !a.authors.isEmpty, !b.authors.isEmpty else { return true }
        return a.authors.contains { x in
            b.authors.contains { y in
                CatalogRename.key(x) == CatalogRename.key(y) || CatalogRename.sameName(CatalogRename.words(x), CatalogRename.words(y))
                    || surname(x) == surname(y)
            }
        }
    }

    /// El apellido para comparar: lo que va antes de la coma («Cortázar, Julio») o la última palabra.
    static func surname(_ name: String) -> String {
        if let comma = name.firstIndex(of: ",") { return CatalogRename.key(String(name[..<comma])) }
        return CatalogRename.words(name).last ?? ""
    }

    /// Cuál conviene conservar: el que tiene más subrayados y avance; luego EPUB; luego el más antiguo.
    public static func preferred(_ group: [Book], highlights: [UUID: Int]) -> UUID? {
        group.max { a, b in
            let rank = { (book: Book) -> (Int, Int, Int, Double) in
                (highlights[book.id] ?? 0,
                 book.readingStatus == .toRead ? 0 : 1,
                 book.formats.first == "EPUB" ? 1 : 0,
                 -(book.addedAt?.timeIntervalSince1970 ?? 0))
            }
            return rank(a) < rank(b)
        }?.id
    }

    /// Los datos del que se queda, completados con los de los otros: lo que le falta, todas
    /// las etiquetas e identificadores, y el estado de lectura más avanzado.
    /// Después de juntar: la carpeta del otro libro solo se tira si ya no queda nada suyo más
    /// que portada y metadata.opf (auditoría 1). Un archivo que no se movió, también uno que
    /// sigue en iCloud sin bajar (`.Rayuela.pdf.icloud`), deja la carpeta donde está.
    public static func canDiscardFolder(containing names: [String]) -> Bool {
        let disposable: Set<String> = [CalibreLayout.coverFileName, CalibreLayout.opfFileName, ".DS_Store"]
        return names.allSatisfy { disposable.contains(CloudFile.realName(ofPlaceholder: $0) ?? $0) }
    }

    public static func merged(keep: Book, with others: [Book]) -> Book {
        var book = keep
        for other in others {
            if book.authors.isEmpty { book.authors = other.authors }
            if book.series == nil { book.series = other.series; book.seriesIndex = other.seriesIndex }
            if book.language == nil { book.language = other.language }
            if (book.publisher ?? "").isEmpty { book.publisher = other.publisher }
            if (book.published ?? "").isEmpty { book.published = other.published }
            if (book.summary ?? "").isEmpty { book.summary = other.summary }
            if book.rating == nil { book.rating = other.rating }
            for tag in other.tags where !book.tags.contains(where: { CatalogRename.key($0) == CatalogRename.key(tag) }) {
                book.tags.append(tag)
            }
            book.identifiers.merge(other.identifiers) { mine, _ in mine }
            if progress(other.readingStatus) > progress(book.readingStatus) { book.readingStatus = other.readingStatus }
            if let added = other.addedAt, added < (book.addedAt ?? .distantFuture) { book.addedAt = added }
            // Sus archivos ya son de este libro: importarlos otra vez no lo duplica (M4).
            for hash in [other.fileHash].compactMap({ $0 }) + other.extraHashes
            where hash != book.fileHash && !book.extraHashes.contains(hash) {
                book.extraHashes.append(hash)
            }
        }
        return book
    }

    /// Los libros que terminaron en `id`, también por cadenas (X se juntó en Y y luego Y en Z:
    /// los subrayados de X son de Z). `table`: libro que se quedó → los que se juntaron en él.
    /// Un ciclo (dos dispositivos juntando al revés) no se repite sin fin y nunca incluye a `id`.
    public static func absorbed(into id: UUID, table: [UUID: [UUID]]) -> [UUID] {
        var seen: Set<UUID> = [id], result: [UUID] = [], queue = table[id] ?? []
        while let next = queue.first {
            queue.removeFirst()
            guard seen.insert(next).inserted else { continue }
            result.append(next)
            queue.append(contentsOf: table[next] ?? [])
        }
        return result
    }

    /// Dónde vas en un libro, para juntar duplicados: el avance y cuándo lo guardaste.
    public struct Spot: Equatable, Sendable {
        public var fraction: Double
        public var updatedAt: Date?
        public init(fraction: Double, updatedAt: Date?) {
            self.fraction = fraction
            self.updatedAt = updatedAt
        }
    }

    /// Al juntar, la posición que se queda: la más avanzada (si empataste, la más reciente).
    /// Devuelve su lugar en `spots` (el primero es el libro que se queda), o nil si no hay.
    public static func furthest(_ spots: [Spot?]) -> Int? {
        let known = spots.enumerated().compactMap { index, spot in spot.map { (index, $0) } }
        return known.max { a, b in
            if a.1.fraction != b.1.fraction { return a.1.fraction < b.1.fraction }
            return (a.1.updatedAt ?? .distantPast) < (b.1.updatedAt ?? .distantPast)
        }?.0
    }

    static func progress(_ status: ReadingStatus) -> Int {
        switch status {
        case .toRead: 0
        case .abandoned: 1
        case .reading: 2
        case .finished: 3
        }
    }
}
