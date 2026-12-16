import LectoraCore
import SwiftUI

/// Lo que se lee: el cuadro de una página, o la página entera.
@MainActor @Observable
final class ComicReader {
    var pageCount = 0
    var page = 0
    var panel = 0
    var wholePage = false
    /// DT2: un PDF de texto se lee como documento: siempre la página completa, sin cuadros.
    var document = false
    var image: CGImage?
    var panels: [ComicPanel] = []
    var direction: ComicReadingDirection = .leftToRight
    var loading = true
    /// Lo que pesa el cómic mientras baja de iCloud.
    var downloading: Int64?
    /// El archivo que baja, para el porcentaje.
    var downloadingFile: URL?
    var errorMessage: String?
    /// CM1: los controles se ven al abrir y un toque en el centro los esconde o los enseña.
    var chrome = true
    /// EX2: con el Duo abierto (pantalla ancha) la página completa enseña dos, como un cómic de papel.
    var spread = false
    var facing: CGImage?
    /// Miniaturas de las páginas para la tira y «Todas las páginas».
    var thumbs: [Int: CGImage] = [:]
    /// Las páginas con marcador (☆).
    var marks: Set<Int> = []
    let title: String

    private var pages: ComicPages?
    private var plan = ComicPlan()
    private let store: ComicPlanStore
    private let key: String
    private var width: CGFloat = 0
    /// Al llegar a una página nueva cuadro por cuadro se ve primero entera, como en Kindle o Marvel: así sabes
    /// dónde estás y ves la página como la dibujaron. El siguiente toque entra al primer cuadro.
    var overview = false

    /// Consulta temporal sin recorte. No altera el modo elegido ni el cuadro guardado.
    private(set) var inspectingPage = false
    var canInspect: Bool {
        view == .panels && !wholePage && !document && !overview && !loading && !pageFailed
            && panels.indices.contains(panel) && panels[panel] != .wholePage
    }

    func inspectPage() {
        guard canInspect else { return }
        inspectingPage = true
    }

    func resumePanel() { inspectingPage = false }

    /// Ancho entre alto de la pantalla: un cuadro mucho más ancho o alto que ella se recorre en pasos.
    private var screenAspect: Double = 0
    private var loadTask: Task<Void, Never>?
    /// Páginas ya dibujadas antes de que llegues (la que sigue y la de antes), al ancho de ahora.
    private var ready: [Int: CGImage] = [:]
    private var readyWidth: CGFloat = 0
    private var preparing: Task<Void, Never>?

    private let bookID: UUID?
    /// Dónde se guarda dónde ibas y tus marcadores; las pruebas pasan una en una carpeta temporal.
    private let library: LibraryStore

    init(file: URL, bookID: UUID?, library: LibraryStore? = nil, plans: ComicPlanStore? = nil) {
        self.file = file
        self.bookID = bookID
        let library = library ?? .shared
        self.library = library
        title = bookID.flatMap { id in library.books.first { $0.id == id }?.title }
            ?? file.deletingPathExtension().lastPathComponent
        key = bookID?.uuidString ?? file.deletingPathExtension().lastPathComponent
        store = plans ?? .app
        // Aplicar la posición sincronizada antes de renovar los cuadros guardados.
        let synced = bookID.flatMap { library.position(for: $0)?.cfi }.flatMap { Self.place(from: $0) }
        plan = store.load(key, resuming: synced)
        let saved = Set(UserDefaults.standard.array(forKey: "comicMarks." + key) as? [Int] ?? [])
        if let bookID {
            // Los marcadores son los mismos que en «Página» y viajan a tus otros aparatos. Los que guardaba
            // antes solo este lector se pasan una vez a la biblioteca.
            let have = PageBookmarks.pages(in: library.bookmarks(for: bookID))
            for page in saved.subtracting(have) {
                library.addBookmark(Bookmark(bookID: bookID, cfi: PageBookmarks.cfi(forPage: page), fraction: 0, excerpt: nil))
            }
            UserDefaults.standard.removeObject(forKey: "comicMarks." + key)
            marks = have.union(saved)
        } else {
            marks = saved
        }
        direction = plan.direction
    }

    private let file: URL
    private var started = false
    /// Abre el cómic una sola vez, desde la vista (`.task`). Antes lo abría el `init`, y SwiftUI crea un
    /// lector nuevo cada vez que se rehace la pantalla: cada uno abría el PDF entero y guardaba su página.
    func start() async {
        guard !started else { return }
        started = true
        await open(file)
    }

    /// Al cerrar: lo que se estaba dibujando ya no escribe nada.
    func stop() {
        loadTask?.cancel(); preparing?.cancel()
        flushPosition()
    }

    /// Al cerrar o pasar al fondo conserva el último cuadro visible, nunca la página que falló.
    func flushPosition() {
        if savedOnce, !pageFailed { save(closing: true) }
    }
    /// No bajó de iCloud: se ofrece volver a intentarlo ahí mismo.
    var cloudFailed = false
    func retryDownload() async { loading = true; await open(file) }

    /// La página no se pudo dibujar (dañada o sin memoria): se dice, no se queda en negro.
    var pageFailed = false

    /// El cuadro que se ve, en fracciones de la página.
    var focus: ComicPanel {
        if inspectingPage { return .wholePage }
        if overview { return look?.content ?? .wholePage }
        if wholePage { return wholeSteps.indices.contains(wholeStep) ? wholeSteps[wholeStep] : .wholePage }
        guard panels.indices.contains(panel), panels[panel] != .wholePage else { return look?.content ?? .wholePage }
        return panels[panel]
    }

    /// Cómo se ve la página completa (sin márgenes, con el color de su papel) y sus pasos: uno, o dos mitades
    /// si es una doble página en el iPhone parado.
    var look: ComicPages.Look?
    var wholeSteps: [ComicPanel] = [.wholePage]
    var wholeStep = 0
    private var looks: [Int: ComicPages.Look] = [:]

    /// El fondo detrás de la página completa: el de su papel, para que no quede un marco negro.
    /// Una página sin cuadros (portada, splash) también se ve entera, con su papel.
    var paper: ComicPages.PaperTone? {
        (wholePage && !spread) || overview || (!wholePage && panels == [.wholePage]) ? look?.paper : nil
    }

    private func open(_ file: URL) async {
        // En iCloud el cómic puede no estar en el aparato: primero se baja (antes se abría el marcador y se quedaba trabado).
        if !CloudFiles.isDownloaded(file) {
            downloading = CloudFiles.size(of: file) ?? 0; downloadingFile = file
            let arrived = await CloudFiles.ensureDownloaded(file)
            downloading = nil
            guard arrived else {
                loading = false
                cloudFailed = true
                return
            }
        }
        do {
            let opened = try await Task.detached(priority: .userInitiated) { try ComicPages(file: file) }.value
            pages = opened
            pageCount = opened.count
            // Un manga con su ficha se abre de derecha a izquierda solo, salvo que hayas elegido el sentido.
            if plan.directionChosen != true,
               let declared = await Task.detached(priority: .userInitiated, operation: { opened.declaredDirection }).value,
               declared != direction {
                direction = declared; plan.direction = declared
            }
            aspects = await Task.detached(priority: .userInitiated) { opened.aspects() }.value
            // Lo que se detecta la primera vez queda anotado: así la ficha («Abrir como») dice lo que pasó.
            // Mirar si tiene texto abre varias páginas: fuera de la pantalla, o se traba.
            var mode = PDFReadMode.chosen(for: key)
            if mode == nil { mode = await Task.detached(priority: .userInitiated) { opened.looksLikeDocument }.value ? .document : .comic }
            guard let mode else { return }
            PDFReadMode.choose(mode, for: key)
            document = mode == .document
            if document { wholePage = true }
            restoreView()
            // Donde ibas queda puesto de una vez: si el ancho llega mientras carga, pide esta página y no la primera.
            page = min(max(0, plan.page), opened.count - 1)
            panel = plan.panel
            show(page: page, panel: panel)
        } catch {
            loading = false
            errorMessage = ReaderOpening.message(for: "damaged", fileExists: FileManager.default.fileExists(atPath: file.path))
        }
    }

