import LectoraCore
import PDFKit
import SwiftUI

#if os(macOS)
typealias PlatformColor = NSColor
#else
typealias PlatformColor = UIColor
#endif

/// PD1 · Un PDF que es documento se lee como un libro de verdad: hojas que se deslizan, pellizcas
/// para acercar, el texto se selecciona y se subraya (y viaja a tus otros aparatos como cualquier
/// subrayado) y la lupa busca adentro. «Leer como cómic» vive en «Aa» (3 dic 2026). Antes cada
/// página era una foto en el lector de cómics y un libro de 400 páginas se trababa.
@MainActor @Observable
final class PDFDocumentModel {
    let file: URL
    let bookID: UUID
    let title: String
    var document: PDFDocument?
    var page = 0
    var pageCount = 0
    var loading = true
    var errorMessage: String?
    /// Lo que pesa el PDF mientras baja de iCloud.
    var downloading: Int64?
    /// Hay texto elegido: aparece «Subrayar».
    var selection: PDFSelection?
    var searchText = ""
    var matches: [PDFSelection] = []
    var match = 0
    /// La vista de PDFKit, para ir a una página o enseñar una búsqueda.
    weak var view: PDFView?
    /// El PDF resultó cómic: lo abre el lector de cuadros.
    var wantsComic = false

    init(file: URL, bookID: UUID?) {
        self.file = file
        self.bookID = bookID ?? AnnotationStore.bookID(for: file)
        title = bookID.flatMap { id in LibraryStore.shared.books.first { $0.id == id }?.title }
            ?? file.deletingPathExtension().lastPathComponent
    }

    func open() async {
        Perf.begin("Abrir PDF")
        defer { Perf.end("Abrir PDF") }
        if !CloudFiles.isDownloaded(file) {
            downloading = CloudFiles.size(of: file) ?? 0
            let arrived = await CloudFiles.ensureDownloaded(file)
            downloading = nil
            guard arrived else {
                loading = false
                errorMessage = "No pude bajar el PDF de iCloud. Revisa tu conexión e inténtalo de nuevo."
                return
            }
        }
        let file = file
        // PDFDocument no es Sendable, pero aquí solo se abre: lo demás pasa en el hilo de la interfaz.
        nonisolated(unsafe) let opened = await Task.detached(priority: .userInitiated) { PDFDocument(url: file) }.value
        guard let opened, opened.pageCount > 0 else {
            loading = false
            errorMessage = ReaderOpening.message(for: "damaged", fileExists: FileManager.default.fileExists(atPath: file.path))
            return
        }
        // Un escaneo sin texto (casi siempre un cómic) va al lector de cuadros, salvo que hayas elegido.
        let key = bookID.uuidString
        if PDFReadMode.chosen(for: key) == nil {
            // Mirar si tiene texto abre varias páginas: fuera de la pantalla, o se traba.
            let isDocument = await Task.detached(priority: .userInitiated) {
                let letters = PDFKind.samples(pageCount: opened.pageCount).map { opened.page(at: $0)?.string?.filter(\.isLetter).count ?? 0 }
                return PDFKind.isDocument(lettersPerSample: letters, pageCount: opened.pageCount)
            }.value
            PDFReadMode.choose(isDocument ? .document : .comic, for: key)
            if !isDocument { loading = false; wantsComic = true; return }
        }
        document = opened
        pageCount = opened.pageCount
        if let cfi = LibraryStore.shared.position(for: bookID)?.cfi, let saved = Self.page(from: cfi) {
            page = min(max(0, saved), opened.pageCount - 1)
        }
        loading = false
    }

    /// «pdf:36» → página 36 (desde cero). También entiende «comic:36:0», por si antes lo leías como cómic.
    static func page(from cfi: String) -> Int? {
        let parts = cfi.split(separator: ":")
        guard parts.count >= 2, parts[0] == "pdf" || parts[0] == "comic" else { return nil }
        return Int(parts[1])
    }

    func pageChanged(to index: Int) {
        guard index != page || !savedOnce, pageCount > 0 else { return }
        page = index
        savedOnce = true
        LibraryStore.shared.savePosition(.init(cfi: "pdf:\(index)", fraction: Double(index + 1) / Double(pageCount)), for: bookID)
    }
    private var savedOnce = false

    // MARK: Subrayar

    /// Subraya lo elegido: un subrayado normal de Gabinete, anclado a las cajas de cada renglón.
    func underline(_ store: AnnotationStore) {
        guard let selection, let document, let quote = selection.string, !quote.isEmpty else { return }
        let anchor = PDFAnchor.encode(selection, in: document)
        let annotation = Annotation(bookID: bookID, cfi: anchor, quote: quote)
        try? store.save(annotation)
        view?.clearSelection()
        self.selection = nil
        drawHighlights(store)
    }

