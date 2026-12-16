import LectoraCore
import SwiftUI

/// Biblioteca: título con dos acciones, filtros en texto, conteo con el orden,
/// y portadas (con series en pila) o lista con índice A–Z.
struct LibraryScreen: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Desde cuántos libros aparece el índice A–Z.
    static let letterIndexMinimum = 15
    @EnvironmentObject private var model: AppModel
    @AppStorage(LibraryKeys.sort) private var sort: LibrarySort = .recent
    @AppStorage(LibraryKeys.layout) private var layout: LibraryLayout = .covers
    /// Capturas: `-screenshot.filter Leyendo` abre con ese filtro elegido (UX-2a).
    @State private var filter: LibraryFilter = .all
    /// El género elegido, que se suma al filtro de arriba («Leyendo» de «Fantasía»).
    @State private var genre: GenreChoice = .any
    @State private var path = NavigationPath()
    /// CO2: «Estante nuevo» a la vista en la Biblioteca (antes solo en Editar de un libro).
    @State private var justSaved: UUID?
    @State private var saveFailure: String?
    private enum Section: String, Identifiable, CaseIterable {
        case discover = "Descubrir", catalog = "Catálogo", saved = "Guardados"
        var id: Self { self }
    }
    @State private var section: Section = .discover
    @State private var creatingShelf = false
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Dónde termina el renglón del conteo y el orden: el índice A–Z empieza debajo.
    @State private var letterIndexTop: CGFloat = 0
    @Environment(\.windowLayout) private var window
    /// Lo que el índice A–Z se aparta de su orilla: en la lista de un pliego, la mitad del lomo (ahí
    /// quedaba sobre el lomo, junto al pliegue); junto a la franja de la hora, su aire; si no, nada.
    private var indexEdge: CGFloat {
        if besideSpine { return window.spineHalf }
        return window.strip == .trailing ? Theme.Space.stripAir : 0
    }
    /// Lo que las filas le dejan al índice: su columna y el aire de su orilla.
    private var indexRows: CGFloat {
        if besideSpine { return Theme.Space.letterIndexBySpine }
        return window.strip == .trailing ? Theme.Space.letterIndexByStrip : Theme.Space.letterIndex
    }
    private var besideSpine: Bool { NativeSplit<EmptyView, EmptyView>.listBesideFold(window) }
    private static let contentSpace = "biblioteca"

    private var books: [ShelfBook] {
        model.shelf(sortedBy: sort, filter: filter, genre: genre)
    }

    /// Hay de dónde elegir solo con dos géneros o más.
    private var genres: [GenreChoice] { GenreChoice.options(for: model.shelf) }

    /// El índice solo tiene sentido con la lista ordenada por título y más libros de los que
    /// caben en una pantalla (con dos, eran 27 letras de adorno), y no con la letra más grande.
    private func showsLetterIndex(_ books: [ShelfBook]) -> Bool {
        layout == .list && sort == .title && books.count >= Self.letterIndexMinimum && LetterIndex.shows(at: typeSize)
    }

    /// Donde iría el índice A–Z pero la letra es tan grande que no cabe.
    private func jumpsByLetter(_ books: [ShelfBook]) -> Bool {
        layout == .list && sort == .title && books.count >= Self.letterIndexMinimum && !LetterIndex.shows(at: typeSize)
    }

    private func jump(to letter: String, in books: [ShelfBook], _ scroller: ScrollViewProxy) {
        if let target = books.first(where: { $0.sortTitle.firstLetter == letter }) {
            withAnimation(Theme.Motion.unlessReduced(Theme.Motion.standard, reduceMotion)) { scroller.scrollTo(target.id, anchor: .top) }
        }
    }

    /// Sin libros porque tu biblioteca no ha bajado de iCloud (bajando o ya dejé de esperar).
    private var cloudEmpty: Bool {
        model.shelf.isEmpty && (model.library.waitingForCloud || model.library.cloudGaveUp)
    }

    var body: some View {
        let books = self.books
        let indexed = section == .catalog && showsLetterIndex(books)
        // Con el Duo abierto, la biblioteca a la izquierda y el libro que tocas a la derecha, con la lista |
        // detalle de iOS (D-9B). Al llegar, la derecha ya trae la ficha del libro que lees (D2-B).
        return NativeSplit(path: $path, opens: { path in if let book = model.currentBook { path.append(book) } }, listing: filter) {
            ScrollViewReader { scroller in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ScreenHeading(title: "Biblioteca") {
                            #if os(iOS)
                            SettingsButton()
                            #endif
                            // Sin libros (o mientras bajo, o si dejé de esperar) no hay nada que acomodar.
                            if !model.shelf.isEmpty && section == .catalog {
                                IconButton(systemImage: layout == .covers ? "list.bullet" : "square.grid.2x2",
                                           label: layout == .covers ? "Ver como lista" : "Ver portadas") {
                                    withAnimation(Theme.Motion.unlessReduced(Theme.Motion.standard, reduceMotion)) { layout = layout == .covers ? .list : .covers }
                                }
                            }
                            // El único acento verde de la pantalla. Mientras bajo tu biblioteca de iCloud se
                            // ve apagado y abajo digo por qué (auditoría 6: escondido, no sabías por qué).
                            AccentIconButton(systemImage: LibraryAction.addBooks.symbol, label: LibraryAction.addBooks.title) { model.addBooks() }.disabled(model.addBooksBlocked != nil)
                        }

                        // PB1: mientras bajan las portadas, el estante dice cómo va (con libros ya a la vista).
                        // Sin libros no hay nada que filtrar (auditoría 8): el vacío dice qué hacer.
                        if !model.shelf.isEmpty {
                            FilterBar(items: Section.allCases, selection: $section) { $0.rawValue }
                                .padding(.top, Theme.Space.s)
                        }
                        if section == .catalog && !model.shelf.isEmpty {
                            FilterBar(items: LibraryFilter.options(for: model.shelf), selection: $filter) { $0.title }
                                .padding(.top, Theme.Space.s)
                        }
                        // Con libros a la vista, el porqué del «+» apagado (sin libros lo dice el vacío).
                        if let blocked = model.addBooksBlocked, !model.shelf.isEmpty {
                            ReasonLine(blocked)
                                .padding(.top, Theme.Space.s)
                        }

                        // Mientras bajo tu biblioteca de iCloud no digo «0 libros» (auditoría 5): el vacío dice qué pasa.
                        // Ni «0 libros» si dejé de esperar: el vacío dice que no ha bajado (auditoría 6).
                        // Ni «0 libros» junto a «Todavía no hay libros» (auditoría 8); mientras añado, sí digo cómo voy.
                        // Ni «0 libros» sobre un filtro vacío: lo dice el vacío (ronda 3 del Duo, A37).
                        if (section == .catalog && !model.shelf.isEmpty && !books.isEmpty) || (model.library.progressLine != nil && !cloudEmpty) {
                            CountLine(text: summary(books)) {
                                // Sin libros a la vista no hay nada que ordenar (auditoría 4).
                                if genres.count > 2 {
                                    SortMenu(options: genres, selection: $genre, icon: \.icon, title: \.title,
                                             name: "Género", glyph: "line.3.horizontal.decrease", label: \.label,
                                             compact: true, shows: { $0 != .any })
                                }
                                if !books.isEmpty {
                                    SortMenu(options: LibrarySort.allCases, selection: $sort, icon: \.icon, title: \.title, compact: true, shows: { _ in false })
                                }
                                // «Estante nuevo» como ícono del mismo tamaño que el orden: su renglón propio cargaba la pantalla (14 dic 2026).
                                CountLineButton(systemImage: "rectangle.stack.badge.plus", label: "Estante nuevo") { creatingShelf = true }
                                // Con la letra más grande no hay índice A–Z: un menú salta a la letra.
                                if jumpsByLetter(books) {
                                    LetterJumpMenu(letters: LetterIndex.letters.filter { letter in books.contains { $0.sortTitle.firstLetter == letter } }) { letter in
                                        jump(to: letter, in: books, scroller)
                                    }
                                }
                            }
                            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.contentSpace)).maxY } action: { letterIndexTop = $0 }
                        }
                        // Añadir muchos libros se puede parar (P3): lo que ya entró se queda.
                        if model.library.progress != nil {
                            TextAction(title: "Dejar de añadir", systemImage: "stop.circle") { model.library.cancelImport() }
                        }

                        // Bajo el conteo, todo deja libre la columna del índice A–Z, que empieza ahí: el conteo y
                        // su orden van a la orilla de las acciones de arriba (ronda 6, A14).
                        VStack(alignment: .leading, spacing: 0) {
                            // Solo en «Todos»: con un filtro, sus libros no son los que se ven (auditoría 3).
                            // En una ventana baja, «Por revisar» y los estantes lado a lado: uno bajo otro
                            // se comían más de la mitad del alto antes del primer libro (ronda 3 del Duo, A33).
                            if filter == .all, hasLinks {
                                // La ventana de la lista, leída adentro del pliego: de pie es la mitad de abajo,
                                // baja, y leída afuera se armaba como alta (ronda 11, C2).
                                InsideFold { inner, _ in
                                    if inner.isShort, !typeSize.isAccessibilitySize {
                                        ViewThatFits(in: .horizontal) {
                                            HStack(spacing: Theme.Space.gutter) { links }
                                            VStack(spacing: 0) { links }
                                        }
                                    } else {
                                        VStack(spacing: 0) { links }
                                    }
                                }
                                // Pegados al conteo, que ya mide un renglón de 44: con más aire, el encabezado
                                // pasaba de la mitad del alto antes de la primera portada (ronda 6, A11, A13) y
                                // de pie sobraban 50 pt entre «18 LIBROS» y «Por revisar» (ronda 7, A34).
                                .padding(.top, Theme.Space.xs)
                            }

                            if model.shelf.isEmpty {
                                EmptyState(library: LibraryEmptyKind(waitingForCloud: model.library.waitingForCloud,
                                                                         cloudGaveUp: model.library.cloudGaveUp),
                                                  add: { model.addBooks() }, welcome: { model.welcomeRequested = true })
                            } else if section == .discover {
                                LibrarianHome(save: saveForLater, catalog: { section = .catalog })
                                    .padding(.top, Theme.Space.l)
                            } else if section == .saved {
                                savedBooks.padding(.top, Theme.Space.l)
                            } else if books.isEmpty {
                                EmptyState(title: EmptyCopy.noMatch(filter).title, message: EmptyCopy.noMatch(filter).message,
                                           actionTitle: EmptyCopy.showAll) { filter = .all; genre = .any }
                            } else {
                                switch layout {
                                case .covers:
                                    InsideFold { inner, _ in
                                        LibraryCovers(items: model.coverItems(sortedBy: sort, filter: filter, genre: genre)).equatable()
                                            .padding(.top, inner.isShort ? Theme.Space.s : Theme.Space.l)
                                    }
                                case .list: list(books).padding(.top, Theme.Space.s)
                                }
                            }
                        }
                        .padding(.trailing, indexed ? indexRows : 0)
                    }
                    .screenContent(wide: true)
                    .coordinateSpace(.named(Self.contentSpace))
                }
                // Al doblar o desdoblar, la lista sigue donde ibas.
                .keepsScroll()
                .overlay(alignment: .trailing) {
                    if indexed {
                        LetterIndex { letter in jump(to: letter, in: books, scroller) }
                        .frame(maxHeight: .infinity)
                        .padding(.top, letterIndexTop)
                        // Junto a la franja de la hora o al lomo, su aire: las letras iban pegadas a ellos.
                        .padding(.trailing, indexEdge)
                    }
                }
            }
            .screen()
            .undoNotice($justSaved, text: { _ in "Guardado en Para después" }, undo: undoSave)
            .errorAlert("No pude cambiar el estante", message: $saveFailure, back: "Volver a Biblioteca")
            .onAppear(perform: openScreenForScreenshots)
            #if DEBUG
            // La lista de duplicados llega después de montar la Biblioteca.
            .onChange(of: model.shelfVersion) { _, _ in
                if LaunchOptions.frozen { applyScreenshotFilter() }
            }
            #endif
            .onAppear { openRequested(model.libraryRequest) }
            .newShelfAlert($creatingShelf, empty: true) { name in
                let before = Set(model.library.shelves.map(\.id))
                do { try model.library.newShelf(named: name, with: []) } catch {
                    model.library.explain("No pude crear el estante", error.localizedDescription)
                    return
                }
                if let made = model.library.shelves.first(where: { !before.contains($0.id) }) {
                    path.append(ShelfRef(id: made.id))
                }
            }
            .onChange(of: model.libraryRequest) { _, request in openRequested(request) }
            // Si el filtro elegido se queda sin libros y desaparece, vuelve a «Todos».
            .onChange(of: LibraryFilter.options(for: model.shelf)) { _, options in
                if !options.contains(filter) { filter = .all }
            }
            .onChange(of: genres) { _, options in
                if !options.contains(genre) { genre = .any }
            }
        } placeholder: {
            FoldPlaceholder(title: "Elige un libro") { "Toca un libro \($0) y aquí ves su ficha, sin dejar tu biblioteca." }
        }
    }

    private var savedBooks: some View {
        let saved = model.shelf.filter(\.savedForLater)
        return VStack(alignment: .leading, spacing: Theme.Space.l) {
            SectionHeader("Para después")
            if saved.isEmpty {
                Text("Guarda un libro desde Descubrir y lo encontrarás aquí.")
                    .foregroundStyle(Theme.secondaryInk)
                TextAction(title: "Volver a Descubrir") { section = .discover }
            } else {
                list(saved)
            }
            LibrarianPreferences()
        }
    }

    private func saveForLater(_ book: ShelfBook) {
        guard let id = book.bookID else { return }
        let name = Bookseller.savedShelf
        do {
            if let shelf = model.library.shelves.first(where: { LibraryQuery.fold($0.name) == LibraryQuery.fold(name) }) {
                try model.library.put([id], in: shelf)
            } else {
                try model.library.newShelf(named: name, with: [id])
            }
            justSaved = id
        } catch { saveFailure = error.localizedDescription }
    }

    private func undoSave(_ id: UUID) {
        guard let shelf = model.library.shelves.first(where: { LibraryQuery.fold($0.name) == LibraryQuery.fold(Bookseller.savedShelf) }),
              let current = model.library.book(id: id), shelf.hasByHand(current) else { return }
        do { try model.library.toggle(id, in: shelf) }
        catch { saveFailure = error.localizedDescription }
    }

    private var hasLinks: Bool {
        // «Estante nuevo» ya es un ícono del conteo: aquí solo «Por revisar» y tus estantes.
        section == .catalog && (!model.library.reviews.isEmpty || !model.library.filled.isEmpty || !model.library.shelves.isEmpty)
    }

    /// «Por revisar» y los estantes guardados (CB-1: búsquedas que se llenan solas).
    @ViewBuilder
    private var links: some View {
        if !model.library.reviews.isEmpty || !model.library.filled.isEmpty {
            FoldLink(value: ReviewInboxRef()) {
                // El número es lo que espera una decisión tuya; lo que se completó solo se
                // cuenta solo cuando no queda nada dudoso.
                LinkRow(title: "Por revisar", value: "\(model.library.reviews.isEmpty ? model.library.filled.count : model.library.reviews.count)",
                        marked: !model.library.reviews.isEmpty)
            }
            .buttonStyle(.plain)
        }
        ForEach(model.library.shelves) { shelf in
            FoldLink(value: ShelfRef(id: shelf.id)) {
                LinkRow(title: shelf.name, value: "\(model.library.books.filter(shelf.contains).count)", symbol: SavedShelf.symbol)
            }
            .buttonStyle(.plain)
        }
    }

    /// La tarjeta de llegada (AL1) pide la ficha de un libro o «Por revisar».
    private func openRequested(_ request: LibraryRequest?) {
        guard let request else { return }
        model.libraryRequest = nil
        filter = .all
        genre = .any
        path = NavigationPath()
        switch request {
        case .book(let id): if let book = model.shelfBook(id: id) { path.append(book) }
        case .review: path.append(ReviewInboxRef())
        }
    }

    private func applyScreenshotFilter() {
        if let wanted = LaunchOptions.filter,
           let chosen = LibraryFilter.options(for: model.shelf).first(where: { $0.title == wanted }) {
            section = .catalog
            filter = chosen
        }
    }

    /// Capturas automáticas: abre la pantalla pedida al arrancar.
    private func openScreenForScreenshots() {
        applyScreenshotFilter()
        guard path.isEmpty else { return }
        switch LaunchOptions.screen {
        case "review": path.append(ReviewInboxRef())
        case "detail", "edit", "candidates", "cover":
            let wanted = LaunchOptions.book.flatMap { title in model.shelf.first { $0.title.contains(title) } }
            if let first = wanted ?? model.shelf.first { path.append(first) }
        case "shelf": if let first = model.library.shelves.first { path.append(ShelfRef(id: first.id)) }
        case "series": if let ref = model.shelf.lazy.compactMap(SeriesRef.init).first { path.append(ref) }
        default: break
        }
    }

    /// Cuenta lo que ves: con un filtro, los libros de ese filtro (antes decía «9 libros»
    /// con «Leyendo» elegido y uno solo a la vista, UX-2a).
    private func summary(_ shown: [ShelfBook]) -> String {
        if let line = model.library.progressLine ?? OfferDownloads.shared.summaryLine { return line }
        if !model.library.identifying.isEmpty {
            return "Buscando datos en internet…"
        }
        let inCloud = shown.filter(\.inCloudOnly).count
        var books = shown.count.counted("libro", "libros")
        // En «Series» se ven pilas, no libros: «1 serie · 3 libros» (decía «3 libros» bajo una pila).
        if filter == .series {
            books = "\(Set(shown.compactMap(SeriesRef.init)).count.counted("serie", "series")) · \(books)"
        }
        return inCloud == 0 || filter == .cloud ? books : "\(books) · \(inCloud) en la nube"
    }

    private func list(_ books: [ShelfBook]) -> some View {
        LazyVStack(spacing: 0) {
            ForEach(books) { book in
                FoldLink(value: book) {
                    BookRow(book: book, libraryList: true) {
                        if book.inCloudOnly {
                            Image(systemName: "icloud").accessibilityLabel("En iCloud")
                        }
                    }
                }
                .buttonStyle(.plain)
                .deviceCopyMenu(book)
                .id(book.id)
            }
        }
    }
}

