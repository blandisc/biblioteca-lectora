import CryptoKit
import Foundation
import LectoraCore
import Observation
import os
import WebKit

/// Estado y comandos del lector. Recibe los eventos de `reader.js`.
@MainActor
final class ReaderController: NSObject, ObservableObject, WKScriptMessageHandler {
    struct Location: Equatable {
        var fraction: Double
        var cfi: String?
        var chapter: String?
        /// Entrada del índice del capítulo actual.
        var chapterHref: String? = nil
        /// Posición en «páginas» de foliate (ubicaciones de ~1,500 caracteres).
        var page: Int?
        var pageCount: Int?
        var excerpt: String?
        /// Palabras que faltan para terminar el capítulo (para «6 min para terminar el capítulo»).
        var chapterWordsLeft: Int? = nil
        /// Lo leído del capítulo, de 0 a 1 (la rayita bajo el pie en continuo).
        var chapterDone: Double? = nil
        /// Palabras que faltan para terminar el libro, estimadas por su largo.
        var bookWordsLeft: Int? = nil
    }

    @Published private(set) var title: String?
    /// El idioma del libro según el EPUB («en», «es-MX»…): de él salen la traducción y Wikipedia.
    @Published private(set) var language: String?
    /// Lo elegido para «Consultar» (SG-4): abre la tarjeta con traducción, Wikipedia y diccionario.
    @Published var lookup: String?

    /// Una entrada del índice del libro.
    struct ContentsEntry: Identifiable, Equatable {
        let id: Int
        let label: String
        let href: String?
        /// 0 = capítulo; 1, 2… = secciones dentro.
        let depth: Int
    }

    /// Un resultado de buscar en el libro: el texto alrededor y dónde está.
    struct SearchResult: Identifiable, Equatable {
        let id: Int
        let cfi: String
        let chapter: String
        let before: String
        let match: String
        let after: String
        /// La página del libro donde cae (como la cuenta el pie) y su lugar de 0 a 1.
        let page: Int?
        let fraction: Double
    }

    private static func searchResults(_ items: [[String: Any]], from start: Int) -> [SearchResult] {
        items.enumerated().compactMap { index, item in
            guard let cfi = item["cfi"] as? String else { return nil }
            return SearchResult(id: start + index, cfi: cfi, chapter: item["chapter"] as? String ?? "",
                                before: item["pre"] as? String ?? "", match: item["match"] as? String ?? "",
                                after: item["post"] as? String ?? "", page: item["page"] as? Int,
                                fraction: (item["fraction"] as? Double)?.readingFraction ?? 0)
        }
    }

    @Published private(set) var contents: [ContentsEntry] = []
    /// Buscar en el libro vive aparte (`ReaderSearch`, AU-2): cada avance y cada capítulo con
    /// resultados redibujaba el lector entero. Se lee por aquí, como antes.
    let searchState = ReaderSearch()
    private(set) var searchResults: [SearchResult] {
        get { searchState.results }
        set { searchState.results = newValue }
    }
    /// Búsqueda en curso (0 a 1), o `nil`.
    private(set) var searchProgress: Double? {
        get { searchState.progress }
        set { searchState.progress = newValue }
    }
    private(set) var searchedQuery: String {
        get { searchState.query }
        set { searchState.query = newValue }
    }
    /// El resultado al que fuiste desde la lista: la barrita de la página sigue desde ahí.
    var searchIndex: Int? {
        get { searchState.index }
        set { searchState.index = newValue }
    }
    @Published private(set) var location: Location?
    /// El libro ya sabe en qué página estás: al abrir, foliate acomoda el libro y
    /// avisa varias páginas seguidas («Página 23», luego «Página 27»). Hasta que deja
    /// de moverse no se ve ni la página ni un número.
    @Published private(set) var isSettled = false
    /// Lo que dice el folio (capítulo y pie): mientras la hoja da vuelta se queda
    /// la página de antes; cambia cuando la nueva ya está a la vista, no antes.
    @Published private(set) var folioLocation: Location?
    /// La hoja está dando vuelta (lo marca `ReaderPagesController`).
    var isTurning = false { didSet { if !isTurning { folioLocation = location } } }
    /// CFI de los marcadores que caen en la página visible. Lo calcula reader.js
    /// comparando cada marcador con el principio y el final de la página, así
    /// la cinta sigue ahí aunque la página se vuelva a paginar (letra, controles).
    @Published private(set) var bookmarksOnPage: Set<String> = []
    @Published var errorMessage: String?
    /// Un subrayado que no se guardó: no impide seguir leyendo.
    @Published var saveError: String?
    /// Algo que salió bien y conviene saber (el pasaje quedó en una nota).
    @Published var notice: String?
    /// El subrayado que acabas de quitar (para «Deshacer»).
    @Published var removedHighlight: RemovedHighlight?
    /// Subrayado que se tocó (CFI), para ofrecer borrarlo.
    @Published var tappedHighlight: String?
    /// Hay texto seleccionado: aparece la barra propia de la selección.
    @Published var hasSelection = false
    /// Subrayado recién hecho al que se le está escribiendo una nota.
    @Published var noteTarget: Annotation?
    @Published var noteDraft = ""
    @Published var noteError: String?
    private var failedNote: Annotation?
    @Published var looseError: String?
    /// Subrayado que se lleva a una nota del Cuaderno.
    @Published var noteLinkTarget: Annotation?
    /// La sesión de lectura de este libro (se mide mientras lees).
    @Published private(set) var session: SessionTracker?

    /// Toque en la página, con la posición horizontal de 0 a 1.
    var onTap: ((Double) -> Void)?
    /// HR1: tocaste la palabra donde empieza la hendidura.
    var onSlitPick: (() -> Void)?
    /// Lectura guiada, el renglón (LG-B): si está puesta y dónde va la guía
    /// (arriba y alto, en puntos de la vista del libro). `nil` mientras se busca.
    @Published private(set) var guiding = false
    @Published private(set) var guideBand: GuideBand?
    /// Nueva posición, ya asentada (un instante después de pasar página).
    var onPositionSettled: ((Location) -> Void)?
    private var settleTask: Task<Void, Never>?
    /// La posición que espera a asentarse: si cierras el libro o sales de la app antes, se
    /// guarda igual (`flushPosition`).
    private var unsavedLocation: Location?
    /// Cómo guardar `unsavedLocation`: el de su libro, tomado cuando se movió (auditoría 3). Al
    /// saltar a otro libro, `onPositionSettled` ya es el del nuevo.
    private var saveUnsaved: ((Location) -> Void)?

