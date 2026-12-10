import LectoraCore
import SwiftUI

struct ReviewInboxRef: Hashable {}

struct FilledRef: Hashable {
    let bookID: UUID
}

struct CandidatesRef: Hashable {
    let bookID: UUID
    /// Buscar de nuevo al abrir (desde la ficha: «Buscar en internet»).
    var searchesFirst = false
}

/// «Por revisar»: los libros cuyos datos de internet no fueron seguros. Se resuelven uno
/// por uno o en lote (UX-5): completar de una vez los muy probables (solo se llena lo que
/// falta) o elegir varios y mantener sus datos. Todo lote pide confirmación y se deshace.
/// Es la misma pantalla en el iPhone y en la Mac.
struct ReviewScreen: View {
    @EnvironmentObject private var model: AppModel
    /// A medio abrir, la franja bajo el pliegue: ahí van sus acciones (R2-D7-B).
    @Environment(\.bridgeBelow) private var bridgeBelow
    /// Elegir varios para mantener sus datos.
    @State private var choosing = false
    @State private var chosen = Set<UUID>()
    @State private var confirming: ReviewBatch?
    @State private var working = false
    /// El lote se hizo en esta visita: su «Deshacer» va arriba, donde lo viste pasar. Al volver, va con
    /// «Lo que completé solo» (P3; el lote vive en la biblioteca, `lastReviewBatch`).
    @State private var batchJustDone = false
    @State private var errorMessage: String?

    private var pending: [ShelfBook] {
        model.library.reviews.keys
            .compactMap { model.shelfBook(id: $0.uuidString) }
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    /// Los que se pueden completar sin preguntar uno por uno.
    private var safe: [UUID] {
        pending.compactMap(\.bookID).filter { MetadataMatcher.isSafeSuggestion(model.library.reviews[$0] ?? []) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ScreenHeading(title: "Por revisar")
                // La explicación solo si hay libros dudosos: sobre «Se completaron solos» confunde. Su
                // primera frase y lo demás detrás de «Más»; mientras eliges, solo lo que hace elegir.
                // Entera llenaba la pantalla con la letra grande, y acostado no dejaba ver los libros
                // al elegir (ronda 4, A7, A24).
                if !pending.isEmpty {
                    if choosing {
                        HelpText(text: "Los que elijas se quedan con los datos que tienen ahora.")
                    } else {
                        let parts = Self.split(intro)
                        #if os(macOS)
                        HelpText(text: parts.first, more: parts.rest, prominent: true)
                        #else
                        HelpText(text: parts.first, more: parts.rest)
                        #endif
                    }
                }
                if let lastBatch, !batchWithFilled {
                    UndoNotice(text: lastBatch.text) { undo(lastBatch.undo) }
                        .padding(.top, Theme.Space.l)
                        .transition(.opacity)
                }
                if !model.library.pendingLookup.isEmpty {
                    waiting.padding(.top, Theme.Space.l)
                }
                if working {
                    LoadingLine(text: "Completando los libros muy probables…")
                        .padding(.top, Theme.Space.l)
                }
                if pending.isEmpty && filled.isEmpty {
                    EmptyState(title: "Todo en orden", message: "No hay libros pendientes de revisar.")
                } else if !pending.isEmpty {
                    // A medio abrir van en la franja bajo el pliegue, al pulgar (ronda 12, B6).
                    if bridgeBelow == nil { bulkActions.padding(.top, Theme.Space.s) }
                    LazyVStack(spacing: 0) {
                        ForEach(pending) { book in
                            if let id = book.bookID { row(book, id) }
                        }
                    }
                }
                if !filled.isEmpty { filledSection }
            }
            .animation(Theme.Motion.standard, value: lastBatch?.text)
            .onDisappear { batchJustDone = false }
            .screenContent()
        }
        // «Mantener los datos de N libros» fijo abajo mientras eliges: al final de una lista
        // larga no se veía y había que bajar hasta él.
        // A medio abrir, en la franja bajo el pliegue: arriba tapaba la tercera fila (ronda 9, B5).
        .pinnedFooter(shown: !pending.isEmpty && (choosing || bridgeBelow != nil)) {
            if bridgeBelow != nil {
                // A medio abrir, todas las acciones de la lista en la franja: arriba se ve, abajo se toca
                // (R2-D7-B); se quedaban arriba y la franja iba vacía (ronda 12, B6).
                HStack(spacing: Theme.Space.l) {
                    bulkActions
                    if choosing { keepButton(fills: false) }
                }
            } else {
                keepButton(fills: true)
            }
        }
        .pushedScreen()
        .disabled(working)
        .question(confirming?.title ?? "", item: $confirming) { batch in
            Button(batch.action) { run(batch) }
            Button("Dejarlos por revisar", role: .cancel) {}
        } message: { batch in
            Text(batch.message)
        }
        .errorAlert("No pude deshacer el cambio", message: $errorMessage, back: "Volver a la revisión")
        #if DEBUG
        // Capturas: `-screenshot.demo reviewConfirm` pide confirmar «Completar los muy probables»,
        // `reviewDone` los completa (y enseña «Deshacer»), `reviewChoose` elige el primero y
        // `reviewKeep` mantiene sus datos.
        .task {
            try? await Task.sleep(for: .seconds(1))
            let first = pending.prefix(1).compactMap(\.bookID)
            switch LaunchOptions.demo {
            case "reviewConfirm": confirming = .completeSafe(safe)
            case "reviewDone": run(.completeSafe(safe))
            case "reviewChoose": choosing = true; chosen = Set(first)
            case "reviewKeep": run(.keep(first))
            default: break
            }
        }
        #endif
    }

