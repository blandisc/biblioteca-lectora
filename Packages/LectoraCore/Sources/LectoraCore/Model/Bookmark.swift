import Foundation

/// Un marcador: la cinta del lector en una página. Vive en el registro de la
/// biblioteca, así que viaja entre tus dispositivos.
public struct Bookmark: Identifiable, Hashable, Sendable {
    public var id: UUID
    public var bookID: UUID
    public var cfi: String
    /// Avance en el libro (0 a 1), para reconocer la página aunque cambie la letra.
    public var fraction: Double
    /// Las primeras palabras de la página.
    public var excerpt: String?
    public var createdAt: Date

    public init(id: UUID = UUID(), bookID: UUID, cfi: String, fraction: Double, excerpt: String?, createdAt: Date = Date()) {
        self.id = id
        self.bookID = bookID
        self.cfi = cfi
        self.fraction = fraction
        self.excerpt = excerpt
        self.createdAt = createdAt
    }

    enum Field {
        static let bookID = "book_id"
        static let cfi = "cfi"
        static let fraction = "fraction"
        static let excerpt = "excerpt"
        static let createdAt = "created_at"
    }

    public init?(id: UUID, fields: [String: JSONValue]) {
        guard let bookID = fields[Field.bookID]?.stringValue.flatMap(UUID.init(uuidString:)),
              let cfi = fields[Field.cfi]?.stringValue else { return nil }
        self.init(id: id, bookID: bookID, cfi: cfi, fraction: fields[Field.fraction]?.doubleValue ?? 0,
                  excerpt: fields[Field.excerpt]?.stringValue,
                  createdAt: Date(timeIntervalSince1970: fields[Field.createdAt]?.doubleValue ?? 0))
    }

    public func changes(clock: HybridLogicalClock) -> [Change] {
        [
            (Field.bookID, JSONValue.string(bookID.uuidString)),
            (Field.cfi, .string(cfi)),
            (Field.fraction, .number(fraction)),
            (Field.excerpt, excerpt.map(JSONValue.string) ?? .null),
            (Field.createdAt, .number(createdAt.timeIntervalSince1970)),
        ].map { Change(hlc: clock.tick(), entity: .bookmark, entityID: id, field: $0.0, value: $0.1) }
    }

    public static func deletion(id: UUID, clock: HybridLogicalClock) -> Change {
        Change(hlc: clock.tick(), entity: .bookmark, entityID: id, field: Change.deletedField, value: .bool(true))
    }

    /// «Deshacer» tras quitar un marcador: la lápida se levanta con un cambio más nuevo y los campos
    /// se escriben otra vez, así vuelve el mismo marcador, en su renglón, en todos tus aparatos.
    public func restoration(clock: HybridLogicalClock) -> [Change] {
        changes(clock: clock)
            + [Change(hlc: clock.tick(), entity: .bookmark, entityID: id, field: Change.deletedField, value: .bool(false))]
    }

    /// Un marcador que llega de otro archivo al juntar duplicados: su CFI apunta a otro libro,
    /// así que solo conserva su avance («avance:0.42») y el lector abre a esa altura.
    static let approximatePrefix = "avance:"

    public static func approximateCFI(_ fraction: Double) -> String {
        approximatePrefix + String(fraction.readingFraction ?? 0)
    }

    /// El avance de un marcador aproximado, o nil si es un CFI de verdad.
    public static func approximateFraction(_ cfi: String) -> Double? {
        guard cfi.hasPrefix(approximatePrefix) else { return nil }
        return Double(cfi.dropFirst(approximatePrefix.count))?.readingFraction
    }

    /// El mismo marcador, pasado a otro libro cuyo archivo es otro: sin su CFI.
    public func moved(to bookID: UUID) -> Bookmark {
        Bookmark(bookID: bookID, cfi: Self.approximateCFI(fraction), fraction: fraction, excerpt: excerpt, createdAt: createdAt)
    }

    // Si un marcador cae en la página visible lo decide reader.js (`setBookmarks`):
    // compara su punto con el principio y el final de la página. Comparar el
    // principio exacto o el avance falla en cuanto la página se vuelve a paginar.
}

extension LibraryState {
    /// Marcadores vivos de un libro, en el orden del libro.
    public func bookmarks(for bookID: UUID) -> [Bookmark] {
        ids(of: .bookmark)
            .compactMap { id in fields(of: .bookmark, id: id).flatMap { Bookmark(id: id, fields: $0) } }
            .filter { $0.bookID == bookID }
            .sorted { $0.fraction < $1.fraction }
    }
}

extension Bookmark {
    /// El marcador más cercano después (o antes) de `fraction`; al llegar al final da la vuelta.
    public static func next(after fraction: Double, in marks: [Bookmark], forward: Bool) -> Bookmark? {
        let sorted = marks.sorted { $0.fraction < $1.fraction }
        if forward { return sorted.first { $0.fraction > fraction } ?? sorted.first }
        return sorted.last { $0.fraction < fraction } ?? sorted.last
    }
}
