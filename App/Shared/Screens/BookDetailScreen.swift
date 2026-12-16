import LectoraCore
import SwiftUI

/// Ficha de un libro: portada, datos, sinopsis, leer y editar.
struct BookDetailScreen: View {
    let book: ShelfBook
    @EnvironmentObject private var model: AppModel
    @ObservedObject private var sessionStore = SessionStore.shared
    /// Abiertos en el pliego, fuera de la ficha: al doblar, la ficha pasa de una página a la pila y se
    /// rehace; «Editar datos» seguía abierto solo si vivía afuera (ronda 3 del Duo, C1).
    @Kept private var editing: Bool
    @State private var searching = false
    @State private var formatError: String?
    @State private var deleting: [UUID]?
    @State private var creatingShelf = false
    @State private var shelfMessage: String?
    @Kept private var choosingCover: Bool
    @Environment(\.windowLayout) private var window
    @Environment(\.dynamicTypeSize) private var typeSize

    init(book: ShelfBook) {
        self.book = book
        _editing = Kept("ficha-editar-\(book.id)")
        _choosingCover = Kept("ficha-portada-\(book.id)")
    }

    /// Datos al día: después de editar, la ficha se actualiza sola.
    private var live: ShelfBook { model.shelfBook(id: book.id) ?? book }
    private var record: Book? { model.book(for: live) }

    private func bookPart(withAction: Bool) -> some View {
        VStack(spacing: Theme.Space.l) {
            if window.isShort || window.tabletop || typeSize.isAccessibilitySize {
                identity(alignment: .top, width: Theme.Size.coverArrival)
            } else {
                identity(alignment: .center, width: Theme.Size.coverHeroShort)
            }
            if withAction { action }
        }
    }

    private func identity(alignment: VerticalAlignment, width: CGFloat) -> some View {
        HStack(alignment: alignment, spacing: Theme.Space.l) {
            ShelfCover(book: live, showsDownload: false).frame(width: width)
            names(alignment: .leading)
        }
    }

