import LectoraCore
import SwiftUI

/// Cuaderno: tus notas (Markdown en Gabinete/Notas) y tus subrayados.
struct NotebookScreen: View {
    enum Part: String, CaseIterable, Identifiable {
        case notes = "Notas"
        case highlights = "Subrayados"
        var id: Self { self }
    }

    /// Orden de los subrayados.
    enum HighlightOrder: String, CaseIterable, Identifiable {
        case recent = "Recientes"
        case books = "Por libro"
        var id: Self { self }
        var icon: String { self == .recent ? "clock" : "books.vertical" }
    }

    @EnvironmentObject private var model: AppModel
    @State private var part: Part = LaunchOptions.screen == "highlights" ? .highlights : .notes
    @State private var order: HighlightOrder = .recent
    @State private var path = NavigationPath()
    /// Subrayado que se lleva a una nota (toque largo en el Cuaderno).
    @State private var toNote: Annotation?
    /// La nota que deslizaste para borrar: se pregunta antes, como en la nota misma.
    @State private var deleting: Note?
    @State private var errorMessage: String?

    private var highlights: [Annotation] { model.annotations.allAnnotations() }
    private var notes: [Note] { model.notes.notes }

    private func shelfBook(_ id: UUID) -> ShelfBook? {
        model.shelfBook(id: id.uuidString)
    }