    /// Guarda ya la posición que esperaba a asentarse (al cerrar el libro o salir de la app):
    /// antes se perdía si te ibas en menos de `Reader.saveSettle`.
    func flushPosition() {
        settleTask?.cancel()
        settleTask = nil
        let save = saveUnsaved ?? onPositionSettled
        saveUnsaved = nil
        guard let location = unsavedLocation else { return }
        unsavedLocation = nil
        save?(location)
    }

    let schemeHandler = ReaderSchemeHandler()
    private(set) weak var webView: WKWebView?
    private var isReady = false
    private var pendingOpen: String?
    private var colorScript: String?
    private var bookmarksScript: String?
    private var fontScript: String?
    private var flowScript: String?
    private var bookID: UUID?
    // Reabrir el mismo EPUB también invalida las selecciones pendientes de WebKit.
    private var documentID = UUID()
    private var selectionContext: SelectionContext {
        SelectionContext(document: documentID, opening: annotations.openingID)
    }
    private struct SelectionContext: Equatable {
        let document: UUID
        let opening: UUID
    }
    /// Dónde viven los subrayados de este libro (`ReaderView` pasa el suyo; las pruebas, uno temporal).
    var annotations: AnnotationStore = .shared
    /// Lo último que se pidió abrir, para «Intentar de nuevo» y para recuperarse si WebKit cae.
    private var lastOpen: (file: URL, bookID: UUID?, cfi: String?, fraction: Double?)?
    /// Vigila que la primera página llegue (P1): si no, lo digo y ofrezco «Intentar de nuevo».
    private var openWatchdog: Task<Void, Never>?
    /// Lo que espera la primera página antes de rendirse (`Theme.Reader.openWait`); las pruebas lo acortan.
    var openWait = Theme.Reader.openWait
    /// Cuántas veces cayó el proceso de la página con este libro: a la segunda, ya no insisto solo.
    private var crashes = 0
    /// Hay algo que volver a abrir.
    var canRetry: Bool { lastOpen != nil }