    /// La única manera de terminar, como acción principal; arriba solo se sale sin hacer nada («Salir sin
    /// elegir»). Eran dos «terminar» y la de verdad iba en gris (A48).
    private func keepButton(fills: Bool) -> some View {
        PrimaryButton(title: keepTitle(chosen.count), fillsWidth: fills) {
            confirming = .keep(Array(chosen))
        }
        .disabled(chosen.isEmpty)
    }

    /// Completar los muy probables y elegir varios, sobre la lista.
    private var bulkActions: some View {
        AdaptiveStack(spacing: Theme.Space.l) {
            if !choosing, !safe.isEmpty {
                TextAction(title: safe.count == 1 ? "Completar el muy probable" : "Completar los \(safe.count) muy probables",
                           systemImage: "text.badge.checkmark") {
                    confirming = .completeSafe(safe)
                }
            }
            Spacer(minLength: 0)
            if choosing {
                // Con su dibujo, como las otras de la fila (ronda 11, C15); ninguno es el de un estado del
                // libro («Leído» es `checkmark.circle`, ronda 11, C3) ni el de otra acción (la varita es buscar
                // datos, ronda 12, C1). «Elegir todos» lleva la marca de la fila elegida (`ChoiceMark`, C6).
                TextAction(title: chosen.count == pending.count ? "Quitar la elección" : "Elegir todos",
                           systemImage: chosen.count == pending.count ? "circle.slash" : "largecircle.fill.circle") {
                    chosen = chosen.count == pending.count ? [] : Set(pending.compactMap(\.bookID))
                }
            }
            // «Salir sin elegir»: junto a «Elegir todos», «Dejar de elegir» se leía como quitar la elección
            // (ronda 7, A38).
            TextAction(title: choosing ? "Salir sin elegir" : "Elegir varios",
                       systemImage: choosing ? "checklist.unchecked" : "checklist") {
                withAnimation(Theme.Motion.standard) {
                    choosing.toggle()
                    chosen = []
                }
            }
        }
    }

