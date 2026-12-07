import Foundation
import LectoraCore

/// Orden de la Biblioteca. El valor crudo es lo que se guarda (no cambiarlo); lo que se lee es `title`,
/// cada uno con su ícono en el menú (7 dic 2026).
enum LibrarySort: String, CaseIterable, Identifiable {
    case recent = "Recientes"
    case lastRead = "Última lectura"
    case title = "Título"
    case author = "Autor"
    case series = "Serie"
    case progress = "Avance"
    case state = "Estado"
    var id: Self { self }

    var title: String {
        switch self {
        case .recent: "Agregados hace poco"
        case .lastRead: "Leídos hace poco"
        case .title: "Título"
        case .author: "Autor"
        case .series: "Serie"
        case .progress: "Avance"
        case .state: "Estado"
        }
    }

    var icon: String {
        switch self {
        case .recent: "plus.circle"
        case .lastRead: "clock.arrow.circlepath"
        case .title: "textformat"
        case .author: "person"
        case .series: "books.vertical"
        case .progress: "chart.bar"
        case .state: "bookmark"
        }
    }

    func sorted(_ books: [ShelfBook]) -> [ShelfBook] {
        let byTitle: (ShelfBook, ShelfBook) -> Bool = { $0.sortTitle.localizedStandardCompare($1.sortTitle) == .orderedAscending }
        switch self {
        case .recent: return books.sorted { ($0.addedAt ?? .distantPast) > ($1.addedAt ?? .distantPast) }
        // Los que nunca abriste van al final, por título.
        case .lastRead: return books.sorted { a, b in
            switch (a.lastReadAt, b.lastReadAt) {
            case let (x?, y?): return x > y
            case (.some, nil): return true
            case (nil, .some): return false
            case (nil, nil): return byTitle(a, b)
            }
        }
        case .title: return books.sorted(by: byTitle)
        case .author: return books.sorted { $0.authorSort.localizedStandardCompare($1.authorSort) == .orderedAscending }
        // Por serie y su número; los sueltos al final, por título.
        case .series: return books.sorted { a, b in
            switch (a.series, b.series) {
            case let (x?, y?) where x != y: return x.localizedStandardCompare(y) == .orderedAscending
            case (.some, .some): return (a.seriesIndex ?? 0) < (b.seriesIndex ?? 0)
            case (.some, nil): return true
            case (nil, .some): return false
            case (nil, nil): return byTitle(a, b)
            }
        }
        case .progress: return books.sorted { $0.progress > $1.progress }
        // Leyendo, luego por leer, luego el resto en el orden de los estados; dentro, por título.
        case .state: return books.sorted { a, b in
            let order = ReadingState.allCases
            let i = order.firstIndex(of: a.state) ?? 0, j = order.firstIndex(of: b.state) ?? 0
            return i != j ? i < j : byTitle(a, b)
        }
        }
    }
}

/// Portadas o lista.
enum LibraryLayout: String, CaseIterable, Identifiable {
    case covers = "Portadas"
    case list = "Lista"
    var id: Self { self }
}

/// Filtros rápidos de la Biblioteca: los mismos estados, con los mismos nombres y la misma
/// regla, que la barra lateral de la Mac (`ReadingState`, C1).
enum LibraryFilter: Hashable, Identifiable {
    case all
    case state(ReadingState)
    case series
    case cloud
    /// Bajados a este aparato: para leer sin conexión.
    case onDevice
    case duplicates
    var id: Self { self }

    /// Los estados siempre; «Abandonados», «Series», «Sin descargar» y «Posibles duplicados»
    /// solo si hay alguno, como en la Mac (antes salían vacíos y el último se cortaba).
    static func options(for books: [ShelfBook]) -> [LibraryFilter] {
        let states = ReadingState.allCases.filter { $0 != .abandoned }.map(LibraryFilter.state)
        let extra: [LibraryFilter] = [.state(.abandoned), .series, .onDevice, .cloud, .duplicates]
        return [.all] + states + extra.filter { filter in books.contains(where: filter.includes) }
    }

    var title: String {
        switch self {
        case .all: "Todos"
        case .state(let state): state.group
        case .series: "Series"
        case .cloud: "Sin descargar"
        case .onDevice: "Descargados"
        case .duplicates: Duplicates.title
        }
    }

    func includes(_ book: ShelfBook) -> Bool {
        switch self {
        case .all: true
        case .state(let state): book.state == state
        case .series: book.series != nil
        case .cloud: book.inCloudOnly
        // Solo cuando tu biblioteca vive en iCloud: en un Gabinete local todo está aquí y sobra.
        case .onDevice: book.inCloud && !book.inCloudOnly
        case .duplicates: book.possibleDuplicate
        }
    }
}

/// Una serie, abierta desde su pila de portadas. Se distingue por autor: dos
/// «Trilogía» de autores distintos no se mezclan.
struct SeriesRef: Hashable {
    let name: String
    let authorSort: String

    init(name: String, authorSort: String) {
        self.name = name
        self.authorSort = authorSort
    }

    init?(_ book: ShelfBook) {
        guard let series = book.series else { return nil }
        self.init(name: series, authorSort: book.authorSort)
    }

    func contains(_ book: ShelfBook) -> Bool {
        book.series == name && book.authorSort == authorSort
    }
}

enum LibraryKeys {
    static let sort = "library.sort"
    static let layout = "library.layout"
}

/// Para empujar la pantalla de un estante (CB-1).
struct ShelfRef: Hashable {
    let id: UUID
}