/// DS-A (Fer, 9 dic 2026): una repisa que se desliza de lado, con su rótulo, arriba de la cuadrícula de
/// la Biblioteca: lo que llevas a medias y lo que nunca has abierto, para que no se entierren.
struct ShelfStrip: View, Equatable {
    let title: String
    let items: [ShelfBook]
    /// El pie dice el título del libro en vez de su estado y autor (en la repisa de un autor, EX-B).
    var showsTitles = false
    var question: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            if let question {
                Text(title).font(.bookTitleShort)
                Text(question).font(.prose).foregroundStyle(Theme.secondaryInk)
                    .padding(.bottom, Theme.Space.s)
            } else {
                SectionHeader(title)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                // `HStack`, no la perezosa: esa medía su alto con el primer libro y un pie más largo
                // («¿Duplicado?» bajo el tercero) se encimaba en el rótulo de la repisa de abajo. Son 12 a lo más.
                HStack(alignment: .top, spacing: Theme.Space.l) {
                    ForEach(items) { book in
                        FoldLink(value: book) {
                            if question != nil {
                                ShelfCover(book: book).accessibilityLabel(book.title + ", " + book.author)
                            } else {
                                CoverCell(book: book, caption: showsTitles ? nil : book.caption)
                            }
                        }
                            .buttonStyle(PressableStyle())
                            .deviceCopyMenu(book)
                            .frame(width: Theme.Size.shelfStripCover)
                    }
                }
            }
            .scrollClipDisabled()
        }
    }

    /// Las repisas de la Biblioteca, de lo que hay en ella: vacías no salen.
    static func strips(from books: [ShelfBook], excluding pickID: String? = nil) -> [ShelfStrip] {
        guard books.count >= Theme.Size.shelfStripMinimumBooks else { return [] }
        let books = books.filter { $0.id != pickID }
        let reading = books.filter(\.isReading)
            .sorted { ($0.lastReadAt ?? .distantPast) > ($1.lastReadAt ?? .distantPast) }
        let unopened = books.filter { $0.progress == 0 && $0.lastReadAt == nil && $0.state != .finished }
            .sorted { ($0.addedAt ?? .distantPast) > ($1.addedAt ?? .distantPast) }
        return [ShelfStrip(title: "Sigue leyendo", items: Array(reading.prefix(Theme.Size.shelfStripMaximum))),
                ShelfStrip(title: "Sin abrir", items: Array(unopened.prefix(Theme.Size.shelfStripMaximum)))]
            .filter { !$0.items.isEmpty }
    }
}