    @ViewBuilder
    private func row(_ book: ShelfBook, _ id: UUID) -> some View {
        if choosing {
            Button {
                if chosen.contains(id) { chosen.remove(id) } else { chosen.insert(id) }
            } label: {
                BookRow(book: book, detail: detail(for: id)) { ChoiceMark(selected: chosen.contains(id), multiple: true) }
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(chosen.contains(id) ? .isSelected : [])
        } else {
            NavigationLink(value: CandidatesRef(bookID: id)) {
                BookRow(book: book, detail: detail(for: id)) {
                    Image(systemName: "chevron.right").foregroundStyle(Theme.tertiaryInk)
                }
            }
            .buttonStyle(.plain)
        }
    }

    /// La primera frase y lo demás («Más»): con la letra grande la explicación llenaba la pantalla (ronda 4, A24).
    static func split(_ text: String) -> (first: String, rest: String?) {
        guard let end = text.range(of: ". ") else { return (text, nil) }
        return (String(text[..<end.lowerBound]) + ".", String(text[end.upperBound...]))
    }

    /// Lo de arriba dice lo que pasó con estos libros: los que encontré con dudas, los que no
    /// encontré o los dos (decía «Encontré estos libros» sobre filas «No lo encontré»).
    private var intro: String {
        let ids = pending.compactMap(\.bookID)
        let found = ids.filter { !(model.library.reviews[$0] ?? []).isEmpty }.count
        if found == ids.count {
            return "Encontré estos libros en internet, pero no estoy seguro de que sean los tuyos. Elige los datos correctos o conserva los que tienen."
        }
        if found == 0 {
            return "No encontré estos libros en internet. Busca con otro título, autor o ISBN, escribe sus datos a mano o conserva los que tienen."
        }
        return "De algunos encontré datos en internet, pero no estoy seguro de que sean los tuyos; otros no los encontré. Abre cada uno para elegir sus datos o conservar los que tienen."
    }

    private func keepTitle(_ count: Int) -> String {
        // Corto: con la letra más grande la barra ocupaba cuatro renglones (auditoría 8). Lo que
        // hace se explica arriba, sobre la lista.
        count == 0 ? "Elige los libros" : "Mantener los datos de \(count.counted("libro", "libros"))"
    }

    private func run(_ batch: ReviewBatch) {
        switch batch {
        case .completeSafe(let ids):
            working = true
            Task {
                let undo = await model.library.completeSafeReviews(ids)
                working = false
                batchJustDone = true
                model.library.lastReviewBatch = .init(text: undo.completed.isEmpty
                    ? "Ya tenían todo: dejé \(undo.reviews.count.counted("libro", "libros")) como estaban."
                    : "Completé \(undo.completed.count.counted("libro", "libros")) con sus datos muy probables; los ves en «Lo que completé solo».", undo: undo)
            }
        case .keep(let ids):
            let undo = model.library.dismissReviews(ids)
            choosing = false
            chosen = []
            batchJustDone = true
            model.library.lastReviewBatch = .init(text: "Dejé \(undo.reviews.count.counted("libro", "libros")) con sus datos de siempre.", undo: undo)
        }
    }

    private func undo(_ batch: LibraryStore.ReviewUndo) {
        do {
            try model.library.undo(batch)
            model.library.lastReviewBatch = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    /// El último lote, guardado en la biblioteca.
    private var lastBatch: LibraryStore.ReviewBatchRecord? { model.library.lastReviewBatch }

    /// Al volver a la pantalla, el «Deshacer» de un lote que completó libros va con ellos.
    private var batchWithFilled: Bool {
        !batchJustDone && !(lastBatch?.undo.completed.isEmpty ?? true) && !filled.isEmpty
    }

    private var filled: [ShelfBook] {
        model.library.filled
            .sorted { $0.value.date > $1.value.date }
            .compactMap { model.shelfBook(id: $0.key.uuidString) }
    }

    /// Lo que se completó solo: para revisarlo de un vistazo y deshacer lo que no quieras.
    private var filledSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(title: "Lo que completé solo") {
                // Dice qué pasa: los das por buenos y salen de la lista («Todo bien» no lo decía).
                TextAction(title: "Darlos por buenos") { model.library.forgetAllFilled() }
            }
            Text("Datos que tomé de internet porque estaba seguro. Revísalos y deshaz lo que no quieras.")
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryInk)
                .padding(.top, Theme.Space.xs)
            if batchWithFilled, let lastBatch {
                UndoNotice(text: lastBatch.text) { undo(lastBatch.undo) }
                    .padding(.top, Theme.Space.s)
            }
            LazyVStack(spacing: 0) {
                ForEach(filled) { book in
                    if let id = book.bookID, let record = model.library.filled[id] {
                        NavigationLink(value: FilledRef(bookID: id)) {
                            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                                BookRow(book: book, detail: record.changes.map(\.field.label).joined(separator: ", ")) {
                                    Image(systemName: "chevron.right").foregroundStyle(Theme.tertiaryInk)
                                }
                                // Antes → después, de un vistazo, sin abrir el libro (7 dic 2026).
                                FilledChangeLines(changes: record.changes)
                                    .padding(.leading, Theme.Size.coverRowText)
                                    .padding(.bottom, Theme.Space.s)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.top, Theme.Space.s)
        }
        .padding(.top, Theme.Space.xxl)
    }

    /// Libros que no se pudieron buscar por falta de conexión.
    private var waiting: some View {
        let count = model.library.pendingLookup.count
        return Button {
            Task { await model.library.retryPendingLookups() }
        } label: {
            LinkRow(title: count.counted("libro espera conexión", "libros esperan conexión"),
                    value: model.library.identifying.isEmpty ? "Buscar ahora" : "Buscando…")
        }
        .buttonStyle(.plain)
        .disabled(!model.library.identifying.isEmpty)
    }

    private func detail(for id: UUID) -> String {
        guard let candidates = model.library.reviews[id], let best = candidates.first else {
            return "No lo encontré en internet"
        }
        let count = candidates.count.counted("opción", "opciones")
        return "\(count) · \(best.verdict)"
    }
}

/// Lo que se hace en lote en «Por revisar», con lo que dice su confirmación.
enum ReviewBatch: Hashable {
    case completeSafe([UUID])
    case keep([UUID])

    private var count: String {
        switch self {
        case .completeSafe(let ids), .keep(let ids): ids.count.counted("libro", "libros")
        }
    }

    var title: String {
        switch self {
        case .completeSafe: "¿Completar \(count) con sus datos muy probables?"
        case .keep: "¿Mantener los datos de \(count)?"
        }
    }

    var message: String {
        switch self {
        case .completeSafe:
            "Solo lleno lo que les falta (autor, año, editorial, ISBN, sinopsis, portada): lo que ya tienen no cambia. Puedes deshacerlo aquí mismo o dato por dato en «Lo que completé solo»."
        case .keep:
            "Salen de «Por revisar» sin cambiar nada. Puedes deshacerlo aquí mismo."
        }
    }

    var action: String {
        switch self {
        case .completeSafe: "Completar \(count)"
        case .keep: "Mantener los datos de \(count)"
        }
    }
}

/// Elegir entre los libros encontrados (con vista previa de lo que cambia),
/// buscar con otros datos, conservar los tuyos o escribirlos a mano.
struct CandidatesScreen: View {
    let bookID: UUID
    var searchesFirst = false
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var previewing: MetadataCandidate?
    /// Abiertos en el pliego, fuera de esta pantalla (que se rehace al doblar, C1).
    @Kept private var editing: Bool
    @Kept private var searchingOther: Bool
    @State private var unreachable = false
    @State private var connectingGoogle = false
    /// Lo encontré pero no lo pude guardar: otro trabajo corre (mover el Gabinete). No es «sin conexión».
    @State private var busyReason: String?
    /// Lo que vuelvo a buscar en cuanto termine el trabajo que corre.
    @State private var pendingAsk: Ask?
    /// Cada vez que me encuentro ocupado, una espera nueva (aunque sea lo mismo).
    @State private var waits = 0
    /// Ya lo estaba buscando (la vuelta de lo pendiente o el lote): espero ese resultado (auditoría 8, B2).
    @State private var alreadySearching = false

    init(bookID: UUID, searchesFirst: Bool = false) {
        self.bookID = bookID
        self.searchesFirst = searchesFirst
        _editing = Kept("candidatos-editar-\(bookID)")
        _searchingOther = Kept("candidatos-otros-\(bookID)")
    }

    private var book: ShelfBook? { model.shelfBook(id: bookID.uuidString) }
    private var candidates: [MetadataCandidate] { model.library.reviews[bookID] ?? [] }
    private var searching: Bool { model.library.identifying.contains(bookID) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ScreenHeading(title: "Elige los datos")
                if let book {
                    // Cada parte con su rótulo de sección, como toda la app (ronda 3 del Duo, B32).
                    SectionHeader("Tus datos ahora")
                        .padding(.top, Theme.Space.l)
                    BookRow(book: book, detail: book.author)
                }

                Group {
                    if searching {
                        LoadingLine(text: alreadySearching ? Self.alreadySearchingLine : "Buscando en internet…")
                            .padding(.vertical, Theme.Space.xl)
                    } else if let busyReason {
                        EmptyState(title: "Espera un momento",
                                   message: "\(busyReason) En cuanto termine, lo vuelvo a buscar solo.")
                    } else if unreachable {
                        EmptyState(title: "Sin conexión",
                                   message: "No pude preguntar en internet. Lo intento de nuevo cuando vuelvas a abrir la app, o ahora:")
                        SecondaryButton(title: "Intentar de nuevo", systemImage: "arrow.clockwise") { Task { await research() } }
                            .padding(.top, Theme.Space.l)
                    } else if candidates.isEmpty {
                        EmptyState(title: "No lo encontré",
                                   message: "Prueba con otro título, autor o ISBN, o escribe los datos a mano.")
                    } else {
                        SectionHeader("Encontrados en internet")
                            .padding(.top, Theme.Space.xl)
                        // Sin Google Books solo se pregunta a Open Library, que tiene poco en español (Fer, 10 dic
                        // 2026): se dice aquí, junto a lo encontrado, y cómo tener más.
                        if MetadataKeys.google == nil {
                            VStack(alignment: .leading, spacing: 0) {
                                Text("Solo busqué en Open Library, que tiene pocos libros en español.")
                                    .font(.footnote)
                                    .foregroundStyle(Theme.secondaryInk)
                                    .fixedSize(horizontal: false, vertical: true)
                                // Lleva directo a donde se pone la clave; al volver con ella, busco otra vez.
                                TextAction(title: "Conectar Google Books", systemImage: "link") { connectingGoogle = true }
                            }
                            .padding(.top, Theme.Space.s)
                            .accessibilityIdentifier("candidates.onlyOpenLibrary")
                        }
                        LazyVStack(spacing: 0) {
                            ForEach(candidates) { candidate in
                                Button { previewing = candidate } label: {
                                    CandidateRow(candidate: candidate)
                                }
                                .buttonStyle(.plain)
                                .accessibilityHint("Muestra qué cambiaría en tu libro")
                            }
                        }
                    }
                }

                VStack(spacing: Theme.Space.l) {
                    SecondaryButton(title: "Buscar con otros datos", systemImage: "magnifyingglass") { searchingOther = true }
                    SecondaryButton(title: "Escribir a mano", systemImage: "pencil") { editing = true }
                    // Salir sin cambiar se dice igual en toda la app, y con su dibujo como los otros dos (A41).
                    SecondaryButton(title: SheetWording.leave, systemImage: SheetWording.leaveSymbol) {
                        model.library.dismissReview(bookID)
                        dismiss()
                    }
                }
                .padding(.top, Theme.Space.xl)
                .disabled(searching)
            }
            .screenContent()
        }
        .pushedScreen()
        .task {
            if searchesFirst { await research() }
        }
        .task(id: waits) {
            guard let ask = pendingAsk else { return }
            await model.library.waitUntilIdle()
            guard !Task.isCancelled else { return }
            show(await run(ask), asked: ask)
        }
        .sidePanel(isPresented: $connectingGoogle, typing: true) {
            NavigationStack {
                DataSourcesScreen { connectingGoogle = false }
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            CloseButton(label: "Volver a los resultados", style: .bar) { connectingGoogle = false }
                        }
                    }
            }
            .environmentObject(model)
        }
        // Al volver con la clave puesta, busco otra vez: ahora también en Google.
        .onChange(of: connectingGoogle) { _, open in
            if !open, MetadataKeys.google != nil { Task { await research() } }
        }
        .sidePanel(item: $previewing) { candidate in
            CandidatePreview(bookID: bookID, candidate: candidate) { dismiss() }
        }
        .sidePanel(isPresented: $searchingOther, typing: true, keep: "candidatos-otros-\(bookID)") {
            if let record = model.library.book(id: bookID) {
                OtherSearchSheet(book: record) { title, author, isbn in
                    Task {
                        let ask = Ask.other(title: title, author: author, isbn: isbn)
                        show(await run(ask), asked: ask)
                    }
                }
            }
        }
        .sidePanel(isPresented: $editing, typing: true, keep: "candidatos-editar-\(bookID)") {
            if let record = model.library.book(id: bookID) { MetadataEditorView(book: record) }
        }
    }

    private func research() async {
        show(await run(.again), asked: .again)
    }

    /// Lo que pediste buscar: lo mismo otra vez o con otros datos.
    enum Ask: Equatable {
        case again
        case other(title: String, author: String?, isbn: String?)
    }

    /// Lo que digo mientras espero la búsqueda que ya corría de este libro.
    static let alreadySearchingLine = "Ya lo estoy buscando; en cuanto termine te enseño lo que encontré…"

    private func run(_ ask: Ask) async -> MetadataService.Decision? {
        // Ya lo estaba buscando (auditoría 8, B2): antes `identify` devolvía nil, el «Buscando» se
        // quitaba y no salía nada. Espero esa búsqueda; si dejó candidatos, te los enseño, y si no
        // (completó lo seguro o no lo encontró), busco lo que pediste.
        if model.library.identifying.contains(bookID) {
            alreadySearching = true
            await model.library.waitUntilSearched(bookID)
            alreadySearching = false
            if Task.isCancelled { return nil }
            if ask == .again, !candidates.isEmpty { return .review }
        }
        switch ask {
        case .again: return await model.library.identify(bookID, askAlways: true)
        case .other(let title, let author, let isbn): return await model.library.search(title: title, author: author, isbn: isbn, for: bookID)
        }
    }

    /// Sin conexión y ocupado son dos cosas (auditoría 6): cada una con sus palabras. Ocupado (un
    /// trabajo de toda la biblioteca), espero a que termine y lo vuelvo a buscar solo (auditoría 7).
    private func show(_ decision: MetadataService.Decision?, asked: Ask) {
        unreachable = decision == .unreachable
        busyReason = decision == .busy ? (model.library.busyReason ?? LibraryWork.moving.reason) : nil
        pendingAsk = decision == .busy ? asked : nil
        if decision == .busy { waits += 1 }
    }
}