    func makeWebView() -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.setURLSchemeHandler(schemeHandler, forURLScheme: ReaderSchemeHandler.scheme)
        // Sin ciclo de retención: el controlador solo guarda el WebView de forma débil.
        configuration.userContentController.add(self, name: "lectora")
        let webView = LectoraWebView(frame: .zero, configuration: configuration)
        webView.controller = self
        webView.navigationDelegate = self
        #if os(iOS)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        // Las asas de la selección, del verde del subrayado (no del azul del sistema).
        webView.tintColor = UIColor(Theme.accent)
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        #else
        webView.setValue(false, forKey: "drawsBackground")
        #endif
        #if DEBUG
        if #available(iOS 16.4, macOS 13.3, *) { webView.isInspectable = true }
        #endif
        webView.load(URLRequest(url: ReaderSchemeHandler.readerURL))
        documentID = UUID()
        self.webView = webView
        return webView
    }

    /// Abre un libro (copia local) y, si existe, vuelve a la última posición.
    func open(bookFile: URL, bookID: UUID? = nil, lastCFI: String? = nil, fraction: Double? = nil) {
        Perf.begin("Abrir libro")
        // Saltar de A a B en menos de `Reader.saveSettle`: la última página de A se guarda en A.
        flushPosition()
        anchorBatch = nil
        documentID = UUID()
        schemeHandler.bookFile = bookFile
        isSettled = false
        if lastOpen?.file != bookFile { crashes = 0 }
        lastOpen = (bookFile, bookID, lastCFI, fraction)
        watchOpening()
        self.bookID = bookID ?? AnnotationStore.bookID(for: bookFile)
        // Solo los libros del catálogo tienen sesiones (para el diario y la ficha).
        session = bookID.map { SessionTracker(bookID: $0) }
        let cfiArgument = lastCFI.map(Self.js) ?? "null"
        // Sin CFI pero con avance (un libro juntado con otro, auditoría de medios): abre ahí.
        let fractionArgument = fraction?.readingFraction.map { "\($0)" } ?? "null"
        let script = "window.lectora.open('\(ReaderSchemeHandler.bookURL(for: bookFile).absoluteString)', \(cfiArgument), \(fractionArgument))"
        if isReady { evaluate(script) } else { pendingOpen = script }
    }

    /// Si la primera página no llega a tiempo, no se queda en «Abriendo el libro…» para siempre.
    private func watchOpening() {
        openWatchdog?.cancel()
        openWatchdog = Task { [weak self] in
            try? await Task.sleep(for: self?.openWait ?? Theme.Reader.openWait)
            guard !Task.isCancelled, let self, !self.isSettled, self.errorMessage == nil else { return }
            Bitacora.lector.error("El libro no abrió a tiempo")
            self.errorMessage = ReaderOpening.stuck
        }
    }

    /// «Intentar de nuevo»: vuelve a cargar el lector y abre el libro donde ibas.
    func retryOpen() {
        guard let lastOpen else { return }
        errorMessage = nil
        isReady = false
        webView?.reload()
        open(bookFile: schemeHandler.bookFile ?? lastOpen.file, bookID: lastOpen.bookID,
             lastCFI: location?.cfi ?? lastOpen.cfi, fraction: location == nil ? lastOpen.fraction : nil)
    }

    /// El archivo del libro abierto cambió de carpeta (auditoría 8, A1): no lo vuelvo a abrir (ya
    /// está cargado); solo, si el lector lo vuelve a pedir, lo sirvo desde su carpeta nueva.
    func follow(bookFile: URL) {
        guard schemeHandler.bookFile != nil, schemeHandler.bookFile != bookFile else { return }
        schemeHandler.bookFile = bookFile
    }

    func next() { turn(forward: true) }
    func previous() { turn(forward: false) }

    #if os(iOS)
    /// Las hojas del lector (la página que se dobla con el dedo).
    weak var pages: ReaderPagesController? { didSet { updateCurl() } }
    /// Color del papel, para la hoja que da vuelta.
    var pageBackground = UIColor(Theme.paper) { didSet { pages?.paper = pageBackground } }
    /// Cómo se pasa la hoja en páginas (se elige en «Aa»).
    var turnStyle: ReaderTurnStyle = .matte { didSet { updateCurl() } }
    #endif
    /// En páginas (no en continuo) se pasa como una hoja que da vuelta.
    private var isScrolled = false
    /// Si el libro corre en continuo ahora (tocar solo muestra u oculta los controles).
    var scrolls: Bool { isScrolled }
    /// Con texto seleccionado no se dobla la hoja: el dedo está moviendo la selección.
    private var isSelecting = false
    private var atStart = false
    private var atEnd = false
    /// Pasaste (tú, no al abrir) a la última página del libro: llegar es terminarlo.
    @Published private(set) var reachedEnd = false

    func canTurn(forward: Bool) -> Bool { forward ? !atEnd : !atStart }

    private func updateCurl() {
        #if os(iOS)
        pages?.drags = !isScrolled && !isSelecting
        // Con «reducir movimiento», la hoja no se mueve: se funde (o cambia al instante).
        let calm: ReaderTurnStyle = turnStyle == .none ? .none : .fade
        pages?.style = UIAccessibility.isReduceMotionEnabled ? calm : turnStyle
        pages?.paper = pageBackground
        // La sombra del lomo solo con dos páginas a cada lado del pliegue: con una sola página (el Duo
        // cerrado, un iPhone) no hay lomo y se veía como una mancha en la orilla (ronda 4, A34).
        pages?.spine = !isScrolled && (pageBox?.columns ?? 1) >= 2
        #endif
    }

    private func turn(forward: Bool) {
        Perf.begin("Pasar página")
        #if os(iOS)
        if !isScrolled, let pages {
            pages.turn(forward: forward)
            return
        }
        if forward, canTurn(forward: true) { turnedForward() }
        #endif
        evaluate(forward ? "window.lectora.next()" : "window.lectora.prev()")
    }

    /// Cuánto jalas en la orilla del capítulo, aparte: solo lo mira su aviso, no todo el lector.
    let pull = ChapterPull()

    #if os(iOS)
    /// El toque en la mano al llenarse el «jala para el siguiente capítulo».
    private let pullFeedback = UIImpactFeedbackGenerator(style: .medium)
    private let turnFeedback = UIImpactFeedbackGenerator(style: .soft)

    /// Un toque muy leve en la mano al pasar a la página siguiente (se apaga en «Aa»).
    func turnedForward() {
        guard UserDefaults.standard.object(forKey: ReaderKeys.haptics) as? Bool ?? true else { return }
        turnFeedback.impactOccurred(intensity: Theme.Reader.turnHaptic)
    }
    #endif

    /// Pasa de página sin animación y avisa si de verdad se movió.
    func turnInstantly(forward: Bool, done: @escaping (Bool) -> Void) {
        guard let webView else { done(false); return }
        // Si la página no contesta (su proceso murió), la hoja no se queda a media vuelta.
        let answer = Deadline.once(after: Theme.Reader.webAnswerWait, fallback: false, done)
        webView.callAsyncJavaScript("return await window.lectora.turn(dir)",
                                    arguments: ["dir": forward ? 1 : -1], in: nil, in: .page) { result in
            answer(((try? result.get()) as? Bool) ?? false)
        }
    }
    func goTo(fraction: Double) { evaluate("window.lectora.goToFraction(\(fraction))") }

    func scrub(to fraction: Double, remember: Bool) {
        evaluate("window.lectora.scrubTo(\(fraction), \(remember))")
    }

    func returnFromScrub(_ origin: Location) {
        let target = origin.cfi.map(Self.js) ?? "null"
        evaluate("window.lectora.returnFromScrub(\(target), \(origin.fraction))")
    }

    // MARK: Lectura guiada

    func startGuide() {
        guiding = true
        evaluate("window.lectora.guideStart(\(Theme.Reader.guideAnchor))")
    }
    /// Un renglón más (`forward`) o uno menos.
    func stepGuide(forward: Bool) { evaluate("window.lectora.guideStep(\(forward ? 1 : -1))") }
    func stopGuide() {
        guiding = false
        guideBand = nil
        evaluate("window.lectora.guideStop()")
    }

    /// La hendidura: el capítulo entero (o, con `nextChapter`, el siguiente) y dónde empezar: la
    /// palabra elegida si hay una, si no lo primero de la página que ves (LR1). `nil` si no hay más.
    func slitText(nextChapter: Bool = false) async -> SlitOpening? {
        guard let webView else { return nil }
        let script = nextChapter ? "return await window.lectora.slitNextSection()" : "return window.lectora.slitText()"
        // Con tope (P1): si la página no contesta, la hendidura dice que no hay más en vez de trabarse.
        return try? await Deadline.race(Theme.Reader.slitWait) { @MainActor in
            let value = try await webView.callAsyncJavaScript(script, contentWorld: .page) as? [String: Any]
            guard let text = value?["text"] as? String else { return nil }
            return SlitOpening(text: text, start: (value?["start"] as? NSNumber)?.intValue ?? 0,
                               chosen: (value?["chosen"] as? Bool) ?? false,
                               notes: (value?["notes"] as? [String]) ?? [], markers: (value?["markers"] as? [Int]).map { Set($0) })
        }
    }
    /// Marca en la página la oración donde empieza la hendidura (AR2), y la quita.
    func slitMark(from: Int, to: Int) { evaluate("window.lectora.slitMark(\(from), \(to))") }
    /// HR1: el próximo toque en la página elige dónde empieza la hendidura.
    func pickSlitStart(_ on: Bool) { evaluate("window.lectora.slitPickStart(\(on))") }
    func slitUnmark() { evaluate("window.lectora.slitUnmark()") }
    /// Al salir de la hendidura: el libro queda en el pedazo donde ibas.
    func slitGoTo(offset: Int) { evaluate("window.lectora.slitGoTo(\(offset))") }
    /// Ir a una entrada del índice, a un resultado o a un subrayado (href o CFI).
    func goTo(target: String) {
        // Un marcador que venía de otro archivo (al juntar duplicados) solo sabe su avance.
        if let fraction = Bookmark.approximateFraction(target) { return goTo(fraction: fraction) }
        evaluate("window.lectora.goTo(\(Self.js(target)))")
    }

    func search(_ query: String) {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        searchedQuery = text
        searchProgress = text.count >= 2 ? 0 : nil
        searchResults = []
        searchIndex = nil
        evaluate("window.lectora.search(\(Self.js(text)))")
    }

    /// Ir a un resultado de la búsqueda (por su lugar en la lista).
    func goToResult(_ index: Int) {
        guard searchResults.indices.contains(index) else { return }
        searchIndex = index
        goTo(target: searchResults[index].cfi)
    }

    func clearSearch() {
        searchIndex = nil
        searchedQuery = ""
        searchResults = []
        searchProgress = nil
        evaluate("window.lectora.clearSearch()")
    }
    /// Lo que ocupan arriba la isla y la barra de estado.
    private static var safeTop: CGFloat {
        #if os(iOS)
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        return (windows.first { $0.isKeyWindow } ?? windows.first)?.safeAreaInsets.top ?? 0
        #else
        0
        #endif
    }

    /// La caja del libro en la ventana (iPhone): el aire de cada lado y abajo, y cuántas páginas.
    struct PageBox: Equatable {
        var leading: CGFloat = 0
        var trailing: CGFloat = 0
        var bottom: CGFloat = 0
        var toolsAbove = false
        var clockRow = false
        var columns = 1
        /// El lomo entre las dos páginas (o el aire entre columnas): el del pliegue, `Space.fold`.
        var spine: CGFloat = Theme.Space.fold
    }
    /// La pone el lector (`ReaderView.pageBox`) antes de cada `setScrolled`.
    var pageBox: PageBox? { didSet { if pageBox != oldValue { updateCurl() } } }

    /// Páginas o continuo. Se guarda para mandarlo cuando el lector esté listo.
    func setScrolled(_ scrolled: Bool) {
        let changed = isReady && flowScript != nil && scrolled != isScrolled
        isScrolled = scrolled
        updateCurl()
        #if os(iOS)
        let curl = "true" // en el iPhone la página se dobla; en la Mac se desliza
        // El pliego (`ReaderView.pageBox`): el aire de cada lado, el lomo, cuántas páginas y el
        // renglón en letras. En un iPhone, una página con margen igual a los dos lados; en el Duo
        // abierto y acostado, dos páginas centradas en el pliegue.
        let box = pageBox ?? PageBox()
        let extraTop: CGFloat = box.clockRow ? -Theme.Reader.clockLift : (box.toolsAbove ? Theme.Space.l : 0)
        let measure = ", pageGap: \(Int(box.spine)), measureEms: \(Theme.Reader.lineEms), "
            + "sideLeading: \(Int(box.leading)), sideTrailing: \(Int(box.trailing)), sideBottom: \(Int(box.bottom)), "
            + "columns: \(box.columns)"
        #else
        let extraTop: CGFloat = 0
        let curl = "false"
        // En la Mac el renglón no se estira con la ventana: una columna centrada de unas 66
        // letras (`Size.readingMeasure`), aunque la ventana sea ancha (MX-B).
        let measure = ", maxInlineSize: \(Int(Theme.Size.readingMeasure)), columns: \(Theme.Mac.readingColumns)"
        #endif
        // En continuo el texto llega hasta la orilla de la pantalla (sin margen arriba);
        // el principio del capítulo sí empieza debajo de la isla.
        let top = scrolled ? 0 : Int(Theme.Reader.pageMarginTop + extraTop)
        let scrollTop = Int(Self.safeTop + Theme.Reader.pageMarginTop + extraTop)
        let script = "window.lectora.setStyle({ flow: '\(scrolled ? "scrolled" : "paginated")', curl: \(curl), "
            + "margin: \(top), marginBottom: \(Int(Theme.Reader.pageMarginBottom)), "
            + "scrollTop: \(scrollTop), textMargin: \(Int(Theme.Reader.textMargin))\(measure) })"
        flowScript = script
        guard isReady else { return }
        #if os(iOS)
        // Cambiar de forma con la página de antes desvaneciéndose encima, sin brinco.
        if changed, let pages {
            pages.dissolve { [weak self] settled in
                guard let self, let webView = self.webView else { settled(); return }
                self.evaluate(script)
                // La foto se va cuando el libro ya está acomodado, no a un tiempo fijo; si la página
                // no contesta, se va igual (P1): la foto vieja no se queda encima para siempre.
                let gone = Deadline.once(after: Theme.Reader.webAnswerWait, fallback: ()) { settled() }
                webView.callAsyncJavaScript("await window.lectora.settled(ms)",
                                            arguments: ["ms": Theme.Reader.flowSettle.milliseconds],
                                            in: nil, in: .page) { _ in gone(()) }
            }
            return
        }
        #endif
        evaluate(script)
    }

    /// Colores del texto según el tema (hex CSS, p. ej. "#1C1B19").
    func setColors(text: String, link: String) {
        let script = "window.lectora.setStyle({ textColor: '\(text)', linkColor: '\(link)' })"
        colorScript = script
        if isReady { evaluate(script) }
    }

    /// Los marcadores del libro (sus CFI), para saber cuáles caen en la página.
    /// El marcador de continuo pasó de un renglón a otro: de qué CFI, a cuál y el texto que sigue.
    var onBookmarkMoved: ((_ from: String, _ to: String, _ excerpt: String?) -> Void)?

    /// Mantener el dedo sobre la cinta de continuo sin moverla: quitar ese marcador (QT1).
    var onBookmarkLongPressed: ((_ cfi: String) -> Void)?

    /// MK-A (9 dic 2026): la cinta de continuo que tocaste, con su altura en la pantalla, para poner
    /// «Mover» y «Quitar» a su lado; y si «Mover» espera el renglón que toques.
    struct MarkMenu: Equatable { let cfi: String; let y: CGFloat }
    @Published var markMenu: MarkMenu?
    @Published private(set) var movingMark = false

    /// «Mover»: el siguiente toque en el texto lleva ahí el marcador; `nil` lo cancela.
    func moveMarkOnTap(_ cfi: String?) {
        movingMark = cfi != nil
        webView?.callAsyncJavaScript("window.lectora.moveBookmarkOnTap(cfi)", arguments: ["cfi": cfi.map { $0 as Any } ?? NSNull()],
                                     in: nil, in: .page) { _ in }
    }

    /// «Marcar aquí»: el renglón donde empieza lo seleccionado, su CFI y el texto que sigue.
    func selectionLine(_ done: @escaping (_ cfi: String, _ excerpt: String?) -> Void) {
        let context = selectionContext
        webView?.callAsyncJavaScript("return window.lectora.selectionLine()", arguments: [:], in: nil, in: .page) { [weak self] result in
            MainActor.assumeIsolated {
                guard self?.selectionContext == context,
                      case .success(let value) = result, let line = value as? [String: Any],
                      let cfi = line["cfi"] as? String else { return }
                done(cfi, line["excerpt"] as? String)
            }
        }
    }

    /// Con VoiceOver: sube (`by: -1`) o baja (`by: 1`) un renglón el marcador `cfi`.
    func nudgeBookmark(_ cfi: String, by: Int) {
        webView?.callAsyncJavaScript("return window.lectora.nudgeBookmark(cfi, by)",
                                     arguments: ["cfi": cfi, "by": by], in: nil, in: .page) { _ in }
    }

    func setBookmarks(_ cfis: [String]) {
        guard let data = try? JSONSerialization.data(withJSONObject: cfis),
              let json = String(data: data, encoding: .utf8) else { return }
        let script = "window.lectora.setBookmarks(\(json))"
        bookmarksScript = script
        if isReady { evaluate(script) }
    }

    /// En continuo, el renglón que se lee arriba (un par de renglones bajo el desvanecido): su CFI y el
    /// texto que sigue. Es lo que guarda el marcador (MC-E1). `nil` si no hay renglón.
    func readingLine(_ done: @escaping (_ cfi: String, _ excerpt: String?) -> Void) {
        let y = Double(Self.safeTop + Theme.Reader.topFade)
        let context = selectionContext
        webView?.callAsyncJavaScript("return window.lectora.readingLine(y, lines)",
                                     arguments: ["y": y, "lines": Theme.Reader.bookmarkLinesBelowFade],
                                     in: nil, in: .page) { [weak self] result in
            MainActor.assumeIsolated {
                guard self?.selectionContext == context,
                      case .success(let value) = result, let line = value as? [String: Any],
                      let cfi = line["cfi"] as? String else { return }
                done(cfi, line["excerpt"] as? String)
            }
        }
    }

    /// Tipografía (pila CSS), tamaño relativo de la letra, si el texto va justificado y lo demás de
    /// «Aa»: el aire entre renglones, el ancho del renglón, si se respeta el diseño del libro y la
    /// letra más gruesa del modo tinta.
    func setFont(family: String, scale: Double, justify: Bool, lineHeight: Double, measureShare: Double,
                 bookDesign: Bool, ink: Bool) {
        let script = "window.lectora.setStyle({ fontFamily: \(Self.js(family)), fontScale: \(scale), justify: \(justify), "
            + "lineHeight: \(lineHeight), measureShare: \(measureShare), bookDesign: \(bookDesign), ink: \(ink) })"
        fontScript = script
        if isReady { evaluate(script) }
    }

    // MARK: Subrayados

    /// Subraya la selección actual con lápiz y la guarda. Con `withNote`, abre la
    /// nota del subrayado; con `toNote`, la hoja para llevarlo a una nota del Cuaderno.
    func highlightSelection(withNote: Bool = false, toNote: Bool = false) {
        guard let bookID else { return }
        let context = selectionContext
        webView?.evaluateJavaScript("window.lectora.takeSelection()") { [weak self] result, _ in
            MainActor.assumeIsolated {
                guard let self, self.selectionContext == context, self.bookID == bookID,
                      let selection = result as? [String: Any] else { return }
                self.applySelection(selection, bookID: bookID, withNote: withNote, toNote: toNote)
            }
        }
    }

    /// Volver a seleccionar el mismo pasaje conserva la nota y su identidad.
    func applySelection(_ selection: [String: Any], bookID: UUID, withNote: Bool, toNote: Bool) {
        guard let cfi = selection["cfi"] as? String, let text = selection["text"] as? String else { return }
        let mark: Annotation
        if let existing = annotations.annotations(forBook: bookID).first(where: { $0.cfi == cfi }) {
            mark = existing
        } else {
            mark = Annotation(
                bookID: bookID, cfi: cfi, quote: text,
                prefix: selection["prefix"] as? String, suffix: selection["suffix"] as? String,
                color: "pencil"
            )
            do {
                try annotations.save(mark)
                evaluate("window.lectora.addHighlight(\(Self.js(cfi)))")
            } catch {
                saveError = error.localizedDescription
                return
            }
        }
        if withNote { noteDraft = mark.note ?? ""; noteTarget = mark }
        if toNote { noteLinkTarget = mark }
    }

    /// Copia el texto seleccionado y suelta la selección.
    func copySelection() {
        let context = selectionContext
        webView?.evaluateJavaScript("window.lectora.takeSelection()") { [weak self] result, _ in
            MainActor.assumeIsolated {
                guard self?.selectionContext == context, let text = (result as? [String: Any])?["text"] as? String else { return }
                #if os(iOS)
                UIPasteboard.general.string = text
                #else
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
                #endif
            }
        }
    }

    /// «Consultar»: suelta la selección y abre la tarjeta con lo elegido.
    func lookUpSelection() {
        let context = selectionContext
        webView?.evaluateJavaScript("window.lectora.takeSelection()") { [weak self] result, _ in
            MainActor.assumeIsolated {
                guard self?.selectionContext == context, let text = (result as? [String: Any])?["text"] as? String else { return }
                let term = WordLookup.term(from: text)
                guard !term.isEmpty else { return }
                self?.hasSelection = false
                self?.lookup = term
            }
        }
    }

    /// Suelta la selección sin hacer nada.
    func clearSelection() {
        evaluate("window.lectora.takeSelection()")
    }

    // El aviso se cierra incluso si falla la escritura. Conserva el pasaje y el texto
    // hasta que la persona pueda volver a editar o descarte la nota expresamente.
    func saveNote(for target: Annotation) {
        // El aviso ya se encarga de cerrar su enlace. Publicar el cierre dos veces
        // durante la actualización de SwiftUI puede interrumpir el siguiente aviso.
        let trimmed = noteDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        let original = (target.note ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != original else { noteDraft = ""; return }
        guard var annotation = annotations.annotations(forBook: target.bookID).first(where: { $0.id == target.id }) else {
            failedNote = target
            noteError = "Ya no encuentro este subrayado. Copia tu texto antes de salir."
            return
        }
        // Otra ventana o una sincronización pueden cambiar la nota durante la edición.
        let current = (annotation.note ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed != current else { noteDraft = ""; return }
        guard current == original else {
            failedNote = annotation
            noteError = "La nota cambió mientras escribías. Tu borrador sigue en el editor. Si lo guardas de nuevo, reemplazará la nota actual."
            return
        }
        annotation.note = trimmed
        do {
            try annotations.save(annotation)
            noteDraft = ""
        } catch {
            failedNote = target
            noteError = "Tu texto sigue en el editor. " + error.localizedDescription
        }
    }

    func resumeNote() {
        noteError = nil
        noteTarget = failedNote
        failedNote = nil
    }

    func changeLoose(_ annotation: Annotation, restoring: Bool) -> Bool {
        do {
            if restoring { try annotations.restore(annotation) }
            else { try annotations.delete(id: annotation.id) }
            return true
        } catch {
            looseError = (restoring ? "No pude recuperar el subrayado. " : "El subrayado sigue en la lista. ") + error.localizedDescription
            return false
        }
    }

    func saveAnchor(_ target: Annotation, cfi: String) -> Bool {
        var annotation = target
        annotation.cfi = cfi
        do {
            try annotations.save(annotation)
            return true
        } catch {
            // Si el archivo vuelve a estar disponible se intenta al volver a abrir.
            saveError = "No pude guardar la ubicación del subrayado. Lo intentaré al volver a abrir el libro."
            return false
        }
    }

    /// El subrayado que tocaste, para la tarjeta con sus acciones.
    var tappedAnnotation: Annotation? {
        guard let bookID, let cfi = tappedHighlight else { return nil }
        return annotations.annotations(forBook: bookID).first { $0.cfi == cfi }
    }

    /// «Llevar a una nota» desde un subrayado que ya existe.
    func sendToNote(cfi: String) {
        guard let bookID else { return }
        noteLinkTarget = annotations.annotations(forBook: bookID).first { $0.cfi == cfi }
    }

    /// Quita un subrayado. Si no se pudo borrar, se queda en la página y te lo digo (P1); si se
    /// quitó, «Deshacer» lo trae de vuelta unos segundos (`removedHighlight`).
    func removeHighlight(cfi: String) {
        var removed: [Annotation] = []
        if let bookID {
            for annotation in annotations.annotations(forBook: bookID) where annotation.cfi == cfi {
                do {
                    try annotations.delete(id: annotation.id)
                    removed.append(annotation)
                } catch {
                    Bitacora.lector.error("No pude quitar un subrayado: \(error.localizedDescription, privacy: .public)")
                    saveError = "No pude quitar el subrayado; sigue en la página. Vuelve a intentarlo en un momento."
                }
            }
        }
        // Lo que no se borró se queda pintado: la página dice lo que de verdad guardé.
        guard saveError == nil || !removed.isEmpty else { return }
        evaluate("window.lectora.removeHighlight(\(Self.js(cfi)))")
        if !removed.isEmpty { removedHighlight = RemovedHighlight(cfi: cfi, annotations: removed) }
    }

    /// El subrayado que acabas de quitar, mientras «Deshacer» sigue a la vista.
    struct RemovedHighlight: Equatable {
        var cfi: String
        var annotations: [Annotation]
    }

    /// «Deshacer»: vuelve el subrayado, con su nota, al registro y a la página.
    func undoRemove(_ removed: RemovedHighlight) {
        do {
            for annotation in removed.annotations { try annotations.restore(annotation) }
            evaluate("window.lectora.addHighlight(\(Self.js(removed.cfi)))")
        } catch {
            saveError = "No pude traer de vuelta el subrayado. Vuelve a intentarlo en un momento."
        }
    }

    private func restoreHighlights() {
        guard let bookID else { return }
        let values = annotations.annotations(forBook: bookID).compactMap(\.cfi)
        guard !values.isEmpty,
              let data = try? JSONSerialization.data(withJSONObject: values),
              let array = String(data: data, encoding: .utf8)
        else { return }
        evaluate("window.lectora.setHighlights(\(array))")
    }

    // Solo un resultado negativo completo se recuerda. Al interrumpir la búsqueda
    // se reintentan las citas pendientes la próxima vez que se abre el libro.
    private struct AnchorBatch {
        let id = UUID().uuidString
        let opening: UUID
        let book: UUID
        var quotes: [UUID: String]
    }
    private var anchorBatch: AnchorBatch?

    private static func missKey(_ mark: Annotation, book: UUID) -> String {
        let digest = Data(SHA256.hash(data: Data(mark.quote.utf8))).base64EncodedString()
        return "subrayados.sinCoincidencia.v3.\(book).\(mark.id).\(digest)"
    }

    private func anchorPending() {
        guard let bookID else { return }
        let pending = annotations.annotations(forBook: bookID)
            .filter { $0.cfi == nil && !UserDefaults.standard.bool(forKey: Self.missKey($0, book: bookID)) }
        guard !pending.isEmpty,
              let data = try? JSONSerialization.data(withJSONObject: pending.map { ["id": $0.id.uuidString, "queries": QuoteAnchor.queries(for: $0.quote)] as [String: Any] }),
              let array = String(data: data, encoding: .utf8)
        else { return }
        let batch = AnchorBatch(opening: annotations.openingID, book: bookID,
                                quotes: Dictionary(pending.map { ($0.id, $0.quote) }, uniquingKeysWith: { _, last in last }))
        anchorBatch = batch
        evaluate("window.lectora.anchor(\(array), \(Self.js(batch.id)))")
    }

    private func receiveAnchor(_ body: [String: Any]) {
        guard let batch = body["batch"] as? String, batch == anchorBatch?.id,
              let bookID, bookID == anchorBatch?.book, annotations.openingID == anchorBatch?.opening,
              let id = (body["id"] as? String).flatMap(UUID.init(uuidString:)),
              let quote = anchorBatch?.quotes.removeValue(forKey: id),
              let mark = annotations.annotation(id: id), mark.cfi == nil, mark.quote == quote,
              mark.bookID == bookID || annotations.mergedIDs(bookID).contains(mark.bookID) else { return }
        if body["cfi"] is NSNull {
            UserDefaults.standard.set(true, forKey: Self.missKey(mark, book: bookID))
            return
        }
        guard let cfi = body["cfi"] as? String, !cfi.isEmpty, saveAnchor(mark, cfi: cfi) else { return }
        evaluate("window.lectora.addHighlight(\(Self.js(cfi)))")
    }

    /// Literal de cadena JavaScript seguro.
    private static func js(_ string: String) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: [string]),
              let array = String(data: data, encoding: .utf8)
        else { return "''" }
        return String(array.dropFirst().dropLast())
    }

    #if DEBUG
    /// Capturas: en continuo baja `screens` pantallas sin contarlo como avance (no se guarda la posición).
    func demoScreenDown(_ screens: Double) {
        evaluate("(r => r?.scrollBy(r.size * \(screens), 0))(document.querySelector('foliate-view')?.renderer)")
    }
    #endif

    private func evaluate(_ script: String) {
        webView?.evaluateJavaScript(script, completionHandler: nil)
    }

    nonisolated func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        MainActor.assumeIsolated {
            guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
            handle(type: type, body: body)
        }
    }

    private func handle(type: String, body: [String: Any]) {
        switch type {
        case "ready":
            isReady = true
            if let colorScript { evaluate(colorScript) }
            if let fontScript { evaluate(fontScript) }
            if let flowScript { evaluate(flowScript) }
            if let bookmarksScript { evaluate(bookmarksScript) }
            if let pendingOpen {
                evaluate(pendingOpen)
                self.pendingOpen = nil
            }
        case "opened":
            Perf.end("Abrir libro")
            title = body["title"] as? String
            language = body["language"] as? String
            let entries = (body["toc"] as? [[String: Any]]) ?? []
            let found: [ContentsEntry] = entries.enumerated().compactMap { index, entry in
                guard let label = entry["label"] as? String, !label.isEmpty else { return nil }
                return ContentsEntry(id: index, label: label, href: entry["href"] as? String, depth: entry["depth"] as? Int ?? 0)
            }
            // Una parte del libro es encabezado, no capítulo: sus capítulos se ven como capítulos.
            let depths = ChapterHeading.contentsDepths(labels: found.map(\.label), depths: found.map(\.depth))
            contents = zip(found, depths).map { ContentsEntry(id: $0.id, label: $0.label, href: $0.href, depth: $1) }
            restoreHighlights()
            anchorPending()
        case "bookmarkMoved":
            // La cinta de continuo arrastrada a otro renglón (o movida con VoiceOver).
            if let from = body["from"] as? String, let to = body["to"] as? String {
                movingMark = false
                markMenu = nil
                onBookmarkMoved?(from, to, body["excerpt"] as? String)
            }
        case "bookmarkLift":
            // La cinta se levantó bajo el dedo: arrastrar la mueve; soltar ahí abre «Mover / Quitar».
            #if os(iOS)
            pullFeedback.impactOccurred()
            #endif
        case "bookmarkTap":
            if let cfi = body["cfi"] as? String, let y = body["y"] as? Double {
                markMenu = markMenu?.cfi == cfi ? nil : MarkMenu(cfi: cfi, y: CGFloat(y))
            }
        case "bookmarkMoveEnded":
            movingMark = false
        case "bookmarkLongPress":
            if let cfi = body["cfi"] as? String { onBookmarkLongPressed?(cfi) }
        case "marks":
            bookmarksOnPage = Set(body["cfis"] as? [String] ?? [])
        case "relocate":
            Perf.end("Pasar página")
            // Al moverse el texto, «Mover / Quitar» ya no está junto a su cinta (MK-A).
            if markMenu != nil, !movingMark { markMenu = nil }
            // Un avance que no es número (NaN de foliate en secciones de dos páginas)
            // no mueve nada: se queda el último bueno.
            let fraction = (body["fraction"] as? Double)?.readingFraction ?? location?.fraction ?? 0
            atStart = body["atStart"] as? Bool ?? false
            atEnd = body["atEnd"] as? Bool ?? false
            if body["moved"] as? Bool == true { reachedEnd = atEnd }
            location = Location(
                fraction: fraction,
                cfi: body["cfi"] as? String,
                chapter: body["chapter"] as? String,
                chapterHref: body["chapterHref"] as? String,
                page: (body["current"] as? Int).map { $0 + 1 },
                pageCount: body["total"] as? Int,
                excerpt: body["excerpt"] as? String,
                chapterWordsLeft: body["chapterLeft"] as? Int,
                chapterDone: body["chapterDone"] as? Double,
                bookWordsLeft: body["bookLeft"] as? Int
            )
            if !isTurning { folioLocation = location }
            // El libro se enseña con la primera página que dibuja: antes esperaba un cuarto de
            // segundo fijo más por si se movía (revisión de rendimiento, 7 dic 2026). reader.js ya
            // aplicó tu letra antes de dibujarla, así que no salta.
            if !isSettled {
                isSettled = true
                openWatchdog?.cancel()
                // El estudio del Duo espera a que el libro esté en su página antes de retratarlo.
                #if DEBUG
                if LaunchOptions.frozen { FileManager.default.createFile(atPath: LaunchOptions.readyMarker.path, contents: nil) }
                #endif
            }
            session?.pageShown(words: body["words"] as? Int ?? 0,
                               fraction: fraction,
                               jumped: body["jumped"] as? Bool ?? false)
            settleTask?.cancel()
            // Abrir el libro no es leerlo (UX-1e): la posición se guarda hasta que tú lo
            // mueves; antes, solo abrirlo ya decía «5 % leído».
            if let location, body["moved"] as? Bool == true {
                unsavedLocation = location
                saveUnsaved = onPositionSettled
                settleTask = Task { [weak self] in
                    try? await Task.sleep(for: Theme.Reader.saveSettle)
                    guard !Task.isCancelled else { return }
                    self?.flushPosition()
                }
            }
        case "searchProgress":
            if (body["query"] as? String) == searchedQuery { searchProgress = (body["progress"] as? Double)?.readingFraction }
        case "searchFound":
            // Lo que se va encontrando, capítulo por capítulo: siempre al final de la lista.
            guard (body["query"] as? String) == searchedQuery else { break }
            searchResults += Self.searchResults(body["results"] as? [[String: Any]] ?? [], from: searchResults.count)
        case "searchResults":
            guard (body["query"] as? String) == searchedQuery else { break }
            searchResults = Self.searchResults(body["results"] as? [[String: Any]] ?? [], from: 0)
            // Al terminar, queda entre las búsquedas recientes de este libro.
            if searchedQuery.count >= 2, let bookID { _ = RecentSearches.add(searchedQuery, count: searchResults.count, for: bookID) }
            searchProgress = nil
        case "anchored":
            receiveAnchor(body)
        case "guide":
            if let top = body["top"] as? Double, let height = body["height"] as? Double {
                // La página donde está el renglón (con dos páginas, solo esa se aclara).
                let across = (body["left"] as? Double).flatMap { left in
                    (body["right"] as? Double).map { CGFloat(left)...CGFloat($0) }
                }
                guideBand = GuideBand(rows: CGFloat(top)...CGFloat(top + height), across: across)
            } else {
                guideBand = nil
            }
        case "guideTurn":
            (body["dir"] as? Int ?? 1) > 0 ? next() : previous()
        case "slitPick":
            onSlitPick?()
        case "tap":
            if let x = body["x"] as? Double { onTap?(x) }
        case "pull":
            // En continuo, cuánto jalas en la orilla para cambiar de capítulo (`ChapterPull`).
            let dir = body["dir"] as? Int ?? 0, progress = (body["progress"] as? NSNumber)?.doubleValue ?? 0
            if body.keys.contains("title") { pull.title = body["title"] as? String }
            if pull.dir != dir || pull.progress != progress { pull.dir = dir; pull.progress = progress }
            #if os(iOS)
            if body["ready"] as? Bool == true { pullFeedback.impactOccurred() }
            #endif
        case "selecting":
            isSelecting = body["active"] as? Bool ?? false
            hasSelection = isSelecting
            updateCurl()
        case "annotation":
            tappedHighlight = body["cfi"] as? String
        case "error":
            // En español y en primera persona (auditoría 7): el lector web decía «Load failed».
            let file = schemeHandler.bookFile
            errorMessage = ReaderOpening.message(for: body["message"] as? String,
                                                 fileExists: file.map { FileManager.default.fileExists(atPath: $0.path) } ?? true)
        default:
            break
        }
    }
}