    /// Pinta los subrayados de este PDF (los tuyos de cualquier aparato) sobre sus páginas.
    func drawHighlights(_ store: AnnotationStore) {
        guard let document else { return }
        for index in 0..<document.pageCount {
            guard let page = document.page(at: index) else { continue }
            for old in page.annotations where old.userName == PDFAnchor.owner { page.removeAnnotation(old) }
        }
        for note in store.annotations(forBook: bookID) {
            guard let cfi = note.cfi, let boxes = PDFAnchor.decode(cfi) else { continue }
            for box in boxes {
                guard let page = document.page(at: box.page) else { continue }
                let mark = PDFAnnotation(bounds: box.rect, forType: .highlight, withProperties: nil)
                mark.color = PlatformColor(Theme.accent).withAlphaComponent(Theme.Reader.pdfHighlight)
                mark.userName = PDFAnchor.owner
                page.addAnnotation(mark)
            }
        }
    }

    // MARK: Buscar

    func search() {
        guard let document, !searchText.isEmpty else { matches = []; return }
        matches = document.findString(searchText, withOptions: [.caseInsensitive, .diacriticInsensitive])
        match = 0
        showMatch()
    }

    func nextMatch(forward: Bool) {
        guard !matches.isEmpty else { return }
        match = (match + (forward ? 1 : matches.count - 1)) % matches.count
        showMatch()
    }

    private func showMatch() {
        guard matches.indices.contains(match) else { return }
        view?.setCurrentSelection(matches[match], animate: true)
        view?.go(to: matches[match])
    }
}

/// Cómo se ancla un subrayado en un PDF: la página y la caja de cada renglón, en puntos del PDF.
/// «pdf:3:10,20,200,12;3:10,34,180,12».
enum PDFAnchor {
    static let owner = "gabinete"

    struct Box: Equatable { let page: Int; let rect: CGRect }

    static func encode(_ selection: PDFSelection, in document: PDFDocument) -> String {
        let boxes = selection.selectionsByLine().compactMap { line -> String? in
            guard let page = line.pages.first else { return nil }
            let index = document.index(for: page)
            let r = line.bounds(for: page).integral
            return "\(index):\(Int(r.minX)),\(Int(r.minY)),\(Int(r.width)),\(Int(r.height))"
        }
        return "pdf:" + boxes.joined(separator: ";")
    }

    static func decode(_ cfi: String) -> [Box]? {
        guard cfi.hasPrefix("pdf:") else { return nil }
        let boxes = cfi.dropFirst("pdf:".count).split(separator: ";").compactMap { part -> Box? in
            let halves = part.split(separator: ":")
            guard halves.count == 2, let page = Int(halves[0]) else { return nil }
            let n = halves[1].split(separator: ",").compactMap { Double($0) }
            guard n.count == 4, let x = n.first, let height = n.last else { return nil }
            let rest = n.dropFirst().dropLast()
            guard let y = rest.first, let width = rest.last else { return nil }
            return Box(page: page, rect: CGRect(x: x, y: y, width: width, height: height))
        }
        return boxes.isEmpty ? nil : boxes
    }
}

struct PDFDocumentScreen: View {
    let readAsComic: () -> Void
    @State private var model: PDFDocumentModel
    @EnvironmentObject private var appModel: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var searching = false
    @FocusState private var searchFocused: Bool

