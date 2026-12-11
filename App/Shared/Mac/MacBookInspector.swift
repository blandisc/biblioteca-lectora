#if os(macOS)
import LectoraCore
import SwiftUI
import UniformTypeIdentifiers

/// La ficha a la derecha de la tabla (MG-1). Con un libro, todos sus datos; con varios,
/// lo que cambies se aplica a todos (lo que dejes en blanco no se toca).
struct MacBookInspector: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var library: LibraryStore
    let ids: Set<UUID>

    @State private var draft = Draft()
    @State private var loaded = Draft()
    /// El libro como estaba al abrir la ficha: al guardar solo se escribe lo que cambiaste
    /// desde entonces, encima del libro de ahora (auditoría 1).
    @State private var loadedBook: Book?
    @State private var errorMessage: String?
    /// Mientras se buscan los datos en internet: la ficha lo dice, no corre en silencio (C8).
    @State private var finding = false
    /// Cambiar la portada (MX-B): una imagen de tu Mac o una de internet, como en el iPhone.
    @State private var choosingCoverFile = false
    @State private var choosingInternetCover = false
    /// Las portadas de internet de este libro, en fila bajo la portada, como en Editar datos del iPhone.
    @State private var webCovers: [URL] = []
    @State private var pickedCover: URL?
    /// La portada que tenía antes de elegir una de internet: «Antes: tu portada» la regresa.
    @State private var previousCover: Data?
    /// Una nota del libro abierta desde la ficha.
    @State private var openNote: NoteRef?

    private var books: [Book] { books(ids) }

    private func books(_ ids: Set<UUID>) -> [Book] {
        let found = ids.compactMap { library.book(id: $0) }.sorted { $0.title < $1.title }
        #if DEBUG
        // Capturas: `-screenshot.long` enseña el libro elegido con datos larguísimos, solo en
        // pantalla (no se guarda), para revisar que la ficha corte con «…» (UX-3b).
        if UserDefaults.standard.bool(forKey: "screenshot.long") {
            return found.map { book in
                var long = book
                long.title = "Historia verdadera de la conquista de la Nueva España escrita por uno de sus conquistadores"
                long.authors = ["Bernal Díaz del Castillo Fernández de Córdoba y Grijalva", "Juan Ginés de Sepúlveda y Montenegro"]
                long.series = "Crónicas de Indias y relaciones del siglo dieciséis"
                long.publisher = "Imprenta del Reino, por Francisco Martínez Abad y herederos"
                long.tags = ["Crónicas", "Historia de México", "Siglo XVI", "Conquista"]
                return long
            }
        }
        #endif
        return found
    }

    var body: some View {
        Group {
            if books.isEmpty {
                EmptyState(title: EmptyCopy.chooseBook.title, message: EmptyCopy.chooseBook.message, systemImage: "book.closed", style: .mac)
            } else if books.count == 1, let book = books.first {
                single(book)
            } else {
                many(books)
            }
        }
        // De papel, como la tabla (auditoría 6): la ficha se veía con el gris del sistema.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .macPaper()
        .onAppear(perform: load)
        // M12: al cambiar de libro se guarda lo que dejaste escrito, como en Finder o Fotos;
        // antes se perdía sin aviso.
        .onChange(of: ids) { old, _ in
            if draft != loaded { save(old) }
            load()
        }
        .onDisappear { if draft != loaded { save(ids) } }
        // El libro cambió por fuera (lo abriste y pasó a «Leyendo», llegó de iCloud): si no estás
        // escribiendo nada, la ficha enseña lo de ahora y no lo de cuando la abriste.
        .onChange(of: books.map(Draft.init)) { _, _ in if draft == loaded { load() } }
        .onChange(of: books.map { model.shelfBook(id: $0.id.uuidString)?.state }) { _, _ in if draft == loaded { load() } }
        .errorAlert("No pude guardar los datos", message: $errorMessage, back: "Volver a la ficha")
    }

    // MARK: Un libro

    private func single(_ book: Book) -> some View {
        let shelf = model.shelfBook(id: book.id.uuidString)
        return Form {
            Section {
                HStack(alignment: .top, spacing: Theme.Space.l) {
                    CoverView(title: book.title, author: shelf?.author ?? "",
                              style: shelf?.cover ?? .generated(for: book.title), image: shelf?.coverImage)
                        .frame(width: Theme.Mac.inspectorCover.width, height: Theme.Mac.inspectorCover.height)
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        // Un título largo se corta con «…» en vez de empujar la ficha (regla 9).
                        Text(book.title).font(.rowTitle).foregroundStyle(Theme.ink)
                            .lineLimit(Theme.Size.labelLines).truncationMode(.tail)
                        Text(shelf?.author ?? "").foregroundStyle(Theme.secondaryInk)
                            .lineLimit(1).truncationMode(.tail)
                        if let shelf, shelf.progress > 0 {
                            Text("\(shelf.progress.percentText) leído").foregroundStyle(Theme.secondaryInk).monospacedDigit()
                        }
                    }
                }
                // Leer, como el doble clic en la tabla, y cambiar la portada.
                HStack(spacing: Theme.Space.s) {
                    if let shelf {
                        Button { model.open(shelf) } label: { Label(shelf.state.openAction, systemImage: shelf.state.symbol) }
                            .disabled(shelf.file == nil)
                            .help("Abrir el libro en su ventana")
                    }
                    Menu("Cambiar portada") {
                        Button("Elegir una imagen…") { choosingCoverFile = true }
                        Button("Buscar portada en internet…") { choosingInternetCover = true }
                    }
                    .help("Cambiar la portada")
                }
                // Acciones en tinta, no en verde (regla 1), en claro y en oscuro.
                .tint(Theme.ink)
                if !webCovers.isEmpty {
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        Text("\(Image(systemName: "globe")) De internet")
                            .font(.fieldHint).foregroundStyle(Theme.secondaryInk)
                        HStack(spacing: Theme.Space.s) {
                            ForEach(webCovers, id: \.self) { url in
                                CoverChoiceCell(option: .remote(url), selection: coverChoice(for: book),
                                                width: Theme.Size.editorWebCover, showsLabel: false)
                            }
                        }
                        if pickedCover != nil, previousCover != nil {
                            FieldAction(prefix: "Antes", value: "tu portada", symbol: "arrow.uturn.backward") {
                                coverChoice(for: book).wrappedValue = nil
                            }
                        }
                    }
                }
            }
            annotations(of: book)
            if !book.formatOptions.isEmpty {
                Section("Formatos") {
                    FormatList(options: book.formatOptions,
                               folder: library.fileURL(for: book)?.deletingLastPathComponent()) { file in
                        do { try library.chooseFormat(file, of: book.id) } catch { errorMessage = error.localizedDescription }
                    } remove: { file in
                        do { try library.removeFormat(file, of: book.id) } catch { errorMessage = error.localizedDescription }
                    }
                }
            }
            Section(BookSection.book.rawValue) {
                // Lo que trajo internet bajo cada campo, con «Antes» para volver, como en el iPhone.
                let web = library.reviews[book.id] ?? []
                TextField("Título", text: $draft.title).oneLine()
                    .suggesting(current: draft.title, original: book.title, suggestions: web.map(\.title)) { draft.title = $0 }
                TextField("Autores", text: $draft.authors, prompt: .fieldPrompt("Sepáralos con &")).oneLine()
                    .suggesting(current: draft.authors, original: BookFields.authorsText(book.authors),
                                suggestions: web.map { BookFields.authorsText($0.authors.map(TextMatch.readableAuthor)) }) { draft.authors = $0 }
                VStack(alignment: .leading, spacing: 0) {
                    TextField("Serie", text: $draft.series).oneLine()
                        .suggesting(current: draft.series, original: book.series ?? "", suggestions: web.compactMap(\.series)) { draft.series = $0 }
                    if BookFields.seriesLooksLikeCollection(series: draft.series, publisher: draft.publisher) {
                        Text("Parece la colección de la editorial, no una serie de libros.")
                            .font(.fieldHint).foregroundStyle(Theme.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                        FieldAction(value: "Quitar la serie", symbol: "xmark") { draft.series = "" }
                    }
                }
                // Solo con serie: sin ella, «Número en la serie» era un renglón vacío que no decía nada (10 dic 2026).
                if !draft.series.trimmingCharacters(in: .whitespaces).isEmpty || !draft.seriesIndex.isEmpty {
                    TextField("Número en la serie", text: $draft.seriesIndex).oneLine()
                    if SeriesIndexInput(draft.seriesIndex).isInvalid {
                        Text(SeriesIndexInput.hint).font(.fieldHint).foregroundStyle(Theme.secondaryInk)
                    }
                }
            }
            Section(BookSection.edition.rawValue) {
                let web = library.reviews[book.id] ?? []
                TextField("Editorial", text: $draft.publisher).oneLine()
                    .suggesting(current: draft.publisher, original: book.publisher ?? "", suggestions: web.compactMap(\.publisher)) { draft.publisher = $0 }
                TextField("Publicado", text: $draft.published, prompt: .fieldPrompt(BookFields.publishedPrompt)).oneLine()
                    .suggesting(current: draft.published, original: book.published ?? "", suggestions: web.compactMap(\.published)) { draft.published = $0 }
                TextField("ISBN", text: $draft.isbn).oneLine()
                    .suggesting(current: draft.isbn, original: book.identifiers["isbn"] ?? "", suggestions: web.compactMap(\.isbn)) { draft.isbn = $0 }
                LanguagePicker(code: $draft.language)
            }
            Section(BookSection.reading.rawValue) {
                StatusPicker(status: $draft.status)
                LabeledContent("Valoración") { RatingPicker(rating: $draft.rating) }
                TextField("Etiquetas", text: $draft.tags, prompt: .fieldPrompt("Sepáralas con comas")).oneLine()
            }
            Section(BookSection.summary.rawValue) {
                // Con la letra y el fondo del resto de la ficha, no un recuadro blanco aparte.
                TextEditor(text: $draft.summary)
                    .font(.prose)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: Theme.Mac.summary)
            }
            buttons(count: 1)
        }
        .formScreen()
        .task(id: book.id) {
            pickedCover = nil; previousCover = nil
            webCovers = await library.webCovers(for: book)
        }
        #if DEBUG
        // Capturas: con un libro elegido (`-screenshot.pick Rayuela`), `-screenshot.inspector note`
        // abre su primera nota y `cover`, «Buscar portada en internet…», como el clic.
        .task(id: book.id) {
            switch UserDefaults.standard.string(forKey: "screenshot.inspector") {
            case "note": openNote = model.notes.notes(linking: book.title).first.map { NoteRef(fileName: $0.fileName) }
            case "cover": choosingInternetCover = true
            default: break
            }
        }
        #endif
        .fileImporter(isPresented: $choosingCoverFile, allowedContentTypes: [.image]) { result in
            setCover(result, for: book)
        }
        .sheet(isPresented: $choosingInternetCover) {
            CoverPickerSheet(bookID: book.id)
                .environmentObject(model)
                .frame(width: Theme.Mac.sheet.width, height: Theme.Mac.sheet.height)
        }
        // Al cerrarla se olvida lo que llevabas en ella (ronda 4, C11).
        .onChange(of: openNote?.token) { old, _ in
            if let old { NotesStore.shared.closeNote(old) }
        }
        .sheet(item: $openNote) { ref in
            NavigationStack {
                NoteScreen(ref: ref)
                    // En una hoja no hay barra arriba que deje su aire (en la ventana sí): el que le toca.
                    .contentMargins(.top, Theme.Space.screenTopInSheet, for: .scrollContent)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Volver a la ficha") { openNote = nil }
                        }
                    }
            }
            .environmentObject(model)
            .frame(width: Theme.Mac.sheet.width, height: Theme.Mac.sheet.height)
        }
    }

    /// Los subrayados y las notas del libro, los primeros (`Lists.inspectorItems`): cada uno
    /// se abre con un clic, el subrayado en su página y la nota en su hoja.
    @ViewBuilder
    private func annotations(of book: Book) -> some View {
        let highlights = model.annotations.annotations(forBook: book.id)
        let notes = model.notes.notes(linking: book.title)
        if !highlights.isEmpty {
            Section(highlights.count.counted("subrayado", "subrayados")) {
                ForEach(highlights.prefix(Theme.Lists.inspectorItems)) { highlight in
                    Button { model.openPassage(annotationID: highlight.id) } label: {
                        Text(highlight.quote)
                            .font(.quote)
                            .foregroundStyle(Theme.ink)
                            .lineLimit(Theme.Size.labelLines)
                            .truncationMode(.tail)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Abrir el libro en este subrayado")
                }
                if highlights.count > Theme.Lists.inspectorItems {
                    Text("y \(highlights.count - Theme.Lists.inspectorItems) más en el libro")
                        .foregroundStyle(Theme.secondaryInk)
                }
            }
        }
        if !notes.isEmpty {
            Section(notes.count.counted("nota", "notas")) {
                ForEach(notes.prefix(Theme.Lists.inspectorItems)) { note in
                    Button { openNote = NoteRef(fileName: note.fileName) } label: {
                        Label(note.title, systemImage: "note.text")
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Abrir la nota")
                }
                if notes.count > Theme.Lists.inspectorItems {
                    Text("y \(notes.count - Theme.Lists.inspectorItems) más en el Cuaderno")
                        .foregroundStyle(Theme.secondaryInk)
                }
            }
        }
    }

    /// Elegir una portada de internet la pone en el libro en el momento, como «Elegir una imagen…»; quitarla
    /// regresa la que tenía.
    private func coverChoice(for book: Book) -> Binding<CoverChoiceRow.Option?> {
        Binding(
            get: { pickedCover.map { .remote($0) } },
            set: { choice in
                switch choice {
                case .remote(let url)?:
                    Task {
                        guard let (data, _) = try? await URLSession.shared.data(from: url),
                              let current = library.book(id: book.id) else { return }
                        if pickedCover == nil { previousCover = library.coverData(for: current) }
                        do { _ = try library.update(current, cover: data); pickedCover = url }
                        catch { errorMessage = error.localizedDescription }
                    }
                default:
                    guard let previousCover, let current = library.book(id: book.id) else { return }
                    do { _ = try library.update(current, cover: previousCover); pickedCover = nil; self.previousCover = nil }
                    catch { errorMessage = error.localizedDescription }
                }
            }
        )
    }

    /// La portada elegida de un archivo: se guarda en el libro como en el iPhone (`update(_:cover:)`).
    /// Lo que dejaste escrito en la ficha se queda como estaba.
    private func setCover(_ result: Result<URL, Error>, for book: Book) {
        do {
            let url = try result.get()
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)
            guard let current = library.book(id: book.id) else { return }
            _ = try library.update(current, cover: data)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: Varios libros

    private func many(_ books: [Book]) -> some View {
        Form {
            Section {
                Text(books.count.counted("libro elegido", "libros elegidos")).font(.rowTitle)
                Text("Lo que escribas lo aplico a todos. Lo que dejes en blanco no cambia.")
                    .foregroundStyle(Theme.secondaryInk)
            }
            Section(BookSection.book.rawValue) {
                TextField("Autores", text: $draft.authors, prompt: .fieldPrompt(placeholder(BulkEdit.common(books) { BookFields.authorsText($0.authors) }))).oneLine()
                TextField("Serie", text: $draft.series, prompt: .fieldPrompt(placeholder(BulkEdit.common(books) { $0.series ?? "" }))).oneLine()
            }
            Section(BookSection.edition.rawValue) {
                TextField("Editorial", text: $draft.publisher, prompt: .fieldPrompt(placeholder(BulkEdit.common(books) { $0.publisher ?? "" }))).oneLine()
                LanguagePicker(code: $draft.language, none: BulkEdit.common(books) { $0.language ?? "" }
                    .map { $0.isEmpty ? "Sin cambiar" : "Sin cambiar (\(BookFields.languageName($0)))" } ?? "Sin cambiar (\(BookFields.mixed.lowercased()))")
            }
            Section(BookSection.reading.rawValue) {
                StatusPicker(status: $draft.status, keeps: "Sin cambiar")
                TextField("Agregar etiquetas", text: $draft.tags, prompt: .fieldPrompt("Sepáralas con comas")).oneLine()
                TextField("Quitar etiquetas", text: $draft.removeTags,
                          prompt: .fieldPrompt(BookFields.tagsText(BulkEdit.sharedTags(books)).nonEmpty ?? "Sepáralas con comas")).oneLine()
            }
            buttons(count: books.count)
        }
        .formScreen()
    }

    private func buttons(count: Int) -> some View {
        Group {
            Section {
                if finding {
                    LoadingLine(text: "Buscando datos en internet…")
                } else {
                    Button {
                        let targets = ids
                        finding = true
                        Task {
                            for id in targets { _ = await library.identify(id) }
                            finding = false
                        }
                    } label: {
                        Label(LibraryAction.findData(count: count), systemImage: LibraryAction.findData.symbol)
                    }
                    .help("En Open Library (y Google Books, si pusiste su clave)")
                }
            }
            Section {
                HStack {
                    Button("Deshacer cambios") { draft = loaded }
                        .disabled(draft == loaded)
                    Spacer()
                    Button(count == 1 ? "Guardar cambios" : "Guardar en \(count.counted("libro", "libros"))") { save(ids) }
                        .keyboardShortcut("s")
                        .macMainAction()
                        .disabled(draft == loaded || (count == 1 && SeriesIndexInput(draft.seriesIndex).isInvalid))
                }
            }
        }
    }

    private func placeholder(_ common: String?) -> String {
        guard let common else { return BookFields.mixed }
        return common.isEmpty ? "—" : common
    }

    // MARK: Guardar

    private func load() {
        if books.count == 1, let book = books.first {
            draft = Draft(book)
            // El mismo estado que la tabla (C1): abierto es «Leyendo» aunque no lo hayas marcado.
            if let shelf = model.shelfBook(id: book.id.uuidString) { draft.status = shelf.state.status }
            loadedBook = book
        } else {
            draft = Draft()
            draft.status = nil
            loadedBook = nil
        }
        loaded = draft
    }

    /// Guarda en los libros de `targets`: los elegidos ahora, o los de antes si cambiaste de libro.
    /// Un número de tomo que no sirve no se guarda (se queda el que había).
    private func save(_ targets: Set<UUID>) {
        var failed: [String] = []
        let books = books(targets)
        if books.count == 1, let current = books.first {
            // Lo que no tocaste (la valoración de 3.5, una sinopsis que llegó de internet) se queda
            // como está ahora; antes la ficha entera pisaba lo más nuevo.
            let base = loadedBook?.id == current.id ? loadedBook ?? current : current
            let edited = Book.applyingEdits(from: draft.applied(to: base), loaded: loaded.applied(to: base), onto: current)
            do { _ = try library.update(edited) } catch { failed.append(error.localizedDescription) }
        } else {
            let edit = draft.bulk
            for book in books where !edit.isEmpty {
                do { _ = try library.update(edit.apply(to: book)) } catch { failed.append("«\(book.title.isolated)»: \(error.localizedDescription)") }
            }
        }
        errorMessage = failed.isEmpty ? nil : failed.joined(separator: "\n")
        load()
    }
}

/// Lo que escribes en la ficha, como texto, antes de guardarlo en el libro.
private struct Draft: Equatable {
    var title = ""
    var authors = ""
    var series = ""
    var seriesIndex = ""
    var tags = ""
    var removeTags = ""
    var language = ""
    var publisher = ""
    var published = ""
    var isbn = ""
    var status: ReadingStatus? = .toRead
    var rating: Double?
    var summary = ""

    init() {}

    init(_ book: Book) {
        title = book.title
        authors = BookFields.authorsText(book.authors)
        series = book.series ?? ""
        seriesIndex = book.seriesIndex.flatMap(ShelfBook.number) ?? ""
        tags = BookFields.tagsText(book.tags)
        language = book.language ?? ""
        publisher = book.publisher ?? ""
        published = book.published ?? ""
        isbn = book.identifiers["isbn"] ?? ""
        status = book.readingStatus
        rating = (book.rating ?? 0).safeInt.map { min(5, max(0, $0)) }.flatMap { $0 == 0 ? nil : Double($0) }
        summary = book.summary ?? ""
    }

    func applied(to book: Book) -> Book {
        var book = book
        book.title = title.trimmingCharacters(in: .whitespaces).nonEmpty ?? book.title
        book.authors = BookFields.authors(authors)
        book.series = series.trimmingCharacters(in: .whitespaces).nonEmpty
        book.seriesIndex = book.series == nil ? nil : SeriesIndexInput(seriesIndex).value(keeping: book.seriesIndex)
        book.tags = BookFields.tags(tags)
        book.language = language.trimmingCharacters(in: .whitespaces).nonEmpty
        book.publisher = publisher.trimmingCharacters(in: .whitespaces).nonEmpty
        book.published = published.trimmingCharacters(in: .whitespaces).nonEmpty
        book.identifiers["isbn"] = BookFields.isbn(isbn)
        book.readingStatus = status ?? book.readingStatus
        book.rating = rating
        book.summary = summary.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
        return book
    }

    /// Con varios libros: solo lo que escribiste.
    var bulk: BulkEdit {
        BulkEdit(authors: BookFields.authors(authors).nonEmpty,
                 series: series.trimmingCharacters(in: .whitespaces).nonEmpty.map { .some($0) },
                 language: language.trimmingCharacters(in: .whitespaces).nonEmpty.map { .some($0) },
                 publisher: publisher.trimmingCharacters(in: .whitespaces).nonEmpty.map { .some($0) },
                 readingStatus: status,
                 addTags: BookFields.tags(tags),
                 removeTags: BookFields.tags(removeTags))
    }
}

/// «» se vuelve nil: para unir solo los datos que sí hay.
extension Collection {
    var nonEmpty: Self? { isEmpty ? nil : self }
}
#endif
