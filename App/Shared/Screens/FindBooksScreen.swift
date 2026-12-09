import LectoraCore
import SwiftUI

/// «Buscar libros»: escribes un título o un autor y ves lo que hay en internet para agregar a tu Gabinete. Primero
/// lo libre (Project Gutenberg e Internet Archive, para todos); en la versión personal de la Mac, también Z-Library
/// a través de `zlib`. Un libro agregado entra por la misma puerta que los demás (duplicados, datos, portada).
struct FindBooksScreen: View {
    @EnvironmentObject private var model: AppModel
    private let dismiss = SheetDismiss()
    @State private var query = ""
    @FocusState private var focused: Bool
    @State private var outcome: BookFinder.Outcome?
    @State private var searching = false
    @State private var states: [String: OfferState] = [:]
    @State private var errorMessage: String?
    @State private var task: Task<Void, Never>?
    #if os(macOS) && GABINETE_PERSONAL
    @State private var zlibReady = ZLibraryConnector.shared.isInstalled
    @State private var remaining: Int?
    #endif

    private var term: String { query.trimmingCharacters(in: .whitespaces) }

    private var finder: BookFinder {
        var sources: [any BookSearching] = [GutenbergSearch(), InternetArchiveSearch()]
        #if os(macOS) && GABINETE_PERSONAL
        if zlibReady { sources.append(ZLibraryCLI(runner: ZLibraryConnector.shared)) }
        #endif
        return BookFinder(sources: sources)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    SearchField(prompt: "Título o autor", text: $query, focused: $focused, onSubmit: search,
                                onClear: { outcome = nil })
                        .padding(.top, Theme.Space.l)
                    HelpText(text: "Busco en Project Gutenberg e Internet Archive: libros libres, que puedes leer y guardar sin pedir permiso.")
                        .padding(.top, Theme.Space.s)
                    personal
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
            .onAppear {
                if let preset = LaunchOptions.findQuery, query.isEmpty { query = preset; search() } else { focused = true }
            }
            .onDisappear { task?.cancel() }
        }
    }

    @ViewBuilder private var content: some View {
        if searching {
            LoadingLine(text: "Buscando «\(term.isolated)»…").padding(.top, Theme.Space.xl)
        } else if let outcome {
            ForEach(outcome.failureLines, id: \.self) { line in
                ReasonLine(line).padding(.top, Theme.Space.s)
            }
            if outcome.offers.isEmpty {
                if outcome.failures.isEmpty {
                    EmptyState(title: "Sin resultados para «\(term.isolated)»",
                               message: "Prueba con menos palabras, o solo con el apellido del autor.")
                }
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(outcome.offers) { offer in
                        OfferRow(offer: offer, state: states[offer.id] ?? .idle, blocked: model.addBooksBlocked) { fetch(offer) }
                    }
                }
                .padding(.top, Theme.Space.s)
            }
        }
    }

    /// Lo que solo existe en la versión personal de la Mac: preparar el conector y cuántas descargas quedan.
    @ViewBuilder private var personal: some View {
        #if os(macOS) && GABINETE_PERSONAL
        if !zlibReady {
            VStack(alignment: .leading, spacing: 0) {
                ReasonLine("Para buscar también en Z-Library necesito el programa zlib en tu Mac y un conector de dos líneas. Tu contraseña nunca pasa por Gabinete: entras con «zlib login» en la Terminal.")
                TextAction(title: "Preparar Z-Library") {
                    Task { zlibReady = await ZLibraryConnector.shared.install() }
                }
            }
            .padding(.top, Theme.Space.s)
        } else if let remaining {
            ReasonLine("Z-Library: te quedan \(remaining.counted("descarga", "descargas")) hoy.").padding(.top, Theme.Space.s)
        }
        #endif
    }

    private func search() {
        task?.cancel()
        guard BookFinder.isSearchable(term) else { return }
        outcome = nil
        searching = true
        let finder = finder
        let wanted = term
        task = Task {
            let result = await finder.search(wanted)
            guard !Task.isCancelled else { return }
            outcome = result
            searching = false
            #if os(macOS) && GABINETE_PERSONAL
            if zlibReady { remaining = await ZLibraryCLI(runner: ZLibraryConnector.shared).remainingDownloads() }
            #endif
        }
    }

    private func fetch(_ offer: BookOffer) {
        guard model.addBooksBlocked == nil else { return }
        switch states[offer.id] ?? .idle {
        case .idle, .failed: break
        default: return
        }
        states[offer.id] = .fetching(nil)
        Task {
            var file: URL?
            do {
                file = try await BookFetcher.shared.fetch(offer) { done in states[offer.id] = .fetching(done) }
                let results = await model.library.importFiles([file!])
                switch results.first {
                case .success(.added): states[offer.id] = .added
                case .success(.duplicate): states[offer.id] = .had
                case .failure(let error): throw error
                case nil: states[offer.id] = .idle
                }
            } catch is CancellationError {
                states[offer.id] = .idle
            } catch {
                states[offer.id] = .failed(error.localizedDescription)
                errorMessage = "«\(offer.title.isolated)»: \(error.localizedDescription)"
            }
            if let file { BookFetcher.shared.clean(file) }
        }
    }
}
