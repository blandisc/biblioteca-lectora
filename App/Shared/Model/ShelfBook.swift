import SwiftUI
import LectoraCore

/// Libro tal como lo muestra la interfaz, a partir de un `Book` del catálogo.
struct ShelfBook: Identifiable, Hashable {
    /// Estable para los libros importados (la ruta del archivo); aleatorio en los de ejemplo.
    var id = UUID().uuidString
    var title: String
    var author: String
    /// 0...1
    var progress: Double
    var addedDaysAgo: Int
    var inCloudOnly: Bool
    /// Lo que pesa el libro si sigue en la nube (AL1: «☁︎ 47 MB» en la portada).
    var cloudSize: Int64? = nil
    /// Vive en iCloud (se puede bajar o quitar de este aparato). Se mira al armar la lista, no al dibujar.
    var inCloud = false
    var cover: CoverStyle
    /// Archivo local, si el libro está en este dispositivo.
    var file: URL? = nil
    /// Línea de estado de la tarjeta de inicio («Cap. VII · 12 min para terminarlo»).
    var note: String? = nil
    /// Libros de la serie, si este libro la representa en la biblioteca.
    var seriesCount: Int? = nil
    /// La última frase que leíste, para «Donde lo dejaste».
    var lastSentence: String? = nil
    /// Libro del catálogo, si es real.
    var bookID: UUID? = nil
    /// `cover.jpg` del libro, si tiene.
    var coverImage: URL? = nil
    /// El catálogo llegó antes que la portada o su marcador de iCloud.
    var pendingCover: URL? = nil
    var series: String? = nil
    var seriesIndex: Double? = nil
    var addedAt: Date? = nil
    /// Primer autor como «Apellido, Nombre», para ordenar.
    var authorSort: String = ""
    /// Título sin artículo inicial, para ordenar y para el índice A–Z.
    var sortTitle: String = ""
    /// Última vez que lo abriste.
    var lastReadAt: Date? = nil
    /// En qué va: lo marcado a mano o, si no, el avance (igual que en la Mac).
    var state: ReadingState = .toRead
    /// Parece estar dos veces en tu biblioteca (`DuplicateFinder`, como en la Mac): lleva su marca (UX-2d).
    var possibleDuplicate = false
    /// Idioma tal como viene del libro y año de publicación: para las repisas de Explorar (EX-B).
    var language: String? = nil
    /// Sus géneros, sin los estantes a mano: para filtrar la Biblioteca por género.
    var genres: [String] = []
    var year: Int? = nil
    var authors: [String] = []
    var savedForLater = false
    var discoverySummary = ""

    var isReading: Bool { progress > 0 && progress < 1 }
    var isFinished: Bool { progress >= 1 }
    /// Lo más que avanza un libro que no está terminado.
    static let notFinishedCap = 0.99
    var isNew: Bool { addedDaysAgo < 7 && progress == 0 }

    /// Lo que el motor de Explorar necesita de este libro.
    var discoveryItem: Discovery.Item {
        Discovery.Item(id: id, title: title, authors: authors.isEmpty ? [author] : authors, language: language, year: year,
                       series: series, seriesIndex: seriesIndex,
                       unopened: progress == 0 && lastReadAt == nil && state == .toRead, finished: state == .finished || isFinished)
    }

    /// Línea corta bajo la portada: «43 % · Cervantes», «Nuevo · Kahneman»…
    /// Lo que se dice cuando el libro no trae autor. La portada dibujada no lo pinta: «AUTOR…» cortado era ruido.
    static let unknownAuthor = "Autor desconocido"

    var caption: String {
        if isReading {
            let percent = progress.percentNumber == 100 ? "Más del 99 %" : progress.percentText
            return "\(percent) · \(author.isolated)"
        }
        if isFinished { return "Leído · \(author.isolated)" }
        if isNew { return "Nuevo · \(author.isolated)" }
        return author
    }
}

