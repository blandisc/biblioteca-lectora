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
    /// Lo que acabas de quitar desde aquí, mientras «Deshacer» sigue a la vista (AU-1, 9 dic 2026): antes un
    /// toque equivocado en el menú se llevaba el marcador o el subrayado, nota incluida, sin vuelta.
    @State private var removedMark: Bookmark?
    @State private var removedLoose: Annotation?
    @FocusState private var searchFocused: Bool
    @Environment(\.windowLayout) private var window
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
            // «Deshacer» antes del campo de abajo: así sale arriba de él (y del teclado), no encima.
            .undoNotice($removedMark, lasts: Theme.Motion.readingUndoWindow, symbol: "bookmark.slash",
                        text: { _ in "Quité el marcador." }) { library.restoreBookmark($0) }
            .undoNotice($controller.removedHighlight, lasts: Theme.Motion.readingUndoWindow, symbol: "highlighter",
                        text: { _ in "Quité el subrayado." }) { controller.undoRemove($0) }
            .undoNotice($removedLoose, lasts: Theme.Motion.readingUndoWindow, symbol: "highlighter",
                        text: { _ in "Quité el subrayado." }) { _ = controller.changeLoose($0, restoring: true) }
            .errorAlert("No pude cambiar el subrayado", message: $controller.looseError, back: "Volver a las marcas")
            .oneNoticeAtATime($removedMark, $controller.removedHighlight)
            .oneNoticeAtATime($controller.removedHighlight, $removedLoose)
            .oneNoticeAtATime($removedLoose, $removedMark)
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
                // El teclado solo para buscar algo nuevo: con lo de antes a la vista, tapaba todos sus
                // resultados (ronda 5, A4).
                if part == .search, query.isEmpty { searchFocused = true }
            }
            .keepsDraft($query, as: "búsqueda")
            .keepsDraft($part, as: "parte")
            .onChange(of: controller.searchProgress == nil) { _, done in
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
                        guard let href = entry.href else { return }
                        controller.goTo(target: href)
                        dismiss()
                    } label: {
                        ContentsRow(label: entry.label, depth: entry.depth, isCurrent: isCurrent(entry))
                    }
                    .buttonStyle(.plain)
                    .disabled(entry.href == nil)
                    // Sin destino no cierra la hoja ni finge moverte: se ve apagado (AU-1).
                    .opacity(entry.href == nil ? Theme.Emphasis.folio : Theme.Emphasis.full)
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
            BookSearchResults(controller: controller, bookID: bookID, query: $query) { dismiss() }
        }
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
                                Button(role: .destructive) {
                                    library.removeBookmark(id: mark.id)
                                    withAnimation(Theme.Motion.standard) { removedMark = mark }
                                } label: {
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
                            if let cfi = highlight.cfi {
                                Button {
                                    controller.goTo(target: cfi)
                                    dismiss()
                                } label: {
                                    QuoteBlock(label: label(for: highlight), text: highlight.quote, note: highlight.note)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button(role: .destructive) { controller.removeHighlight(cfi: cfi) } label: {
                                        Label("Borrar subrayado", systemImage: "trash")
                                    }
                                }
                            } else {
                                // Sin lugar en este libro no lleva a ningún lado: no parece botón (antes un toque no
                                // hacía nada) y su rótulo dice por qué. Se puede borrar igual (AU-1).
                                QuoteBlock(label: label(for: highlight), text: highlight.quote, note: highlight.note)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .opacity(Theme.Emphasis.folio)
                                    .contentShape(Rectangle())
                                    .contextMenu {
                                        Button(role: .destructive) { removeLoose(highlight) } label: {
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

    private func removeLoose(_ highlight: Annotation) {
        guard controller.changeLoose(highlight, restoring: false) else { return }
        withAnimation(Theme.Motion.standard) { removedLoose = highlight }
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