/// Vista previa de un candidato: qué cambiaría en tu libro, campo por campo,
/// y si quieres también su portada.
struct CandidatePreview: View {
    let bookID: UUID
    @State var candidate: MetadataCandidate
    /// Al aplicar, también se cierra la pantalla de candidatos.
    let onApplied: () -> Void
    @EnvironmentObject private var model: AppModel
    /// Hoja o, con el Duo abierto y acostado, panel en una página: se cierra igual (`SheetDismiss`).
    private let dismiss = SheetDismiss()
    @State private var coverOptions: [CoverChoiceRow.Option] = []
    @State private var coverChoice: CoverChoiceRow.Option?
    @State private var loadingCovers = true
    @State private var applying = false
    @State private var errorMessage: String?
    /// Lo que desmarcaste: se queda como lo tenías (como en Calibre, Fer 10 dic 2026).
    @State private var keeping: Set<MetadataMatcher.Field> = []

    private var book: Book? { model.library.book(id: bookID) }

    private func take(_ field: MetadataMatcher.Field) -> Binding<Bool> {
        Binding(get: { !keeping.contains(field) },
                set: { take in withAnimation(Theme.Motion.standard) { if take { keeping.remove(field) } else { keeping.insert(field) } } })
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top, spacing: Theme.Space.l) {
                        CandidateCover(candidate: candidate, width: Theme.Size.coverEditor)
                        VStack(alignment: .leading, spacing: Theme.Space.xs) {
                            WholeWordsText(candidate.title).font(.rowTitle).foregroundStyle(Theme.ink)
                            Text(candidate.authors.first.map(TextMatch.readableAuthor) ?? "").font(.subheadline).foregroundStyle(Theme.secondaryInk)
                            DotLine(parts: [candidate.verdict, candidate.source.rawValue])
                                .font(.caption)
                                .foregroundStyle(Theme.tertiaryInk)
                            if !candidate.reasons.isEmpty {
                                Text(candidate.reasons).font(.caption).foregroundStyle(Theme.tertiaryInk)
                            }
                        }
                    }