extension CoverStyle {
    /// Portada tipográfica para libros sin imagen: color fijo según el título.
    static func generated(for title: String) -> CoverStyle {
        // Doce tonos de cubierta bien separados entre sí (cálidos, fríos, claros y oscuros).
        let palette: [(UInt32, UInt32)] = [
            (0x2A2927, 0xEDEAE2), (0x3E4A6B, 0xEEF0F6), (0xC98B4E, 0x2B1A0E),
            (0x2F5D50, 0xF1EBDD), (0xE4C887, 0x2E2010), (0x5A2E2A, 0xF3E6D8), // ds-exception: portadas generadas
            (0xD9D2C3, 0x1C1B19), (0x6B4E7A, 0xF1EAF4), (0x1F2A44, 0xE9DFC9),
            (0xB8C4B0, 0x1E261C), (0x9A3B2E, 0xF7E8E0), (0x4F6D7A, 0xEEF3F5), // ds-exception: portadas generadas
        ]
        // FNV-1a: títulos parecidos caen en colores distintos.
        var hash: UInt32 = 2_166_136_261
        for scalar in title.unicodeScalars { hash = (hash ^ scalar.value) &* 16_777_619 }
        let index = Int(hash % UInt32(palette.count))
        return CoverStyle(background: Color(hex: palette[index].0), foreground: Color(hex: palette[index].1)) // ds-exception: portadas generadas
    }
}

extension ShelfBook {
    /// Libro de la biblioteca real.
    @MainActor
    /// `facts`: lo que ya se sabe de sus archivos, leído fuera del hilo de la pantalla
    /// (`AppModel.fileFacts`), o `.unknown`. Siempre hay que darlos: leerlos aquí, uno por uno, trababa la app.
    init(book: Book, library: LibraryStore, seriesCount: Int? = nil, facts: FileFacts) {
        let position = library.position(for: book.id)
        let progress = book.readingStatus == .finished ? 1 : (position?.fraction ?? 0)
        let file = library.readingURL(for: book)
        let days = book.addedAt.flatMap { (Date().timeIntervalSince($0) / 86_400).safeInt } ?? 999
        self.init(
            id: book.id.uuidString,
            title: book.title,
            author: book.authors.isEmpty ? ShelfBook.unknownAuthor : BookFields.authorsText(book.authors),
            progress: progress,
            addedDaysAgo: days,
            // En iCloud Drive con «Optimizar almacenamiento», el libro puede no estar bajado.
            inCloudOnly: facts.cloudOnly,
            cover: .generated(for: book.title),
            file: file,
            note: book.series.map { series in
                book.seriesIndex.flatMap(ShelfBook.number).map { "\(series.isolated) · \($0)" } ?? series
            // «Listo para leer» solo si no lo has empezado: junto a «2 % leído» se contradice.
            } ?? (progress > 0 ? nil : "Listo para leer"),
            seriesCount: seriesCount,
            lastSentence: position?.excerpt,
            bookID: book.id,
            coverImage: facts.hasCover ? library.coverFile(for: book).map { ShelfBook.versioned($0, library.coverWrites[book.id] ?? 0) } : nil,
            series: book.series,
            seriesIndex: book.seriesIndex,
            addedAt: book.addedAt,
            authorSort: book.authors.first.map(Book.authorSort) ?? "",
            sortTitle: book.sortTitle,
            lastReadAt: position?.updatedAt,
            state: ReadingState(book.readingStatus, progress: progress)
        )
        pendingCover = facts.pendingCover
        discoverySummary = book.summary ?? ""
        savedForLater = book.tags.contains { LibraryQuery.fold($0) == LibraryQuery.fold(SavedShelf.handTag(Bookseller.savedShelf)) }
        genres = GenreChoice.genres(of: book.tags)
        inCloud = facts.inCloud
        language = book.language
        year = Discovery.year(from: book.published)
        authors = book.authors
        // Leído aparte con lo demás del disco (`FileFacts`): en la pantalla abría cientos de marcadores
        // de iCloud al armar el estante (revisión 4 dic 2026).
        if inCloudOnly { cloudSize = facts.cloudSize }
    }

