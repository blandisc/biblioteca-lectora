import LectoraCore
import SwiftUI

/// Buscar, en su propio espacio del dock (y en la barra lateral de la Mac). Mismo título y
/// margen que las demás pantallas. Busca en tus libros, tus subrayados y tus notas (SG-3):
/// cada palabra, en cualquier orden y sin acentos; «autor:» o «serie:» acotan los libros y
/// sus subrayados, como en la tabla de la Mac.
struct SearchScreen: View {
    @EnvironmentObject private var model: AppModel
    @State private var query = ""
    @State private var completed: SearchTask?
    private var request: SearchTask {
        SearchTask(term: term, online: online, shelf: model.shelfVersion,
                   highlights: model.annotations.revision, notes: model.notes.revision)
    }
    /// Lo encontrado para `term`; nil mientras se busca. Se calcula una vez por búsqueda: antes se
    /// recorrían libros, subrayados y notas en cada dibujo, con cada letra (revisión 4 dic 2026).
    @State private var found: (books: [ShelfBook], highlights: [Annotation], notes: [Note])?
    @FocusState private var focused: Bool
    @State private var recents: [RecentSearches.Item] = []
    /// Lo que abres desde los resultados (en el pliego, en la página derecha).
    @State private var path = NavigationPath()
    /// «Ver los 12 subrayados»: de inicio solo los primeros.
    @State private var showsAllHighlights = false
    /// «Ver los 840 libros»: de inicio solo los primeros. La primera letra encuentra casi toda la biblioteca y
    /// dibujar mil filas de golpe trababa la pantalla ~segundos (la «primera búsqueda lenta», 13 dic 2026).
    @State private var showsAllBooks = false
    /// «Guardar como estante» con esta búsqueda (CB-1).
    @State private var savingShelf: String?
    @Environment(\.windowLayout) private var window

    /// Sin pliegue (el Duo cerrado, un iPhone), el campo va abajo, al pulgar, sobre las pestañas
    /// (R2-D6-B, 30 nov 2026); con el Duo abierto, bajo el título de su página.
    /// Del teléfono entero, a propósito: sin pliego (cerrado), el campo va abajo (R2-D6-B).
    /// En la Mac, siempre arriba: la búsqueda de una ventana va arriba, no al pie como el pulgar en el teléfono
    /// (10 dic 2026: la Mac no tiene pliego y el campo quedaba al pie de la ventana).
    private var fieldBelow: Bool {
        #if os(macOS)
        false
        #else
        window.fold == nil
        #endif
    }
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Lo que pides buscar en internet desde el teclado (la búsqueda de tu Gabinete va sola).
    @State private var internetSubmits = 0
    private var online: Bool { model.searchScope == .internet }

    private var field: some View {
        SearchField(prompt: online ? SearchWording.internetPrompt : SearchWording.prompt, shortPrompt: SearchWording.title,
                    text: $query, focused: $focused, onSubmit: { if online { internetSubmits += 1 } else { remember() } })
    }

    /// Como en Música: arriba eliges dónde buscas, con el mismo campo para los dos.
    private var scopePicker: some View {
        SegmentedChoice(options: SearchScope.allCases, selection: $model.searchScope) { Label($0.title, systemImage: $0.icon) }
            .accessibilityLabel("Dónde buscar")
    }

    private var term: String { query.trimmingCharacters(in: .whitespaces) }

    typealias Found = (books: [ShelfBook], highlights: [Annotation], notes: [Note])

    /// Lo que hace falta para buscar, tomado de la pantalla de una vez: la búsqueda corre fuera de
    /// ella y no traba el teclado con mil libros (revisión de rendimiento, 7 dic 2026).
    struct Corpus: Sendable {
        var books: [Book]
        var keys: [UUID: String]
        var shelf: [ShelfBook]
        var highlights: [Annotation]
        var notes: [Note]
    }

    private var corpus: Corpus {
        Corpus(books: model.library.books, keys: model.library.searchKeys(), shelf: model.shelf,
               highlights: model.annotations.allAnnotations(), notes: model.notes.notes)
    }