    init(bookFile: URL, bookID: UUID?, readAsComic: @escaping () -> Void) {
        self.readAsComic = readAsComic
        _model = State(initialValue: PDFDocumentModel(file: bookFile, bookID: bookID))
    }

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            if let document = model.document {
                PDFKitView(document: document, model: model)
                    .ignoresSafeArea(edges: .bottom)
                    .onAppear { model.drawHighlights(appModel.annotations) }
            } else if let size = model.downloading {
                FirstDownloadArt(text: "Bajando el PDF de iCloud · \(CloudFiles.sizeText(size))…")
            } else if model.loading {
                LoadingLine(text: "Abro el PDF…")
            }
        }
        .safeAreaInset(edge: .top) { topBar }
        .safeAreaInset(edge: .bottom) { bottomBar }
        .task { await model.open(); if model.wantsComic { readAsComic() } }
        .onReceive(appModel.annotations.$revision) { _ in model.drawHighlights(appModel.annotations) }
        .errorAlert("No pude abrir el libro", message: $model.errorMessage, back: "Volver a la biblioteca") { dismiss() }
    }

    private var topBar: some View {
        HStack(spacing: Theme.Space.s) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down").roundInGlass()
            }
            .accessibilityLabel("Cerrar «\(model.title)»")
            if searching {
                TextField("Buscar en el PDF", text: $model.searchText)
                    .textFieldStyle(.roundedBorder)
                    .focused($searchFocused)
                    .submitLabel(.search)
                    .onSubmit { model.search() }
                Button { searching = false; model.matches = [] } label: {
                    Image(systemName: "xmark").roundInGlass()
                }
                .accessibilityLabel("Dejar de buscar")
            } else {
                Spacer()
                Button { searching = true; searchFocused = true } label: {
                    Image(systemName: "magnifyingglass").roundInGlass()
                }
                .accessibilityLabel("Buscar en el PDF")
                Menu {
                    Button { PDFReadMode.choose(.comic, for: model.bookID.uuidString); readAsComic() } label: {
                        Label("Leer como cómic, cuadro por cuadro", systemImage: "rectangle.split.2x2")
                    }
                } label: {
                    Text("Aa").roundInGlass()
                }
                .menuStyle(.button)
                .accessibilityLabel("Cómo se lee")
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, Theme.Reader.chromeInset)
    }

    @ViewBuilder private var bottomBar: some View {
        HStack(spacing: Theme.Space.s) {
            if model.selection != nil {
                Button { model.underline(appModel.annotations) } label: {
                    Label(SelectionAction.highlight.title, systemImage: SelectionAction.highlight.symbol)
                        .font(.bodyStrong)
                        .padding(.horizontal, Theme.Space.l)
                        .frame(minHeight: Theme.Size.tapTarget)
                        .glassPanel(cornerRadius: Theme.Radius.panel)
                }
            } else if !model.matches.isEmpty {
                Button { model.nextMatch(forward: false) } label: { Image(systemName: "chevron.up").roundInGlass() }
                    .accessibilityLabel("Anterior")
                Text("Resultado \(model.match + 1) de \(model.matches.count)")
                    .font(.subheadline.monospacedDigit())
                Button { model.nextMatch(forward: true) } label: { Image(systemName: "chevron.down").roundInGlass() }
                    .accessibilityLabel("Siguiente")
            } else if model.pageCount > 0 {
                Text("Página \(model.page + 1) de \(model.pageCount)")
                    .font(.subheadline.monospacedDigit())
                    .padding(.horizontal, Theme.Space.l)
                    .frame(minHeight: Theme.Size.tapTarget)
                    .glassPanel(cornerRadius: Theme.Radius.panel)
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.ink)
        .padding(.bottom, Theme.Space.s)
    }
}

#if os(macOS)
private typealias ViewRepresentable = NSViewRepresentable
#else
private typealias ViewRepresentable = UIViewRepresentable
#endif

/// La vista de PDFKit: una sola columna que se desliza, ajustada al ancho.
private struct PDFKitView: ViewRepresentable {
    let document: PDFDocument
    let model: PDFDocumentModel

    func makeCoordinator() -> Coordinator { Coordinator(model: model) }

    #if os(macOS)
    func makeNSView(context: Context) -> PDFView { make(context) }
    func updateNSView(_ view: PDFView, context: Context) {}
    #else
    func makeUIView(context: Context) -> PDFView { make(context) }
    func updateUIView(_ view: PDFView, context: Context) {}
    #endif

    private func make(_ context: Context) -> PDFView {
        let view = PDFView()
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.autoScales = true
        view.backgroundColor = PlatformColor(Theme.paper)
        view.document = document
        if let page = document.page(at: model.page) { view.go(to: page) }
        model.view = view
        let center = NotificationCenter.default
        center.addObserver(context.coordinator, selector: #selector(Coordinator.pageChanged(_:)), name: .PDFViewPageChanged, object: view)
        center.addObserver(context.coordinator, selector: #selector(Coordinator.selectionChanged(_:)), name: .PDFViewSelectionChanged, object: view)
        return view
    }

    @MainActor final class Coordinator: NSObject {
        let model: PDFDocumentModel
        init(model: PDFDocumentModel) { self.model = model }

        @objc func pageChanged(_ note: Notification) {
            guard let view = note.object as? PDFView, let page = view.currentPage, let document = view.document else { return }
            model.pageChanged(to: document.index(for: page))
        }

        @objc func selectionChanged(_ note: Notification) {
            guard let view = note.object as? PDFView else { return }
            let selection = view.currentSelection
            model.selection = (selection?.string?.isEmpty == false) ? selection : nil
        }
    }
}