    /// «3» o «2.5». Un número no finito o gigante no se muestra (C5: `Int(inf)` cerraba la app).
    static func number(_ value: Double) -> String? {
        guard value.isFinite, abs(value) < 1e9 else { return nil }
        return value.rounded() == value ? String(Int(value)) : String(value)
    }
}

/// El número del tomo que escribiste en la ficha: vacío, de 0 a 9999 (con punto o coma), o
/// inválido. «inf» o «1e20» pasaban por `Double(_:)` y cerraban la app en cada arranque (C5).
enum SeriesIndexInput: Equatable {
    case empty
    case number(Double)
    case invalid

    static let range: ClosedRange<Double> = 0...9999
    /// Lo que dice la ficha debajo del campo cuando el número no sirve.
    static let hint = "Escribe un número del 0 al 9999."

    init(_ text: String) {
        let clean = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        if clean.isEmpty {
            self = .empty
        } else if let value = Double(clean), value.isFinite, Self.range.contains(value) {
            self = .number(value)
        } else {
            self = .invalid
        }
    }

    var isInvalid: Bool { self == .invalid }

    /// El número que se guarda; si no sirve, se queda el que ya tenía el libro.
    func value(keeping current: Double?) -> Double? {
        switch self {
        case .empty: nil
        case .number(let value): value
        case .invalid: current
        }
    }
}

/// Lo que la estantería necesita saber del disco de cada libro: si está solo en iCloud y si tiene
/// portada. Leerlo cuesta (en iCloud, cada archivo es una consulta): se lee aparte y se guarda.
struct FileFacts: Equatable, Sendable {
    var inCloud: Bool
    var cloudOnly: Bool
    var hasCover: Bool
    var pendingCover: URL? = nil
    /// Lo que bajaría, si solo está en iCloud.
    var cloudSize: Int64? = nil

    /// Mientras no se sabe: se supone bajado y con portada (la vista dibuja la tipográfica si no está).
    static let unknown = FileFacts(inCloud: false, cloudOnly: false, hasCover: true)

    /// `inCloudFolder: false` (la biblioteca no está en iCloud): sin conflictos ni marcadores que buscar, basta con
    /// ver si la portada existe. Eran ~5 consultas al disco por libro en cada arranque (10 dic 2026).
    static func read(file: URL?, cover: URL?, inCloudFolder: Bool = true) -> FileFacts {
        guard inCloudFolder else {
            return FileFacts(inCloud: false, cloudOnly: false,
                             hasCover: cover.map { FileManager.default.fileExists(atPath: $0.path) } ?? false, cloudSize: nil)
        }
        if let cover, FileManager.default.fileExists(atPath: cover.path) { CloudFiles.settleConflicts(cover) }
        let status = file.map(CloudFiles.status)
        let cloudOnly = status.map { !$0.downloaded } ?? false
        let present = cover.map { FileManager.default.fileExists(atPath: $0.path) || CloudFile.isPlaceholder($0) } ?? false
        return FileFacts(inCloud: status?.inCloud ?? false, cloudOnly: cloudOnly,
                         hasCover: present, pendingCover: present ? nil : cover,
                         cloudSize: cloudOnly ? file.flatMap(CloudFiles.size) : nil)
    }
}

extension ShelfBook {
    /// La portada nueva se escribe en el mismo `cover.jpg`: con la misma dirección, la pantalla seguía
    /// enseñando la de antes hasta salir y volver (Fer, 10 dic 2026). La marca `#v2` la vuelve otra; el
    /// archivo que se lee es el mismo (la marca no es parte de la ruta).
    static func versioned(_ url: URL, _ writes: Int) -> URL {
        guard writes > 0, var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return url }
        parts.fragment = "v\(writes)"
        return parts.url ?? url
    }
}
