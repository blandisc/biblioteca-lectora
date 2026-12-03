import LectoraCore
import SwiftUI

/// Lo que se lee: el cuadro de una página, o la página entera.
@MainActor @Observable
final class ComicReader {
    var pageCount = 0
    var page = 0
    var panel = 0
    var wholePage = false
    var image: CGImage?
    var panels: [ComicPanel] = []
    var direction: ComicReadingDirection = .leftToRight
    var loading = true
    /// Lo que pesa el cómic mientras baja de iCloud.
    var downloading: Int64?
    var errorMessage: String?

    private var pages: ComicPages?
    private var plan = ComicPlan()
    private let store: ComicPlanStore
    private let key: String
    private var width: CGFloat = 0
    private var loadTask: Task<Void, Never>?

    init(file: URL, bookID: UUID?) {
        key = bookID?.uuidString ?? file.deletingPathExtension().lastPathComponent
        store = ComicPlanStore(folder: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Comics", isDirectory: true))
        plan = store.load(key)
        direction = plan.direction
        Task { await open(file) }
    }

    /// El cuadro que se ve, en fracciones de la página.
    var focus: ComicPanel {
        guard !wholePage, panels.indices.contains(panel) else { return .wholePage }
        return panels[panel]
    }

    private func open(_ file: URL) async {
        // En iCloud el cómic puede no estar en el aparato: primero se baja (antes se abría el marcador y se quedaba trabado).
        if !CloudFiles.isDownloaded(file) {
            downloading = CloudFiles.size(of: file) ?? 0
            let arrived = await CloudFiles.ensureDownloaded(file)
            downloading = nil
            guard arrived else {
                loading = false
                errorMessage = "No pude bajar el cómic de iCloud. Revisa tu conexión e inténtalo de nuevo."
                return
            }
        }
        do {
            let opened = try await Task.detached(priority: .userInitiated) { try ComicPages(file: file) }.value
            pages = opened
            pageCount = opened.count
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
    func fit(width: CGFloat) {
        guard abs(width - self.width) > 1 else { return }
        self.width = width
        if pages != nil { show(page: page, panel: panel) }
    }

    func show(page target: Int, panel wanted: Int, last: Bool = false) {
        guard let pages, pages.count > 0 else { return }
        let target = min(max(0, target), pages.count - 1)
        let width = max(self.width, Theme.Size.tapTarget) * Theme.Reader.comicSharpness
        let known = plan.panels(on: target)
        loading = true
        loadTask?.cancel()
        loadTask = Task {
            let found: [ComicPanel]
            if let known { found = known } else {
                found = await Task.detached(priority: .userInitiated) { pages.panels(target) }.value
            }
            let drawn = await Task.detached(priority: .userInitiated) { pages.image(target, width: width) }.value
            guard !Task.isCancelled else { return }
            if known == nil { plan.pages[target] = found }
            let ordered = ComicPlan.ordered(found, direction: direction)
            image = drawn
            panels = ordered
            page = target
            panel = last ? ordered.count - 1 : min(max(0, wanted), ordered.count - 1)
            loading = false
            save()
            prepare(after: target)
        }
    }

    /// Busca de una vez los cuadros de la página que sigue, para que pasar de página no espere.
    private func prepare(after page: Int) {
        guard let pages, page + 1 < pages.count, plan.pages[page + 1] == nil else { return }
        let next = page + 1
        Task {
            let found = await Task.detached(priority: .utility) { pages.panels(next) }.value
            plan.pages[next] = found
        }
    }

    /// Un paso hacia adelante o hacia atrás: cuadro a cuadro o, con la página completa, página a página.
    func move(forward: Bool) {
        if wholePage {
            show(page: page + (forward ? 1 : -1), panel: 0)
            return
        }
        let step = ComicPlan.step(from: page, panel: panel, forward: forward, pageCount: pageCount) { [plan, panels, page] index in
            index == page ? panels.count : (plan.pages[index]?.count ?? 1)
        }
        switch step {
        case .panel(let target, let next) where target == page: panel = next; save()
        case .panel(let target, _): show(page: target, panel: 0, last: !forward)
        case .end, .start: break
        }
    }

    func toggleWholePage() { wholePage.toggle() }

    func setDirection(_ new: ComicReadingDirection) {
        guard new != direction else { return }
        direction = new
        plan.direction = new
        show(page: page, panel: 0)
    }

    private func save() {
        plan.page = page
        plan.panel = panel
        try? store.save(plan, for: key)
    }

    var positionText: String {
        let pageText = "Página \(page + 1) de \(pageCount)"
        guard !wholePage, panels.count > 1 else { return pageText }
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

    @State private var reader: ComicReader
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(bookFile: URL, bookID: UUID? = nil) {
        self.bookFile = bookFile
        self.bookID = bookID
        _reader = State(initialValue: ComicReader(file: bookFile, bookID: bookID))
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                Theme.Reader.comicNight.ignoresSafeArea()
                if let image = reader.image {
                    ComicStage(image: image, focus: reader.focus, size: size, shaded: !reader.wholePage)
                        // Con Reducir movimiento la vista no viaja: el cuadro nuevo se funde sobre el anterior.
                        .id(reduceMotion ? "\(reader.page)-\(reader.panel)-\(reader.wholePage)" : "\(reader.page)")
                        .transition(.opacity)
                }
                if reader.loading {
                    ProgressView(reader.downloading.map { "Bajando el cómic de iCloud · \(CloudFiles.sizeText($0))…" }
                                 ?? (reader.image == nil ? "Abro el cómic…" : "Busco los cuadros…"))
                        .tint(Theme.paper)
                        .foregroundStyle(Theme.paper)
                }
            }
            .animation(Theme.Motion.comic(reduceMotion), value: reader.focus)
            .animation(Theme.Motion.comic(reduceMotion), value: reader.page)
            .contentShape(Rectangle())
            .gesture(taps(width: size.width))
            .simultaneousGesture(swipe)
            .simultaneousGesture(pinch)
            .onAppear { reader.fit(width: size.width) }
            .onChange(of: size.width) { _, width in reader.fit(width: width) }
            .accessibilityElement()
            .accessibilityLabel(reader.wholePage ? "Página completa" : "Cuadro")
            .accessibilityValue(reader.positionText)
            .accessibilityHint("Desliza arriba o abajo para cambiar de cuadro.")
            .accessibilityAdjustableAction { direction in
                reader.move(forward: direction == .increment)
            }
            .accessibilityAction(named: reader.wholePage ? "Cuadro por cuadro" : "Página completa") {
                withAnimation(Theme.Motion.comic(reduceMotion)) { reader.toggleWholePage() }
            }
        }
        .overlay(alignment: .top) { controls }
        .overlay(alignment: .bottom) {
            Text(reader.positionText)
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(Theme.paper)
                .dynamicTypeSize(...Theme.Letter.readerChromeLargest)
                .padding(Theme.Space.s)
                .accessibilityHidden(true)
        }
        .errorAlert("No pude abrir el libro", message: $reader.errorMessage, back: "Volver a la biblioteca") { dismiss() }
    }

    private var controls: some View {
        HStack {
            CloseButton(label: "Cerrar el cómic", style: .glass) { dismiss() }
            Spacer()
            Button {
                withAnimation(Theme.Motion.comic(reduceMotion)) { reader.toggleWholePage() }
            } label: {
                Label(reader.wholePage ? "Cuadro por cuadro" : "Página completa",
                      systemImage: reader.wholePage ? "rectangle.inset.filled" : "doc")
                    .labelStyle(.iconOnly)
                    .foregroundStyle(Theme.ink)
                    .frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget)
                    .glassCircle()
            }
            .buttonStyle(.plain)
            Menu {
                Picker("Orden de lectura", selection: Binding(get: { reader.direction }, set: { reader.setDirection($0) })) {
                    ForEach(ComicReadingDirection.allCases, id: \.self) { Text($0.name).tag($0) }
                }
            } label: {
                Label("Orden de lectura", systemImage: "arrow.left.arrow.right")
                    .labelStyle(.iconOnly)
                    .foregroundStyle(Theme.ink)
                    .frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget)
                    .glassCircle()
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
        }
        .padding(.horizontal, Theme.Space.l)
    }

    /// En manga, la orilla izquierda y deslizar a la derecha avanzan.
    private var forwardIsLeft: Bool { reader.direction == .rightToLeft }

    private func taps(width: CGFloat) -> some Gesture {
        SpatialTapGesture(count: 2)
            .onEnded { _ in withAnimation(Theme.Motion.comic(reduceMotion)) { reader.toggleWholePage() } }
            .exclusively(before: SpatialTapGesture().onEnded { tap in
                let share = tap.location.x / max(width, 1)
                if share >= Theme.Reader.nextZone { reader.move(forward: !forwardIsLeft) }
                else if share <= Theme.Reader.edgeZone { reader.move(forward: forwardIsLeft) }
                else { reader.move(forward: true) }
            })
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: Theme.Reader.comicSwipe)
            .onEnded { drag in
                guard abs(drag.translation.width) > abs(drag.translation.height) else { return }
                let towardLeft = drag.translation.width < 0
                reader.move(forward: towardLeft != forwardIsLeft)
            }
    }

