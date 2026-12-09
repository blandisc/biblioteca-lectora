import LectoraCore
import SwiftUI

/// «Buscar libros»: escribes un título, un autor o un ISBN y ves lo que hay en internet para agregar a tu Gabinete.
/// Primero lo libre (Project Gutenberg e Internet Archive, para todos); en la edición personal, también las fuentes con
/// cuenta (`Edition`). Un libro agregado entra por la misma puerta que los demás (duplicados, datos, portada).
///
/// De arriba abajo: el campo, qué fuentes contestaron y los filtros, el conteo con su orden y los libros. Lo que falla
/// se explica con su causa y su salida (`DiagnosisNote`); las demás fuentes siguen.
struct FindBooksScreen: View {
    @EnvironmentObject private var model: AppModel
    private let dismiss = SheetDismiss()
    @Environment(\.foldDepth) private var depth
    @State private var query = ""
    @FocusState private var focused: Bool
    @State private var filters = SearchFilters(language: BookLanguage.device)
    @State private var outcome: BookFinder.Outcome?
    @State private var searching = false
    @State private var loadingMore = false
    @ObservedObject private var downloads = OfferDownloads.shared
    @State private var errorMessage: String?
    @State private var task: Task<Void, Never>?
    /// Cada búsqueda tiene su número: lo que llega de una anterior (o de «Ver más» de una anterior) se tira.
    @State private var generation = 0
    @State private var recents = FindRecents.load()
    @State private var route: Route?
    /// El libro que tocaste sin tener cuenta: al volver de conectarla, sigue solo con esa descarga.
    @State private var pending: BookOffer?
    @State private var quotaLines: [String: String] = [:]
    @State private var filtersAtOpen = SearchFilters()

    enum Route: Hashable {
        case account(String)
        case status(String)
        case filters
        /// El detalle de un libro: lo identifica la mejor edición de su grupo.
        case detail(String)
    }