    /// Libros, subrayados y notas que encuentra `term`. Con el texto de cada libro ya plegado.
    nonisolated static func search(_ term: String, in corpus: Corpus) -> Found {
        let parsed = LibraryQuery(term)
        guard !parsed.isEmpty else { return ([], [], []) }
        let matching = corpus.books.filter { parsed.matches($0, key: corpus.keys[$0.id] ?? LibraryQuery.searchKey($0)) }
        let found = Set(matching.map(\.id.uuidString))
        let books = corpus.shelf.filter { found.contains($0.id) }
        guard term.count >= 2 else { return (books, [], []) }
        // Con filtros, primero los libros que los cumplen (una vez, no por cada subrayado).
        let allowed = parsed.filters.isEmpty ? nil : Set(corpus.books.filter(parsed.matchesFilters).map(\.id))
        let highlights = corpus.highlights.filter { highlight in
            if let allowed, !allowed.contains(highlight.bookID) { return false }
            return parsed.words.isEmpty || parsed.matches(text: [highlight.quote, highlight.note])
        }
        // Las notas no son de un libro: con `autor:` y compañía no salen.
        let notes = parsed.filters.isEmpty
            ? corpus.notes.filter { parsed.matches(text: [NoteMarkdown.searchText($0.text), $0.fileName]) } : []
        return (books, highlights, notes)
    }

    /// Los últimos libros que abriste, con su avance (calculados al armar el estante).
    private var recentlyOpened: [ShelfBook] { model.recentlyOpened }

    /// BS-B (Fernando, 6 dic 2026): ninguna búsqueda abre en blanco. Los autores con más libros
    /// de su biblioteca, como atajos que ya traen su filtro (calculados una vez por estante).
    private var authorShortcuts: [(name: String, count: Int)] { model.authorShortcuts }