/// Las portadas de la Biblioteca. Aparte y comparable: un aviso de la app («buscando datos», importar)
/// vuelve a dibujar la pantalla, pero no mil portadas si siguen siendo las mismas (revisión de
/// rendimiento, 7 dic 2026). Por eso no observa al modelo.
struct LibraryCovers: View, Equatable {
    let items: [ShelfBook]

    var body: some View {
        CoverGrid {
            ForEach(items) { book in
                Group {
                    if book.seriesCount != nil, let ref = SeriesRef(book) {
                        FoldLink(value: ref) { CoverCell(book: book) }
                    } else {
                        FoldLink(value: book) { CoverCell(book: book) }
                    }
                }
                .buttonStyle(PressableStyle())
                .deviceCopyMenu(book)
            }
        }
    }
}


/// El catálogo conserva sus filtros y la vista elegida al explorar.
private struct LibrarianHome: View {
    @EnvironmentObject private var model: AppModel
    let save: (ShelfBook) -> Void
    let catalog: () -> Void
    @State private var tableIndex = 0

    var body: some View {
        let explore = model.daily.state
        let strips = ShelfStrip.strips(from: model.shelf, excluding: explore.pick?.id)
        VStack(alignment: .leading, spacing: Theme.Space.xl) {
            if let pick = explore.pick {
                TodayPick(book: pick, recommendation: explore.reason, save: { save(pick) },
                          canSkip: model.daily.canSkip, prefer: { model.daily.prefer(pick.id) }) { model.daily.skip() }
                    .onAppear { model.daily.seen(pick.id) }
                    .onChange(of: pick.id) { _, id in model.daily.seen(id) }
            }
            if !explore.tables.isEmpty {
                let index = tableIndex % explore.tables.count
                let table = explore.tables[index]
                VStack(alignment: .leading, spacing: Theme.Space.s) {
                    SectionHeader(title: "Mesa del día") {
                        if explore.tables.count > 1 {
                            TextAction(title: "Otra mesa", systemImage: "arrow.right") {
                                tableIndex = (index + 1) % explore.tables.count
                            }
                        }
                    }
                    table.equatable().id(table.title)
                        .onAppear { model.daily.seenTable(table.title) }
                        .onChange(of: table.title) { _, title in model.daily.seenTable(title) }
                }
            }
            if explore.isEmpty && strips.isEmpty && !model.daily.preparing {
                Text("Puedes elegir tu próxima lectura en el catálogo.").foregroundStyle(Theme.secondaryInk)
            }
            ForEach(strips, id: \.title) { $0.equatable() }
            ForEach(explore.shelves, id: \.title) { $0.equatable() }
            TextAction(title: "Ver catálogo", systemImage: "books.vertical", action: catalog)
        }
    }
}

private struct LibrarianPreferences: View {
    @EnvironmentObject private var model: AppModel
    @State private var confirming = false

    var body: some View {
        let daily = model.daily
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            SectionHeader("Tu librero")
            Text("Tus lecturas, los libros guardados y tus últimas cinco preferencias orientan las recomendaciones.")
                .font(.subheadline).foregroundStyle(Theme.secondaryInk)
            ForEach(daily.favorites, id: \.id) { book in
                HStack {
                    WholeWordsText(book.title).frame(maxWidth: .infinity, alignment: .leading)
                    TextAction(title: "Quitar") { daily.removePreference(book.id) }
                }
            }
            ShareLink(item: daily.markdown) { Label("Compartir perfil", systemImage: "square.and.arrow.up") }
            TextAction(title: "Olvidar sugerencias recientes") { confirming = true }
                .question("¿Olvidar las sugerencias y mesas recientes?", isPresented: $confirming) {
                    Button("Olvidar", role: .destructive) { daily.forgetHistory() }
                    Button("Conservar historial", role: .cancel) {}
                } message: {
                    Text("Conservarás tus preferencias y los libros guardados.")
                }
        }
    }
}
