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
    var searchText = "" {
        didSet {
            // El botón de borrar y el teclado cambian el texto sin enviar otra búsqueda.
            if searchText != oldValue, finding || searched != nil { endSearch() }
        }
    }
    var matches: [PDFSelection] = []
    var match = 0
    /// La vista de PDFKit, para ir a una página o enseñar una búsqueda.
    weak var view: PDFView?
    /// El PDF resultó cómic: lo abre el lector de cuadros.
    var wantsComic = false

    /// Dónde se guarda dónde ibas; las pruebas pasan una en una carpeta temporal.
    let library: LibraryStore

    @MainActor init(file: URL, bookID: UUID?, library: LibraryStore? = nil) {
        self.file = file
        let library = library ?? .shared
        self.library = library
        self.bookID = bookID ?? AnnotationStore.bookID(for: file)
        title = bookID.flatMap { id in library.books.first { $0.id == id }?.title }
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
                cloudFailed = true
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
        if let cfi = library.position(for: bookID)?.cfi, let saved = Self.page(from: cfi) {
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

    // La portada va sola. PDFKit puede anunciar la hoja izquierda de un pliego
    // aunque se haya llegado a la derecha desde una búsqueda o un marcador.
    @ObservationIgnored var changingLayout = false
    func displayedPage(_ index: Int, spread: Bool) {
        guard !changingLayout, (0..<pageCount).contains(index) else { return }
        if spread, (index + 1) / 2 == (page + 1) / 2 { return }
        pageChanged(to: index)
    }

    func pageChanged(to index: Int) {
        guard index != page || !savedOnce, pageCount > 0 else { return }
        page = index
        savedOnce = true
        library.savePosition(.init(cfi: "pdf:\(index)", fraction: Double(index + 1) / Double(pageCount)), for: bookID)
    }
    private var savedOnce = false

    // MARK: Subrayar

    /// Subraya lo elegido: un subrayado normal de Gabinete, anclado a las cajas de cada renglón.
    func underline(_ store: AnnotationStore) {
        guard let selection, let document, let quote = selection.string, !quote.isEmpty else { return }
        let anchor = PDFAnchor.encode(selection, in: document)
        let annotation = Annotation(bookID: bookID, cfi: anchor, quote: quote)
        do { try store.save(annotation) } catch {
            library.explain("No pude guardar el subrayado", "El texto sigue seleccionado. \(error.localizedDescription)")
            return
        }
        view?.clearSelection()
        self.selection = nil
        drawHighlights(store)
    }

    /// No bajó de iCloud: se ofrece volver a intentarlo ahí mismo.
    var cloudFailed = false

    /// Buscando todavía, y lo último que se terminó de buscar (para decir «sin resultados»).
    var finding = false
    var searched: String?
    @ObservationIgnored private var findObservers: [NSObjectProtocol] = []

    /// Las hojas donde pinté subrayados: al repintar solo se limpian esas.
    @ObservationIgnored private var highlighted: Set<Int> = []
    /// Miniaturas de la barra de abajo ya hechas.
    @ObservationIgnored fileprivate var thumbnails: [Int: CGImage] = [:]
    /// Miniaturas y muestras de cuadros, fuera del hilo de la pantalla.
    @ObservationIgnored private(set) lazy var sampler = PDFPageSampler(url: file)


    /// Pinta los subrayados de este PDF (los tuyos de cualquier aparato) sobre sus páginas.
    func drawHighlights(_ store: AnnotationStore) {
        guard let document else { return }
        // Solo las hojas que ya tenían subrayados: antes recorría las 1,000 hojas de un PDF en cada cambio.
        for index in highlighted {
            guard let page = document.page(at: index) else { continue }
            for old in page.annotations where old.userName == PDFAnchor.owner { page.removeAnnotation(old) }
        }
        highlighted = []
        for note in store.annotations(forBook: bookID) {
            guard let cfi = note.cfi, let boxes = PDFAnchor.decode(cfi) else { continue }
            for box in boxes {
                guard let page = document.page(at: box.page) else { continue }
                let mark = PDFAnnotation(bounds: box.rect, forType: .highlight, withProperties: nil)
                mark.color = PlatformColor(Theme.highlight).withAlphaComponent(Theme.Reader.pdfHighlight)
                mark.userName = PDFAnchor.owner
                page.addAnnotation(mark)
                highlighted.insert(box.page)
            }
        }
    }

    // MARK: Buscar

    /// Busca por partes, sin congelar la pantalla: el primer resultado aparece en cuanto se encuentra y
    /// los demás se van sumando (antes un PDF de cientos de hojas dejaba la app quieta varios segundos).
    func search() {
        guard let document else { return }
        endSearch()
        guard !searchText.isEmpty else { return }
        finding = true
        let wanted = searchText
        findObservers = [
            NotificationCenter.default.addObserver(forName: .PDFDocumentDidFindMatch, object: document, queue: .main) { [weak self] note in
                guard let found = note.userInfo?["PDFDocumentFoundSelection"] as? PDFSelection else { return }
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.matches.append(found)
                    if self.matches.count == 1 { self.showMatch() }
                }
            },
            NotificationCenter.default.addObserver(forName: .PDFDocumentDidEndFind, object: document, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.finding = false
                    self.searched = wanted
                    self.findObservers.forEach(NotificationCenter.default.removeObserver)
                    self.findObservers = []
                }
            },
        ]
        document.beginFindString(searchText, withOptions: [.caseInsensitive, .diacriticInsensitive])
    }

    /// Dejar de buscar: suelta la búsqueda en curso y lo marcado.
    func endSearch() {
        findObservers.forEach(NotificationCenter.default.removeObserver)
        findObservers = []
        if finding { document?.cancelFindString() }
        matches = []; match = 0; finding = false; searched = nil
        clearSelection()
    }

    func nextMatch(forward: Bool) {
        guard !matches.isEmpty else { return }
        match = (match + (forward ? 1 : matches.count - 1)) % matches.count
        showMatch()
    }

    func clearSelection() { view?.clearSelection(); selection = nil }

    private func showMatch() {
        guard matches.indices.contains(match) else { return }
        view?.setCurrentSelection(matches[match], animate: true)
        view?.go(to: matches[match])
        if let document, let target = matches[match].pages.first {
            let index = document.index(for: target)
            if (0..<pageCount).contains(index) { pageChanged(to: index) }
        }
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

/// VP1 · Cómo se ve un PDF: la vista y el fondo, recordados para cada PDF.
enum PDFLayout: String, CaseIterable, Identifiable {
    case pages, spread, scroll
    var id: Self { self }
    var name: String {
        switch self {
        case .pages: "Una página"
        case .spread: "Dos páginas"
        case .scroll: "Continuo"
        }
    }
    var symbol: String {
        switch self {
        case .pages: "doc"
        case .spread: "book"
        case .scroll: "arrow.up.and.down.text.horizontal"
        }
    }
}

enum PDFPaper: String, CaseIterable, Identifiable {
    case paper, white, night
    var id: Self { self }
    var name: String {
        switch self {
        case .paper: "Papel"
        case .white: "Blanco"
        case .night: "Noche"
        }
    }
    var swatch: Color {
        switch self {
        case .paper: Theme.paper
        case .white: Theme.Reader.pdfWhite
        case .night: Theme.Reader.pdfNight
        }
    }
}

/// Lo que elegiste para un PDF, guardado con su libro.
enum PDFLook {
    static func layout(for book: UUID) -> PDFLayout {
        UserDefaults.standard.string(forKey: "pdfLayout." + book.uuidString).flatMap(PDFLayout.init) ?? .pages
    }
    static func paper(for book: UUID) -> PDFPaper {
        UserDefaults.standard.string(forKey: "pdfPaper." + book.uuidString).flatMap(PDFPaper.init) ?? .paper
    }
    static func save(_ layout: PDFLayout, _ paper: PDFPaper, for book: UUID) {
        UserDefaults.standard.set(layout.rawValue, forKey: "pdfLayout." + book.uuidString)
        UserDefaults.standard.set(paper.rawValue, forKey: "pdfPaper." + book.uuidString)
    }
}

/// Una entrada del índice del PDF.
struct PDFChapter: Identifiable {
    let id: Int
    let title: String
    let page: Int
    let depth: Int
}

extension PDFDocumentModel {
    /// El índice del PDF, aplanado, en orden.
    var chapters: [PDFChapter] {
        guard let document, let root = document.outlineRoot else { return [] }
        var found: [PDFChapter] = []
        func walk(_ item: PDFOutline, depth: Int) {
            for index in 0..<item.numberOfChildren {
                guard let child = item.child(at: index) else { continue }
                if let label = child.label, !label.isEmpty, let target = child.destination?.page {
                    found.append(PDFChapter(id: found.count, title: label, page: document.index(for: target), depth: depth))
                }
                walk(child, depth: depth + 1)
            }
        }
        walk(root, depth: 0)
        return found
    }

    /// La miniatura de una hoja para la barra de abajo: se dibuja aparte, sin trabar el dedo; se guardan
    /// las últimas.
    func thumbnail(_ index: Int) async -> CGImage? {
        if let kept = thumbnails[index] { return kept }
        guard let sampler else { return nil }
        let width = Theme.Reader.scrubThumb.width * Theme.Reader.comicSharpness
        let flag = CancelFlag()
        let drawn = await withTaskCancellationHandler {
            await Task.detached(priority: .userInitiated) { sampler.image(index, width: width, unless: flag) }.value
        } onCancel: { flag.cancel() }
        guard !Task.isCancelled, let drawn else { return nil }
        thumbnails[index] = drawn
        thumbnails.keepNearest(Theme.Reader.comicThumbsKept, to: index)
        return drawn
    }
    func go(to index: Int) {
        guard let target = document?.page(at: min(max(0, index), pageCount - 1)) else { return }
        // A la orilla de arriba de la hoja: en «Seguido», `go(to: página)` a veces no movía nada y solo
        // cambiaba el número.
        let top = CGPoint(x: 0, y: target.bounds(for: .cropBox).maxY)
        view?.go(to: PDFDestination(page: target, at: top))
        pageChanged(to: min(max(0, index), pageCount - 1))
    }
}

struct PDFDocumentScreen: View {
    let readAsComic: (_ fromLook: Bool) -> Void
    @State private var model: PDFDocumentModel
    @EnvironmentObject private var appModel: AppModel
    @ObservedObject private var library: LibraryStore
    /// Lo que ya se sabe de cada cómic (sus cuadros); las pruebas pasan uno en una carpeta temporal.
    private let plans: ComicPlanStore
    @Environment(\.dismiss) private var dismiss
    /// Un título de libro: con letra de accesibilidad baja a dos renglones en vez de cortarse en uno.
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.windowLayout) private var layoutWindow
    private var toolsAbove: Bool { layoutWindow.readerToolsAbove }
    @State private var searching = false
    @FocusState private var searchFocused: Bool
    @State private var controlsShown = true
    @State private var showingIndex = false
    @State private var showingLook = false
    /// La pantalla es ancha (iPad, Mac, Duo abierto) y elegiste ahí una sola hoja.
    @State private var isWide = false
    @State private var oneInWide = false
    @State private var layout: PDFLayout
    @State private var paper: PDFPaper
    @State private var chapters: [PDFChapter] = []
    /// El número de hoja mientras arrastras la barra.
    @State private var scrubbing: Int?
    @State private var scrubOrigin: Int?
    /// CQ1: la búsqueda de cuadros, de 0 a 1, mientras corre.
    @State private var checking: Double?
    @State private var checkTask: Task<Void, Never>?
    @State private var noPanels = false
    /// Modo tinta (ET1), el mismo que en los libros: hoja blanca pura (o negra, con «De noche, invertir» y el
    /// fondo Noche), la página cambia al instante y los controles van planos.
    @AppStorage(InkMode.storageKey) private var inkOn = false
    @AppStorage(InkMode.invertKey) private var inkInvert = false
    private var ink: InkMode { InkMode(enabled: inkOn, invertAtNight: inkInvert) }
    private var inkInverted: Bool { ink.invertsPage(isNight: paper == .night) }
    /// Claro u oscuro de lo que rodea la hoja: el del fondo, o el de la tinta si está prendida.
    private var pageScheme: ColorScheme { inkOn ? (inkInverted ? .dark : .light) : (paper == .night ? .dark : .light) }
    private var backdrop: Color {
        guard inkOn else { return paper.swatch }
        return inkInverted ? Theme.Reader.pdfNight : Theme.Reader.pdfWhite
    }
    /// Lo que tiñe la hoja: con tinta, nada (blanco puro).
    private var pageTint: Color {
        if inkOn { return Theme.Reader.pdfWhite }
        return paper == .paper ? Theme.paper : paper == .night ? Theme.Reader.pdfNightDim : Theme.Reader.pdfWhite
    }

    @MainActor init(bookFile: URL, bookID: UUID?, lookOpen: Bool = false, library: LibraryStore? = nil, plans: ComicPlanStore? = nil,
         readAsComic: @escaping (_ fromLook: Bool) -> Void) {
        self.readAsComic = readAsComic
        let library = library ?? .shared
        _library = ObservedObject(wrappedValue: library)
        self.plans = plans ?? .app
        _showingLook = State(initialValue: lookOpen)
        let model = PDFDocumentModel(file: bookFile, bookID: bookID, library: library)
        _model = State(initialValue: model)
        _layout = State(initialValue: PDFLook.layout(for: model.bookID))
        _paper = State(initialValue: PDFLook.paper(for: model.bookID))
    }

    var body: some View {
        GeometryReader { window in
            let wide = window.size.width > window.size.height && window.size.width >= Theme.Size.readingPanel
            ZStack {
                backdrop.ignoresSafeArea()
                if let document = model.document {
                    PDFKitView(document: document, model: model, layout: shown(wide: wide), instant: inkOn)
                        // Noche baja la luz de la hoja, sin voltear colores: al invertir, las fotos y los
                        // dibujos salían como negativos (Fernando, 6 dic 2026). Lo de alrededor queda negro.
                        // Solo la tinta invertida, que tú pediste, voltea la hoja: blanco sobre negro puro.
                        .colorMultiply(pageTint)
                        .overlay { Theme.Reader.pdfWhite.opacity(inkInverted ? Theme.Emphasis.full : 0).blendMode(.difference).allowsHitTesting(false) }
                        .ignoresSafeArea()
                        .simultaneousGesture(TapGesture().onEnded {
                            guard model.selection == nil else { return }
                            withAnimation(Theme.Motion.standard) { controlsShown.toggle() }
                        })
                        .onAppear {
                            model.drawHighlights(appModel.annotations)
                            chapters = model.chapters
                        }
                } else if let size = model.downloading {
                    FirstDownloadArt(text: "Bajando el PDF de iCloud\(DownloadCenter.arrivedText(model.file, size: size))…",
                                     done: DownloadCenter.shared.downloading(model.file))
                } else if model.loading {
                    LoadingLine(text: "Abro el PDF…")
                }
            }
            .onAppear { isWide = wide }
            .onChange(of: wide) { _, now in isWide = now }
        }
        .safeAreaInset(edge: .top) { if controlsShown, !showingLook { topControls.transition(.opacity) } }
        .safeAreaInset(edge: .bottom) { if !showingLook, controlsShown || model.selection != nil { bottom.transition(.opacity) } }
        .scrubBubbleHost()
        .environment(\.colorScheme, pageScheme)
        .environment(\.plainSurfaces, ink.plainSurfaces)
        .transaction { if inkOn { $0.animation = nil } }
        .task {
            await model.open()
            if model.wantsComic { readAsComic(false); return }
            // Capturas: «Aa» abierta de una vez (`-screenshot.screen appearance`).
            if LaunchOptions.screen == "appearance" { showingLook = true }
            if let jump = LaunchOptions.jump { try? await Task.sleep(for: .seconds(Theme.Motion.sheetSettle)); model.go(to: jump) }
        }
        .onReceive(appModel.annotations.$revision) { _ in model.drawHighlights(appModel.annotations) }
        .onChange(of: layout) { PDFLook.save(layout, paper, for: model.bookID) }
        .onChange(of: paper) { PDFLook.save(layout, paper, for: model.bookID) }
        .onDisappear {
            checkTask?.cancel()
            if searching { model.endSearch() }
        }
        // Al cerrar, se olvida el «sin cuadros»: volvía a salir al reabrir.
        .onChange(of: showingLook) { if !showingLook { checkTask?.cancel(); checking = nil; noPanels = false } }
        .sidePanel(isPresented: $showingIndex, lowerHalf: true) { indexSheet }
        .sidePanel(isPresented: $showingLook, lowerHalf: true,
                   paper: PanelPaper(readingCard: true, color: backdrop, scheme: pageScheme)) { lookSheet }
        .errorAlert("No pude bajar el PDF de iCloud", isPresented: $model.cloudFailed,
                    message: "Revisa tu conexión.", back: "Volver a la biblioteca",
                    onRetry: { model.loading = true; Task { await model.open(); if model.wantsComic { readAsComic(false) } } },
                    onBack: { dismiss() })
        .errorAlert("No pude abrir el libro", message: $model.errorMessage, back: "Volver a la biblioteca") { dismiss() }
    }

    // MARK: Arriba: cerrar y marcador, como en los libros

    private var topControls: some View {
        HStack {
            CloseButton(label: "Cerrar «\(model.title.isolated)»", style: .glass, mark: .down) { dismiss() }
            Spacer()
            if model.pageCount > 0 {
                if toolsAbove && !searching && model.selection == nil { pdfTools }
                Button(action: toggleBookmark) {
                    BookmarkGlyph(on: currentBookmark != nil).glassCircle()
                }
                .accessibilityLabel(currentBookmark == nil ? "Poner marcador en esta página" : "Quitar el marcador")
                .sensoryFeedback(.selection, trigger: currentBookmark != nil)
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, Theme.Reader.chromeInset)
        .padding(.top, toolsAbove ? Theme.Reader.chromeEdge : 0)
    }

    private var currentBookmark: Bookmark? {
        library.pageBookmark(bookID: model.bookID, page: model.page)
    }

    private func toggleBookmark() {
        library.togglePageBookmark(bookID: model.bookID, page: model.page, pageCount: model.pageCount) {
            model.document?.page(at: model.page)?.string.map { String($0.prefix(Theme.Reader.pdfBookmarkExcerpt)) }
        }
    }

    // MARK: Abajo: el mismo panel que un libro

    @ViewBuilder private var bottom: some View {
        Group {
            // Mientras buscas, el resultado marcado no es algo que elegiste: sigue la tarjeta «2 de 9».
            if model.selection != nil, !searching {
                Button { model.underline(appModel.annotations) } label: {
                    Label(SelectionAction.highlight.title, systemImage: SelectionAction.highlight.symbol)
                        .font(.bodyStrong)
                        .padding(.horizontal, Theme.Space.l)
                        .frame(minHeight: Theme.Size.tapTarget)
                        .glassPanel(cornerRadius: Theme.Radius.panel)
                }
            } else if model.pageCount > 0 {
                panel {
                    if searching { searchCard }
                    else if toolsAbove { compactCard }
                    else { readingCard }
                }
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.ink)
        .padding(.bottom, Theme.Space.s)
    }

    private func panel<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(.horizontal, Theme.Reader.panelInset)
            .padding(.vertical, toolsAbove && !searching ? Theme.Space.xs : Theme.Reader.panelInset)
            .glassPanel(cornerRadius: Theme.Radius.panel, clipped: true)
            .frame(maxWidth: Theme.Size.readingPanel)
            .dynamicTypeSize(...Theme.Letter.readerChromeLargest)
            .padding(.horizontal, Theme.Reader.chromeInset)
    }

    private var chapter: PDFChapter? { chapters.last { $0.page <= (scrubbing ?? model.page) } }

    /// Arriba del capítulo, el título del PDF; sin índice, «Índice» invita a abrirlo.
    private var eyebrow: String { chapter == nil ? "Índice" : model.title }

    @ViewBuilder private var pdfTools: some View {
        Button { searching = true; searchFocused = true } label: {
            Image(systemName: "magnifyingglass").roundInGlass()
        }
        .accessibilityLabel(SearchWording.inBook)
        Button(action: openLook) {
            Text("Aa").roundInGlass()
        }
        .accessibilityLabel("Cómo se ve el PDF")
    }

    private var pdfScrubber: some View {
        PageScrubber(page: model.page, count: model.pageCount, label: "Avance en el PDF",
                     bookmarks: library.bookmarks(for: model.bookID).compactMap { PDFDocumentModel.page(from: $0.cfi) },
                     thumbnail: { await model.thumbnail($0) },
                     jump: { target in
                         guard target != model.page else { return }
                         if scrubOrigin == nil { scrubOrigin = model.page }
                         model.go(to: target)
                     },
                     dragging: $scrubbing)
    }

    @ViewBuilder private var scrubReturn: some View {
        if let origin = scrubOrigin {
            ScrubReturn(title: "Volver a \(origin + 1)") {
                model.go(to: origin)
                scrubOrigin = nil
            }
        }
    }

    private var compactCard: some View {
        HStack(spacing: Theme.Space.s) {
            Button { showingIndex = true } label: {
                ViewThatFits(in: .horizontal) {
                    Text(chapter?.title ?? model.title)
                        .font(.rowTitle)
                        .lineLimit(typeSize.isAccessibilitySize ? Theme.Size.labelLines : 1)
                        .fixedSize(horizontal: false, vertical: true)
                    Image(systemName: "list.bullet").font(.icon)
                }
                .frame(minWidth: Theme.Size.tapTarget, minHeight: Theme.Size.tapTarget)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Índice y marcadores")
            .accessibilityValue(chapter?.title ?? model.title)
            pdfScrubber.frame(minWidth: Theme.Size.scrubberMin)
            ViewThatFits(in: .horizontal) {
                Text("Pág. \((scrubbing ?? model.page) + 1) de \(model.pageCount)")
                Text("\((scrubbing ?? model.page) + 1)/\(model.pageCount)")
            }
            .font(.footnote.monospacedDigit())
            .lineLimit(1)
            .layoutPriority(1)
            scrubReturn.labelStyle(.iconOnly)
        }
    }

    private var readingCard: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            HStack(spacing: Theme.Space.s) {
                Button { showingIndex = true } label: {
                    // Como la tarjeta de abajo del libro: rótulo en tinta de vidrio y su mismo aire.
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        SectionLabel(text: eyebrow, tone: Theme.ink.opacity(Theme.Emphasis.glass))
                            .lineLimit(1)
                        Text(chapter?.title ?? model.title)
                            .font(.rowTitle)
                            .lineLimit(typeSize.isAccessibilitySize ? Theme.Size.labelLines : 1)
                    }
                    .frame(maxWidth: .infinity, minHeight: Theme.Size.tapTarget, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Índice y marcadores")
                pdfTools
            }
            pdfScrubber
            let current = scrubbing ?? model.page
            let progress = Double(current) / Double(max(1, model.pageCount - 1))
            AdaptiveStack(spacing: Theme.Space.s) {
                DotLine(parts: ["Pág. \(current + 1) de \(model.pageCount)", progress.percentText])
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Theme.ink.opacity(Theme.Emphasis.glass))
                    .contentTransition(.numericText())
                    .frame(maxWidth: .infinity, alignment: .leading)
                scrubReturn
            }
            .frame(minHeight: Theme.Size.tapTarget)
            .padding(.vertical, -Theme.Size.tapBleed)
        }
    }

    private var searchCard: some View {
        VStack(spacing: Theme.Space.s) {
            HStack(spacing: Theme.Space.s) {
                // El mismo campo que el buscador del libro: el del sistema se veía de otra app (6 dic 2026).
                SearchField(prompt: SearchWording.inBook, text: $model.searchText, focused: $searchFocused,
                            onSubmit: { model.search() })
                CloseButton(label: "Dejar de buscar", style: .inGlass) { searching = false; model.endSearch() }
            }
            if model.matches.isEmpty, model.finding {
                LoadingLine(text: "Buscando…")
            } else if model.matches.isEmpty, let searched = model.searched {
                Text("No aparece «\(searched)» en este PDF.")
                    .font(.footnote).foregroundStyle(Theme.secondaryInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if !model.matches.isEmpty {
                HStack {
                    Button { model.nextMatch(forward: false) } label: { Image(systemName: "chevron.left").roundInGlass() }
                        .accessibilityLabel("Ir al resultado anterior")
                    Spacer()
                    Text(model.finding ? "\(model.match + 1) de \(model.matches.count)…" : "\(model.match + 1) de \(model.matches.count)").font(.subheadline.monospacedDigit())
                    Spacer()
                    Button { model.nextMatch(forward: true) } label: { Image(systemName: "chevron.right").roundInGlass() }
                        .accessibilityLabel("Ir al siguiente resultado")
                }
            }
        }
    }

    // MARK: Índice y marcadores

    private var indexSheet: some View {
        NavigationStack {
            List {
                let marks = library.bookmarks(for: model.bookID)
                    .compactMap { mark in PDFDocumentModel.page(from: mark.cfi).map { (mark, $0) } }
                    .sorted { $0.1 < $1.1 }
                if !marks.isEmpty {
                    Section("Marcadores") {
                        ForEach(marks, id: \.0.id) { mark, page in
                            Button { model.go(to: page); showingIndex = false } label: {
                                HStack {
                                    Image(systemName: "bookmark.fill").foregroundStyle(Theme.highlight)
                                    Text(chapters.last { $0.page <= page }?.title ?? "Página \(page + 1)").lineLimit(1)
                                    Spacer()
                                    Text("\(page + 1)").foregroundStyle(Theme.secondaryInk).monospacedDigit()
                                }
                            }
                            .swipeActions { Button("Quitar", role: .destructive) { library.removeBookmark(id: mark.id) } }
                        }
                    }
                }
                Section(chapters.isEmpty ? "Este PDF no trae índice" : "Índice") {
                    ForEach(chapters) { item in
                        Button { model.go(to: item.page); showingIndex = false } label: {
                            HStack {
                                Text(item.title)
                                    .font(item.id == chapter?.id ? .rowTitleMedium : .rowTitle)
                                    .padding(.leading, item.depth == 0 ? 0 : Theme.Space.l)
                                    .lineLimit(Theme.Size.labelLines)
                                Spacer()
                                Text("\(item.page + 1)").foregroundStyle(Theme.secondaryInk).monospacedDigit()
                            }
                        }
                    }
                }
            }
            .foregroundStyle(Theme.ink)
            .pushedScreen(model.title, sheet: true)
        }
    }

    /// «Aa» siempre abre: si quedó marcada como abierta sin verse (al cambiar de lector), se vuelve a armar.
    private func openLook() {
        guard showingLook else { showingLook = true; return }
        showingLook = false
        Task { @MainActor in showingLook = true }
    }

    /// Lo que se ve: en pantalla ancha, dos hojas salvo que hayas pedido una.
    private func shown(wide: Bool) -> PDFLayout {
        wide && layout == .pages && !oneInWide ? .spread : layout
    }

    // MARK: «Aa» · Cómo se ve el PDF

    private var lookSheet: some View {
        ReadLookSheet(tab: .page, searching: checking, noPanels: noPanels,
                      choose: { tab in
                          guard tab == .comic else { return }
                          if checking != nil { checkTask?.cancel(); checking = nil } else { noPanels = false; checkPanels() }
                      },
                      retryComic: { noPanels = false; openAsComic() },
                      // «Aa» marca lo que ves: en pantalla ancha, «Dos hojas» aunque no lo hayas elegido; y elegir
                      // «Hoja por hoja» ahí sí deja una (antes no cambiaba nada).
                      layout: Binding(get: { shown(wide: isWide) }, set: { layout = $0; oneInWide = $0 == .pages }),
                      paper: $paper)
            // La hoja sale de la pantalla y no hereda su Noche: se oscurecía solo el PDF.
            .environment(\.colorScheme, pageScheme)
    }

    // MARK: CQ1 · Buscar cuadros una sola vez

    private func checkPanels() {
        guard model.document != nil else { return }
        let key = model.bookID.uuidString
        var plan = plans.load(key)
        // Ya se miró una vez: no se vuelve a buscar (antes cada visita a «Cómic» repetía la búsqueda).
        if let known = plan.hasPanels {
            if known { openAsComic() } else { noPanels = true }
            return
        }
        guard let sampler = model.sampler else { return }
        let samples = PDFKind.panelSamplePages(pageCount: model.pageCount)
        checking = 0
        checkTask = Task {
            var counts: [Int] = []
            for (done, index) in samples.enumerated() {
                if Task.isCancelled { return }
                // Una página que no se pudo dibujar no cuenta: si no, un PDF quedaba «sin cuadros» para siempre.
                // Se dibuja y se busca fuera del hilo de la pantalla, con su propia copia del PDF: antes la
                // tarjeta y la barra se congelaban mientras buscaba.
                let width = CGFloat(ComicPanelFinder.sampleWidth)
                let found = await Task.detached(priority: .userInitiated) {
                    sampler.image(index, width: width).map(ComicPages.panels(in:))
                }.value
                if let found {
                    counts.append(found.count)
                }
                checking = Double(done + 1) / Double(samples.count)
            }
            if Task.isCancelled { return }
            checking = nil
            let has = PDFKind.hasPanels(panelsPerSample: counts)
            // Solo se recuerda si se pudieron mirar todas las muestras.
            if counts.count == samples.count {
                // La muestra pequeña sirve para clasificar. El lector calcula los encuadres
                // sobre la página a tamaño de lectura, como en el resto del libro.
                plan = plans.load(key)
                plan.hasPanels = has
                do { try plans.save(plan, for: key) } catch {
                    library.explain("No pude guardar los cuadros", "Al volver a abrir el PDF podría tener que buscarlos otra vez. \(error.localizedDescription)")
                }
            }
            if has { openAsComic() } else { noPanels = true }
        }
    }

    private func openAsComic() {
        PDFReadMode.choose(.comic, for: model.bookID.uuidString)
        // Pediste el cómic: abre cuadro por cuadro, no la página entera con sus cuatro cuadros (6 dic 2026).
        ComicView.startInPanels(for: model.bookID.uuidString)
        // Suelta este PDF antes de que el lector de cuadros abra el suyo: dos copias de un PDF grande no caben.
        model.view = nil
        model.document = nil
        readAsComic(showingLook)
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
    let layout: PDFLayout
    /// Modo tinta: la hoja cambia al instante, sin deslizarse (sin el carrusel de páginas de iOS).
    var instant = false

    func makeCoordinator() -> Coordinator { Coordinator(model: model) }

    #if os(macOS)
    func makeNSView(context: Context) -> PDFView { make(context) }
    func updateNSView(_ view: PDFView, context: Context) { apply(layout, to: view); fitZoom(view) }
    #else
    func makeUIView(context: Context) -> PDFView { make(context) }
    func updateUIView(_ view: PDFView, context: Context) { apply(layout, to: view); fitZoom(view) }
    #endif

    /// Alejarse se detiene en la hoja completa: antes la dejaba diminuta y luego rebotaba de golpe.
    private func fitZoom(_ view: PDFView) {
        DispatchQueue.main.async {
            let fit = view.scaleFactorForSizeToFit
            guard fit > 0 else { return }
            // Solo si cambió: volver a ponerlo en cada repintado reacomodaba la hoja.
            guard abs(view.minScaleFactor - fit) > Theme.Reader.pdfZoomSlack else { return }
            view.minScaleFactor = fit
            view.maxScaleFactor = fit * Theme.Reader.pdfMaxZoom
            // Que vuelva a ajustarse al ancho con el tope nuevo: en «Seguido» quedaba cortada a la derecha.
            view.autoScales = true
        }
    }

    private func make(_ context: Context) -> PDFView {
        let view = PDFView()
        // Transparente alrededor de las hojas: se ve el fondo elegido (papel, blanco o, en Noche, negro).
        // Antes era blanco, y en Noche lo de alrededor quedaba claro o volteado.
        view.backgroundColor = .clear
        #if os(iOS)
        // Asas y lupa de la selección en el verde de Gabinete, no en el azul del sistema.
        view.tintColor = PlatformColor(Theme.highlight)
        #endif
        view.document = document
        apply(layout, to: view)
        if let page = document.page(at: model.page) { view.go(to: page) }
        model.view = view
        let center = NotificationCenter.default
        center.addObserver(context.coordinator, selector: #selector(Coordinator.pageChanged(_:)), name: .PDFViewPageChanged, object: view)
        center.addObserver(context.coordinator, selector: #selector(Coordinator.selectionChanged(_:)), name: .PDFViewSelectionChanged, object: view)
        #if os(iOS)
        for direction in [UISwipeGestureRecognizer.Direction.left, .right] {
            let swipe = UISwipeGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.swiped(_:)))
            swipe.direction = direction
            swipe.delegate = context.coordinator
            view.addGestureRecognizer(swipe)
        }
        #endif
        return view
    }

    /// Hoja por hoja se pasa de lado como un libro; dos hojas, con la portada sola; seguido, hacia abajo.
    private func apply(_ layout: PDFLayout, to view: PDFView) {
        let mode: PDFDisplayMode = switch layout {
        case .pages: .singlePage
        case .spread: .twoUp
        case .scroll: .singlePageContinuous
        }
        #if os(iOS)
        let carousel = layout == .pages && !instant
        guard view.displayMode != mode || view.document == nil || view.isUsingPageViewController != carousel else { return }
        #else
        guard view.displayMode != mode || view.document == nil else { return }
        #endif
        let page = document.page(at: model.page) ?? view.currentPage
        model.changingLayout = true
        defer { model.changingLayout = false }
        view.displayMode = mode
        view.displaysAsBook = layout == .spread
        view.displayDirection = layout == .scroll ? .vertical : .horizontal
        #if os(iOS)
        view.usePageViewController(carousel)
        #endif
        view.autoScales = true
        if let page { view.go(to: page) }
        fitZoom(view)
    }

    @MainActor final class Coordinator: NSObject {
        let model: PDFDocumentModel
        init(model: PDFDocumentModel) { self.model = model }

        @objc func pageChanged(_ note: Notification) {
            guard let view = note.object as? PDFView, let page = view.currentPage, let document = view.document else { return }
            model.displayedPage(document.index(for: page), spread: view.displayMode == .twoUp && view.displaysAsBook)
        }

        @objc func selectionChanged(_ note: Notification) {
            guard let view = note.object as? PDFView else { return }
            let selection = view.currentSelection
            model.selection = (selection?.string?.isEmpty == false) ? selection : nil
        }

        #if os(iOS)
        /// Modo tinta en «Hoja por hoja»: sin el carrusel de iOS, deslizar cambia la hoja al instante.
        @objc func swiped(_ swipe: UISwipeGestureRecognizer) {
            guard let view = swipe.view as? PDFView, view.displayMode == .singlePage, !view.isUsingPageViewController else { return }
            if swipe.direction == .left { view.goToNextPage(nil) } else { view.goToPreviousPage(nil) }
        }
        #endif
    }
}

#if os(iOS)
extension PDFKitView.Coordinator: UIGestureRecognizerDelegate {
    nonisolated func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                                       shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
}
#endif