    /// El ancho de pantalla manda qué tan fina se dibuja la página.
    func fit(width: CGFloat, height: CGFloat) {
        let aspect = height > 0 ? Double(width / height) : screenAspect
        // Al girar o cambiar de alto, los pasos de un cuadro ancho se vuelven a partir.
        let reshaped = screenAspect > 0 && abs(aspect - screenAspect) / screenAspect > 0.05
        screenAspect = aspect
        guard abs(width - self.width) > 1 || reshaped else { return }
        self.width = width
        // Se queda en el mismo lugar de la página aunque los pasos cambien de número.
        if pages != nil {
            let anchor = !wholePage && !overview && panels.indices.contains(panel) ? panels[panel] : nil
            show(page: page, panel: panel, overview: overview, near: anchor)
        }
    }

    func show(page target: Int, panel wanted: Int, last: Bool = false, overview wantsOverview: Bool = false, near: ComicPanel? = nil) {
        guard let pages, pages.count > 0 else { return }
        let target = min(max(0, target), pages.count - 1)
        // Sin el ancho de la pantalla todavía, se espera: dibujar a 0 dejaba una página diminuta y sus
        // cuadros mal buscados guardados para siempre. `fit(width:)` la pide al llegar.
        guard width > 0 else { page = target; panel = wanted; return }
        let width = drawWidth
        if readyWidth != width { ready = [:]; readyWidth = width }
        // Un documento no tiene cuadros: no los busco (buscarlos en cada página de un PDF de 400 trababa la app).
        let known = document ? [ComicPanel.wholePage] : plan.unorderedPanels(on: target)
        let cached = ready[target]
        let pair = spread && wholePage && target + 1 < pages.count ? target + 1 : nil
        let cachedFacing = pair.flatMap { ready[$0] }
        // La página ya dibujada aparece al instante: sin «cargando» ni esperar a otra tarea.
        loading = cached == nil
        Perf.begin("Página de cómic")
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            let drawn: CGImage?
            if let cached { drawn = cached } else {
                drawn = await Task.detached(priority: .userInitiated) { pages.image(target, width: width) }.value
            }
            guard !Task.isCancelled else { return }
            var found = known
            let cachedLook = self?.looks[target]
            var pageLook = cachedLook
            if let drawn, known == nil || cachedLook == nil {
                let analysis = await Task.detached(priority: .userInitiated) {
                    ComicPages.analyze(drawn, panels: known, look: cachedLook)
                }.value
                found = analysis.0
                pageLook = analysis.1
            }
            guard !Task.isCancelled else { return }
            var facing = cachedFacing
            if let pair, facing == nil {
                facing = await Task.detached(priority: .userInitiated) { pages.image(pair, width: width) }.value
            }
            // Todo cambia junto y solo si este paso sigue siendo el último que pediste: antes un toque
            // rápido dejaba la imagen de una página con los cuadros y la posición de otra.
            guard let self, !Task.isCancelled else { return }
            if let drawn { ready[target] = drawn }
            if let pair, let facing { ready[pair] = facing }
            // Lo que salió de una página que no se pudo dibujar no se guarda: se vuelve a intentar.
            if known == nil, drawn != nil, let found { plan.pages[target] = found }
            let aspect = drawn.map { Double($0.width) / Double(max(1, $0.height)) } ?? 0
            // Cada cuadro se ve entero, aunque sea más ancho que la pantalla (13 dic 2026).
            let ordered = ComicPlan.ordered(found ?? [.wholePage], direction: direction)
            if drawn == nil { flushPosition() }
            image = drawn
            self.facing = facing
            pageFailed = drawn == nil
            panels = ordered
            // La vista de la página entera se decide aquí, junto con la imagen: antes se encendía antes de que
            // llegara la página nueva y la vieja se alejaba un instante.
            if target != page || drawn == nil { resumePanel() }
            overview = wantsOverview && ordered.count > 1
            page = target
            if let pageLook { looks[target] = pageLook }
            look = pageLook
            wholeSteps = ComicPlan.wholePageSteps(content: pageLook?.content ?? .wholePage, pageAspect: aspect,
                                                  screenAspect: screenAspect, direction: direction)
            wholeStep = last ? wholeSteps.count - 1 : 0
            // Solo una imagen válida consume el encuadre de la versión anterior.
            let restored = drawn == nil ? 0 : plan.resumeIndex(on: target, requested: wanted, in: ordered)
            if let near, near != .wholePage, !last {
                let cx = near.x + near.width / 2, cy = near.y + near.height / 2
                panel = ordered.indices.min { a, b in
                    let pa = ordered[a], pb = ordered[b]
                    return hypot(pa.x + pa.width / 2 - cx, pa.y + pa.height / 2 - cy) < hypot(pb.x + pb.width / 2 - cx, pb.y + pb.height / 2 - cy)
                } ?? 0
            } else {
                panel = last ? ordered.count - 1 : restored
            }
            loading = false
            Perf.end("Página de cómic")
            if !pageFailed { save() }
            prepare(around: target)
        }
    }

    private var drawWidth: CGFloat { max(self.width, Theme.Size.tapTarget) * Theme.Reader.comicSharpness }

    /// Dibuja de una vez la página que sigue (y la de antes) con sus cuadros, para que pasar de página
    /// no espere. Solo se guardan esas: un cómic de 400 páginas no se queda entero en memoria.
    private func prepare(around page: Int) {
        guard let pages else { return }
        let width = drawWidth
        let pairs = spread && wholePage
        let step = pairs ? 2 : 1
        // A dos páginas, la de enfrente también (antes cada pliego dibujaba su segunda hoja al llegar).
        let wanted = (pairs ? [page + 2, page + 3, page - 2, page - 1] : [page + 1, page - 1])
            .filter { (0..<pages.count).contains($0) }
        // La que estás viendo se queda: regresar una página ya no la vuelve a dibujar.
        let keep = Set(wanted + [page, page + step - 1])
        ready = ready.filter { keep.contains($0.key) }
        preparing?.cancel()
        let flag = CancelFlag()
        preparing = Task { [weak self] in
            guard let self else { return }
            for index in wanted where ready[index] == nil {
                guard !Task.isCancelled else { return }
                let drawn = await withTaskCancellationHandler {
                    await Task.detached(priority: .utility) { pages.image(index, width: width, unless: flag) }.value
                } onCancel: { flag.cancel() }
                guard !Task.isCancelled, let drawn, width == readyWidth else { return }
                ready[index] = drawn
                let known = document ? [ComicPanel.wholePage] : plan.unorderedPanels(on: index)
                let appearance = looks[index]
                guard known == nil || appearance == nil else { continue }
                let analysis = await Task.detached(priority: .utility) {
                    ComicPages.analyze(drawn, panels: known, look: appearance)
                }.value
                guard !Task.isCancelled, width == readyWidth else { return }
                if known == nil, plan.unorderedPanels(on: index) == nil { plan.pages[index] = analysis.0 }
                looks[index] = analysis.1
            }
        }
    }

    /// Un paso hacia adelante o hacia atrás: cuadro a cuadro o, con la página completa, página a página.
    func move(forward: Bool) {
        if inspectingPage { resumePanel(); return }
        if overview {
            overview = false
            if forward { return }
        }
        if wholePage {
            // Las dos mitades de una doble página antes de cambiar de página.
            if !spread, forward, wholeStep + 1 < wholeSteps.count { wholeStep += 1; return }
            if !spread, !forward, wholeStep > 0 { wholeStep -= 1; return }
            let step = spread ? 2 : 1
            if !forward, !spread { show(page: page - 1, panel: 0, last: true); return }
            show(page: page + (forward ? step : -step), panel: 0)
            return
        }
        let step = ComicPlan.step(from: page, panel: panel, forward: forward, pageCount: pageCount) { [plan, panels, page] index in
            index == page ? panels.count : (plan.count(on: index) ?? 1)
        }
        switch step {
        case .panel(let target, let next) where target == page: panel = next; save()
        case .panel(let target, _):
            show(page: target, panel: 0, last: !forward, overview: forward && Self.pageFirst)
        case .end, .start: break
        }
    }

    /// CC-2 · «Ver la página entera antes del primer cuadro» (Aa › Más ajustes). Encendido de fábrica: así sabes
    /// dónde estás y ves la página como la dibujaron antes de entrar a sus cuadros.
    static let pageFirstKey = "comicPageFirst"
    static var pageFirst: Bool { UserDefaults.standard.object(forKey: pageFirstKey) as? Bool ?? true }

    /// CC-5 · Esta página la corregiste a mano.
    var corrected: Bool { plan.isCorrected(page) }
    /// Hay un cuadro después del que ves en esta página (para «Unir con el siguiente cuadro»).
    var canJoin: Bool { canAdjust && panel + 1 < panels.count }
    var canAdjust: Bool {
        !document && !wholePage && !overview && !inspectingPage && view == .panels && !loading && !pageFailed && panels.indices.contains(panel)
    }

    func adjust(_ adjustment: ComicPanel.Adjustment) {
        guard canAdjust, let edited = plan.adjusting(page: page, panel: panel, adjustment: adjustment) else { return }
        applyCorrection(edited.plan, keep: edited.focus)
    }
    var canReadWhole: Bool { !document && panels != [.wholePage] }

    /// CC-5 · Une el cuadro que ves con el siguiente: un solo cuadro que cubre a los dos, entero.
    func joinWithNext() {
        guard canJoin, let joined = plan.joining(page: page, panel: panel) else { return }
        applyCorrection(joined, keep: focus)
    }

    /// CC-5 · Esta página se lee entera, sin cuadros.
    func readThisPageWhole() { guard canReadWhole else { return }; applyCorrection(plan.wholePage(page), keep: nil) }

    /// CC-5 · Vuelve a los cuadros que encontró el buscador.
    func restoreDetected() {
        guard corrected else { return }
        applyCorrection(plan.undoingCorrection(page), keep: focus)
        // Si lo detectado no estaba guardado (buscador nuevo), se busca otra vez.
        if plan.pages[page] == nil { show(page: page, panel: 0) }
    }

    private func applyCorrection(_ new: ComicPlan, keep: ComicPanel?) {
        plan = new
        overview = false
        let ordered = plan.panels(on: page) ?? [.wholePage]
        panels = ordered
        // Te quedas donde estabas: el cuadro que contiene al que veías (al unir), o el que tiene su centro (al
        // volver a lo detectado), o el más cercano.
        panel = keep.map { ordered.firstIndex(of: $0) ?? ComicPlan.nearest(to: $0, in: ordered) } ?? 0
        save(closing: true)
    }

    /// En un documento no hay cuadros que buscar: siempre la página completa.
    func toggleWholePage() { guard !document else { return }; wholePage.toggle(); overview = false; wholeStep = 0 }

    /// «Aa» · cómo se lee: cuadro por cuadro, la página completa o seguido hacia abajo.
    var view: ComicView = .panels {
        didSet {
            resumePanel()
            UserDefaults.standard.set(view.rawValue, forKey: "comicView." + key)
            if view != .scroll { wholePage = document || view == .page }
        }
    }
    /// «Aa» · cómo se pasa de un cuadro a otro.
    var motion: ComicMotion = ComicMotion(rawValue: UserDefaults.standard.string(forKey: "comicMotion") ?? "") ?? .glide {
        didSet { UserDefaults.standard.set(motion.rawValue, forKey: "comicMotion") }
    }

    func restoreView() {
        view = document ? .page : ComicView(rawValue: UserDefaults.standard.string(forKey: "comicView." + key) ?? "") ?? .panels
    }

    /// Una página para «Seguido», dibujada fuera de la pantalla.
    func scrollImage(_ index: Int, width: CGFloat) async -> CGImage? {
        guard let pages else { return nil }
        let flag = CancelFlag()
        // Si la página ya salió de la pantalla antes de su turno, no se dibuja.
        return await withTaskCancellationHandler {
            await Task.detached(priority: .userInitiated) { pages.image(index, width: width, unless: flag) }.value
        } onCancel: { flag.cancel() }
    }

    /// La forma de cada página (alto entre ancho), leída una vez al abrir: «Seguido» aparta su lugar
    /// exacto y no salta cuando llega la imagen.
    var aspects: [CGFloat] = []

    /// Al deslizar en «Seguido», la página que ves es dónde vas.
    func scrolled(to index: Int) {
        guard index != page else { return }
        pageFailed = false
        page = index
        panel = 0
        save()
    }

    func setDirection(_ new: ComicReadingDirection) {
        guard new != direction else { return }
        direction = new
        plan.direction = new
        plan.directionChosen = true
        show(page: page, panel: 0)
    }

    private func save(closing: Bool = false) {
        let newPage = plan.page != page
        plan.page = page
        plan.panel = panel
        // El plan completo se guarda por página. La posición mínima se registra también
        // al pasar de cuadro: al cerrar el proceso, la escena puede no llegar a avisar.
        if closing || newPage || !savedOnce || bookID == nil {
            write()
            savedOnce = true
        }
        guard let bookID, pageCount > 0 else { return }
        let cfi = "comic:\(page):\(panel)"
        guard lastRecordedCFI != cfi else { return }
        library.savePosition(.init(cfi: cfi, fraction: Double(page + 1) / Double(pageCount)), for: bookID)
        lastRecordedCFI = cfi
    }
    private var savedOnce = false
    private var lastRecordedCFI: String?
    private var planErrorReported = false

    /// Escribe el plan sin borrar lo que la hoja del PDF haya anotado mientras (si tiene cuadros).
    private func write() {
        if plan.hasPanels == nil { plan.hasPanels = store.load(key).hasPanels }
        do {
            try store.save(plan, for: key)
            planErrorReported = false
        } catch {
            guard !planErrorReported else { return }
            planErrorReported = true
            library.explain("No pude guardar los cuadros", "Al volver a abrir el libro, podrían faltar tus ajustes de lectura. \(error.localizedDescription)")
        }
    }

    /// «comic:11:2» → página 11, cuadro 2.
    static func place(from cfi: String) -> (page: Int, panel: Int)? {
        let parts = cfi.split(separator: ":")
        if parts.count == 2, parts[0] == "pdf", let page = Int(parts[1]), page >= 0 { return (page, 0) }
        guard parts.count == 3, parts[0] == "comic", let page = Int(parts[1]), page >= 0,
              let panel = Int(parts[2]), panel >= 0 else { return nil }
        return (page, panel)
    }

    /// EX2: la pantalla ancha (Duo abierto, iPad o Mac) lee a dos páginas en la página completa.
    func fit(wide: Bool) {
        guard wide != spread else { return }
        spread = wide
        if pages != nil { show(page: page, panel: panel, overview: overview) }
    }

    func jump(to target: Int) {
        resumePanel()
        wholePage = document
        overview = false
        show(page: target, panel: 0)
    }

    func toggleMark() {
        if marks.contains(page) { marks.remove(page) } else { marks.insert(page) }
        guard let bookID else {
            UserDefaults.standard.set(Array(marks).sorted(), forKey: "comicMarks." + key)
            return
        }
        // «pdf:11»: el mismo marcador en el cómic y en «Página» (`PageBookmarks`).
        library.togglePageBookmark(bookID: bookID, page: page, pageCount: pageCount)
    }

    /// La miniatura de una página (se dibuja una vez, fuera de la pantalla).
    /// La miniatura de una página para la barra de abajo: la de la tira si ya está, o se dibuja.
    func thumbnail(_ index: Int) async -> CGImage? {
        await loadThumb(index)
        return thumbs[index]
    }

    func loadThumb(_ index: Int) async {
        guard thumbs[index] == nil, let pages else { return }
        let width = Theme.Reader.comicThumbDrawn
        let flag = CancelFlag()
        // Al recorrer la cuadrícula rápido, las que ya no ves no se dibujan.
        let drawn = await withTaskCancellationHandler {
            await Task.detached(priority: .utility) { pages.image(index, width: width, unless: flag) }.value
        } onCancel: { flag.cancel() }
        if let drawn {
            thumbs[index] = drawn
            // Un cómic de 400 páginas no guarda 400 miniaturas: suelta las más lejanas.
            thumbs.keepNearest(Theme.Reader.comicThumbsKept, to: index)
        }
    }

    /// Lo leído, de 0 a 1, para la raya de la barra de arriba.
    var progress: CGFloat { pageCount > 0 ? CGFloat(page + 1) / CGFloat(pageCount) : 0 }

    var positionText: String {
        let pageText = "Página \(page + 1) de \(pageCount)"
        if inspectingPage { return "Toca para volver al cuadro \(panel + 1)" }
        guard !wholePage, !overview, panels.count > 1 else { return pageText }
        return "\(pageText) · cuadro \(panel + 1) de \(panels.count)"
    }
}

