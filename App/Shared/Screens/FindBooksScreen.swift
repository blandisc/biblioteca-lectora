import LectoraCore
import SwiftUI

/// «Internet» dentro de Buscar (como el catálogo de Música junto a tu biblioteca): escribes un título, un autor o un
/// ISBN en el mismo campo de Buscar y ves lo que hay en internet para agregar a tu Gabinete. Primero lo libre (Project
/// Gutenberg e Internet Archive, para todos); en la edición personal, también las fuentes con cuenta (`Edition`). Un
/// libro agregado entra por la misma puerta que los demás (duplicados, datos, portada).
///
/// De arriba abajo: los filtros en un renglón, el conteo, qué fuentes contestaron y los libros. Tocar un libro abre su
/// tarjeta desde abajo (sin dejar la lista); entrar a una cuenta, también. Lo que falla se explica con su causa y su
/// salida (`DiagnosisNote`); las demás fuentes siguen.
struct FindBooksPane: View {
    @EnvironmentObject private var model: AppModel
    /// El texto del campo de Buscar (es el mismo para tu Gabinete y para internet).
    @Binding var query: String
    /// Sube cada vez que pides buscar desde el teclado.
    let submits: Int
    @State private var filters = SearchFilters(language: BookLanguage.device)
    @State private var outcome: BookFinder.Outcome?
    @State private var searching = false
    @State private var loadingMore = false
    @ObservedObject private var downloads = OfferDownloads.shared
    @State private var errorMessage: String?
    @State private var task: Task<Void, Never>?
    /// Cada búsqueda tiene su número: lo que llega de una anterior (o de «Ver más» de una anterior) se tira.
    @State private var generation = 0
    /// Lo último que se pidió a las fuentes: escribir lo mismo no vuelve a preguntar.
    @State private var searchedTerm: String?
    @State private var searchedFilters: SearchFilters?
    @State private var recents = FindRecents.load()
    @State private var card: Card?
    /// El libro que tocaste sin tener cuenta: al volver de conectarla, sigue solo con esa descarga.
    @State private var pending: BookOffer?
    @State private var quotaLines: [String: String] = [:]

    /// Lo que sube desde abajo sobre la lista.
    enum Card: Identifiable, Hashable {
        /// El detalle de un libro: lo identifica la mejor edición de su grupo.
        case detail(String)
        case account(String)
        case status(String)
        var id: Self { self }
    }