                    Text("Portada")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryInk)
                        .padding(.top, Theme.Space.xl)
                    if loadingCovers {
                        LoadingLine(text: "Buscando portadas…").padding(.vertical, Theme.Space.l)
                    } else if coverOptions.allSatisfy({ if case .current = $0 { return true }; return false }) {
                        // Nada que elegir: con portada, lo dice; sin ella, que no hubo.
                        Text(coverOptions.isEmpty ? "No encontré portadas en internet." : "Se queda la tuya: internet no trae una mejor.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.secondaryInk)
                            .padding(.top, Theme.Space.xs)
                    } else {
                        CoverChoiceRow(options: coverOptions, selection: $coverChoice)
                    }

                    Text("Lo que cambia · toca para dejar el tuyo")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryInk)
                        .padding(.top, Theme.Space.xl)
                    if let preview {
                        // Solo lo que cambia, antes → después (VP2); lo igual cabe en una línea.
                        let rows = Self.comparison(preview, book)
                        ForEach(rows.filter(\.changes), id: \.label) { row in
                            CompareRow(label: row.label, new: row.new, old: row.old, chosen: take(row.field))
                        }
                        let same = rows.filter { !$0.changes }.map(\.label)
                        if !same.isEmpty {
                            Text("Sin cambios: \(same.map { $0 == "ISBN" ? $0 : $0.lowercased() }.joined(separator: ", "))")
                                .font(.caption)
                                .foregroundStyle(Theme.tertiaryInk)
                                .padding(.top, Theme.Space.s)
                        }
                    }

                    if let summary = candidate.summary {
                        Button { take(.summary).wrappedValue.toggle() } label: {
                            // La marca en la misma columna que las de arriba, y el texto que se queda a la vista:
                            // al desmarcar se ve tu sinopsis, no solo «se queda la tuya» (10 dic 2026).
                            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
                                ChoiceMark(selected: !keeping.contains(.summary), multiple: true)
                                QuoteBlock(label: keeping.contains(.summary) ? "Sinopsis · se queda la tuya" : "Sinopsis",
                                           text: keeping.contains(.summary)
                                               ? (book?.summary.map(MetadataCleaner.readableSummary) ?? "Sin sinopsis")
                                               : MetadataCleaner.readableSummary(summary))
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityValue(keeping.contains(.summary) ? "Se queda la tuya" : "Se usa la de internet")
                        .padding(.top, Theme.Space.xl)
                    } else if candidate.workKey != nil {
                        LoadingLine(text: "Buscando la sinopsis…").padding(.top, Theme.Space.xl)
                    }

                    PrimaryButton(title: applying ? "Guardando…" : applyTitle, fillsWidth: true) { apply() }
                        .disabled(applying || applyTitle == Self.nothingToApply)
                        .padding(.top, Theme.Space.xl)
                }
                .screenContent()
            }
            .pushedScreen("Vista previa")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CloseButton(label: "Cerrar la vista previa", style: .bar) { dismiss() }
                }
            }
        }
        .task {
            candidate = await model.library.details(for: candidate, bookID: bookID)
        }
        .task {
            var urls = await model.library.coverOptions(for: candidate, bookID: bookID)
            let current = book.flatMap { model.library.coverURL(for: $0) }
            await model.library.rememberCovers(urls)
            urls = CoverImaging.distinct(urls)
            // La misma portada que ya tienes solo vale si es bastante más grande (10 dic 2026: «La actual» y
            // «Google · grande» eran idénticas).
            if let current, let data = try? Data(contentsOf: current) {
                CoverImaging.remember(data, for: current)
                let mine = CoverImaging.pixelHeight(current) ?? 0
                urls = urls.filter { !CoverImaging.same($0, as: current) || (CoverImaging.pixelHeight($0) ?? 0) * 4 > mine * 5 }
            }
            coverOptions = (current.map { [.current($0)] } ?? []) + urls.map { .remote($0) }
            // Sin portada, la primera de internet; con portada, la tuya (salvo que sea muy probable).
            let keepsMine = current != nil && candidate.confidence < MetadataMatcher.autoApplyThreshold
            coverChoice = keepsMine ? coverOptions.first : (urls.first.map { .remote($0) } ?? coverOptions.first)
            loadingCovers = false
        }
        .errorAlert("No pude aplicar los datos", message: $errorMessage, back: "Volver a la vista previa")
    }

    struct Comparison { let field: MetadataMatcher.Field; let label: String; let new: String?; let old: String?
        /// Cambia si trae algo distinto a lo tuyo (un acento cuenta).
        var changes: Bool { !(new ?? "").isEmpty && new != old }
    }

    static func comparison(_ preview: Book, _ book: Book?) -> [Comparison] {
        [Comparison(field: .title, label: "Título", new: preview.title, old: book?.title),
         Comparison(field: .author, label: "Autor", new: preview.authors.first, old: book?.authors.first),
         Comparison(field: .published, label: "Publicado", new: preview.published, old: book?.published),
         Comparison(field: .publisher, label: "Editorial", new: preview.publisher, old: book?.publisher),
         Comparison(field: .language, label: "Idioma", new: preview.language.map(BookFields.languageName),
                    old: book?.language.map(BookFields.languageName)),
         Comparison(field: .isbn, label: "ISBN", new: preview.identifiers["isbn"], old: book?.identifiers["isbn"]),
         Comparison(field: .series, label: "Serie", new: preview.series.map { name in
             preview.seriesIndex.flatMap(ShelfBook.number).map { "\(name.isolated) · \($0)" } ?? name
         }, old: book?.series),
         Comparison(field: .tags, label: "Géneros", new: preview.tags.joined(separator: ", "), old: book?.tags.joined(separator: ", "))]
    }

    static let nothingToApply = "Nada que cambiar"

    /// Dice qué va a hacer: «Cambiar 2 datos y la portada», «Cambiar solo la portada» (10 dic 2026).
    private var applyTitle: String {
        var count = preview.map { Self.comparison($0, book).filter { $0.changes && !keeping.contains($0.field) }.count } ?? 0
        if candidate.summary != nil, candidate.summary != book?.summary, !keeping.contains(.summary) { count += 1 }
        let cover: Bool = { if case .remote = coverChoice { return true }; return false }()
        switch (count, cover) {
        case (0, false): return Self.nothingToApply
        case (0, true): return "Cambiar solo la portada"
        case (1, _): return cover ? "Cambiar 1 dato y la portada" : "Cambiar 1 dato"
        default: return cover ? "Cambiar \(count) datos y la portada" : "Cambiar \(count) datos"
        }
    }

    /// El libro como quedaría (mismas reglas que al aplicar).
    private var preview: Book? {
        book.map { MetadataMatcher.replace($0, with: candidate) }
    }

    private func apply() {
        applying = true
        Task {
            do {
                let pick: LibraryStore.CoverPick
                switch coverChoice {
                case .remote(let url): pick = .url(url)
                case .current, nil: pick = .keep
                }
                try await model.library.apply(candidate, to: bookID, cover: pick, keeping: keeping)
                dismiss()
                onApplied()
            } catch {
                errorMessage = error.localizedDescription
            }
            applying = false
        }
    }
}