/// Lector de cómics cuadro por cuadro (CU-1, 3 dic 2026: E1 A1 M1 S1 O1). Abre ya en el primer
/// cuadro (E1); lo demás de la página queda en penumbra (A1); la vista viaja de un cuadro al
/// siguiente y con Reducir movimiento se funde (M1); doble toque, pellizcar o «Página completa»
/// enseñan la página entera (S1); el orden (izquierda a derecha o manga) se elige por libro (O1).
struct ComicReaderView: View {
    let bookFile: URL
    var bookID: UUID? = nil
    /// TB2: un PDF pasa a la pestaña Página (el lector de documento). Un CBZ no tiene esa pestaña.
    var readAsPage: (() -> Void)? = nil

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.windowLayout) private var readerWindow
    @State private var reader: ComicReader
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @MainActor init(bookFile: URL, bookID: UUID? = nil, readAsPage: (() -> Void)? = nil, lookOpen: Bool = false,
         library: LibraryStore? = nil, plans: ComicPlanStore? = nil) {
        _showsLook = State(initialValue: lookOpen)
        self.bookFile = bookFile
        self.bookID = bookID
        self.readAsPage = readAsPage
        _reader = State(initialValue: ComicReader(file: bookFile, bookID: bookID, library: library, plans: plans))
    }

    /// La página o el cuadro con su zoom (aparte del cuerpo: junto, el compilador no alcanzaba a revisarlo).
    @ViewBuilder private func stage(_ size: CGSize) -> some View {
    ZStack {
        Theme.Reader.comicNight.ignoresSafeArea()
        if let paper = reader.paper {
            Theme.Reader.comicPaper(red: paper.redShare, green: paper.greenShare, blue: paper.blueShare).ignoresSafeArea().transition(.opacity)
        }
        if reader.view == .scroll {
            ComicScrollPages(reader: reader, width: size.width)
                .onTapGesture { withAnimation(Theme.Motion.standard) { reader.chrome.toggle() } }
                // Lo mismo que en páginas: con VoiceOver también se enseñan y esconden los controles.
                .accessibilityAction(named: reader.chrome ? "Esconder los controles" : "Enseñar los controles") { reader.chrome.toggle() }
        } else if reader.wholePage, reader.spread, let image = reader.image {
            HStack(spacing: 0) {
                ForEach(Array(spreadImages(image).enumerated()), id: \.offset) { _, page in
                    Image(decorative: page, scale: 1).resizable().interpolation(.high).scaledToFit()
                }
            }
            .padding(Theme.Space.s)
            .scaleEffect(zoom * liveZoom, anchor: zoomAnchor).offset(pan)
        } else if let image = reader.image {
            ComicStage(image: image, focus: reader.focus, size: size, shaded: !reader.wholePage && !reader.overview && !reader.inspectingPage && reader.panels != [.wholePage])
                .scaleEffect(zoom * liveZoom, anchor: zoomAnchor).offset(pan)
                // Con Reducir movimiento la vista no viaja: el cuadro nuevo se funde sobre el anterior.
                .id(fades ? "\(reader.page)-\(reader.panel)-\(reader.wholePage)-\(reader.inspectingPage)" : "\(reader.page)")
                .transition(.opacity)
        }
        turnHint(size)
        status
    }
    }

    /// CC-1 · Un cuadro muy ancho con el teléfono parado se ve chico: arriba, entre cerrar y el marcador, un ícono discreto sugiere
    /// girar. De lado, el cuadro llena la pantalla (entero, nunca partido). Se calla tras unas veces o desde «Aa».
    @ViewBuilder private func turnHint(_ size: CGSize) -> some View {
        if let image = reader.image, let key = turnKey(size, image: image),
           turnHintOn, turnHintCount < Theme.Reader.comicTurnHintTimes || turnHintFor == key {
            Button { turnHintOn = false } label: {
                Image(systemName: "rotate.right").font(.bodyStrong).foregroundStyle(Theme.ink)
                    .frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget)
                    .glassCircle()
            }
            .buttonStyle(.plain)
            .environment(\.colorScheme, .dark)
            .accessibilityLabel("Gira el teléfono para ver este cuadro más grande")
            .accessibilityHint("Toca para no volver a sugerirlo.")
            // Arriba al centro, en el renglón de cerrar y el marcador: fuera del dibujo (antes, bajo el cuadro, tapaba la página).
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .transition(.opacity)
            .task(id: key) {
                guard turnHintFor != key else { return }
                turnHintFor = key
                turnHintCount += 1
            }
        }
    }

    /// El cuadro que se ve, si es de los que piden girar el teléfono: «página-cuadro».
    private func turnKey(_ size: CGSize, image: CGImage) -> String? {
        guard reader.view != .scroll, !reader.wholePage, !reader.overview, !reader.inspectingPage, !reader.document,
              reader.panels != [.wholePage], compactWidth, size.height > size.width else { return nil }
        let focus = reader.focus
        let aspect = focus.width * Double(image.width) / max(focus.height * Double(image.height), 1)
        return aspect >= Theme.Reader.comicTurnAspect ? "\(reader.page)-\(reader.panel)" : nil
    }

    /// El cuadro se ajusta al ancho, y la página doble solo cuando la pantalla está acostada.
    private func fit(_ size: CGSize) {
        let wide: Bool = size.width > size.height
        reader.fit(width: size.width, height: size.height)
        reader.fit(wide: wide)
    }

    /// La página con sus gestos y su zoom (en partes: todo junto, el compilador de la CI no alcanzaba a revisarlo).
    private func touchable(_ size: CGSize) -> some View {
        stage(size)
        .animation(Theme.Motion.unlessReduced(Theme.Motion.comic(fades), inkOn), value: reader.focus)
        .animation(Theme.Motion.unlessReduced(Theme.Motion.comic(fades), inkOn), value: reader.page)
        .contentShape(Rectangle())
        .gesture(taps(width: size.width), isEnabled: reader.view != .scroll)
        .simultaneousGesture(swipe, isEnabled: reader.view != .scroll)
        // CC-5: mantener presionado ofrece corregir la página.
        .simultaneousGesture(LongPressGesture().onEnded { _ in if canFix { showsFix = true } },
                             isEnabled: reader.view != .scroll && !reader.document)
        .question("Corregir esta página", isPresented: $showsFix) {
            fixActions
            Button("Dejarla como está", role: .cancel) {}
        } message: { Text("Ver la página es temporal. Los ajustes de los cuadros se guardan en este cómic.") }
        .onChange(of: reader.focus) { resetZoom() }
        .onChange(of: reader.page) { resetZoom() }
        .onChange(of: reader.inspectingPage) { resetZoom() }
        .onChange(of: reader.wholePage) { resetZoom() }
        .onAppear { fit(size); stageSize = size }
        .onChange(of: size) { _, newSize in fit(newSize); stageSize = newSize }
    }

    /// Lo que VoiceOver dice y hace sobre la página.
    private func accessible(_ page: some View) -> some View {
        page
        .accessibilityElement()
        .accessibilityLabel(reader.wholePage || reader.overview || reader.inspectingPage ? "Página completa" : "Cuadro")
        .accessibilityValue(reader.inspectingPage ? "Página \(reader.page + 1) de \(reader.pageCount)" : reader.positionText)
        .accessibilityHint(reader.inspectingPage ? "Desliza arriba o abajo para volver al cuadro \(reader.panel + 1)." :
            (reader.wholePage ? "Desliza arriba o abajo para cambiar de página." : "Desliza arriba o abajo para cambiar de cuadro."))
        .accessibilityAction(named: reader.chrome ? "Esconder los controles" : "Enseñar los controles") { reader.chrome.toggle() }
        .accessibilityAdjustableAction { direction in
            reader.move(forward: direction == .increment)
        }
        .accessibilityActions {
            if reader.inspectingPage {
                Button("Volver al cuadro \(reader.panel + 1)") { reader.resumePanel() }
            } else {
                if canFix { Button("Corregir esta página") { showsFix = true } }
                if reader.canInspect {
                    Button("Ver página sin perder el cuadro") { reader.inspectPage() }
                }
                if !reader.document && reader.view != .scroll {
                    Button(reader.wholePage ? "Cuadro por cuadro" : "Página completa") {
                        withAnimation(Theme.Motion.comic(fades)) { reader.toggleWholePage() }
                    }
                }
            }
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            accessible(touchable(size))
        }
        .overlay(alignment: .top) { if reader.chrome, coachSeen, !showsLook, !reader.inspectingPage { topBar.transition(.opacity) } }
        .overlay(alignment: .bottom) {
            if reader.chrome, coachSeen, !showsLook, !reader.inspectingPage {
                bottomBar.transition(.opacity)
            } else if !showsLook, coachSeen || reader.view == .scroll {
                Text(reader.positionText)
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(Theme.paper)
                    .dynamicTypeSize(...Theme.Letter.readerChromeLargest)
                    .padding(Theme.Space.s)
                    .background {
                        if reader.inspectingPage { Theme.Reader.comicNight.opacity(Theme.Reader.comicCoachShade) }
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        // La guía de la primera vez, solo con la página a la vista y fuera de Continuo (donde los lados
        // no avanzan): salía sobre «Bajando de iCloud» y sobre los errores.
        .overlay { if !coachSeen, reader.image != nil, reader.view != .scroll { coach } }
        .scrubBubbleHost()
        .animation(Theme.Motion.standard, value: reader.chrome)
        // Modo tinta: controles planos, sin vidrio ni sombras, y nada se anima.
        .environment(\.plainSurfaces, InkMode(enabled: inkOn).plainSurfaces)
        .transaction { if inkOn { $0.animation = nil } }
        .sidePanel(isPresented: $showsAllPages, closeLabel: "Cerrar todas las páginas") { ComicPageGrid(reader: reader) }
        .sidePanel(isPresented: $showsLook, lowerHalf: true,
                   paper: PanelPaper(readingCard: true, color: Theme.Reader.comicSheet, scheme: .dark)) {
            ReadLookSheet(tab: .comic, showsTabs: readAsPage != nil,
                          choose: { if $0 == .page { readAsPage?() } },
                          comicView: $reader.view,
                          direction: Binding(get: { reader.direction }, set: { reader.setDirection($0) }),
                          motion: $reader.motion,
                          pageFirst: $pageFirst, turnHint: $turnHintOn)
                // El escenario del cómic es negro: su tarjeta también es de noche, como hoja y como panel.
                .environment(\.colorScheme, .dark)
        }
        .errorAlert(reader.document ? "No pude bajar el PDF de iCloud" : "No pude bajar el cómic de iCloud", isPresented: $reader.cloudFailed,
                    message: "Revisa tu conexión.", back: "Volver a la biblioteca",
                    onRetry: { Task { await reader.retryDownload() } }, onBack: { dismiss() })
        .errorAlert("No pude abrir el libro", message: $reader.errorMessage, back: "Volver a la biblioteca") { dismiss() }
        .task { await reader.start() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { reader.flushPosition() } }
        .onDisappear { reader.stop() }
        // Capturas: «Aa» abierta de una vez (`-screenshot.screen appearance`).
        .onAppear { if LaunchOptions.screen == "appearance" { coachSeen = true; showsLook = true } }
    }

    /// Bajando, abriendo, la página que viene o la que no se pudo dibujar.
    @ViewBuilder private var status: some View {
        if reader.loading, let size = reader.downloading {
            FirstDownloadArt(text: "Bajando \(reader.document ? "el PDF" : "el cómic") de iCloud · \(CloudFiles.sizeText(size))\(DownloadCenter.percentSuffix(reader.downloadingFile))…", tone: Theme.paper)
        } else if reader.loading, reader.image == nil {
            LoadingLine(text: reader.document ? "Abro el PDF…" : "Abro el cómic…", tone: Theme.paper)
        } else if reader.loading {
            // Con la página de antes a la vista, solo un aviso chico de que la siguiente viene.
            ProgressView().tint(Theme.paper).accessibilityLabel("Abro la página")
        } else if reader.pageFailed {
            VStack(spacing: Theme.Space.l) {
                Text("No pude dibujar la página \(reader.page + 1).").font(.body).foregroundStyle(Theme.paper)
                TextAction(title: "Volver a intentarlo") { reader.show(page: reader.page, panel: 0) }
                    .environment(\.colorScheme, .dark)
            }
        }
    }

    @State private var showsAllPages = false
    /// El zoom del pellizco: lo que quedó puesto, lo que va en vivo y hacia dónde se corrió.
    @State private var zoom: CGFloat = 1
    @State private var liveZoom: CGFloat = 1
    @State private var pan: CGSize = .zero
    @State private var zoomAnchor: UnitPoint = .center
    @State private var stageSize: CGSize = .zero
    @State private var panStart: CGSize = .zero
    /// «Aa» siempre abre: si quedó marcada como abierta sin verse, se vuelve a armar.
    private func openLook() {
        guard showsLook else { showsLook = true; return }
        showsLook = false
        Task { @MainActor in showsLook = true }
    }
    @State private var showsLook = false
    /// Con Reducir movimiento, o si elegiste «Se funde», el cuadro nuevo aparece sobre el anterior sin viajar.
    /// Con modo tinta el cuadro y la página cambian al instante: ni viaja ni se funde (ET1).
    private var fades: Bool { reduceMotion || reader.motion == .fade || inkOn }
    @AppStorage(InkMode.storageKey) private var inkOn = false
    /// La guía de la primera vez (CM1): cómo se pasa de cuadro y cómo se ve la página.
    @AppStorage("comicCoachSeen") private var coachSeen = false
    /// CC-1: la sugerencia de girar (se apaga desde «Aa» o tocándola) y cuántas veces ya salió.
    @AppStorage(ComicReaderView.turnHintKey) private var turnHintOn = true
    @AppStorage("comicTurnHintCount") private var turnHintCount = 0
    @State private var turnHintFor: String?
    static let turnHintKey = "comicTurnHint"
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// Solo en el teléfono: en el iPad y la Mac no hay que girar nada.
    private var compactWidth: Bool { sizeClass == .compact }
    #else
    private var compactWidth: Bool { false }
    #endif
    @AppStorage(ComicReader.pageFirstKey) private var pageFirst = true
    @State private var showsFix = false

    /// Arriba, como en un libro: cerrar (la flecha hacia abajo) y el marcador, en vidrio y sin barra.
    private var topBar: some View {
        HStack {
            CloseButton(label: reader.document ? "Cerrar el PDF" : "Cerrar el cómic", style: .glass, mark: .down) { dismiss() }
            Spacer()
            if readerWindow.readerToolsAbove && !reader.document { tools }
            Button { withAnimation(Theme.Motion.standard) { reader.toggleMark() } } label: {
                BookmarkGlyph(on: reader.marks.contains(reader.page)).glassCircle()
            }
            .accessibilityLabel(reader.marks.contains(reader.page) ? "Quitar marcador" : "Añadir marcador")
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, Theme.Reader.chromeInset)
    }

    /// Abajo, la misma tarjeta de vidrio del libro: la página encima del título (tocarlo abre todas las
    /// páginas, como el índice), las herramientas redondas, la barra para saltar y dónde vas.
    private var bottomBar: some View {
        Group {
            if readerWindow.readerToolsAbove {
                HStack(spacing: Theme.Space.s) {
                    Button { showsAllPages = true } label: {
                        Image(systemName: "square.grid.2x2")
                            .font(.icon)
                            .frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Todas las páginas")
                    comicScrubber.frame(minWidth: Theme.Size.scrubberMin)
                    Text("\((scrubPage ?? reader.page) + 1)/\(reader.pageCount)")
                        .font(.footnote.monospacedDigit())
                        .lineLimit(1)
                    scrubReturn.labelStyle(.iconOnly)
                }
            } else {
                comicCard
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, Theme.Reader.panelInset)
        .padding(.vertical, readerWindow.readerToolsAbove ? 0 : Theme.Reader.panelInset)
        .glassPanel(cornerRadius: Theme.Radius.panel, clipped: true)
        .contentShape(Rectangle())
        .onTapGesture {}
        .frame(maxWidth: Theme.Size.readingPanel)
        .padding(.horizontal, Theme.Reader.chromeInset)
        .dynamicTypeSize(...Theme.Letter.readerChromeLargest)
    }

    private var comicCard: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            AdaptiveStack(spacing: Theme.Space.s) {
                Button { showsAllPages = true } label: {
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        SectionLabel(text: eyebrow,
                                     tone: Theme.ink.opacity(Theme.Emphasis.glass))
                        Text(reader.title)
                            .font(.rowTitle)
                            .lineLimit(Theme.Size.labelLines)
                            .minimumScaleFactor(Theme.Reader.titleShrink)
                            .multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, minHeight: Theme.Size.tapTarget, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Todas las páginas")
                .accessibilityValue(reader.title)
                // Un PDF que es documento no lleva opciones de cómic.
                if !reader.document {
                    tools
                }
            }
            comicScrubber
            AdaptiveStack(spacing: Theme.Space.s) {
                Text(scrubPage.map { "Ir a la página \($0 + 1)" } ?? reader.positionText)
                    .monospacedDigit()
                    .foregroundStyle(scrubPage == nil ? Theme.ink.opacity(Theme.Emphasis.glass) : Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                scrubReturn
            }
            .font(.footnote)
            .frame(minHeight: Theme.Size.tapTarget)
            .padding(.vertical, -Theme.Size.tapBleed)
        }
    }

    @State private var scrubOrigin: (page: Int, panel: Int, whole: Bool, overview: Bool)?

    private var comicScrubber: some View {
        PageScrubber(page: reader.page, count: reader.pageCount,
                     label: reader.document ? "Avance en el PDF" : "Avance en el cómic",
                     bookmarks: reader.marks.sorted(),
                     thumbnail: { await reader.thumbnail($0) },
                     jump: { target in
                         guard target != reader.page else { return }
                         if scrubOrigin == nil {
                             scrubOrigin = (reader.page, reader.panel, reader.wholePage, reader.overview)
                         }
                         reader.jump(to: target)
                     },
                     dragging: $scrubPage)
    }

    @ViewBuilder private var scrubReturn: some View {
        if let origin = scrubOrigin {
            ScrubReturn(title: "Volver a \(origin.page + 1)") {
                reader.resumePanel()
                reader.wholePage = origin.whole
                reader.show(page: origin.page, panel: origin.panel, overview: origin.overview)
                scrubOrigin = nil
            }
        }
    }

    @State private var scrubPage: Int?
    /// Encima del título, como el capítulo en un libro: el modo en que lees.
    private var eyebrow: String { reader.view == .scroll ? ComicView.scroll.name : reader.wholePage ? ComicView.page.name : ComicView.panels.name }

    private func page(at fraction: Double) -> Int {
        min(max(Int((fraction * Double(reader.pageCount)).rounded(.down)), 0), max(reader.pageCount - 1, 0))
    }

    /// Las herramientas del cómic, redondas y en vidrio como en un libro: «Aa» abre la hoja con todo
    /// (cómo se lee, el orden, el paso entre cuadros y la ayuda).
    private var tools: some View {
        HStack(spacing: Theme.Space.s) {
            if reader.view != .scroll, canFix {
                Menu { fixActions } label: { Image(systemName: "square.dashed").roundInGlass() }
                    .menuIndicator(.hidden)
                    .accessibilityLabel("Corregir esta página")
            }
            Button(action: openLook) {
                Text("Aa").roundInGlass()
            }
            .accessibilityLabel(reader.document ? "Cómo se lee el PDF" : "Cómo se lee el cómic")
        }
    }

    /// CC-5 · Hay algo que corregir en esta página.
    private var canFix: Bool {
        !reader.inspectingPage && reader.view != .scroll && !reader.loading && !reader.pageFailed && (reader.canAdjust || reader.canReadWhole || reader.corrected)
    }

    /// CC-5 · Corregir a mano lo que el buscador no entendió: el mismo menú al mantener presionado y en la barra.
    @ViewBuilder private var fixActions: some View {
        if reader.canInspect {
            Button("Ver página sin perder el cuadro") { reader.inspectPage() }
        }
        if reader.canJoin {
            Button("Unir con el siguiente cuadro", systemImage: "rectangle.compress.vertical") {
                withAnimation(Theme.Motion.comic(fades)) { reader.joinWithNext() }
            }
        }
        if reader.canAdjust {
            if reader.panels[reader.panel].adjusted(.columns) != nil {
                Button("Dividir en izquierda y derecha") { reader.adjust(.columns) }
            }
            if reader.panels[reader.panel].adjusted(.rows) != nil {
                Button("Dividir en arriba y abajo") { reader.adjust(.rows) }
            }
            if reader.panels[reader.panel].adjusted(.expand) != nil {
                Button("Ampliar el encuadre") { reader.adjust(.expand) }
            }
        }
        if reader.canReadWhole {
            Button("Leer esta página entera", systemImage: "doc") {
                withAnimation(Theme.Motion.comic(fades)) { reader.readThisPageWhole() }
            }
        }
        if reader.corrected {
            Button("Volver a los cuadros detectados", systemImage: "arrow.uturn.backward") {
                withAnimation(Theme.Motion.comic(fades)) { reader.restoreDetected() }
            }
        }
    }

    private var coach: some View {
        ComicCoach(document: reader.document, wholePage: reader.wholePage,
                   forwardIsLeft: forwardIsLeft) { coachSeen = true }
    }

    /// Las dos páginas del pliego, en el orden en que se leen (manga: la siguiente a la izquierda).
    private func spreadImages(_ first: CGImage) -> [CGImage] {
        guard let facing = reader.facing else { return [first] }
        return forwardIsLeft ? [facing, first] : [first, facing]
    }

    /// En manga, la orilla izquierda y deslizar a la derecha avanzan.
    private var forwardIsLeft: Bool { reader.direction == .rightToLeft }

    private func taps(width: CGFloat) -> some Gesture {
        // Un toque avanza al instante: sin doble toque que esperar (antes cada toque esperaba unas
        // décimas a ver si venía otro). Ver la página completa es pellizcar o «Aa».
        SpatialTapGesture().onEnded { tap in
            if reader.inspectingPage { reader.resumePanel(); return }
            let share = tap.location.x / max(width, 1)
            if share >= Theme.Reader.nextZone { reader.move(forward: !forwardIsLeft) }
            else if share <= Theme.Reader.edgeZone { reader.move(forward: forwardIsLeft) }
            else { reader.chrome.toggle() }
        }
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: Theme.Reader.comicSwipe)
            .onChanged { drag in
                // Con zoom, arrastrar recorre el cuadro en vez de cambiar de página.
                guard zoom > 1 else { return }
                pan = held(CGSize(width: panStart.width + drag.translation.width, height: panStart.height + drag.translation.height))
            }
            // Un pellizco con desplazamiento también produce arrastre. Resolverlos una vez.
            .simultaneously(with: pinch)
            .onEnded { gestures in
                guard gestures.second == nil, let drag = gestures.first else { panStart = pan; return }
                guard zoom <= 1 else { panStart = pan; return }
                guard abs(drag.translation.width) > abs(drag.translation.height) else { return }
                let towardLeft = drag.translation.width < 0
                reader.move(forward: towardLeft != forwardIsLeft)
            }
    }

    /// Pellizcar acerca de verdad, en vivo: abrir los dedos entra al cuadro (o a la página) hasta 5×; cerrarlos
    /// regresa rebotando al cuadro. Cerrarlos de más desde el cuadro sin zoom sigue enseñando la página completa,
    /// y abrirlos en la página completa (sin zoom) vuelve a los cuadros.
    private var pinch: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                // Se acerca hacia donde pusiste los dedos (antes, siempre hacia el centro de la pantalla).
                if zoom <= 1, liveZoom == 1 { zoomAnchor = value.startAnchor }
                liveZoom = value.magnification
            }
            .onEnded { value in
                let total = zoom * value.magnification
                let wasPlain = zoom <= 1
                liveZoom = 1
                zoom = min(max(total, 1), Theme.Reader.pdfMaxZoom)
                if wasPlain, reader.canInspect, !reader.inspectingPage, value.magnification < Theme.Reader.comicPinchOut {
                    zoom = 1
                    reader.inspectPage()
                } else if wasPlain, !reader.document, !reader.wholePage, !reader.inspectingPage, value.magnification < Theme.Reader.comicPinchOut {
                    zoom = 1
                    withAnimation(Theme.Motion.comic(fades)) { reader.wholePage = true }
                } else if wasPlain, !reader.document, reader.wholePage, value.magnification > Theme.Reader.comicPinchIn {
                    zoom = 1
                    withAnimation(Theme.Motion.comic(fades)) { reader.wholePage = false }
                } else if total < Theme.Reader.comicZoomSnap {
                    resetZoom()
                } else {
                    // Al alejar con zoom, lo corrido no deja ver fuera de la página.
                    pan = held(pan); panStart = pan
                }
            }
    }

    private func resetZoom() {
        withAnimation(Theme.Motion.unlessReduced(Theme.Motion.select, inkOn)) {
            zoom = 1; liveZoom = 1; pan = .zero; panStart = .zero
        }
        zoomAnchor = .center
    }

    /// Lo corrido con zoom, sin pasar de las orillas de lo que ves (antes la página se podía arrastrar fuera).
    private func held(_ offset: CGSize) -> CGSize {
        ComicZoom.held(offset, scale: zoom, anchor: zoomAnchor, size: stageSize)
    }
}

/// La página puesta para que el cuadro llene la pantalla, con lo demás en penumbra (A1).
///
/// El cuadro que se ve es lo que se anima (`animatableData`): en cada momento del viaje se calculan juntos el
/// tamaño de la página, su lugar y el hueco de la penumbra, y se dibujan en un solo `Canvas`. Antes la imagen
/// viajaba (su marco y su corrimiento, cada uno por su lado) y la penumbra brincaba de golpe al cuadro nuevo: al
/// acercar o alejar, el hueco iba un tercio de segundo adelantado a la imagen (La Liga Extraordinaria, 11 dic 2026).
struct ComicStage: View, Animatable {
    let image: CGImage
    var focus: ComicPanel
    let size: CGSize
    /// Qué tanto se oscurece lo de alrededor: 1 en un cuadro, 0 en la página completa (y se funde entre los dos).
    var shade: Double

    init(image: CGImage, focus: ComicPanel, size: CGSize, shaded: Bool) {
        self.image = image; self.focus = focus; self.size = size; shade = shaded ? 1 : 0
    }

    var animatableData: AnimatablePair<AnimatablePair<AnimatablePair<Double, Double>, AnimatablePair<Double, Double>>, Double> {
        get { AnimatablePair(AnimatablePair(AnimatablePair(focus.x, focus.y), AnimatablePair(focus.width, focus.height)), shade) }
        set {
            let f = newValue.first
            focus = ComicPanel(x: f.first.first, y: f.first.second, width: f.second.first, height: f.second.second)
            shade = newValue.second
        }
    }

    /// Dónde queda la página entera y el cuadro en la pantalla para este cuadro.
    static func layout(image: CGSize, focus: ComicPanel, size: CGSize) -> (page: CGRect, hole: CGRect) {
        let aspect = image.width / max(image.height, 1)
        let fit = CGFloat(Theme.Reader.comicFit)
        let fw = max(CGFloat(focus.width), .ulpOfOne), fh = max(CGFloat(focus.height), .ulpOfOne)
        let width = min(size.width * fit / fw, size.height * fit * aspect / fh)
        let height = width / aspect
        let onPage = CGRect(x: CGFloat(focus.x) * width, y: CGFloat(focus.y) * height, width: fw * width, height: fh * height)
        // La página se corre para que el centro del cuadro quede en el centro de la pantalla.
        let screen = CGRect(origin: .zero, size: size)
        let origin = CGPoint(x: screen.midX - onPage.midX, y: screen.midY - onPage.midY)
        return (CGRect(origin: origin, size: CGSize(width: width, height: height)), onPage.offsetBy(dx: origin.x, dy: origin.y))
    }

    var body: some View {
        let placed = Self.layout(image: CGSize(width: image.width, height: image.height), focus: focus, size: size)
        let picture = Image(decorative: image, scale: 1).interpolation(.high)
        Canvas { context, canvas in
            context.draw(picture, in: placed.page)
            guard shade > 0 else { return }
            var night = Path()
            night.addRect(CGRect(origin: .zero, size: canvas))
            night.addRect(placed.hole)
            context.fill(night, with: .color(Theme.Reader.comicNight.opacity(Theme.Reader.guideShade * shade)), style: FillStyle(eoFill: true))
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
    }
}


/// Una página en miniatura: toca y saltas a ella. La que lees va marcada.
private struct ComicThumb: View {
    let reader: ComicReader
    let index: Int
    let size: CGSize

    var body: some View {
        Button { reader.jump(to: index) } label: {
            ZStack(alignment: .topTrailing) {
                Group {
                    if let thumb = reader.thumbs[index] {
                        FittedCover(image: Image(decorative: thumb, scale: 1))
                    } else {
                        Theme.field
                    }
                }
                .frame(width: size.width, height: size.height)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.cover)) // ds-exception: forma del lector
                if reader.marks.contains(index) {
                    Image(systemName: "bookmark.fill").font(.caption).foregroundStyle(Theme.accent)
                }
            }
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.cover) // ds-exception: forma del lector
                .strokeBorder(index == reader.page ? Theme.accent : .clear, lineWidth: Theme.Size.quoteRule))
        }
        .buttonStyle(.plain)
        // Si se soltó para hacer lugar mientras seguía a la vista, se vuelve a dibujar (antes quedaba en blanco).
        .task(id: reader.thumbs[index] == nil) { await reader.loadThumb(index) }
        .accessibilityLabel("Página \(index + 1)" + (reader.marks.contains(index) ? ", con marcador" : ""))
        .accessibilityAddTraits(index == reader.page ? .isSelected : [])
    }
}

