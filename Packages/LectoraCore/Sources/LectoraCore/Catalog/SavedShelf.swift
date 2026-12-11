import Foundation

/// Un estante (CB-1): una búsqueda guardada con nombre, como las bibliotecas virtuales de
/// Calibre. «Historia del Mediterráneo» = `etiqueta:historia mediterráneo`. Se llena solo con
/// los libros que cumplen, en la Mac y en el iPhone; no mueve ningún archivo.
public struct SavedShelf: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    /// Lo que se escribe en el buscador, con sus filtros (`autor:`, `serie:`, `estado:`…).
    public var query: String

    /// Su dibujo, el mismo en el iPhone y en la Mac (regla 8): en la Biblioteca del iPhone un
    /// estante se veía igual que «Por revisar» (ronda 3 del Duo, A34).
    public static let symbol = "books.vertical"

    public init(id: UUID = UUID(), name: String, query: String) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.query = query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// La etiqueta que pone un libro en el estante a mano (CO1, CG1): vive en el libro, así
    /// Calibre y tus otros aparatos también lo ven («Estante: Para el viaje»).
    public static func handTag(_ name: String) -> String { "Estante: \(name)" }
    public var handTag: String { Self.handTag(name) }

    /// Qué dice vacío: cómo se llena. Sin búsqueda (CO1), a mano desde la ficha.
    public var emptyHint: String {
        query.isEmpty ? "Elige los libros que van aquí, o ponlos desde su ficha."
            : "Se llena solo con los libros \(Self.describe(query))."
    }

    /// Por su búsqueda o porque lo pusiste a mano.
    public func contains(_ book: Book) -> Bool {
        if hasByHand(book) { return true }
        let parsed = LibraryQuery(query)
        return !parsed.isEmpty && parsed.matches(book)
    }

    /// Para contar o filtrar muchos libros: la búsqueda se lee una vez y no por libro (con 5000 libros, contar
    /// los de un estante en la barra de la Mac tomaba ~180 ms, 10 dic 2026). `key` es el `searchKey` guardado.
    public struct Matcher: Sendable {
        let tag: String
        let query: LibraryQuery
        public func contains(_ book: Book, key: String) -> Bool {
            if book.tags.contains(where: { LibraryQuery.fold($0) == tag }) { return true }
            return !query.isEmpty && query.matches(book, key: key)
        }
    }

    public var matcher: Matcher { Matcher(tag: LibraryQuery.fold(handTag), query: LibraryQuery(query)) }

    public func hasByHand(_ book: Book) -> Bool {
        let tag = LibraryQuery.fold(handTag)
        return book.tags.contains { LibraryQuery.fold($0) == tag }
    }

    /// El estante que ya guarda esta búsqueda, si hay (auditoría 8: «Guardar estos libros como
    /// estante» seguía ofrecido después de guardarlo y se podía guardar dos veces). Sin distinguir
    /// mayúsculas, acentos ni espacios de más, y en cualquier orden (auditoría 9, B6: «historia
    /// idioma:en» e «idioma:en historia» encuentran lo mismo y son el mismo estante).
    public static func saved(_ query: String, in shelves: [SavedShelf]) -> SavedShelf? {
        let key = Self.key(query)
        guard !key.isEmpty else { return nil }
        return shelves.first { Self.key($0.query) == key }
    }

    /// La búsqueda normalizada: los filtros (`campo:valor`) y las palabras, cada grupo ordenado.
    /// Las palabras que siguen a un filtro cuentan como palabras: se buscan en ese dato o en el
    /// libro, igual que una palabra suelta.
    static func key(_ query: String) -> String {
        let parsed = LibraryQuery(query)
        let filters = parsed.filters.map { "\($0.field.rawValue):\($0.value)" }.sorted()
        let words = Set(parsed.words + parsed.filters.flatMap(\.more)).sorted()
        return (filters + words).joined(separator: " ")
    }

    /// Un nombre para proponer al guardar: la búsqueda sin los nombres de los filtros
    /// («etiqueta:historia idioma:en» → «Historia · En»).
    /// El idioma con su nombre: «idioma:en» → «Inglés», no «En».
    public static func suggestedName(for query: String) -> String {
        parts(of: query).map { part in part.field == .language ? part.value : capitalized(part.value) }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    /// Lo que reúne un estante dicho en palabras, para quien no escribió la búsqueda
    /// («autor:asimov serie:fundación» → «de Asimov · serie Fundación»). En el estante se leía
    /// «AUTOR:ASIMOV SERIE:FUNDACIÓN» y se partía a media palabra con la letra grande.
    public static func describe(_ query: String) -> String {
        parts(of: query).map { part in
            let value = capitalized(part.value)
            switch part.field {
            case .author: return "de \(value)"
            case .series: return "serie \(value)"
            case .tag: return "etiqueta \(value)"
            case .language: return "en \(part.value.lowercased())"
            case .publisher: return "editorial \(value)"
            case .status: return value
            case .isbn: return "ISBN \(part.value)"
            case .title: return "título «\(part.value)»"
            case nil: return "con «\(part.value)»"
            }
        }
        .joined(separator: " · ")
    }

    /// Los filtros de la búsqueda con su valor tal como se escribió; las palabras que siguen a un
    /// filtro son de ese filtro, como en `LibraryQuery`.
    static func parts(of query: String) -> [(field: LibraryQuery.Field?, value: String)] {
        var parts: [(field: LibraryQuery.Field?, value: String)] = []
        for token in LibraryQuery.tokens(query) {
            if let colon = token.firstIndex(of: ":"), colon != token.startIndex,
               let field = LibraryQuery.names[LibraryQuery.fold(String(token[..<colon]))] {
                let value = String(token[token.index(after: colon)...])
                guard !value.isEmpty else { continue }
                parts.append((field, field == .language ? BookFields.languageName(value) : value))
            } else if let last = parts.last {
                parts[parts.count - 1].value = "\(last.value) \(token)"
            } else {
                parts.append((nil, token))
            }
        }
        return parts
    }

    private static func capitalized(_ value: String) -> String {
        value.prefix(1).uppercased() + value.dropFirst()
    }
}