/// «Buscar con otros datos»: cuando el archivo trae un título o autor raro.
struct OtherSearchSheet: View {
    let book: Book
    let onSearch: (String, String?, String?) -> Void
    /// Hoja o, con el Duo abierto y acostado, panel en una página: se cierra igual (`SheetDismiss`).
    private let dismiss = SheetDismiss()
    @State private var title: String
    @State private var author: String
    @State private var isbn: String

    init(book: Book, onSearch: @escaping (String, String?, String?) -> Void) {
        self.book = book
        self.onSearch = onSearch
        _title = State(initialValue: book.title)
        _author = State(initialValue: book.authors.first ?? "")
        _isbn = State(initialValue: book.identifiers["isbn"] ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Título", text: $title, prompt: Text("Título").foregroundStyle(Theme.tertiaryInk))
                    TextField("Autor", text: $author, prompt: Text("Autor").foregroundStyle(Theme.tertiaryInk))
                    TextField("ISBN (opcional)", text: $isbn, prompt: Text("ISBN (opcional)").foregroundStyle(Theme.tertiaryInk))
                        #if os(iOS)
                        .keyboardType(.numbersAndPunctuation)
                        #endif
                } footer: {
                    Text("Con el ISBN de la página legal del libro la búsqueda es exacta.")
                        .formEdge()
                }
            }
            .formScreen()
            .sheetTitle("Buscar con otros datos")
            .sheetActions(leave: SheetAction(title: "Cerrar la búsqueda") { dismiss() },
                          confirm: SheetAction(title: "Buscar con estos datos",
                                               disabled: title.trimmingCharacters(in: .whitespaces).isEmpty && isbn.isEmpty) {
                let trimmed = { (text: String) in text.trimmingCharacters(in: .whitespaces) }
                onSearch(trimmed(title), trimmed(author).isEmpty ? nil : trimmed(author),
                         trimmed(isbn).isEmpty ? nil : trimmed(isbn))
                dismiss()
            })
        }
    }
}

