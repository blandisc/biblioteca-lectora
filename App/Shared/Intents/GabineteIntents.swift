#if os(iOS)
import AppIntents
import CoreSpotlight
import LectoraCore

// Spotlight y Siri (1 dic 2026): tus libros y tus notas aparecen en la búsqueda del iPhone, y Siri
// abre un libro, una nota o sigue donde te quedaste. Son piezas de Apple (App Intents): la app no
// arma su propio índice. Los `id` y las frases son un contrato con el sistema (atajos guardados,
// Spotlight): no se renombran.

// MARK: - Libros

/// Un libro de tu biblioteca. Su `id` es el del catálogo (`Book.id`), que no cambia entre arranques.
struct BookEntity: AppEntity, IndexedEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Libro"
    static let defaultQuery = BookQuery()

    let id: String
    @Property(title: "Título") var title: String
    @Property(title: "Autor") var author: String
    var cover: URL?

    init(_ book: ShelfBook) {
        id = book.id
        cover = book.coverImage
        title = book.title
        author = book.author
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)", subtitle: "\(author)",
                              image: cover.map { DisplayRepresentation.Image(url: $0) })
    }

    var attributeSet: CSSearchableItemAttributeSet {
        let set = defaultAttributeSet
        set.title = title
        set.contentDescription = author
        set.authorNames = [author]
        set.thumbnailURL = cover
        return set
    }
}

struct BookQuery: EntityStringQuery {
    @Dependency private var model: AppModel

    func entities(for identifiers: [BookEntity.ID]) async throws -> [BookEntity] {
        await MainActor.run { identifiers.compactMap { model.shelfBook(id: $0).map(BookEntity.init) } }
    }

    /// Lo que Siri y Atajos ofrecen sin que escribas: el que lees y los de la Mesa.
    func suggestedEntities() async throws -> [BookEntity] {
        await MainActor.run { ([model.currentBook].compactMap { $0 } + model.desk).map(BookEntity.init) }
    }

    func entities(matching string: String) async throws -> [BookEntity] {
        await MainActor.run {
            model.shelf.filter {
                $0.title.localizedStandardContains(string) || $0.author.localizedStandardContains(string)
            }.map(BookEntity.init)
        }
    }

}

/// Abre un libro en el lector (lo usan Spotlight, Siri y Atajos).
struct OpenBookIntent: OpenIntent {
    static let title: LocalizedStringResource = "Abrir libro"
    static let description = IntentDescription("Abre un libro de tu biblioteca donde lo dejaste.")
    static let supportedModes: IntentModes = .foreground(.immediate)

    @Parameter(title: "Libro") var target: BookEntity
    @Dependency private var model: AppModel

    @MainActor
    func perform() async throws -> some IntentResult {
        guard let book = model.shelfBook(id: target.id), model.open(book) else {
            throw GabineteIntentError.notOnThisDevice(target.title)
        }
        return .result()
    }
}

/// «Seguir leyendo»: el último libro que abriste, donde lo dejaste.
struct ContinueReadingIntent: AppIntent {
    static let title: LocalizedStringResource = "Seguir leyendo" // ds-exception: nombre fijo para Siri
    static let description = IntentDescription("Abre el último libro que leías, donde lo dejaste.")
    static let supportedModes: IntentModes = .foreground(.immediate)

    @Dependency private var model: AppModel

    @MainActor
    func perform() async throws -> some IntentResult {
        guard let book = model.currentBook else { throw GabineteIntentError.noBooks }
        guard model.open(book, fromCover: true) else { throw GabineteIntentError.notOnThisDevice(book.title) }
        return .result()
    }
}

// MARK: - Notas

/// Una nota del Cuaderno. Su `id` es el nombre de su archivo: Gabinete nunca lo cambia por su cuenta.
struct NoteEntity: AppEntity, IndexedEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Nota"
    static let defaultQuery = NoteQuery()

    let id: String
    @Property(title: "Título") var title: String
    var preview: String

    init(_ note: Note) {
        id = note.fileName
        preview = note.preview
        title = note.title
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)", subtitle: "\(preview)")
    }

    var attributeSet: CSSearchableItemAttributeSet {
        let set = defaultAttributeSet
        set.title = title
        set.contentDescription = preview
        return set
    }
}

struct NoteQuery: EntityStringQuery {
    @Dependency private var model: AppModel

    func entities(for identifiers: [NoteEntity.ID]) async throws -> [NoteEntity] {
        await MainActor.run { identifiers.compactMap { model.notes.note(fileName: $0).map(NoteEntity.init) } }
    }

    func suggestedEntities() async throws -> [NoteEntity] {
        await MainActor.run { model.notes.notes.prefix(Theme.Lists.desk).map(NoteEntity.init) }
    }

    func entities(matching string: String) async throws -> [NoteEntity] {
        await MainActor.run {
            model.notes.notes.filter { $0.title.localizedStandardContains(string) }.map(NoteEntity.init)
        }
    }

}

/// Abre una nota en el Cuaderno.
struct OpenNoteIntent: OpenIntent {
    static let title: LocalizedStringResource = "Abrir nota"
    static let description = IntentDescription("Abre una nota de tu Cuaderno.")
    static let supportedModes: IntentModes = .foreground(.immediate)

    @Parameter(title: "Nota") var target: NoteEntity
    @Dependency private var model: AppModel

    @MainActor
    func perform() async throws -> some IntentResult {
        model.requestNote(target.id)
        return .result()
    }
}

// MARK: - Siri

