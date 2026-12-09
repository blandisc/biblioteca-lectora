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
    @State private var states: [String: OfferState] = [:]
    @State private var errorMessage: String?
    @State private var task: Task<Void, Never>?
    @State private var route: Route?
    /// El libro que tocaste sin tener cuenta: al volver de conectarla, sigue solo con esa descarga.
    @State private var pending: BookOffer?
    @State private var quotaLines: [String: String] = [:]
    @State private var filtersAtOpen = SearchFilters()

    enum Route: Hashable {
        case account(String)
        case status(String)
        case filters
    }

    private var term: String { query.trimmingCharacters(in: .whitespaces) }
    private var sources: [any PersonalSource] { Edition.personalSources }
    private var finder: BookFinder { BookFinder(sources: Edition.searchers()) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    SearchField(prompt: "Título, autor o ISBN", text: $query, focused: $focused, onSubmit: { search() },
                                onClear: { outcome = nil })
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
            .onDisappear { task?.cancel() }
        }
    }

    @ViewBuilder private func destination(_ route: Route) -> some View {
        switch route {
        case .account(let id): if let source = personal(id) { source.accountScreen() }
        case .status(let id): if let source = personal(id) { SourceStatusScreen(source: source) }
        case .filters: FindFiltersScreen(filters: $filters)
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
            if outcome.offers.isEmpty {
                if outcome.failures.isEmpty { empty(outcome) }
            } else {
                CountLine(text: countText(outcome)) {
                    SortMenu(options: SearchFilters.Order.allCases, selection: $filters.order, icon: \.icon) { $0.title }
                }
                .padding(.top, Theme.Space.s)
                accountNote(outcome)
                LazyVStack(spacing: 0) {
                    ForEach(outcome.offers) { offer in
                        OfferRow(offer: offer, state: state(of: offer), blocked: model.addBooksBlocked, verb: verb(for: offer),
                                 searchAuthor: offer.authors.first.map { author in { searchAuthor(author) } }) { fetch(offer) }
                    }
                }
                if outcome.hasMore { more }
            }
        }
    }

    private func countText(_ outcome: BookFinder.Outcome) -> String {
        let total = outcome.total
        return (outcome.totalIsCapped ? "\(total)+ " : "") + (outcome.totalIsCapped ? "resultados" : total.counted("resultado", "resultados"))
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

    /// Lo que ya tienes se sabe antes de tocar nada (por ISBN): no se gasta una descarga en un libro que ya está.
    private func state(of offer: BookOffer) -> OfferState {
        if let known = states[offer.id] { return known }
        return alreadyOwned(offer) ? .had : .idle
    }

    private func alreadyOwned(_ offer: BookOffer) -> Bool {
        guard !offer.isbns.isEmpty else { return false }
        let mine = Set(model.library.books.compactMap { $0.identifiers["isbn"].flatMap(ISBN.normalized) })
        return offer.isbns.contains { mine.contains($0) }
    }

    // MARK: Acciones

    private func search() {
        task?.cancel()
        guard BookFinder.isSearchable(term) else { return }
        outcome = nil
        searching = true
        let finder = finder, wanted = term, filters = filters
        task = Task {
            let result = await finder.search(wanted, filters: filters)
            guard !Task.isCancelled else { return }
            outcome = result
            searching = false
            await refreshQuota()
        }
    }

    private func loadMore() {
        guard let current = outcome, !loadingMore else { return }
        loadingMore = true
        let finder = finder
        Task {
            let next = await finder.more(current)
            outcome = next
            loadingMore = false
        }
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
        switch state(of: offer) {
        case .idle, .failed: break
        default: return
        }
        // Sin cuenta, la fuente la pide al tocar (no antes) y, al volver conectada, sigue sola con este libro.
        if verb(for: offer) == .locked {
            pending = offer
            route = .account(offer.source.id)
            return
        }
        states[offer.id] = .fetching(nil)
        Task {
            var file: URL?
            do {
                file = try await BookFetcher.shared.fetch(offer) { done in states[offer.id] = .fetching(done) }
                let results = await model.library.importFiles([file!], offers: [file!: offer])
                switch results.first {
                case .success(.added): states[offer.id] = .added
                case .success(.duplicate): states[offer.id] = .had
                case .failure(let error): throw error
                case nil: states[offer.id] = .idle
                }
            } catch is CancellationError {
                states[offer.id] = .idle
            } catch AcquireError.diagnosed(let diagnosis) where diagnosis.needsSignIn {
                states[offer.id] = .idle
                pending = offer
                route = .account(offer.source.id)
            } catch {
                states[offer.id] = .failed(error.localizedDescription)
                errorMessage = "«\(offer.title.isolated)»: \(error.localizedDescription)"
            }
            if let file { BookFetcher.shared.clean(file) }
        }
    }
}