    private var term: String { query.trimmingCharacters(in: .whitespaces) }
    private var sources: [any PersonalSource] { Edition.personalSources }
    private var finder: BookFinder { BookFinder(sources: Edition.searchers()) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    SearchField(prompt: "Título, autor o ISBN", text: $query, focused: $focused, onSubmit: { search() },
                                onClear: { clearSearch() })
                        .padding(.top, Theme.Space.l)
                    strip
                    if let blocked = model.addBooksBlocked {
                        ReasonLine(blocked).padding(.top, Theme.Space.s)
                    }
                    content
                }
                .screenContent()
            }
            .scrollDismissesKeyboard(.immediately)
            .pushedScreen("Buscar libros", sheet: true)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton(label: "Cerrar la búsqueda", style: .bar) { dismiss() } }
            }
            .errorAlert("No pude traer el libro", message: $errorMessage, back: "Volver a la búsqueda")
            .question(downloads.confirmation?.title ?? "", item: $downloads.confirmation) { ask in
                Button("Bajarlo") { downloads.answer(ask, proceed: true) }
                Button("Ahora no", role: .cancel) { downloads.answer(ask, proceed: false) }
            } message: { ask in
                Text(ask.message)
            }
            .onChange(of: downloads.failure) { _, text in
                if let text { errorMessage = text; downloads.failure = nil }
            }
            .onChange(of: downloads.needsAccount) { _, offer in
                guard let offer else { return }
                downloads.needsAccount = nil
                pending = offer
                route = .account(offer.source.id)
            }
            .onChange(of: filters.order) { _, _ in
                // El orden lo hace la fuente (no solo se reacomoda lo que ya llegó): se vuelve a buscar.
                if route == nil, outcome != nil { search() }
            }
            .keepsDraft($query, as: "búsqueda")
            .navigationDestination(item: $route) { route in
                // Un lugar más en la pila: sin él, en la página de un pliego la pantalla no traía «atrás» (ronda 9, B4).
                destination(route).environment(\.foldDepth, depth + 1)
            }
            .onChange(of: route) { old, new in
                guard new == nil, let old else { return }
                if old == .filters, filters != filtersAtOpen, outcome != nil || BookFinder.isSearchable(term) { search() }
                if case .account = old { accountClosed() }
            }
            .onAppear {
                if let preset = LaunchOptions.findQuery, query.isEmpty { query = preset; search() } else { focused = true }
                // Capturas: `-screenshot.screen fuente-personal` abre «Buscar libros» ya con la cuenta de la fuente personal.
                if LaunchOptions.screen == "fuente-personal", let first = sources.first { route = .account(first.source.id) }
            }
            .task { await refreshQuota() }
            .onDisappear { task?.cancel(); generation += 1 }
        }
    }

    @ViewBuilder private func destination(_ route: Route) -> some View {
        switch route {
        case .account(let id): if let source = personal(id) { source.accountScreen() }
        case .status(let id): if let source = personal(id) { SourceStatusScreen(source: source) }
        case .filters: FindFiltersScreen(filters: $filters)
        case .detail(let id): detail(id)
        }
    }

    private func personal(_ id: String) -> (any PersonalSource)? { sources.first { $0.source.id == id } }

    // MARK: Fuentes y filtros

    @ViewBuilder private var strip: some View {
        VStack(alignment: .leading, spacing: 0) {
            SourceStrip(items: stripItems)
            TextAction(title: filterTitle, systemImage: "line.3.horizontal.decrease") {
                filtersAtOpen = filters
                route = .filters
            }
        }
        .padding(.top, Theme.Space.xs)
    }

    private var filterTitle: String {
        let count = filters.activeCount()
        return count == 0 ? "Filtros" : "Filtros · \(count)" + (filterSummary.isEmpty ? "" : " (\(filterSummary))")
    }

    /// «Español, EPUB»: lo puesto, para no abrir la hoja a ver qué había.
    private var filterSummary: String {
        var parts: [String] = []
        if let language = filters.language { parts.append(BookLanguage.label(for: language)) }
        if let format = filters.format { parts.append(format.label) }
        if filters.yearFrom != nil || filters.yearTo != nil {
            parts.append([filters.yearFrom.map(String.init), filters.yearTo.map(String.init)].map { $0 ?? "…" }.joined(separator: "–"))
        }
        if filters.exactPhrase { parts.append("frase exacta") }
        return parts.joined(separator: ", ")
    }

    private var stripItems: [SourceStrip.Item] {
        let all = Edition.searchers().map(\.source)
        return all.map { source in
            SourceStrip.Item(id: source.id, title: source.title, health: health(of: source),
                             action: personal(source.id) == nil ? nil : { route = .status(source.id) })
        }
    }

    private func health(of source: BookOffer.Source) -> Diagnosis.Health? {
        guard let outcome else { return nil }
        if let failure = outcome.failures.first(where: { $0.source == source }) {
            if case .diagnosed(let diagnosis) = failure.error { return diagnosis.health }
            return .down
        }
        return outcome.answered.contains(source) ? .ok : nil
    }

    // MARK: Resultados

    @ViewBuilder private var content: some View {
        if searching {
            LoadingLine(text: "Buscando «\(term.isolated)»…").padding(.top, Theme.Space.xl)
        } else if let outcome {
            failures(outcome)
            let groups = outcome.groups
            if groups.isEmpty {
                if outcome.failures.isEmpty { empty(outcome) }
            } else {
                CountLine(text: countText(groups, outcome)) {
                    SortMenu(options: SearchFilters.Order.allCases, selection: $filters.order, icon: \.icon) { $0.title }
                }
                .padding(.top, Theme.Space.s)
                results(groups, outcome)
                if outcome.hasMore { more }
                otherLanguages(outcome)
            }
        } else {
            starting
        }
    }

    /// Lo libre primero y, aparte, lo que pide tu cuenta: no se mezclan en una misma lista.
    @ViewBuilder private func results(_ groups: [OfferGroup], _ outcome: BookFinder.Outcome) -> some View {
        let owned = ownedKeys
        let free = groups.filter { $0.best.source.isFree }
        let account = groups.filter { !$0.best.source.isFree }
        if !free.isEmpty {
            if !account.isEmpty { SectionHeader("Libres").padding(.top, Theme.Space.l) }
            LazyVStack(spacing: 0) { ForEach(free) { rowView($0, owned: owned) } }
        }
        if !account.isEmpty {
            SectionHeader("Con tu cuenta").padding(.top, Theme.Space.l)
            accountNote(outcome)
            LazyVStack(spacing: 0) { ForEach(account) { rowView($0, owned: owned) } }
        }
    }

    private func rowView(_ group: OfferGroup, owned: OwnedKeys) -> some View {
        row(group.best, others: group.others.count, owned: owned, route: .detail(group.id))
    }

    private func row(_ offer: BookOffer, others: Int = 0, owned: OwnedKeys, route target: Route? = nil) -> OfferRow {
        let state = state(of: offer, owned: owned)
        let bookID = downloads.bookIDs[offer.id]
        return OfferRow(offer: offer, state: state, blocked: model.addBooksBlocked, verb: verb(for: offer),
                        searchAuthor: offer.authors.first.map { author in { searchAuthor(author) } },
                        otherEditions: others, open: target.map { target in { route = target } },
                        read: bookID.map { id in { openBook(id) } }, cancel: { downloads.cancel(offer) }) { fetch(offer) }
    }

    /// Antes de buscar: qué se busca aquí, de dónde salen los libros y lo último que buscaste.
    @ViewBuilder private var starting: some View {
        if recents.isEmpty {
            EmptyState(title: "Libros en internet",
                       message: "Escribe un título, un autor o un ISBN. Busco en \(sourceNames) y lo que elijas entra a tu Gabinete como cualquier otro libro.")
                .padding(.top, Theme.Space.xl)
        } else {
            SectionHeader(title: "Recientes") {
                TextAction(title: "Borrar las recientes") { FindRecents.clear(); recents = [] }
            }
            .padding(.top, Theme.Space.l)
            VStack(spacing: 0) {
                ForEach(recents) { item in
                    RecentSearchRow(text: item.text, count: item.count) { query = item.text; search() }
                }
            }
        }
    }

    private var sourceNames: String { Edition.searchers().map(\.source.title).formatted(.list(type: .and)) }

    private func countText(_ groups: [OfferGroup], _ outcome: BookFinder.Outcome) -> String {
        groups.count.counted("libro", "libros", shown: outcome.hasMore ? "\(groups.count)+" : nil)
    }

    /// Con el idioma puesto de fábrica, quien busca algo en otro idioma lo perdía en silencio: aquí se dice y se quita.
    @ViewBuilder private func otherLanguages(_ outcome: BookFinder.Outcome) -> some View {
        if let language = outcome.filters.language, !outcome.hasMore {
            VStack(alignment: .leading, spacing: 0) {
                ReasonLine("Solo en \(BookLanguage.label(for: language).lowercased()).")
                TextAction(title: "Ver en todos los idiomas", systemImage: "globe") {
                    filters.language = nil
                    search()
                }
            }
            .padding(.top, Theme.Space.s)
        }
    }

    @ViewBuilder private func detail(_ id: String) -> some View {
        if let group = outcome?.groups.first(where: { $0.id == id }) {
            let owned = ownedKeys
            OfferDetailScreen(offers: [group.best] + group.others) { offer in
                row(offer, owned: owned)
            }
        }
    }

    @ViewBuilder private func failures(_ outcome: BookFinder.Outcome) -> some View {
        ForEach(outcome.failures, id: \.source) { failure in
            if case .diagnosed(let diagnosis) = failure.error {
                DiagnosisNote(diagnosis: diagnosis,
                              details: personal(failure.source.id) == nil ? nil : { route = .status(failure.source.id) },
                              signIn: { route = .account(failure.source.id) })
                    .padding(.top, Theme.Space.l)
            } else {
                ReasonLine(failure.error.errorDescription ?? "").padding(.top, Theme.Space.s)
            }
        }
    }

    private func empty(_ outcome: BookFinder.Outcome) -> some View {
        let names = Edition.searchers().map(\.source.title).formatted(.list(type: .and))
        return EmptyState(title: "Nada para «\(term.isolated)»",
                          message: "Busqué en \(names). Prueba con menos palabras, solo el apellido o el ISBN.",
                          actionTitle: filters.language == nil ? nil : "Quitar el filtro de idioma") {
            filters.language = nil
            search()
        }
    }

    /// Lo que cambia para quien no tiene cuenta o para quien sí (cuánto le queda), una sola vez sobre la lista.
    @ViewBuilder private func accountNote(_ outcome: BookFinder.Outcome) -> some View {
        ForEach(sources.filter { source in outcome.offers.contains { $0.source == source.source } }, id: \.source.id) { source in
            if !source.isConnected {
                ReasonLine("\(source.source.title) sin cuenta: puedes ver y elegir; bajar pide conectarla.")
                    .padding(.bottom, Theme.Space.xs)
            } else if let line = quotaLines[source.source.id] {
                ReasonLine(line).padding(.bottom, Theme.Space.xs)
            }
        }
    }

    private var more: some View {
        Group {
            if loadingMore { LoadingLine(text: "Buscando más…") }
            else { TextAction(title: "Ver más resultados", systemImage: "arrow.down.circle", action: loadMore) }
        }
        .frame(maxWidth: .infinity, minHeight: Theme.Size.tapTarget)
        .padding(.top, Theme.Space.s)
    }

    private func verb(for offer: BookOffer) -> OfferVerb {
        if offer.source.isFree { return .add }
        return personal(offer.source.id)?.isConnected == true ? .download : .locked
    }

    /// Lo que ya tienes se sabe antes de tocar nada: por ISBN y, si el libro no lo trae, por título y autor. No se gasta
    /// una descarga en un libro que ya está.
    struct OwnedKeys {
        var isbns: Set<String> = []
        var editions: Set<String> = []
    }

    /// Se arma una vez por pintada de la lista (antes se recalculaba por cada fila).
    private var ownedKeys: OwnedKeys {
        var keys = OwnedKeys()
        for book in model.library.books {
            if let isbn = book.identifiers["isbn"].flatMap(ISBN.normalized) { keys.isbns.insert(isbn) }
            if !book.authors.isEmpty {
                keys.editions.insert(BookOffer(id: "", source: .gutenberg, title: book.title, authors: book.authors, reference: "").editionKey)
            }
        }
        return keys
    }

    private func state(of offer: BookOffer, owned: OwnedKeys) -> OfferState {
        if let known = downloads.state(of: offer) { return known }
        if offer.isbns.contains(where: { owned.isbns.contains($0) }) { return .had }
        if !offer.authors.isEmpty, owned.editions.contains(offer.editionKey) { return .had }
        return .idle
    }

    // MARK: Acciones

    private func clearSearch() {
        task?.cancel()
        generation += 1
        searching = false
        loadingMore = false
        outcome = nil
    }

    private func search() {
        task?.cancel()
        generation += 1
        let mine = generation
        guard BookFinder.isSearchable(term) else {
            searching = false
            return
        }
        outcome = nil
        loadingMore = false
        searching = true
        // Un ISBN es un libro en particular: el idioma de fábrica no debe esconder su edición en inglés.
        var applied = filters
        if ISBN.normalized(term) != nil { applied.language = nil }
        let finder = finder, wanted = term
        task = Task {
            let result = await finder.search(wanted, filters: applied)
            guard mine == generation else { return }
            outcome = result
            searching = false
            if !result.offers.isEmpty { recents = FindRecents.add(wanted, count: result.groups.count) }
            await refreshQuota()
        }
    }

    private func loadMore() {
        guard let current = outcome, !loadingMore else { return }
        loadingMore = true
        let finder = finder, mine = generation
        task = Task {
            let next = await finder.more(current)
            // Si mientras tanto se hizo otra búsqueda, lo que llegó ya no es de esta lista.
            guard mine == generation else { return }
            outcome = next
            loadingMore = false
        }
    }

    private func openBook(_ id: UUID) {
        guard let book = model.shelf.first(where: { $0.bookID == id }) else { return }
        dismiss()
        _ = model.open(book)
    }

    /// Tocar el autor de una fila: busca todo lo suyo.
    private func searchAuthor(_ author: String) {
        query = author
        search()
    }

    private func refreshQuota() async {
        for source in sources where source.isConnected {
            if let line = await source.quotaLine() { quotaLines[source.source.id] = line }
        }
    }

    private func accountClosed() {
        Task { await refreshQuota() }
        guard let offer = pending else { return }
        pending = nil
        if personal(offer.source.id)?.isConnected == true { fetch(offer) }
    }

    private func fetch(_ offer: BookOffer) {
        guard model.addBooksBlocked == nil else { return }
        switch state(of: offer, owned: ownedKeys) {
        case .idle, .failed: break
        default: return
        }
        // Sin cuenta, la fuente la pide al tocar (no antes) y, al volver conectada, sigue sola con este libro.
        if verb(for: offer) == .locked {
            pending = offer
            route = .account(offer.source.id)
            return
        }
        downloads.reset(offer)
        downloads.start(offer, into: model.library)
    }
}

/// Lo último que se buscó en «Buscar libros» (con cuántos libros dio), para volver a hacerlo con un toque.
enum FindRecents {
    private static let key = "buscar.libros.recientes"

    static func load() -> [RecentSearches.Item] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([RecentSearches.Item].self, from: data)) ?? []
    }

    /// La más nueva primero, sin repetir, hasta `Theme.Reader.recentSearches`.
    static func add(_ text: String, count: Int) -> [RecentSearches.Item] {
        var items = load().filter { $0.text.localizedCaseInsensitiveCompare(text) != .orderedSame }
        items.insert(.init(text: text, count: count), at: 0)
        items = Array(items.prefix(Theme.Reader.recentSearches))
        UserDefaults.standard.set(try? JSONEncoder().encode(items), forKey: key)
        return items
    }

    static func clear() { UserDefaults.standard.removeObject(forKey: key) }
}