/// EX1 · Todas las páginas en cuadrícula, para saltar a cualquiera.
private struct ComicPageGrid: View {
    let reader: ComicReader
    /// Como panel (Duo abierto) o como hoja: cierra lo que se abrió, nunca el cómic entero.
    private let dismiss = SheetDismiss()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Todas las páginas").screenTitleFont().padding([.horizontal, .top], Theme.Space.l)
            ScrollViewReader { scroller in
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: Theme.Reader.comicGridThumb), spacing: Theme.Space.s)],
                              spacing: Theme.Space.s) {
                        ForEach(0..<reader.pageCount, id: \.self) { index in
                            VStack(spacing: Theme.Space.xs) {
                                ComicThumb(reader: reader, index: index,
                                           size: Theme.Reader.comicGridPage)
                                Text("\(index + 1)").font(.caption).monospacedDigit().foregroundStyle(Theme.secondaryInk)
                            }
                            .id(index)
                            .simultaneousGesture(TapGesture().onEnded { dismiss() })
                        }
                    }
                    .padding(Theme.Space.l)
                }
                .onAppear { scroller.scrollTo(reader.page, anchor: .center) }
            }
        }
    }
}

extension ComicReadingDirection: @retroactive Identifiable {
    public var id: Self { self }
}

/// «Aa» del cómic: cómo se lee.
enum ComicView: String, CaseIterable, Identifiable {
    case panels, page, scroll
    var id: Self { self }
    /// Al pasar un PDF a cómic desde «Aa», empieza en «Cuadro por cuadro» (la clave es la de `ComicReader`).
    static func startInPanels(for key: String) {
        UserDefaults.standard.set(ComicView.panels.rawValue, forKey: "comicView." + key)
    }
    var name: String {
        switch self {
        case .panels: "Cuadro por cuadro"
        case .page: "Página completa"
        case .scroll: "Continuo"
        }
    }
    /// En la barra de «Cómo avanzas» (PM-A): una palabra, con su ícono.
    var short: String {
        switch self {
        case .panels: "Cuadro"
        case .page: "Página"
        case .scroll: "Continuo"
        }
    }
    var symbol: String {
        switch self {
        case .panels: "rectangle.split.2x2"
        case .page: "doc.richtext"
        case .scroll: "arrow.up.and.down.text.horizontal"
        }
    }
}