    private func names(alignment: HorizontalAlignment) -> some View {
        let text: TextAlignment = alignment == .center ? .center : .leading
        return VStack(alignment: alignment, spacing: Theme.Space.xs) {
            // Título y autor enteros también en una ventana baja (ronda 3, A51).
            WholeWordsText(live.title)
                .font(window.isShort || window.tabletop ? .bookTitleShort : .bookTitle)
                .lineLimit(window.isShort || window.tabletop || typeSize.isAccessibilitySize ? Theme.Size.titleLinesShort : nil)
            WholeWordsText(live.author)
                .font(.body)
                .foregroundStyle(Theme.secondaryInk)
            if let series = live.series {
                // Una serie que se llama como el libro («Fundación», libro 1) no repite el nombre que ya va
                // arriba: «Libro 1 de la serie» (ronda 6, A40).
                let number = live.seriesIndex.flatMap(ShelfBook.number)
                let sameName = series.compare(live.title, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
                DotLine(parts: sameName
                            ? [number.map { "Libro \($0) de la serie" } ?? "De la serie del mismo nombre"]
                            : [series.isolated] + (number.map { ["libro \($0)"] } ?? []),
                        alignment: alignment)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryInk)
            }
        }
        // Autor y serie alineados con el título, también cuando usan dos renglones.
        .multilineTextAlignment(text)
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .top))
    }

    /// Lo principal de la ficha: leer.
    @ViewBuilder
    private var action: some View {
        if let file = live.file {
            // Lo que baja se ve solo en el anillo del botón, sin renglón de velocidad abajo (5 dic 2026).
            HStack(spacing: Theme.Space.s) {
                PrimaryButton(title: live.state.openAction, fillsWidth: true) {
                    model.open(live)
                }
                DownloadButton(file: file)
            }
        } else {
            Text("Aún no está en este dispositivo")
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryInk)
                .frame(maxWidth: .infinity)
        }
    }

    /// Sus datos, duplicados, lectura, notas y subrayados.
    private var factsPart: some View {
        let notes = model.notes.notes(linking: live.title).count
        let marks = live.bookID.map { model.annotations.annotations(forBook: $0).count } ?? 0
        return VStack(alignment: .leading, spacing: 0) {
            readingSection
            let counts = [notes > 0 ? notes.counted("nota", "notas") : nil,
                          marks > 0 ? marks.counted("subrayado", "subrayados") : nil].compactMap { $0 }
            detailRow("Cuaderno", value: counts.joined(separator: " · ")) {
                notesSection
                highlightsSection
            }
            if let record {
                Divider()
                HStack {
                    Text("Datos del libro").mediumWeight()
                    Spacer()
                    TextAction(title: "Editar", tone: Theme.highlight) { editing = true }
                        .frame(minHeight: Theme.Size.tapTarget)
                }
                .frame(minHeight: Theme.Size.row)
                BookFacts(book: record)
                if let number = record.calibreID {
                    SectionLabel(text: "Ficha Nº \(number)")
                        .padding(.vertical, Theme.Space.l)
                }
                formatsSection
                duplicateSection
            }
        }
    }

    private func detailRow<Content: View>(_ title: String, value: String,
                                          @ViewBuilder content: @escaping () -> Content) -> some View {
        VStack(spacing: 0) {
            Divider()
            DisclosureGroup {
                VStack(alignment: .leading, spacing: Theme.Space.l) { content() }
                    .padding(.bottom, Theme.Space.l)
            } label: {
                AdaptiveStack {
                    Text(title).mediumWeight().layoutPriority(1)
                    Spacer()
                    if !value.isEmpty {
                        Text(value).font(.subheadline).foregroundStyle(Theme.secondaryInk)
                            .multilineTextAlignment(.trailing)
                    }
                }
                .frame(minHeight: Theme.Size.row)
            }
        }
    }

    /// De pie en un iPhone (o el Duo cerrado), «Empezar a leer» va fijo al pie, siempre a la vista: bajo
    /// una portada grande quedaba fuera de la vista o bajo las pestañas (ronda 4, A5). En una ventana
    /// baja o un pliego va en su lugar, junto al libro, porque ahí cabe; en una ventana baja con la letra
    /// más grande no cabe y va fijo al pie (ronda 6, A1: las pestañas lo partían). A medio abrir sobre la
    /// mesa también va al pie, que ahí es la franja bajo el pliegue, al pulgar (R2-D7-B; ronda 7, C3).
    private var pinsAction: Bool {
        bridgeBelow != nil || (window.fold == nil && (!window.isShort || typeSize.isAccessibilitySize))
    }
    @Environment(\.bridgeBelow) private var bridgeBelow
    @Environment(\.foldDepth) private var depth

    var body: some View {
        // La ficha como pliego: el libro (portada, título y «Empezar a leer») y sus datos. Una bajo
        // otra en un iPhone; acostado, lado a lado; en el Duo abierto, cada una en su página, nunca la
        // portada sobre el pliegue.
        Group {
            if pinsAction {
                Spread { bookPart(withAction: false) } trailing: { factsPart } footer: { action }
            } else {
                Spread { bookPart(withAction: true) } trailing: { factsPart }
            }
        }
        // Lo que se abra encima en la página derecha de un pliego vuelve «a «Rayuela»».
        .pushedScreen(name: book.title)
        .toolbar {
            if record != nil {
                ScreenAction {
                    BarMenu(title: "Más acciones", systemImage: "ellipsis") {
                        Button { searching = true } label: { Label(LibraryAction.findData.title, systemImage: LibraryAction.findData.symbol) }
                        Button { choosingCover = true } label: { Label("Elegir portada de internet", systemImage: "photo.on.rectangle") }
                        // Estantes a mano (CO1), aparte de los datos: marcados los que ya lo tienen.
                        Divider()
                        if let id = record?.id {
                            Menu {
                                ForEach(model.library.shelves) { shelf in
                                    let inside = record.map(shelf.hasByHand) ?? false
                                    Button { shelfError { try model.library.toggle(id, in: shelf) } } label: {
                                        Label(shelf.name, systemImage: inside ? "checkmark" : SavedShelf.symbol)
                                    }
                                    .disabled(!inside && record.map(shelf.contains) == true)
                                }
                                if !model.library.shelves.isEmpty { Divider() }
                                Button { creatingShelf = true } label: { Label("Estante nuevo…", systemImage: "plus") }
                            } label: { Label("Poner en estante", systemImage: SavedShelf.symbol) }
                        }
                        // DT2: si un PDF se abrió como cómic y era documento (o al revés), se corrige aquí.
                        if let record, model.library.fileURL(for: record)?.pathExtension.lowercased() == "pdf" {
                            Picker("Abrir como", selection: Binding(
                                get: { PDFReadMode.chosen(for: record.id.uuidString) ?? .comic },
                                set: { PDFReadMode.choose($0, for: record.id.uuidString) })) {
                                ForEach(PDFReadMode.allCases, id: \.self) { Text($0.name).tag($0) }
                            }
                            .pickerStyle(.menu)
                        }
                        Divider()
                        Button(role: .destructive) { deleting = record.map { [$0.id] } } label: {
                            Label("Borrar el libro", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .deleteBooksQuestion($deleting, in: model.library)
        .errorAlert("No pude cambiar el estante", message: $shelfMessage, back: "Volver a la ficha")
        .newShelfAlert($creatingShelf) { name in
            if let id = record?.id { shelfError { try model.library.newShelf(named: name, with: [id]) } }
        }
        .navigationDestination(isPresented: $searching) {
            // Un lugar más en la pila: sin él, en la página de un pliego «Elige los datos» se creía la
            // primera y no traía «atrás» (ronda 9, B4).
            if let id = live.bookID { CandidatesScreen(bookID: id, searchesFirst: true).environment(\.foldDepth, depth + 1) }
        }
        // Capturas: `-screenshot.screen edit` abre «Escribir a mano» sobre la ficha; `candidates`,
        // «Buscar con otros datos», y `cover`, «Elegir portada de internet».
        .onAppear {
            switch LaunchOptions.screen {
            case "edit": editing = true
            case "candidates": searching = true
            case "cover": choosingCover = true
            default: break
            }
        }
        // En un pliego, en una página: la ficha sigue a la vista o, si la ficha es la página
        // derecha (lista | detalle), en esa misma.
        .sidePanel(isPresented: $editing, typing: true, keep: "ficha-editar-\(book.id)") {
            if let record { MetadataEditorView(book: record) }
        }
        .sidePanel(isPresented: $choosingCover, keep: "ficha-portada-\(book.id)") {
            if let id = live.bookID { CoverPickerSheet(bookID: id) }
        }
    }
}

/// Portadas de internet para un libro, en cuadrícula: eliges una y listo.
extension BookDetailScreen {
    /// «Formatos»: si el libro tiene más de uno (EPUB y PDF), con cuál lees.
    @ViewBuilder
    private var formatsSection: some View {
        if let record, !record.formatOptions.isEmpty {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                SectionHeader("Formatos")
                FormatList(options: record.formatOptions,
                           folder: model.library.fileURL(for: record)?.deletingLastPathComponent()) { file in
                    do { try model.library.chooseFormat(file, of: record.id) } catch { formatError = error.localizedDescription }
                } remove: { file in
                    do { try model.library.removeFormat(file, of: record.id) } catch { formatError = error.localizedDescription }
                }
            }
            .padding(.top, Theme.Space.l)
            .errorAlert("No pude cambiar el formato", message: $formatError, back: "Volver a la ficha")
        }
    }

    /// «Lectura»: cuánto le has dedicado, cuánto falta, tu ritmo y sus sesiones.
    @ViewBuilder
    private var readingSection: some View {
        let sessions = live.bookID.map { sessionStore.sessions(forBook: $0) } ?? []
        if !sessions.isEmpty || (live.isReading && live.state == .reading) {
            let period = ReadingPeriod(sessions)
            let remaining = live.bookID.flatMap { sessionStore.remaining(forBook: $0, progress: live.progress) }
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                if live.isReading && live.state == .reading {
                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        AdaptiveStack {
                            Text(remaining.map { "≈ \(ReadingFormat.duration($0)) para terminar" } ?? "Donde lo dejaste")
                                .font(.subheadline).foregroundStyle(Theme.secondaryInk)
                            Spacer()
                            Text(live.progress.percentNumber == 100 ? "Más del 99 %" : live.progress.percentText)
                                .mediumWeight().foregroundStyle(Theme.highlight).layoutPriority(1)
                        }
                        ThinProgress(value: live.progress, height: Theme.Space.xs)
                    }
                    if let sentence = live.lastSentence, !sentence.isEmpty {
                        QuoteBlock(text: sentence, hanging: true)
                    }
                }
                if let first = sessions.first {
                    detailRow("Tu lectura", value: ReadingFormat.duration(period.readingSeconds)) {
                        DotLine(parts: [sessions.count.counted("sesión", "sesiones"),
                                        "Desde el \(first.start.es(.dateTime.day().month(.wide).year()))"])
                            .font(.subheadline)
                            .foregroundStyle(Theme.secondaryInk)
                        let calendar = Calendar.current
                        let today = calendar.startOfDay(for: Date())
                        if let start = calendar.date(byAdding: .day, value: -6, to: today),
                           let end = calendar.date(byAdding: .day, value: 1, to: today),
                           let last = sessions.last {
                            let active = last.start >= start
                            let anchor = active ? today : calendar.startOfDay(for: last.start)
                            let since = calendar.date(byAdding: .day, value: -6, to: anchor) ?? start
                            let until = calendar.date(byAdding: .day, value: 1, to: anchor) ?? end
                            SectionHeader(active ? "Últimos 7 días" : "Semana hasta el \(anchor.esShort)")
                            WeekBars(days: period.days(from: since, to: until, calendar: calendar))
                        }
                        if let pace = period.wordsPerMinute {
                            FactRow(label: "Ritmo estimado", value: "\(pace) palabras/min")
                        }
                        ForEach(sessions.reversed().prefix(Theme.Lists.detailSessions)) { session in
                            NavigationLink(value: SessionRef(id: session.id)) { SessionRow(session: session) }
                                .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.bottom, sessions.isEmpty ? Theme.Space.l : 0)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// «Posible duplicado»: con cuál se parece y qué hacer, como en la Mac. Solo la marca bajo el
    /// libro no decía qué hacer con ella (ronda 3 del Duo, A36).
    @ViewBuilder
    private var duplicateSection: some View {
        if live.possibleDuplicate, let id = live.bookID,
           let group = model.library.duplicateGroups().first(where: { $0.contains { $0.id == id } }) {
            let others = group.filter { $0.id != id }.compactMap { model.shelfBook(id: $0.id.uuidString) }
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader(Duplicates.one)
                Text(others.count == 1 ? "Se parece a este libro de tu biblioteca:" : "Se parece a estos libros de tu biblioteca:")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryInk)
                    .padding(.top, Theme.Space.s)
                ForEach(others) { other in
                    NavigationLink(value: other) { BookRow(book: other) }
                        .buttonStyle(.plain)
                }
                TextAction(title: Duplicates.dismiss) { model.library.dismissDuplicates(group) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, Theme.Space.l)
        }
    }

    /// Notas que enlazan este libro con `[[Título]]`, y «Nota nueva» ya enlazada.
    private var notesSection: some View {
        let notes = model.notes.notes(linking: live.title)
        return VStack(alignment: .leading, spacing: 0) {
            SectionHeader(title: "Notas") {
                NavigationLink(value: NoteRef.new(draft: "# \n\n[[\(live.title)]] ")) {
                    Label("Nota nueva", systemImage: "plus").mediumWeight().foregroundStyle(Theme.ink)
                        .frame(minHeight: Theme.Size.tapTarget)
                }
                .buttonStyle(.plain)
            }
            .font(.subheadline)
            if notes.isEmpty {
                Text("Ninguna nota enlaza este libro todavía.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryInk)
                    .padding(.top, Theme.Space.s)
            } else {
                ForEach(notes) { note in
                    NavigationLink(value: NoteRef(fileName: note.fileName)) {
                        NoteRow(note: note, detail: Self.quoteCount(note, title: live.title))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Los subrayados del libro, los primeros tres.
    @ViewBuilder
    private var highlightsSection: some View {
        let highlights = live.bookID.map { model.annotations.annotations(forBook: $0) } ?? []
        if !highlights.isEmpty {
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                SectionHeader(highlights.count.counted("subrayado", "subrayados"))
                ForEach(highlights.prefix(Theme.Reader.foundHighlights)) { highlight in
                    QuoteBlock(text: highlight.quote, note: highlight.note)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// «1 cita» o «3 citas» de este libro en la nota; si no tiene, nada.
    private static func quoteCount(_ note: Note, title: String) -> String? {
        let marker = "[[\(title)]] · [ir al pasaje]"
        let count = note.text.components(separatedBy: marker).count - 1
        guard count > 0 else { return nil }
        return count.counted("cita", "citas")
    }
}

struct CoverPickerSheet: View {
    let bookID: UUID
    @EnvironmentObject private var model: AppModel
    /// Cierra la hoja o, en un pliego, su panel (`SidePanel`).
    private let dismiss = SheetDismiss()
    @State private var options: [URL] = []
    @State private var choice: CoverChoiceRow.Option?
    @State private var loading = true
    @State private var saving = false
    @State private var errorMessage: String?

    private var current: URL? { model.library.book(id: bookID).flatMap { model.library.coverURL(for: $0) } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if options.isEmpty, loading {
                        LoadingLine(text: "Buscando portadas…")
                            .padding(.vertical, Theme.Space.xl)
                    } else if options.isEmpty {
                        EmptyState(title: "Sin portadas", message: "No encontré portadas de este libro en internet.")
                    } else {
                        // Dice qué hacer: «Usar esta portada» se apaga hasta que tocas otra (ronda 10, A3).
                        Text("Toca la que quieras usar. Primero, las de ediciones en el idioma del libro.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.secondaryInk)
                        // Las que ya bajaron, sin esperar a las demás (auditoría 9, B2).
                        CoverGrid {
                            ForEach(allOptions, id: \.self) { option in
                                CoverChoiceCell(option: option, selection: $choice)
                            }
                        }
                        .padding(.top, Theme.Space.l)
                        if loading {
                            LoadingLine(text: "Buscando más portadas…")
                                .padding(.vertical, Theme.Space.l)
                        }
                    }
                }
                .screenContent()
            }
            .pushedScreen("Portada", sheet: true)
            .sheetActions(leave: SheetAction(title: "Dejar la portada") { dismiss() },
                          confirm: SheetAction(title: saving ? "Guardando…" : "Usar esta portada",
                                               disabled: saving || !choosesRemote) { save() })
        }
        .task {
            choice = current.map { .current($0) }
            await model.library.coverOptions(for: bookID) { found in
                options = found
                if choice == nil { choice = found.first.map { .remote($0) } }
            }
            loading = false
        }
        .errorAlert("No pude cambiar la portada", message: $errorMessage, back: "Elegir otra portada")
    }

    private var allOptions: [CoverChoiceRow.Option] {
        (current.map { [.current($0)] } ?? []) + options.map { .remote($0) }
    }

    private var choosesRemote: Bool {
        if case .remote = choice { return true }
        return false
    }

    private func save() {
        guard case .remote(let url) = choice else { return }
        saving = true
        Task {
            do {
                try await model.library.setCover(url, for: bookID)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
            saving = false
        }
    }
}

/// Sinopsis y datos del libro en filas, sin ruido.
private struct BookFacts: View {
    let book: Book
    /// La sinopsis entera (con «Ver más»); vuelve a cerrarse al cambiar de libro.
    @State private var fullSummary = false

    private var rows: [(String, String)] {
        var rows: [(String, String)] = []
        if let published = book.published { rows.append(("Publicado", published)) }
        if let publisher = book.publisher { rows.append(("Editorial", publisher)) }
        if let language = book.language {
            rows.append(("Idioma", BookFields.languageName(language)))
        }
        if let isbn = book.identifiers["isbn"] { rows.append(("ISBN", isbn)) }
        // Los estantes a mano no son géneros: se ven en su estante, no aquí.
        let tags = book.tags.filter { !$0.hasPrefix(SavedShelf.handTag("")) }
        if !tags.isEmpty { rows.append(("Etiquetas", tags.joined(separator: ", "))) }
        // Con varios formatos, «Formatos» dice cuáles y con cuál lees.
        if let path = book.filePath, book.extraFiles.isEmpty { rows.append(("Archivo", (path as NSString).pathExtension.uppercased())) }
        return rows
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            if let summary = book.summary.map(MetadataCleaner.readableSummary), !summary.isEmpty {
                let folds = summary.count > Theme.Size.synopsisFoldChars
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    FoldingText(text: summary, lines: Theme.Size.synopsisLines, open: !folds || fullSummary)
                        .font(.prose)
                        .lineSpacing(Theme.Space.xs)
                        .foregroundStyle(Theme.ink)
                    if folds {
                        TextAction(title: fullSummary ? "Ver menos" : "Ver más") {
                            withAnimation(Theme.Motion.sheet) { fullSummary.toggle() }
                        }
                    }
                }
                .onChange(of: book.id) { _, _ in fullSummary = false }
            }
            VStack(spacing: 0) {
                ForEach(rows, id: \.0) { label, value in
                    FactRow(label: label, value: value)
                }
            }
        }
    }

}

extension BookDetailScreen {
    /// Poner o quitar de un estante; si falla, lo digo.
    func shelfError(_ work: () throws -> Void) {
        do { try work() } catch { shelfMessage = error.localizedDescription }
    }
}