    var body: some View {
        // Con el Duo abierto, la lista a la izquierda y la nota abierta a la derecha, con la lista | detalle
        // de iOS (D-10C). Al llegar, la derecha ya trae tu nota más reciente (D2-B).
        NativeSplit(path: $path, opens: { path in if let note = notes.first { path.append(NoteRef(fileName: note.fileName)) } }, listing: part) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ScreenHeading(title: "Cuaderno") {
                        #if os(iOS)
                        // En la Mac, Ajustes vive en Gabinete › Ajustes… (⌘,): sin engrane en el contenido.
                        SettingsButton(opensForCapture: true)
                        #endif
                        // El acento verde de la pantalla, siempre al final: escribir una nota.
                        AccentIconButton(systemImage: "plus", label: "Nota nueva") { path.append(NoteRef.new()) }
                    }
                    #if os(macOS)
                    // En la Mac, el selector de dos partes de Buscar: las pestañas subrayadas del iPhone quedaban
                    // chicas y perdidas en una ventana ancha (crítica del 10 dic 2026).
                    SegmentedChoice(options: Part.allCases, selection: $part) { Text($0.rawValue) }
                        .padding(.top, Theme.Space.s)
                    #else
                    FilterBar(items: Part.allCases, selection: $part) { $0.rawValue }
                        .padding(.top, Theme.Space.s)
                    #endif

                    summary

                    Group {
                        switch part {
                        case .notes: notesList
                        case .highlights:
                            switch order {
                            case .recent: recent
                            case .books: byBook
                            }
                        }
                    }
                    .padding(.top, part == .notes ? Theme.Space.xs : Theme.Space.l)
                }
                .screenContent()
            }
            // Al doblar o desdoblar, la lista sigue donde ibas: Notas y Subrayados cada una en lo suyo (C15).
            .keepsScroll(part.rawValue)
            .screen()
            .sidePanel(item: $toNote, typing: true) { highlight in
                NoteLinkSheet(annotation: highlight, bookTitle: shelfBook(highlight.bookID)?.title ?? highlight.bookTitle ?? MetadataCleaner.untitled)
            }
            .question("¿Borrar «\((deleting?.title ?? "esta nota").isolated)»?", item: $deleting) { note in
                Button("Borrar la nota", role: .destructive) { delete(note) }
                Button("Conservar la nota", role: .cancel) {}
            } message: { _ in
                Text("Muevo el archivo a Recuperación dentro de Notas. Puedes devolverlo a Notas desde esa carpeta.")
            }
            .errorAlert("No pude borrar la nota", message: $errorMessage, back: "Volver al Cuaderno")
            .onAppear(perform: openForScreenshots)
            .onAppear { openRequested(model.requestedNote) }
            .onChange(of: model.requestedNote) { _, note in openRequested(note) }
        } placeholder: {
            FoldPlaceholder(title: "Elige una nota") { "Toca una nota o un subrayado \($0) y aquí lo lees o lo escribes, con tu lista a la vista." }
        }
    }

    /// «4 notas» o el orden de los subrayados. Dónde viven las notas lo dice Ajustes › Tu Gabinete:
    /// «4 NOTAS · EN NOTAS» se leía raro.
    @ViewBuilder
    private var summary: some View {
        // Sin nada que contar no digo «0 notas» junto a «Sin notas todavía» (auditoría 8).
        switch part {
        case .notes where notes.isEmpty, .highlights where highlights.isEmpty:
            EmptyView()
        case .notes:
            CountLine(text: notes.count.counted("nota", "notas"))
        case .highlights:
            CountLine(text: highlights.count.counted("subrayado", "subrayados")) {
                SortMenu(options: HighlightOrder.allCases, selection: $order, icon: \.icon) { $0.rawValue }
            }
        }
    }

    @ViewBuilder
    private var notesList: some View {
        if notes.isEmpty {
            EmptyState(title: "Sin notas todavía",
                       message: "Escribe ideas, resúmenes o lo que te dejó un libro. Para enlazar un libro, abre dos corchetes y elige su título de tu biblioteca; desde el lector llevas tus subrayados a una nota. Cada nota es un archivo de texto en la carpeta Notas de tu Gabinete, que abre también Obsidian.",
                       actionTitle: "Nota nueva", systemImage: "plus") { path.append(NoteRef.new()) }
        } else {
            LazyVStack(spacing: 0) {
                ForEach(notes) { note in
                    FoldLink(value: NoteRef(fileName: note.fileName)) { NoteRow(note: note, isInLibrary: { model.shelfBook(titled: $0) != nil }) }
                        .buttonStyle(.plain)
                        // Deslizar a la izquierda: borrarla (se pregunta antes, como en la nota).
                        .swipeActions(allowsFullSwipe: false) {
                            SwipeRowAction(title: "Borrar", systemImage: "trash", role: .destructive) { deleting = note }
                        }
                }
            }
            .swipeableRows()
        }
    }

    /// Borra la nota que deslizaste. Si era la que estaba abierta a la derecha (Duo abierto), la página
    /// vuelve a «Elige una nota»: no se queda mostrando un archivo que ya no existe.
    private func delete(_ note: Note) {
        do {
            try model.notes.delete(fileName: note.fileName, original: note.text)
            path = NavigationPath()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// La nota que pidieron Siri o Spotlight: sola en la pila, como si la tocaras en la lista.
    private func openRequested(_ fileName: String?) {
        guard let fileName, model.notes.note(fileName: fileName) != nil else { return }
        part = .notes
        path = NavigationPath([NoteRef(fileName: fileName)])
        model.requestedNote = nil
    }

    /// Capturas automáticas: `-screenshot.screen note` abre la primera nota (`noteEdit`, ya escribiendo).
    private func openForScreenshots() {
        if LaunchOptions.screen == "note" || LaunchOptions.screen == "noteEdit", path.isEmpty, let first = notes.first {
            path.append(NoteRef(fileName: first.fileName, writes: LaunchOptions.screen == "noteEdit"))
        }
    }

    @ViewBuilder
    private var recent: some View {
        if highlights.isEmpty {
            EmptyState(title: "Sin subrayados todavía",
                       message: "Mantén el dedo sobre el texto mientras lees y elige «Subrayar». Lo que marques aparece aquí.",
                       actionTitle: model.currentBook?.state.openAction, action: model.continueReading)
        } else {
            VStack(alignment: .leading, spacing: Theme.Space.xl) {
                ForEach(highlights) { highlight in
                    QuoteBlock(label: shelfBook(highlight.bookID)?.title ?? highlight.bookTitle, text: highlight.quote, note: highlight.note)
                        .contextMenu {
                            Button { toNote = highlight } label: { Label(SelectionAction.toNote.title, systemImage: SelectionAction.toNote.symbol) }
                        }
                        // Deslizar a la derecha: lo mismo que el toque largo, llevarlo a una nota.
                        .swipeActions(edge: .leading) {
                            SwipeRowAction(title: SelectionAction.toNote.title, systemImage: SelectionAction.toNote.symbol) { toNote = highlight }
                        }
                }
            }
            .swipeableRows()
        }
    }

    @ViewBuilder
    private var byBook: some View {
        let grouped = Dictionary(grouping: highlights, by: \.bookID)
        let groups = grouped
            .compactMap { id, items in shelfBook(id).map { BookCount(book: $0, count: items.count) } }
            .sorted { $0.book.title.localizedStandardCompare($1.book.title) == .orderedAscending }
        // Lo que llegó de Readwise de libros que no están en tu biblioteca.
        let outside = grouped.filter { shelfBook($0.key) == nil }
            .map { OutsideBook(id: $0.key, title: $0.value.first?.bookTitle ?? MetadataCleaner.untitled,
                               author: $0.value.first?.bookAuthor, highlights: $0.value) }
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        if groups.isEmpty && outside.isEmpty {
            EmptyState(title: "Sin libros subrayados", message: "Aquí verás cada libro con el número de subrayados que tiene.",
                       actionTitle: model.currentBook?.state.openAction, action: model.continueReading)
        } else {
            LazyVStack(spacing: 0) {
                ForEach(groups) { group in
                    FoldLink(value: group.book) {
                        BookRow(book: group.book, detail: group.book.author) {
                            Text("\(group.count)").monospacedDigit()
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            if !outside.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Space.l) {
                    SectionHeader("Fuera de tu biblioteca")
                    Text("Subrayados que llegaron de Readwise (Kindle, Apple Books…) de libros que no tienes en Gabinete.")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryInk)
                    ForEach(outside) { book in
                        VStack(alignment: .leading, spacing: Theme.Space.l) {
                            TitleDetailRow(title: book.title, detail: book.author)
                            ForEach(book.highlights) { QuoteBlock(text: $0.quote, note: $0.note) }
                        }
                    }
                }
                .padding(.top, Theme.Space.xxl)
            }
        }
    }
}

/// Un libro que solo existe en Readwise, con sus subrayados.
private struct OutsideBook: Identifiable {
    let id: UUID
    let title: String
    let author: String?
    let highlights: [Annotation]
}

private struct BookCount: Identifiable {
    let book: ShelfBook
    let count: Int
    var id: String { book.id }
}
