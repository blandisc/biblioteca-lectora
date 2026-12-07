import Foundation

/// «Borrados recientemente» (B2, 7 dic 2026), como en Fotos: borrar un libro no lo tira. Sale
/// de la biblioteca en todos tus aparatos y su carpeta se guarda en `.lectora/borrados/<id>/`,
/// dentro del Gabinete, así que viaja por iCloud como todo lo demás. Durante 30 días lo puedes
/// recuperar (en cualquier aparato, y vuelve en todos) o borrar para siempre; pasado ese tiempo
/// se vacía solo. Solo entonces se escribe la lápida, que es final.
public enum RecentlyDeleted {
    /// Cuántos días se guarda un libro borrado.
    public static let keepDays = 30
    /// La carpeta de los borrados, dentro de la biblioteca.
    public static let folderName = ".lectora/borrados"

    /// Dónde se guarda la carpeta de un libro borrado.
    public static func folder(for id: UUID, in library: URL) -> URL {
        library.appendingPathComponent(folderName, isDirectory: true)
            .appendingPathComponent(id.uuidString, isDirectory: true)
    }

    /// Mandarlo a «Borrados recientemente».
    public static func trashing(_ id: UUID, at date: Date, clock: HybridLogicalClock) -> Change {
        Change(hlc: clock.tick(), entity: .book, entityID: id, field: Change.trashedField,
               value: .number(date.timeIntervalSince1970))
    }

    /// Recuperarlo: vuelve a estar vivo en todos tus aparatos (gana si es más reciente).
    public static func restoring(_ id: UUID, clock: HybridLogicalClock) -> Change {
        Change(hlc: clock.tick(), entity: .book, entityID: id, field: Change.trashedField, value: .null)
    }

    /// Cuándo se vacía solo.
    public static func purgeDate(trashedAt: Date, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: keepDays, to: trashedAt) ?? trashedAt.addingTimeInterval(Double(keepDays) * 86_400)
    }

    /// ¿Ya pasaron los 30 días?
    public static func isExpired(trashedAt: Date, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        now >= purgeDate(trashedAt: trashedAt, calendar: calendar)
    }

    /// Cuántos días le quedan (al menos 1 mientras siga ahí), como lo dice Fotos.
    public static func daysLeft(trashedAt: Date, now: Date = Date(), calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: now)
        let end = calendar.startOfDay(for: purgeDate(trashedAt: trashedAt, calendar: calendar))
        return max(1, calendar.dateComponents([.day], from: start, to: end).day ?? 1)
    }

    /// Los libros que ya pasaron sus 30 días y hay que borrar para siempre.
    public static func expired(in state: LibraryState, now: Date = Date(), calendar: Calendar = .current) -> [UUID] {
        state.trashedIDs(of: .book).filter { id in
            state.trashedAt(.book, id: id).map { isExpired(trashedAt: $0, now: now, calendar: calendar) } ?? false
        }
    }

    /// Un libro en «Borrados recientemente».
    public struct Entry: Identifiable, Equatable, Sendable {
        public var book: Book
        public var trashedAt: Date
        public var id: UUID { book.id }
    }

    /// Los libros en «Borrados recientemente», el más reciente primero.
    public static func books(in state: LibraryState) -> [Entry] {
        state.trashedIDs(of: .book).compactMap { id -> Entry? in
            guard let date = state.trashedAt(.book, id: id),
                  let book = state.fields(of: .book, id: id).flatMap({ Book(id: id, fields: $0) }) else { return nil }
            return Entry(book: book, trashedAt: date)
        }
        .sorted { $0.trashedAt > $1.trashedAt }
    }
}

/// Lo que pasó al hacer algo con varios libros (borrar cinco): cuántos se hicieron y cuáles no,
/// con su nombre. Nada se detiene en el primero que falla (P1).
public struct BatchOutcome: Equatable, Sendable {
    public var done: Int = 0
    public var failed: [String] = []

    public init(done: Int = 0, failed: [String] = []) {
        self.done = done
        self.failed = failed
    }

    public var total: Int { done + failed.count }

    /// «Borré 4 de 5; no pude con «Rayuela».» (nil si todo salió). En primera persona (regla 7).
    public func failureText(verb: String) -> String? {
        guard !failed.isEmpty else { return nil }
        let names = failed.map { "«\($0.isolated)»" }
        let list = names.count == 1 ? names[0] : names.dropLast().joined(separator: ", ") + " ni " + names[names.count - 1]
        return "\(verb) \(done) de \(total); no pude con \(list)."
    }
}