/// «Aa» del cómic: cómo se pasa de un cuadro al siguiente.
enum ComicMotion: String, CaseIterable, Identifiable {
    case glide, fade
    var id: Self { self }
    var name: String { self == .glide ? "Viaja al cuadro" : "Se funde" }
    var symbol: String { self == .glide ? "arrow.up.left.and.arrow.down.right" : "circle.lefthalf.filled" }
}

/// «Seguido»: las páginas una bajo otra, como una tira; solo se dibujan las que están cerca.
private struct ComicScrollPages: View {
    let reader: ComicReader
    let width: CGFloat
    @State private var visible: Int?

    var body: some View {
        ScrollViewReader { scroller in
            ScrollView {
                LazyVStack(spacing: Theme.Space.xs) {
                    ForEach(0..<reader.pageCount, id: \.self) { index in
                        ComicScrollPage(reader: reader, index: index, width: width)
                            .id(index)
                    }
                }
                .scrollTargetLayout()
            }
            // Dónde vas es la página de arriba, no la última que asomó: antes, al abrir, las primeras
            // páginas aparecían un instante y tu lugar guardado regresaba a la 1.
            .scrollPosition(id: $visible, anchor: .top)
            .onAppear { visible = reader.page; scroller.scrollTo(reader.page, anchor: .top) }
            .onChange(of: visible) { _, now in if let now { reader.scrolled(to: now) } }
        }
    }
}