    var body: some View {
        // Con el Duo abierto, los resultados a la izquierda y lo que tocas a la derecha, con la lista |
        // detalle de iOS (D-10C).
        // Una sola columna siempre (DU1): lo que abres entra encima, con su «atrás».
        NativeSplit(path: $path, columns: false) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // En una ventana baja con el campo al pie, el campo es el encabezado: dice «Buscar» y la
                    // pestaña elegida también; el título de más se comía el renglón de un resultado (ronda 5, A11).
                    // Con la letra más grande tampoco: el título, los conteos y el estante no dejaban ver
                    // ni un libro (ronda 9, A1).
                    // La ventana baja se lee adentro del pliego (`InsideFold`, ronda 12, C8).
                    InsideFold { inner, _ in
                        if !((inner.isShort || typeSize.isAccessibilitySize) && fieldBelow) {
                            ScreenHeading(title: SearchWording.title) {
                                #if os(iOS)
                                SettingsButton()
                                #endif
                            }
                        }
                    }
                    // Campo propio: el del sistema (`.searchable`) quedaba escondido con la barra de
                    // navegación y no había dónde escribir. Abierto, bajo el título; si no, abajo.
                    if !fieldBelow {
                        field.padding(.top, Theme.Space.l)
                    }
                    scopePicker.padding(.top, fieldBelow ? Theme.Space.l : Theme.Space.s)
                    if online {
                        FindBooksPane(query: $query, submits: internetSubmits)
                    } else if term.isEmpty {
                        start
                    } else if let found {
                        if found.books.isEmpty && found.highlights.isEmpty && found.notes.isEmpty {
                            EmptyState(title: "Sin resultados para «\(term.isolated)»",
                                       message: "Busqué cada palabra en títulos, autores, series y etiquetas, en tus subrayados y en tus notas. Para buscar dentro de un libro, ábrelo y toca la lupa.",
                                       actionTitle: "Buscarlo en internet", systemImage: "globe") { model.searchScope = .internet }
                                .padding(.top, Theme.Space.xl)
                        } else {
                            results(found)
                        }
                    }
                }
                .screenContent()
            }
            // Al doblar o desdoblar, la lista sigue donde ibas.
            .keepsScroll()
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if fieldBelow { BottomBar { field } }
            }
            // El campo cambia de lugar al doblar (abajo cerrado, bajo el título abierto): si escribías,
            // sigues escribiendo, con el teclado arriba (ronda 4, C9).
            .onChange(of: fieldBelow) { _, _ in
                guard focused else { return }
                Task { @MainActor in
                    await Task.yield()
                    focused = true
                }
            }
            // Al deslizar se esconde el teclado; y no se abre solo (se ven tus recientes).
            .scrollDismissesKeyboard(.immediately)
            .saveShelfAlert(query: $savingShelf) { model.library.saveShelf($0) }
            .screen()
            .onAppear {
                recents = RecentSearches.load(nil)
                // Lo que la búsqueda necesita se arma al entrar, no con la primera letra: si no, el
                // teclado se trababa un momento al empezar a escribir (Fer, 10 dic 2026).
                Task { @MainActor in
                    await Task.yield()
                    await model.annotations.warmAll()
                    await model.library.warmSearchKeys()
                }
                #if DEBUG
                // Capturas: `-screenshot.query palabra` escribe la búsqueda.
                if let preset = UserDefaults.standard.string(forKey: "screenshot.query") { query = preset }
                // `-screenshot.demo saveShelf` abre «Guardar como estante» con esa búsqueda.
                if LaunchOptions.demo == "saveShelf" { savingShelf = query }
                #endif
            }
            .task(id: request) {
                let current = request
                guard !Task.isCancelled else { return }
                if completed?.term != current.term || current.online { found = nil }
                guard !current.term.isEmpty, !current.online else { completed = nil; return }
                let deadline = ContinuousClock.now.advanced(by: .seconds(Theme.Reader.searchRemember))
                try? await Task.sleep(for: .seconds(Theme.Reader.searchSettle))
                guard !Task.isCancelled else { return }
                let term = current.term, corpus = corpus
                let result = await Task.detached(priority: .userInitiated) { Self.search(term, in: corpus) }.value
                guard !Task.isCancelled, current == request else { return }
                found = result
                completed = current
                // Una búsqueda lenta también se guarda una vez que llega el resultado.
                guard term.count >= 2 else { return }
                try? await Task.sleep(until: deadline, clock: .continuous)
                guard !Task.isCancelled else { return }
                remember()
            }
        } placeholder: {
            FoldPlaceholder(title: "Lo que encuentres") { "Toca un libro, un subrayado o una nota \($0) y aquí lo ves, sin perder tu búsqueda." }
        }
    }

    private func remember() {
        guard term.count >= 2 else { return }
        // Con lo ya encontrado; si aún se busca, la guarda la espera de `searchRemember` en vez de buscar otra vez
        // aquí, en el hilo de la pantalla (el Intro de la primera búsqueda trababa el teclado, 13 dic 2026).
        guard completed == request, let found else { return }
        recents = RecentSearches.add(term, count: found.books.count + found.highlights.count + found.notes.count, for: nil)
    }

    // MARK: Vacía

    @ViewBuilder
    private var start: some View {
        if recents.isEmpty && !authorShortcuts.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader("Para empezar")
                    .padding(.bottom, Theme.Space.xs)
                ForEach(authorShortcuts, id: \.name) { author in
                    RecentSearchRow(text: author.name, count: author.count, icon: "person", unit: ("libro", "libros")) {
                        query = "autor:\(author.name)"
                    }
                }
            }
            .padding(.top, Theme.Space.xl)
        }
        if recents.isEmpty && recentlyOpened.isEmpty && authorShortcuts.isEmpty {
            // vacío-sin-paso: el campo de búsqueda, justo arriba, es el primer paso.
            EmptyState(title: "Busca en tu Gabinete",
                       message: "Encuentra un libro por su título, su autor o su serie, o una idea entre tus subrayados y tus notas. Para ver solo los de un autor o una serie, escribe «autor» o «serie», dos puntos y su nombre.")
        }
        if !recents.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader("Búsquedas recientes")
                    .padding(.bottom, Theme.Space.xs)
                ForEach(recents) { item in
                    RecentSearchRow(text: item.text, count: item.count) { query = item.text }
                }
                TextAction(title: "Borrar recientes") {
                    RecentSearches.clear(nil)
                    recents = []
                }
            }
            .padding(.top, Theme.Space.xl)
        }
        if !recentlyOpened.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader("Abiertos hace poco")
                    .padding(.bottom, Theme.Space.xs)
                ForEach(recentlyOpened) { book in
                    FoldLink(value: book) {
                        BookRow(book: book, detail: "\(book.author.isolated) · \(book.progress.percentText) leído")
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, Theme.Space.xl)
        }
    }

    // MARK: Resultados

    private func results(_ found: (books: [ShelfBook], highlights: [Annotation], notes: [Note])) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // El conteo como los de toda la app, en versalitas (ronda 7, A40).
            CountLine(text: summary(found))
                .padding(.top, Theme.Space.l)
            // Con la letra más grande, el estante después de los libros: antes, no dejaba ver ninguno (ronda 9, A1).
            if !typeSize.isAccessibilitySize { shelfLink(found) }
            if !found.books.isEmpty {
                section("Libros") {
                    let shown = showsAllBooks ? found.books : Array(found.books.prefix(Theme.Reader.foundBooks))
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(shown) { book in
                            FoldLink(value: book) { BookRow(book: book) }
                                .buttonStyle(.plain)
                        }
                    }
                    if found.books.count > shown.count {
                        TextAction(title: "Ver \(found.books.count.counted("libro", "libros"))") { showsAllBooks = true }
                    }
                }
            }
            if typeSize.isAccessibilitySize { shelfLink(found).padding(.top, Theme.Space.l) }
            if !found.highlights.isEmpty {
                section("Tus subrayados") {
                    let shown = showsAllHighlights ? found.highlights : Array(found.highlights.prefix(Theme.Reader.foundHighlights))
                    VStack(alignment: .leading, spacing: Theme.Space.l) {
                        ForEach(shown) { highlight in
                            Button { model.openPassage(annotationID: highlight.id) } label: {
                                QuoteBlock(label: label(for: highlight), text: highlight.quote, note: highlight.note, match: term)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint("Abre el libro en este pasaje")
                        }
                    }
                    .padding(.top, Theme.Space.s)
                    if found.highlights.count > shown.count {
                        TextAction(title: "Ver \(found.highlights.count.counted("subrayado", "subrayados"))") { showsAllHighlights = true }
                    }
                }
            }
            if !found.notes.isEmpty {
                section("Tus notas") {
                    ForEach(found.notes) { note in
                        FoldLink(value: NoteRef(fileName: note.fileName)) { NoteRow(note: note, match: term, isInLibrary: { model.shelfBook(titled: $0) != nil }) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
        .onChange(of: term) { _, _ in showsAllHighlights = false; showsAllBooks = false }
    }

    /// Guardado una vez, ya no se ofrece otra vez: digo dónde quedó y te llevo a él (auditoría 8).
    @ViewBuilder
    private func shelfLink(_ found: (books: [ShelfBook], highlights: [Annotation], notes: [Note])) -> some View {
        if let shelf = SavedShelf.saved(term, in: model.library.shelves) {
            FoldLink(value: ShelfRef(id: shelf.id)) {
                LinkRow(title: "Guardados en tu estante «\(shelf.name.isolated)»")
            }
            .buttonStyle(.plain)
        } else if !found.books.isEmpty {
            TextAction(title: "Guardar estos libros como estante") { savingShelf = term }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(title)
                .padding(.bottom, Theme.Space.xs)
            content()
        }
        .padding(.top, Theme.Space.xl)
    }

    /// «1 libro · 4 subrayados · 1 nota».
    private func summary(_ found: (books: [ShelfBook], highlights: [Annotation], notes: [Note])) -> String {
        return [found.books.count.countedIfAny("libro", "libros"),
                found.highlights.count.countedIfAny("subrayado", "subrayados"),
                found.notes.count.countedIfAny("nota", "notas")].compactMap { $0 }.joined(separator: " · ")
    }

    /// «Agentes del imperio · 12 nov».
    private func label(for highlight: Annotation) -> String {
        let title = model.shelfBook(id: highlight.bookID.uuidString)?.title ?? highlight.bookTitle ?? MetadataCleaner.untitled
        return "\(title.isolated) · \(highlight.createdAt.esDayMonth)"
    }
}

/// Cada cambio del catálogo, los subrayados o las notas actualiza la misma consulta.
struct SearchTask: Equatable {
    let term: String
    let online: Bool
    let shelf: Int
    let highlights: Int
    let notes: Int
}