/// WebView del lector con «Subrayar» y «Nota» en el menú de selección del sistema.
final class LectoraWebView: WKWebView {
    weak var controller: ReaderController?

    #if os(iOS)
    /// Sin el menú negro del sistema: la barra de selección es de Gabinete
    /// (Subrayar, Nota, A una nota, Copiar), abajo, como la del subrayado.
    override func buildMenu(with builder: any UIMenuBuilder) {
        super.buildMenu(with: builder)
        guard builder.system == UIMenuSystem.context else { return }
        let menus: [UIMenu.Identifier] = [.standardEdit, .lookup, .learn, .share, .replace, .spelling,
                                          .spellingPanel, .spellingOptions, .substitutions, .transformations,
                                          .speech, .format, .textStyle, .autoFill]
        for menu in menus { builder.remove(menu: menu) }
        // Lo que WebKit agregue por su cuenta (traducir, etc.) también se va.
        for child in builder.menu(for: .root)?.children ?? [] {
            if let menu = child as? UIMenu { builder.remove(menu: menu.identifier) }
        }
        builder.replaceChildren(ofMenu: .root) { _ in [] }
    }
    #else
    override func willOpenMenu(_ menu: NSMenu, with event: NSEvent) {
        super.willOpenMenu(menu, with: event)
        let underline = NSMenuItem(title: SelectionAction.highlight.title, action: #selector(underlineSelection), keyEquivalent: "")
        underline.target = self
        let note = NSMenuItem(title: SelectionAction.note.title, action: #selector(underlineWithNote), keyEquivalent: "")
        note.target = self
        let toNote = NSMenuItem(title: SelectionAction.toNote.title, action: #selector(underlineToNote), keyEquivalent: "")
        toNote.target = self
        let lookUp = NSMenuItem(title: SelectionAction.lookup.title, action: #selector(lookUpSelection), keyEquivalent: "")
        lookUp.target = self
        menu.insertItem(.separator(), at: 0)
        menu.insertItem(lookUp, at: 0)
        menu.insertItem(toNote, at: 0)
        menu.insertItem(note, at: 0)
        menu.insertItem(underline, at: 0)
    }

    @objc private func underlineSelection() { controller?.highlightSelection() }
    @objc private func underlineWithNote() { controller?.highlightSelection(withNote: true) }
    @objc private func underlineToNote() { controller?.highlightSelection(toNote: true) }
    @objc private func lookUpSelection() { controller?.lookUpSelection() }
    #endif
}

/// Si WebKit cierra el proceso de la página (memoria, un libro que lo tumba), el lector no se
/// queda en blanco: la primera vez se recarga solo donde ibas; si vuelve a caer, lo digo con
/// «Intentar de nuevo» (P1, 7 dic 2026).
extension ReaderController: WKNavigationDelegate {
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        Bitacora.lector.error("El proceso de la página del lector se cerró")
        flushPosition()
        crashes += 1
        if crashes <= 1 {
            retryOpen()
        } else {
            isReady = false
            errorMessage = ReaderOpening.crashed
        }
    }
}

/// Lo que la página le da a la hendidura: el capítulo entero, dónde empezar (en unidades UTF-16) y si
/// es una palabra que elegiste (LR1).
struct SlitOpening: Equatable, Sendable {
    var text: String
    var start: Int
    var chosen: Bool
    /// Lo que dice cada seña ✦ del texto, en orden (NP1): se abre al tocarla en pausa.
    var notes: [String] = []
    var markers: Set<Int>?
}

/// Lo que se busca en el libro, aparte de `ReaderController` (AU-2, 9 dic 2026): con `@Published`
/// en el lector, cada avance de la búsqueda redibujaba la página, el pie y los controles. Con
/// `@Observable`, solo lo redibuja la vista que lo lee (la lista de resultados, la barrita).
@MainActor
@Observable
final class ReaderSearch {
    var results: [ReaderController.SearchResult] = []
    var progress: Double?
    var query = ""
    var index: Int?
}