    private var pinch: some Gesture {
        MagnifyGesture()
            .onEnded { value in
                if !reader.wholePage, value.magnification < Theme.Reader.comicPinchOut {
                    withAnimation(Theme.Motion.comic(reduceMotion)) { reader.wholePage = true }
                } else if reader.wholePage, value.magnification > Theme.Reader.comicPinchIn {
                    withAnimation(Theme.Motion.comic(reduceMotion)) { reader.wholePage = false }
                }
            }
    }
}

/// La página puesta para que el cuadro llene la pantalla, con lo demás en penumbra (A1).
private struct ComicStage: View {
    let image: CGImage
    let focus: ComicPanel
    let size: CGSize
    let shaded: Bool

    var body: some View {
        let aspect = CGFloat(image.width) / CGFloat(max(image.height, 1))
        let fit = CGFloat(Theme.Reader.comicFit)
        let width = min(size.width * fit / CGFloat(focus.width), size.height * fit * aspect / CGFloat(focus.height))
        let height = width / aspect
        let screen = CGRect(origin: .zero, size: size)
        let onPage = CGRect(x: focus.x * width, y: focus.y * height, width: focus.width * width, height: focus.height * height)
        // La página se corre para que el centro del cuadro quede en el centro de la pantalla.
        let origin = CGPoint(x: screen.midX - onPage.midX, y: screen.midY - onPage.midY)
        let hole = onPage.offsetBy(dx: origin.x, dy: origin.y)
        ZStack(alignment: .topLeading) {
            Image(decorative: image, scale: 1)
                .resizable()
                .interpolation(.high)
                .frame(width: width, height: height)
                .offset(x: origin.x, y: origin.y)
            Path { path in
                path.addRect(screen)
                path.addRect(hole)
            }
            .fill(Theme.Reader.comicNight.opacity(shaded ? Theme.Reader.guideShade : 0), style: FillStyle(eoFill: true))
            .allowsHitTesting(false)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
    }
}