private struct ComicScrollPage: View {
    let reader: ComicReader
    let index: Int
    let width: CGFloat
    @State private var image: CGImage?

    private var placeholderAspect: CGFloat {
        let known = reader.aspects.indices.contains(index) ? reader.aspects[index] : 0
        return known > 0 ? known : Theme.Reader.comicGridPage.height / Theme.Reader.comicGridPage.width
    }

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 1).resizable().interpolation(.high).scaledToFit()
            } else {
                Color.clear.frame(height: width * placeholderAspect)
            }
        }
        .frame(width: width)
        .task { image = await reader.scrollImage(index, width: width * Theme.Reader.comicScrollSharpness) }
        .onDisappear { image = nil }
        .accessibilityLabel("Página \(index + 1)")
    }
}

extension Dictionary where Key == Int {
    /// Miniaturas por página con tope: suelta las más lejanas de `page`, nunca todas de golpe (soltarlas
    /// todas obligaba a dibujar otra vez las que estabas viendo). La usan el cómic y el PDF.
    mutating func keepNearest(_ limit: Int, to page: Int) {
        guard count > limit else { return }
        let far = keys.sorted { abs($0 - page) > abs($1 - page) }
        for key in far.prefix(count - limit) { self[key] = nil }
    }
}

/// El pellizco del cómic: hasta dónde se puede correr lo que ves con zoom.
enum ComicZoom {
    /// Con la escala `scale` alrededor de `anchor`, el corrimiento que deja la vista dentro de lo agrandado.
    static func held(_ offset: CGSize, scale: CGFloat, anchor: UnitPoint, size: CGSize) -> CGSize {
        guard scale > 1, size.width > 0, size.height > 0 else { return .zero }
        func clamp(_ value: CGFloat, _ length: CGFloat, _ unit: CGFloat) -> CGFloat {
            let grown = length * (scale - 1)
            return min(max(value, -grown * (1 - unit)), grown * unit)
        }
        return CGSize(width: clamp(offset.width, size.width, anchor.x), height: clamp(offset.height, size.height, anchor.y))
    }
}

