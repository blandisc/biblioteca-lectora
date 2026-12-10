import Foundation

/// Lo que cada libro recuerda en este aparato, fuera del registro (`UserDefaults`): la vista del
/// cómic, sus marcas, cómo se ve el PDF, cómo se abre y lo que buscaste. Las llaves son
/// `<prefijo><uuid del libro>`. Antes nunca se quitaban (AU-3, 9 dic 2026): con años de libros
/// borrados se juntaban miles.
public enum BookPreferences {
    public static let prefixes = ["comicView.", "comicMarks.", "pdfLayout.", "pdfPaper.", "pdfReadMode.", "reader.searches."]

    /// Las llaves de ese libro.
    public static func keys(for book: UUID) -> [String] {
        prefixes.map { $0 + book.uuidString }
    }

    /// De `keys`, las de libros que ya se borraron para siempre (`forgotten`). Solo las que
    /// terminan en un uuid: un cómic sin libro usa el nombre de su archivo y no se toca.
    public static func stale(in keys: some Sequence<String>, forgotten: (UUID) -> Bool) -> [String] {
        keys.filter { key in
            guard let prefix = prefixes.first(where: { key.hasPrefix($0) }),
                  let id = UUID(uuidString: String(key.dropFirst(prefix.count))) else { return false }
            return forgotten(id)
        }
    }

    /// Quita las de un libro (al borrarlo para siempre).
    public static func forget(_ book: UUID, in defaults: UserDefaults = .standard) {
        for key in keys(for: book) { defaults.removeObject(forKey: key) }
    }

    /// Quita las de todos los libros borrados para siempre. Devuelve cuántas quitó.
    @discardableResult
    public static func sweep(_ defaults: UserDefaults = .standard, forgotten: (UUID) -> Bool) -> Int {
        let stale = stale(in: defaults.dictionaryRepresentation().keys, forgotten: forgotten)
        for key in stale { defaults.removeObject(forKey: key) }
        return stale.count
    }
}
