import LectoraCore
import SwiftUI

/// Herramientas del lector, en una hoja: el índice del libro, buscar en el
/// libro y tus marcas en él (marcadores y subrayados). Tocar algo lleva ahí y cierra la hoja.
struct ReaderToolsSheet: View {
    enum Part: String, CaseIterable, Identifiable {
        case contents = "Índice"
        case search = "Buscar"
        case highlights = "Marcas"
        var id: Self { self }
    }

    @ObservedObject var controller: ReaderController
    let bookID: UUID?
    @State var part: Part
    @ObservedObject private var annotations = AnnotationStore.shared
    @ObservedObject private var library = LibraryStore.shared
    /// Cierra la hoja o, en un pliego, su panel (`SidePanel`).
    private let dismiss = SheetDismiss()
    @State private var query = ""
    @FocusState private var searchFocused: Bool
    @Environment(\.windowLayout) private var window
    @State private var recents: [RecentSearches.Item] = []
    /// Lo que buscabas y la parte elegida sobreviven a doblar o girar con el panel abierto.
    @Environment(\.panelDraft) private var panelDraft

    private var highlights: [Annotation] {
        guard let bookID else { return [] }
        return annotations.annotations(forBook: bookID)
    }

    private var bookmarks: [Bookmark] {
        bookID.map { library.bookmarks(for: $0) } ?? []
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    FilterBar(items: Part.allCases, selection: $part, title: { $0.rawValue }, large: true)
                    Group {
                        switch part {
                        case .contents: contents
                        case .search: search
                        case .highlights: highlightList
                        }
                    }
                    .padding(.top, Theme.Space.l)
                }
                .screenContent()
            }
            // Al deslizar la lista se esconde el teclado: caben más resultados.
            .scrollDismissesKeyboard(.immediately)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                // Sin teclado el campo baja a la raya de inicio: no deja franja vacía debajo.
                if part == .search && fieldBelow { BottomBar(overHomeBar: !searchFocused) { searchField } }
            }
            .pushedScreen(name: controller.title ?? "Libro")
            .inlineTitle(controller.title ?? "Libro")
            .toolbar {
                // Una ✕ a la derecha, como «Aa» en su página: las herramientas del libro se cierran con
                // la misma marca (ronda 9, A9 y B19); el nombre ocupaba un renglón entero (A28).
                ToolbarItem(placement: .confirmationAction) {
                    CloseButton(label: "Volver al libro", style: .bar) { dismiss() }
                }
            }
            .onAppear {
                query = panelDraft?.value("búsqueda") ?? controller.searchedQuery
                recents = RecentSearches.load(bookID)
                // El teclado solo para buscar algo nuevo: con lo de antes a la vista, tapaba todos sus
                // resultados (ronda 5, A4).
                if part == .search, query.isEmpty { searchFocused = true }
            }
            .keepsDraft($query, as: "búsqueda")
            .keepsDraft($part, as: "parte")
            .onChange(of: controller.searchProgress == nil) { _, done in
                recents = RecentSearches.load(bookID)
                // En una ventana baja el teclado tapaba todos los resultados (ronda 1, el Duo cerrado
                // acostado; ronda 5, A4, también de pie): al terminar de buscar se baja solo; tocar el
                // campo lo vuelve a abrir.
                if done, window.size.height < Theme.Window.roomyHeight, !controller.searchResults.isEmpty { searchFocused = false }
            }
        }
        .presentationDetents([.large])
    }

    // MARK: Índice

    @ViewBuilder
    private var contents: some View {
        if controller.contents.isEmpty {
            EmptyState(title: "Este libro no trae índice", message: "Puedes moverte con la barra de avance o buscar una palabra.")
        } else {
            LazyVStack(spacing: 0) {
                ForEach(controller.contents) { entry in
                    Button {
                        if let href = entry.href { controller.goTo(target: href) }
                        dismiss()
                    } label: {
                        ContentsRow(label: entry.label, depth: entry.depth, isCurrent: isCurrent(entry))
                    }
                    .buttonStyle(.plain)
                    .disabled(entry.href == nil)
                }
            }
        }
    }

    private func isCurrent(_ entry: ReaderController.ContentsEntry) -> Bool {
        guard let current = controller.location?.chapterHref, let href = entry.href else {
            return entry.label == controller.location?.chapter
        }
        return href == current
    }

    // MARK: Buscar

    /// Los resultados juntos por capítulo, en el orden del libro.
    private struct ChapterGroup: Identifiable {
        let chapter: String
        var results: [ReaderController.SearchResult]
        /// Su propio nombre, no el de su primer resultado: en la misma lista perezosa, dos filas con el
        /// mismo nombre dejan una en blanco; el primer resultado de cada capítulo no se veía (ronda 4, A26).
        var id: String { "capítulo \(results.first?.id ?? 0)" }
    }

    private var groups: [ChapterGroup] {
        controller.searchResults.reduce(into: []) { groups, result in
            if groups.last?.chapter == result.chapter {
                groups[groups.count - 1].results.append(result)
            } else {
                groups.append(ChapterGroup(chapter: result.chapter, results: [result]))
            }
        }
    }

    /// Dónde va «Aquí vas» (`SearchHere`, del paquete, con su prueba): antes de los resultados de tu
    /// página, nunca entre ellos (ronda 7, A19; ronda 8, C10).
    private var nextAhead: Int? {
        guard let here = controller.location?.fraction else { return nil }
        let results = controller.searchResults
        return SearchHere.markBefore(pages: results.map(\.page), fractions: results.map(\.fraction),
                                     here: here, page: controller.location?.page).map { results[$0].id }
    }

    private var searchIsEmpty: Bool {
        !controller.searchedQuery.isEmpty && controller.searchProgress == nil && controller.searchResults.isEmpty
    }

    /// Sin pliegue (el Duo cerrado, un iPhone; también si se abre como hoja, que es su propia ventana),
    /// el campo va abajo, al pulgar, como en Buscar (R2-D6-B): en el libro iba arriba y en Buscar abajo
    /// (ronda 7, A18). Abierto de pie va en la mitad de arriba con el teclado abajo, y el campo arriba. En
    /// una ventana baja (junto al libro, acostado) también arriba: abajo dejaba un solo resultado a la
    /// vista y un hueco bajo el campo (ronda 8, A5).
    private var fieldBelow: Bool { window.fold == nil && !window.isShort }

    private var searchField: some View {
        SearchField(prompt: SearchWording.inBook, shortPrompt: SearchWording.title, text: $query, focused: $searchFocused,
                    onSubmit: { controller.search(query); searchFocused = false },
                    onClear: { controller.clearSearch() })
    }

    private var search: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            if !fieldBelow { searchField }
            if let progress = controller.searchProgress {
                // Cuánto lleva: los resultados van apareciendo abajo mientras busca.
                HStack(spacing: Theme.Space.s) {
                    ThinProgress(value: progress)
                    Text("\(progress.percentText) del libro · \(foundText)")
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(Theme.secondaryInk)
                        .layoutPriority(1)
                }
            } else if !controller.searchResults.isEmpty {
                Text(resultsLine)
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryInk)
            }
            if searchIsEmpty && controller.searchedQuery.count >= 2 {
                EmptyState(title: "No aparece «\(controller.searchedQuery.isolated)» en este libro",
                           message: "Busqué en todo el libro, sin importar acentos ni mayúsculas. Revisa cómo se escribe o prueba con una sola palabra.")
            }
            if controller.searchResults.isEmpty && controller.searchProgress == nil {
                recentList
            }
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(groups) { group in
                    SearchChapterHeading(title: group.chapter, count: group.results.count)
                    ForEach(group.results) { result in
                        if result.id == nextAhead, let page = controller.location?.page {
                            HereMark(text: "Aquí vas · pág. \(page)")
                        }
                        Button {
                            if let index = controller.searchResults.firstIndex(of: result) {
                                controller.goToResult(index)
                            }
                            dismiss()
                        } label: {
                            SearchResultRow(before: result.before, match: result.match, after: result.after,
                                            place: place(of: result))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(accessibilityLabel(for: result))
                    }
                }
            }
        }
        // Busca sola al dejar de escribir (desde tres letras); la tecla «Buscar» también.
        .task(id: query) {
            let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard text.count >= Theme.Reader.searchMinLetters, text != controller.searchedQuery else { return }
            try? await Task.sleep(for: .seconds(Theme.Reader.searchPause))
            guard !Task.isCancelled else { return }
            controller.search(text)
        }
    }

    /// Las búsquedas recientes de este libro (sin lo que se está buscando ahora).
    @ViewBuilder
    private var recentList: some View {
        let shown = recents.filter { $0.text != controller.searchedQuery }
        if !shown.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader("Búsquedas recientes")
                    .padding(.top, Theme.Space.l)
                    .padding(.bottom, Theme.Space.xs)
                ForEach(shown) { item in
                    RecentSearchRow(text: item.text, count: item.count) {
                        query = item.text
                        controller.search(item.text)
                    }
                }
                Button("Borrar recientes") {
                    RecentSearches.clear(bookID)
                    recents = []
                }
                .font(.footnote)
                .foregroundStyle(Theme.secondaryInk)
                .frame(minHeight: Theme.Size.tapTarget)
                .buttonStyle(.plain)
            }
        }
    }

    private func place(of result: ReaderController.SearchResult) -> String {
        if let page = result.page { return "pág. \(page)" }
        return result.fraction.percentText
    }

    private func accessibilityLabel(for result: ReaderController.SearchResult) -> String {
        let number = (controller.searchResults.firstIndex(of: result) ?? 0) + 1
        let place = [result.chapter, result.page.map { "página \($0)" }].compactMap { $0 }.joined(separator: ", ")
        return "Resultado \(number) de \(controller.searchResults.count), \(place). "
            + result.before + result.match + result.after
    }

    private var foundText: String {
        controller.searchResults.count.counted("encontrado", "encontrados")
    }

    private var resultsLine: String {
        let count = controller.searchResults.count, chapters = groups.count
        if count >= 300 { return "Los primeros 300 resultados: prueba con más palabras." }
        let results = count.counted("resultado", "resultados")
        return chapters <= 1 ? results : "\(results) en \(chapters.counted("capítulo", "capítulos"))"
    }

    // MARK: Marcas

    @ViewBuilder
    private var highlightList: some View {
        if highlights.isEmpty && bookmarks.isEmpty {
            EmptyState(title: "Sin marcas en este libro",
                       message: "Toca la cinta arriba para marcar una página, o mantén el dedo sobre el texto y elige «Subrayar». Aquí las encuentras para volver.")
        } else {
            VStack(alignment: .leading, spacing: Theme.Space.xl) {
                if !bookmarks.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        SectionHeader("Marcadores")
                        ForEach(bookmarks) { mark in
                            Button {
                                controller.goTo(target: mark.cfi)
                                dismiss()
                            } label: {
                                ContentsRow(label: "\(mark.fraction.percentText) · \(mark.excerpt ?? "Página marcada")")
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button(role: .destructive) { library.removeBookmark(id: mark.id) } label: {
                                    Label("Quitar marcador", systemImage: "bookmark.slash")
                                }
                            }
                        }
                    }
                }
                if !highlights.isEmpty {
                    VStack(alignment: .leading, spacing: Theme.Space.l) {
                        SectionHeader("Subrayados")
                        ForEach(highlights) { highlight in
                            Button {
                                if let cfi = highlight.cfi {
                                    controller.goTo(target: cfi)
                                    dismiss()
                                }
                            } label: {
                                QuoteBlock(label: label(for: highlight), text: highlight.quote, note: highlight.note)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                if let cfi = highlight.cfi {
                                    Button(role: .destructive) { controller.removeHighlight(cfi: cfi) } label: {
                                        Label("Borrar subrayado", systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }
                }
            }
            // El primer rótulo a la misma altura que la primera entrada del Índice.
            .padding(.top, Theme.Space.rowY)
        }
    }

    /// «12 nov», y de dónde vino si no se encontró su lugar en este libro.
    private func label(for highlight: Annotation) -> String {
        let day = highlight.createdAt.esDayMonth
        guard highlight.cfi == nil else { return day }
        let origin = highlight.source == "calibre" ? "de Calibre" : "de Readwise"
        return "\(day) · \(origin), sin lugar en este libro"
    }
}

/// Las últimas búsquedas en cada libro (y, sin libro, las de la pestaña Buscar),
/// guardadas solo en este dispositivo.
enum RecentSearches {
    struct Item: Codable, Identifiable, Equatable {
        let text: String
        let count: Int
        var id: String { text }
    }

    private static func key(_ bookID: UUID?) -> String? { bookID.map { "reader.searches.\($0.uuidString)" } ?? "search.recent.library" }

    static func load(_ bookID: UUID?) -> [Item] {
        guard let key = key(bookID), let data = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([Item].self, from: data)) ?? []
    }

    /// La más nueva primero, sin repetir, hasta `Theme.Reader.recentSearches`.
    static func add(_ text: String, count: Int, for bookID: UUID?) -> [Item] {
        guard let key = key(bookID) else { return [] }
        var items = load(bookID).filter { $0.text.localizedCaseInsensitiveCompare(text) != .orderedSame }
        items.insert(Item(text: text, count: count), at: 0)
        items = Array(items.prefix(Theme.Reader.recentSearches))
        // En el estudio del Duo las recientes no cambian de una captura a otra.
        if LaunchOptions.frozen { return load(bookID) }
        UserDefaults.standard.set(try? JSONEncoder().encode(items), forKey: key)
        return items
    }

    /// El estudio del Duo: las recientes de la pestaña Buscar, siempre las mismas.
    static func freeze(_ items: [(text: String, count: Int)]) {
        guard let key = key(nil) else { return }
        UserDefaults.standard.set(try? JSONEncoder().encode(items.map { Item(text: $0.text, count: $0.count) }), forKey: key)
    }

    static func clear(_ bookID: UUID?) {
        guard let key = key(bookID) else { return }
        UserDefaults.standard.removeObject(forKey: key)
    }
}