/// CG1. El fondo es negro en ambos modos. El papel claro se limita a la guía.
struct ComicCoach: View {
    let document: Bool
    let wholePage: Bool
    let forwardIsLeft: Bool
    let start: () -> Void
    @Environment(\.windowLayout) private var window

    private var step: String { document || wholePage ? "Página" : "Cuadro" }
    var leftTitle: String { forwardIsLeft ? "\(step) siguiente" : "\(step) anterior" }
    var rightTitle: String { forwardIsLeft ? "\(step) anterior" : "\(step) siguiente" }

    var body: some View {
        Button(action: start) {
            VStack(spacing: Theme.Space.l) {
                GeometryReader { area in
                    let zoneWidth = area.size.width * Theme.Reader.edgeZone
                    let edge = max(0, zoneWidth - Theme.Reader.coachEdgeInset)
                    HStack(spacing: Theme.Space.s) {
                        zone("arrow.left", leftTitle, forwardIsLeft ? "Avanzar" : "Volver")
                            .frame(width: edge)
                        zone("circle.circle", "Mostrar u ocultar controles", "Controles", middle: true)
                        zone("arrow.right", rightTitle, forwardIsLeft ? "Volver" : "Avanzar")
                            .frame(width: edge)
                    }
                    .padding(.horizontal, Theme.Space.l)
                }
                VStack(spacing: Theme.Space.l) {
                    if !document {
                        Text(coachGesture).font(.subheadline)
                            .foregroundStyle(Theme.paper)
                            .multilineTextAlignment(.center)
                    }
                    Text("Empezar").font(.bodyStrong).foregroundStyle(Theme.ink)
                        .padding(.horizontal, Theme.Space.xl)
                        .frame(minHeight: Theme.Size.tapTarget)
                        .background(Theme.paper, in: Capsule()) // ds-exception: forma del lector
                }
                .padding(.horizontal, Theme.Space.l)
                .onToolsPage(ToolsPage(.trailing, in: window))
            }
            .padding(.vertical, Theme.Space.l)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(Theme.Reader.comicNight.opacity(Theme.Reader.comicCoachShade).ignoresSafeArea())
        .environment(\.colorScheme, .light)
        .dynamicTypeSize(...Theme.Letter.readerChromeLargest)
        #if os(macOS)
        .keyboardShortcut(.defaultAction)
        #endif
        .accessibilityLabel("Empezar")
        .accessibilityHint(coachHint)
    }

    private var coachGesture: String {
        #if os(macOS)
        "Junta dos dedos en el trackpad para ver la página completa."
        #else
        "Junta dos dedos para ver la página completa."
        #endif
    }

    var coachHint: String {
        let advance = forwardIsLeft ? "izquierda" : "derecha"
        let back = forwardIsLeft ? "derecha" : "izquierda"
        let zones = "A la \(advance) avanzas, a la \(back) retrocedes. El centro muestra u oculta los controles."
        return document ? zones : zones + " " + coachGesture
    }

    /// En un pliego el texto central queda a la derecha del lomo, dentro de su zona.
    private var middleInset: CGFloat {
        guard window.verticalFold != nil else { return 0 }
        return window.size.width * Theme.Reader.coachCenterShare + window.spineHalf
    }

    private func zone(_ symbol: String, _ text: String, _ short: String, middle: Bool = false) -> some View {
        VStack(spacing: Theme.Space.s) {
            Image(systemName: symbol).font(.largeGlyph)
            ViewThatFits(in: .horizontal) {
                Text(text).font(.bodyStrong).lineLimit(1)
                if !middle {
                    Text(text.replacingOccurrences(of: " ", with: "\n"))
                        .font(.subheadlineStrong).multilineTextAlignment(.center).lineLimit(Theme.Size.labelLines)
                }
                Text(short).font(.subheadlineStrong).lineLimit(1)
                Text(short).font(.footnoteStrong).minimumScaleFactor(Theme.Reader.titleShrink).lineLimit(1)
            }
            .padding(.horizontal, Theme.Space.xs)
        }
        .foregroundStyle(Theme.paper)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.leading, middle ? middleInset : 0)
        .padding(.bottom, window.fold?.axis == .horizontal ? window.spineHalf + Theme.Space.xxl : 0)
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.tile).strokeBorder(Theme.paper.opacity(Theme.Reader.guideShade), style: StrokeStyle(lineWidth: Theme.Size.hairline, dash: [Theme.Space.xs]))) // ds-exception: forma del lector
    }
}