struct GabineteShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: ContinueReadingIntent(), phrases: [
            "Seguir leyendo en \(.applicationName)",
            "Sigue leyendo en \(.applicationName)",
            "Abre mi libro en \(.applicationName)",
        ], shortTitle: "Seguir leyendo", systemImageName: "book") // ds-exception: nombre fijo para Siri
        AppShortcut(intent: OpenBookIntent(), phrases: [
            "Abre \(\.$target) en \(.applicationName)",
            "Leer \(\.$target) en \(.applicationName)",
        ], shortTitle: "Abrir libro", systemImageName: "books.vertical")
        AppShortcut(intent: OpenNoteIntent(), phrases: [
            "Abre la nota \(\.$target) en \(.applicationName)",
        ], shortTitle: "Abrir nota", systemImageName: "note.text")
    }
}

enum GabineteIntentError: Error, CustomLocalizedStringResourceConvertible {
    case noBooks
    case notOnThisDevice(String)

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .noBooks: "Todavía no tienes libros en Gabinete."
        case .notOnThisDevice(let title): "\(DeviceKind.current.here) todavía no está «\(title.isolated)»."
        }
    }
}

// MARK: - El índice

/// Mantiene Spotlight al día con tu biblioteca y tus notas: cada cambio vuelve a escribir lo que hay
/// y borra lo que ya no está.
@MainActor
enum SpotlightIndex {
    static func register(_ model: AppModel) {
        AppDependencyManager.shared.add(dependency: model)
    }

    /// Solo manda lo que cambió desde la última vez (`IndexDiff`): con 5000 libros, borrar e indexar todo en cada
    /// arranque se llevaba casi un segundo de trabajo cada vez. La primera vez (sin memoria) se rehace entero.
    static func update(books: [ShelfBook], notes: [Note]) {
        let books = books.filter { $0.bookID != nil }.map(BookEntity.init)
        let notes = notes.map(NoteEntity.init)
        Task.detached(priority: .utility) {
            var current: [String: UInt64] = [:]
            for book in books { current["b:" + book.id] = IndexDiff.fingerprint([book.title, book.author, book.cover?.path ?? ""]) }
            for note in notes { current["n:" + note.id] = IndexDiff.fingerprint([note.title, note.preview]) }
            let old = Memory.load()
            let index = CSSearchableIndex.default()
            if old == nil {
                try? await index.deleteAppEntities(ofType: BookEntity.self)
                try? await index.deleteAppEntities(ofType: NoteEntity.self)
            }
            let plan = IndexDiff.plan(old: old ?? [:], new: current)
            guard !plan.changed.isEmpty || !plan.removed.isEmpty else { return }
            let gone = { (prefix: String) in plan.removed.filter { $0.hasPrefix(prefix) }.map { String($0.dropFirst(2)) } }
            if !gone("b:").isEmpty { try? await index.deleteAppEntities(identifiedBy: gone("b:"), ofType: BookEntity.self) }
            if !gone("n:").isEmpty { try? await index.deleteAppEntities(identifiedBy: gone("n:"), ofType: NoteEntity.self) }
            let newBooks = books.filter { plan.changed.contains("b:" + $0.id) }
            let newNotes = notes.filter { plan.changed.contains("n:" + $0.id) }
            if !newBooks.isEmpty { try? await index.indexAppEntities(newBooks) }
            if !newNotes.isEmpty { try? await index.indexAppEntities(newNotes) }
            Memory.save(current)
            // Las frases con un libro o una nota («Abre Rayuela en Gabinete») se arman con lo que hay.
            GabineteShortcuts.updateAppShortcutParameters()
        }
    }

    /// Lo último que se mandó a Spotlight, por huella, en Caches (si iOS lo borra, se rehace entero).
    private enum Memory {
        static var file: URL? {
            FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("spotlight.json")
        }

        static func load() -> [String: UInt64]? {
            guard let file, let data = try? Data(contentsOf: file) else { return nil }
            return try? JSONDecoder().decode([String: UInt64].self, from: data)
        }

        static func save(_ memory: [String: UInt64]) {
            guard let spotlightCache = file, let data = try? JSONEncoder().encode(memory) else { return }
            try? data.write(to: spotlightCache, options: .atomic)
        }
    }
}

// MARK: - Cuando iOS pide rehacer el índice (iOS 27)

// `IndexedEntityQuery` es del SDK de iOS 27: la máquina de GitHub aún trae Xcode 26 y ahí solo se
// comprueba que compile. Sin esto, el índice igual se rehace con cada cambio (`SpotlightIndex`).
#if compiler(>=6.4)
extension BookQuery: IndexedEntityQuery {
    func reindexEntities(for identifiers: [BookEntity.ID], indexDescription: CSSearchableIndexDescription) async throws {
        try await CSSearchableIndex.default().indexAppEntities(entities(for: identifiers))
    }

    func reindexAllEntities(indexDescription: CSSearchableIndexDescription) async throws {
        let all = await MainActor.run { model.shelf.filter { $0.bookID != nil }.map(BookEntity.init) }
        try await CSSearchableIndex.default().indexAppEntities(all)
    }
}

extension NoteQuery: IndexedEntityQuery {
    func reindexEntities(for identifiers: [NoteEntity.ID], indexDescription: CSSearchableIndexDescription) async throws {
        try await CSSearchableIndex.default().indexAppEntities(entities(for: identifiers))
    }

    func reindexAllEntities(indexDescription: CSSearchableIndexDescription) async throws {
        let all = await MainActor.run { model.notes.notes.map(NoteEntity.init) }
        try await CSSearchableIndex.default().indexAppEntities(all)
    }
}
#endif
#endif