    private var term: String { query.trimmingCharacters(in: .whitespaces) }
    private var sources: [any PersonalSource] { Edition.personalSources }
    private var finder: BookFinder { BookFinder(sources: Edition.searchers()) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            FindFiltersBar(filters: $filters)
                .padding(.top, Theme.Space.s)
            if let blocked = model.addBooksBlocked {
                ReasonLine(blocked).padding(.top, Theme.Space.s)
            }
            content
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
            card = .account(offer.source.id)
        }
        // Un filtro cambiado se nota al momento: la lista se vuelve a pedir con él (el orden lo hace la fuente).
        .onChange(of: filters) { _, _ in
            if outcome != nil || searching { search() }
        }
        // Intro en el teclado: busca ya (si eso mismo ya se está buscando, no lo vuelve a empezar).
        .onChange(of: submits) { _, _ in
            if searchedTerm == term, searchedFilters == filters, searching || outcome != nil { return }
            search()
        }
        // Como en Música: al dejar de escribir, busca solo. Con pocas letras, no (las fuentes contestan cualquier cosa).
        .task(id: term) {
            if term.isEmpty { clearSearch(); return }
            guard term.count >= Theme.Reader.onlineMinLetters else { return }
            try? await Task.sleep(for: .seconds(Theme.Reader.onlineSettle))
            guard !Task.isCancelled else { return }
            if searchedTerm != term || searchedFilters != filters { search() }
        }
        .sidePanel(item: $card) { card in
            cardView(card).environmentObject(model)
        }
        .onChange(of: card) { old, new in
            if old != nil, new == nil { cardClosed() }
        }
        .onAppear {
            if let preset = LaunchOptions.findQuery, query.isEmpty { query = preset }
            // Capturas: `-screenshot.screen fuente-personal` abre la cuenta de la fuente personal.
            if LaunchOptions.screen == "fuente-personal", let first = sources.first { card = .account(first.source.id) }
        }
        .task { await refreshQuota() }
        .onDisappear { task?.cancel(); generation += 1 }
    }

    @ViewBuilder private func cardView(_ card: Card) -> some View {
        switch card {
        case .detail(let id): detail(id)
        case .account(let id):
            if let source = personal(id) {
                // La ✕ va en el renglón de su título (como Ajustes): en la barra quedaba sola arriba, lejos del título.
                NavigationStack {
                    source.accountScreen { self.card = nil }
                }
            }
        case .status(let id):
            if let source = personal(id) {
                NavigationStack {
                    SourceStatusScreen(source: source)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                CloseButton(label: "Cerrar el estado de \(source.source.title)", style: .bar) { self.card = nil }
                            }
                        }
                }
            }
        }
    }

    private func personal(_ id: String) -> (any PersonalSource)? { sources.first { $0.source.id == id } }

    // MARK: Fuentes

    /// Qué fuentes contestaron: solo después de buscar (antes no hay nada que decir de ellas).
    private var strip: some View {
        SourceStrip(items: Edition.searchers().map(\.source).map { source in
            SourceStrip.Item(id: source.id, title: source.title, health: health(of: source),
                             action: personal(source.id) == nil ? nil : { card = .status(source.id) })
        })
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
            LoadingLine(text: "Buscando «\(term.isolated)» en \(sourceNames)…").padding(.top, Theme.Space.xl)
        } else if let outcome, outcome.isOffline {
            // Sin internet, una sola vez y con su salida (como en Revisar), no un aviso por fuente.
            EmptyState(title: "Sin conexión",
                       message: "No pude buscar en internet. Revisa tu conexión y vuelve a intentarlo.")
                .padding(.top, Theme.Space.xl)
            SecondaryButton(title: "Reintentar", systemImage: "arrow.clockwise") { search() }
                .padding(.top, Theme.Space.l)
        } else if let outcome {
            failures(outcome)
            let groups = outcome.groups
            if groups.isEmpty {
                if outcome.failures.isEmpty { empty }
            } else {
                CountLine(text: countText(groups, outcome))
                results(groups, outcome)
                if !outcome.pending.isEmpty {
                    LoadingLine(text: "Sigo buscando en \(outcome.pending.map(\.title).sorted().formatted(.list(type: .and)))…")
                        .padding(.top, Theme.Space.l)
                }
                if outcome.hasMore { more }
                otherLanguages(outcome)
                // Quién contestó, al pie: arriba competía con los libros (y si una falló, su aviso ya va arriba).
                strip.padding(.top, Theme.Space.l)
            }
        } else if !term.isEmpty && term.count < Theme.Reader.onlineMinLetters {
            ReasonLine("Escribe un poco más para buscar en internet.").padding(.top, Theme.Space.l)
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
            // Aparte de la cuenta de arriba («20+ libros»): pegados se leían como un solo rótulo de dos pisos.
            if !account.isEmpty { SectionHeader("Libres").padding(.top, Theme.Space.l) }
            LazyVStack(spacing: 0) { ForEach(free) { rowView($0, owned: owned) } }
        }
        if !account.isEmpty {
            SectionHeader("Con tu cuenta").padding(.top, Theme.Space.xl)
            accountNote(outcome)
            LazyVStack(spacing: 0) { ForEach(account) { rowView($0, owned: owned) } }
        }
    }

    private func rowView(_ group: OfferGroup, owned: OwnedKeys) -> some View {
        row(group.best, others: group.others.count, owned: owned, opens: .detail(group.id))
    }

    private func row(_ offer: BookOffer, others: Int = 0, owned: OwnedKeys, opens target: Card? = nil, asEdition: Bool = false) -> OfferRow {
        let state = state(of: offer, owned: owned)
        let bookID = downloads.bookIDs[offer.id]
        return OfferRow(offer: offer, state: state, blocked: model.addBooksBlocked, verb: verb(for: offer),
                        searchAuthor: offer.authors.first.map { author in { searchAuthor(author) } },
                        otherEditions: others, open: target.map { target in { card = target } },
                        read: bookID.map { id in { openBook(id) } }, cancel: { downloads.cancel(offer) },
                        asEdition: asEdition) { fetch(offer) }
    }

    /// Antes de buscar: qué se busca aquí, de dónde salen los libros y lo último que buscaste.
    @ViewBuilder private var starting: some View {
        if recents.isEmpty {
            EmptyState(title: "Libros en internet",
                       message: "Escribe un título, un autor o un ISBN. Busco en \(sourceNames) y lo que elijas entra a tu Gabinete como cualquier otro libro.")
                .padding(.top, Theme.Space.xl)
        } else {
            SectionHeader(title: "Búsquedas recientes") {
                TextAction(title: "Borrar") { FindRecents.clear(); recents = [] }
            }
            .padding(.top, Theme.Space.xl)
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
                TextAction(title: "Ver en todos los idiomas", systemImage: "globe") { filters.language = nil }
            }
            .padding(.top, Theme.Space.l)
        }
    }

    @ViewBuilder private func detail(_ id: String) -> some View {
        if let group = outcome?.groups.first(where: { $0.id == id }) {
            let owned = ownedKeys
            OfferDetailCard(offers: [group.best] + group.others) { offer in
                row(offer, owned: owned, asEdition: true)
            }
        }
    }

    @ViewBuilder private func failures(_ outcome: BookFinder.Outcome) -> some View {
        ForEach(outcome.failures, id: \.source) { failure in
            if case .diagnosed(let diagnosis) = failure.error {
                DiagnosisNote(diagnosis: diagnosis,
                              details: personal(failure.source.id) == nil ? nil : { card = .status(failure.source.id) },
                              signIn: { card = .account(failure.source.id) })
                    .padding(.top, Theme.Space.l)
            } else {
                ReasonLine(failure.error.errorDescription ?? "").padding(.top, Theme.Space.l)
            }
        }
    }

    private var empty: some View {
        EmptyState(title: "Nada para «\(term.isolated)»",
                   message: "Busqué en \(sourceNames). Prueba con menos palabras, solo el apellido o el ISBN.",
                   actionTitle: filters == SearchFilters() ? nil : "Quitar los filtros") {
            filters = SearchFilters()
        }
        .padding(.top, Theme.Space.xl)
    }

    /// Lo que cambia para quien no tiene cuenta o para quien sí (cuánto le queda), una sola vez sobre la lista.
    @ViewBuilder private func accountNote(_ outcome: BookFinder.Outcome) -> some View {
        ForEach(sources.filter { source in outcome.offers.contains { $0.source == source.source } }, id: \.source.id) { source in
            if !source.isConnected {
                VStack(alignment: .leading, spacing: 0) {
                    ReasonLine("\(source.source.title) sin cuenta: puedes ver y elegir; para bajar, entra a tu cuenta.")
                    TextAction(title: "Entrar a \(source.source.title)", systemImage: "person.crop.circle") {
                        card = .account(source.source.id)
                    }
                }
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
        .padding(.top, Theme.Space.l)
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
        /// Título y apellidos de lo tuyo, doblados (sin acentos ni mayúsculas): para lo que llega sin autor aparte.
        var titled: [(title: String, surnames: [String])] = []
    }

    static func folded(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    /// Se arma una vez por pintada de la lista (antes se recalculaba por cada fila).
    private var ownedKeys: OwnedKeys {
        var keys = OwnedKeys()
        for book in model.library.books {
            if let isbn = book.identifiers["isbn"].flatMap(ISBN.normalized) { keys.isbns.insert(isbn) }
            if !book.authors.isEmpty {
                keys.editions.insert(BookOffer(id: "", source: .gutenberg, title: book.title, authors: book.authors, reference: "").editionKey)
                let surnames = book.authors.compactMap { $0.split(separator: " ").last.map { Self.folded(String($0)) } }
                keys.titled.append((Self.folded(book.title), surnames))
            }
        }
        return keys
    }

    private func state(of offer: BookOffer, owned: OwnedKeys) -> OfferState {
        if let known = downloads.state(of: offer) { return known }
        if offer.isbns.contains(where: { owned.isbns.contains($0) }) { return .had }
        if !offer.authors.isEmpty, owned.editions.contains(offer.editionKey) { return .had }
        // Se compara ya pulido, como entraría: «La Vuelta Al Mundo En 80 Dias Jules Verne» es el «La Vuelta al Mundo en
        // 80 Dias» que ya tienes; y «Drácula Bram Stoker» (sin autor aparte) es tu «Drácula» de Bram Stoker.
        let clean = MetadataCleaner.clean(Book(id: UUID(), title: offer.title, authors: offer.authors))
        if !clean.authors.isEmpty,
           owned.editions.contains(BookOffer(id: "", source: offer.source, title: clean.title, authors: clean.authors, reference: "").editionKey) {
            return .had
        }
        let raw = Self.folded(offer.title)
        if owned.titled.contains(where: { raw.hasPrefix($0.title) && $0.surnames.contains { !$0.isEmpty && raw.contains($0) } }) {
            return .had
        }
        return .idle
    }

    // MARK: Acciones

    private func clearSearch() {
        task?.cancel()
        generation += 1
        searching = false
        loadingMore = false
        outcome = nil
        searchedTerm = nil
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
        searchedTerm = term
        searchedFilters = filters
        // Un ISBN es un libro en particular: el idioma de fábrica no debe esconder su edición en inglés.
        var applied = filters
        if ISBN.normalized(term) != nil { applied.language = nil }
        let finder = finder, wanted = term
        task = Task {
            // Lo que llega primero se enseña ya; la lista crece con cada fuente que contesta.
            let result = await finder.search(wanted, filters: applied) { partial in
                await MainActor.run {
                    guard mine == generation, !partial.offers.isEmpty else { return }
                    outcome = partial
                    searching = false
                }
            }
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
        card = nil
        _ = model.open(book)
    }

    /// Tocar el autor de una fila: busca todo lo suyo (y cierra la tarjeta, si venía de ahí).
    private func searchAuthor(_ author: String) {
        card = nil
        query = author
        search()
    }

    private func refreshQuota() async {
        for source in sources where source.isConnected {
            if let line = await source.quotaLine() { quotaLines[source.source.id] = line }
        }
    }

    /// Al cerrar una tarjeta: si era la cuenta y quedó conectada, sigue sola con el libro que pedías.
    private func cardClosed() {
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
            card = .account(offer.source.id)
            return
        }
        downloads.reset(offer)
        downloads.start(offer, into: model.library)
    }
}

/// Lo último que se buscó en internet (con cuántos libros dio), para volver a hacerlo con un toque.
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