/// Lo que se completó solo en un libro: dato por dato, con «Deshacer».
struct FilledScreen: View {
    let bookID: UUID
    @EnvironmentObject private var model: AppModel
    /// Hoja o, con el Duo abierto y acostado, panel en una página: se cierra igual (`SheetDismiss`).
    private let dismiss = SheetDismiss()
    @State private var errorMessage: String?

    private var book: ShelfBook? { model.shelfBook(id: bookID.uuidString) }
    private var changes: [FilledChange] { model.library.filled[bookID]?.changes ?? [] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ScreenHeading(title: "Datos nuevos")
                if let book {
                    BookRow(book: book, detail: book.author).padding(.top, Theme.Space.l)
                }
                if changes.isEmpty {
                    EmptyState(title: "Nada que revisar", message: "Ya no quedan datos nuevos en este libro.")
                } else {
                    VStack(spacing: 0) {
                        ForEach(changes, id: \.field) { change in
                            CompareRow(label: change.field.label, new: change.field.display(change.new),
                                       old: change.field.display(change.old)) { undo(change.field) }
                        }
                    }
                    .padding(.top, Theme.Space.l)
                    VStack(spacing: Theme.Space.l) {
                        PrimaryButton(title: "Dejar estos datos", fillsWidth: true) {
                            model.library.forgetFilled(bookID)
                            dismiss()
                        }
                        SecondaryButton(title: "Deshacer todo", systemImage: "arrow.uturn.backward") {
                            do {
                                try model.library.undoAllFilled(for: bookID)
                                dismiss()
                            } catch {
                                errorMessage = error.localizedDescription
                            }
                        }
                    }
                    .padding(.top, Theme.Space.xl)
                }
            }
            .screenContent()
        }
        .pushedScreen()
        .errorAlert("No pude deshacer el cambio", message: $errorMessage, back: "Volver a la revisión")
    }

    private func undo(_ field: FilledField) {
        do {
            try model.library.undoFilled(field, for: bookID)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Lo que tenía y lo que le puse, un renglón por dato: «Autor: — → Mariana Enríquez». La portada y la
/// sinopsis solo dicen que son nuevas o cambiaron; el detalle completo está al abrir el libro.
struct FilledChangeLines: View {
    let changes: [FilledChange]

    var body: some View {
        let shown = changes.prefix(Theme.Lists.filledChanges)
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            ForEach(Array(shown), id: \.field) { change in
                Text(line(change))
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryInk)
                    .lineLimit(Theme.Size.labelLines)
            }
            if changes.count > shown.count {
                Text("y \((changes.count - shown.count).counted("dato más", "datos más"))")
                    .font(.footnote)
                    .foregroundStyle(Theme.tertiaryInk)
            }
        }
    }

    private func line(_ change: FilledChange) -> AttributedString {
        var label = AttributedString(change.field.label + ": ")
        label.foregroundColor = Theme.ink
        switch change.field {
        case .cover, .summary:
            return label + AttributedString(change.old == nil ? "nueva" : "cambiada")
        default:
            var old = AttributedString(change.field.display(change.old) ?? "—")
            old.strikethroughStyle = change.old == nil ? nil : .single
            var new = AttributedString(change.field.display(change.new) ?? "—")
            new.foregroundColor = Theme.ink
            return label + old + AttributedString(" → ") + new
        }
    }
}
