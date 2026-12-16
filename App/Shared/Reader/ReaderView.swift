import LectoraCore
import SwiftUI
import WebKit

/// Pantalla de lectura. El WebView solo renderiza; la interfaz es nativa.
/// Tocar a la izquierda o a la derecha pasa de página, al centro muestra los
/// controles, y el toque largo selecciona texto para subrayar con lápiz.
struct ReaderView: View {
    let bookFile: URL
    /// Libro del catálogo; sus subrayados se guardan con este ID.
    var bookID: UUID? = nil
    /// Abrir en este pasaje (desde «ir al pasaje» de una nota) y no donde lo dejaste.
    var startCFI: String? = nil
    @StateObject private var controller = ReaderController()
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var system = SystemAppearance.shared
    /// El tamaño de texto de iOS: la letra del libro lo sigue, sobre lo que elijas en «Aa».
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @State private var showsSession = false
    /// La tarjeta de «Llegaste al final», con la calificación que vas poniendo.
    /// Bajar el libro de iCloud, la pregunta de datos móviles y la espera al Wi-Fi (`BookDownload`).
    @State private var download = BookDownload()
    /// Abrir el libro (bajarlo, esperar, acomodarlo): se cancela al cerrar el lector.
    @State private var opening: Task<Void, Never>?
    @State private var showsEnd = false
    /// El panel de abajo subido (con el pie y la sesión) o solo la tira.
    /// Hoja de herramientas abierta (índice, buscar o subrayados).
    @State private var tools: ReaderToolsSheet.Part?
    @State private var searchTyping = false
    /// Si las herramientas abiertas (o las que se están cerrando) son Buscar: al cerrar, `tools` ya es
    /// `nil` y el panel brincaba de la mitad de arriba a la de abajo mientras se desvanecía (ronda 9, C4).
    @State private var toolsTyping = false
    @AppStorage(AppearanceKeys.mode) private var mode: AppearanceMode = .system
    /// Como al abrir un libro: los controles a la vista. Para retratar la página limpia se esconden ya
    /// asentado el libro, así la página aprende el alto de la hora como al leer (`pageTop`; ronda 8, B4:
    /// arrancando sin ellos, la captura limpia salía 80 pt más arriba que la de los controles).
    @State private var showsChrome = true
    /// Dónde se guarda dónde ibas y tus subrayados: los de siempre; las pruebas pasan otros en carpetas temporales.
    @ObservedObject var library = LibraryStore.shared
    @ObservedObject var annotations = AnnotationStore.shared
    @State private var showsAppearance = false
    /// La hendidura (HE) a la vista, sobre el libro.
    @State private var slitting = false
    /// HR1: la hoja de los lentes, y el modo que espera a que toques dónde empezar.
    @State private var showsGuide = false
    @State private var pickingStart: Slit.Unit?
    /// Lo que trajo el libro para la hendidura, ya con su oración marcada en la página (AR2).
    @State private var slitOpening: SlitOpening?
    /// Lo que ocupan arriba la isla y la hora: los botones de arriba suben hacia ellas (`chromeTop`).
    @State private var safeTop: CGFloat = 0
    /// Dónde empieza la página: lo que ocupa arriba la hora en esta forma de ventana con los controles a la
    /// vista (el último alto medido así; ronda 9, C7). Al esconder
    /// los controles se esconde la hora y, sin isla (el Duo abierto), la página subía y se volvía a paginar;
    /// así se queda quieta (R2-D9-A, ronda 7, B3). Cada forma recuerda el suyo: al girar o doblar con los
    /// controles escondidos y volver, no se vuelve a paginar (ronda 8, C2).
    @State private var pageTop: CGFloat = 0
    @State private var pageTops: [TopInset.Shape: CGFloat] = [:]
    /// La forma de la ventana (pliegue, baja, franja): de ella sale el pliego del libro.
    @Environment(\.windowLayout) private var window
    @State private var demoStarted = false
    // El sistema escribe nil al desmontar el aviso. Se cierra primero el estado
    // local para no publicar en el controlador a mitad de esa actualización.
    @State private var passageEditor: Annotation?
    @AppStorage(ReaderKeys.font) private var font: ReaderFont = .newYork
    @AppStorage(ReaderKeys.scale) private var scale = 1.0
    @AppStorage(ReaderKeys.theme) private var theme: ReaderTheme = .auto
    @AppStorage(ReaderKeys.autoNight) private var autoNight = true
    @AppStorage(ReaderKeys.flow) private var chosenFlow: ReaderFlow = .paged
    /// El modo en que va el libro ahora: el que elegiste, salvo con el Duo abierto y acostado, donde el
    /// libro siempre va en dos páginas, como un libro abierto. Continuo ahí era una columna con la otra
    /// página vacía (Fernando, 1 dic 2026, decisión L-1). Lo que elegiste vuelve al doblar o girar.
    /// Cuántas veces se ha movido el marcador (para su toque ligero).
    @State private var bookmarkMoves = 0
    /// El marcador que acabas de quitar, mientras «Deshacer» sigue a la vista (QT1).
    @State private var removedBookmark: Bookmark?
    /// Lo alto de la barra de abajo del lector: el aviso de «Deshacer» sale arriba de ella.
    @State private var bottomPanelHeight: CGFloat = 0
    private var noticeLift: CGFloat { showsChrome && !cardCoversFooter ? bottomPanelHeight : 0 }
    /// Cuántos marcadores se han quitado (para su toque).
    @State private var bookmarkRemovals = 0
    private var flow: ReaderFlow { ReaderFlow.shown(chosenFlow, in: window) }
    @AppStorage(ReaderKeys.footer) private var footer: ReaderFooter = .chapterTime
    @AppStorage(ReaderKeys.turn) private var turnStyle: ReaderTurnStyle = .matte
    /// «Aa» y «Más ajustes» (8 dic 2026): interlineado, justificar, ancho, diseño del libro y tinta.
    @AppStorage(ReaderKeys.lineSpacing) private var lineSpacing: ReaderLineSpacing = .normal
    @AppStorage(ReaderKeys.justify) private var justifyMode: ReaderJustify = .automatic
    @AppStorage(ReaderKeys.width) private var textWidth: ReaderTextWidth = .normal
    @AppStorage(ReaderKeys.bookDesign) private var bookDesign = false
    @AppStorage(InkMode.storageKey) private var inkOn = false
    @AppStorage(InkMode.invertKey) private var inkInvert = false
    @Environment(\.colorSchemeContrast) private var contrast
    private var ink: InkMode { InkMode(enabled: inkOn, invertAtNight: inkInvert) }
    @ObservedObject private var sessions = SessionStore.shared
    /// Ajustes: mostrar las palabras de la sesión en el panel del lector.
    @AppStorage(SessionKeys.counter) private var showsCounter = true

    private var palette: ReaderPalette {
        ReaderPalette.resolve(theme, autoNight: autoNight, appIsDark: system.isDark(mode: mode))
            .overlaid(ink: ink, increasedContrast: contrast == .increased)
    }

    /// Título del catálogo (el de `[[ ]]` en las notas); si no, el del archivo.
    private var catalogTitle: String {
        bookID.flatMap { library.book(id: $0)?.title } ?? title
    }

    /// El título limpio de tu biblioteca; el del EPUB o el nombre del archivo solo
    /// si el libro no está en el catálogo. Antes, mientras cargaba, salía el nombre
    /// del archivo («Don Quijote de la Mancha - Miguel de Cervantes»).
    private var title: String {
        bookID.flatMap { library.book(id: $0)?.title }
            ?? controller.title ?? bookFile.deletingPathExtension().lastPathComponent
    }

    // El cuerpo va en tres partes: entero, el compilador de Xcode 26 no alcanzaba a revisarlo.
    var body: some View {
        marksAndStyle(lifecycle(alerts(tail(withOverlays
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    controller.session?.resume()
                } else {
                    // Sales de la app justo después de pasar de página: la posición no se pierde.
                    controller.flushPosition()
                    controller.session?.pause()
                }
            }
            .onDisappear {
                controller.flushPosition()
                controller.session?.finish()
                // Cerrado con la pregunta de datos móviles a la vista: nadie la va a contestar (P1).
                opening?.cancel()
                download.cancel()
            }))))
    }

    /// Controles a la izquierda cuando la hora ocupa la derecha. El margen se conserva al ocultarla.
    /// Dónde van los botones de arriba (cerrar, marcador, terminar el renglón): suben
    /// `Reader.chromeLift` hacia la isla, pero nunca más de lo que hay arriba. En una pantalla sin
    /// isla ni hora arriba (el iPhone Duo cerrado lleva la hora al costado) quedan a
    /// `Reader.chromeEdge` de la orilla: antes se salían por arriba, cortados a la mitad.
    private var clockRow: Bool {
        #if os(iOS)
        window.clockInBar(phoneWidth: Theme.Window.phoneWidth)
            && window.size.height > window.size.width
            && pageTop >= Theme.Reader.clockRowMinimum
        #else
        false
        #endif
    }

    private var chromeTop: CGFloat {
        max(Theme.Reader.chromeEdge - safeTop, -Theme.Reader.chromeLift)
    }

    /// El pliego del libro (iPhone): una página o dos, y el aire de cada lado (`ReaderSpread`).
    private var spread: ReaderSpread {
        let em = Theme.Reader.pageEm * scale * systemScale
        return ReaderSpread.make(window: window, safeLeading: window.leading, safeTrailing: window.trailing,
                                 textMargin: Theme.Reader.textMargin, minColumn: Theme.Reader.minLineEms * em,
                                 twoPages: flow == .paged && !Duo.bookOnePage)
    }

    /// Si el renglón del libro es lo bastante largo para justificarlo (`ReaderSpread.justifies`).
    private var justifies: Bool {
        #if os(iOS)
        let box = pageBox
        let column = ReaderSpread.textColumn(width: window.size.width, leading: box.leading, trailing: box.trailing,
                                             pages: box.columns, spine: box.spine, textMargin: Theme.Reader.textMargin)
        return ReaderSpread.justifies(column: column, em: Theme.Reader.pageEm * scale * systemScale,
                                      minEms: Theme.Reader.justifyMinEms)
        #else
        return true
        #endif
    }

    /// Con el pliegue de arriba abajo y una sola página, el texto va en una y la otra es su margen.
    private var textPageOnly: (leading: CGFloat, trailing: CGFloat)? {
        spread.onePage(in: window, textOnRight: Duo.marginOnLeft)
    }

    /// La caja del libro en la ventana: el aire de cada lado, abajo y cuántas páginas.
    private var pageBox: ReaderController.PageBox {
        let sides = textPageOnly ?? (spread.leading, spread.trailing)
        var bottom: CGFloat = 0
        // A medio abrir sobre la mesa, el libro solo arriba del pliegue, de frente, y sus controles abajo,
        // donde se apoya la mano: nada cae en la arista (R2-D4-B). Abierto y plano de pie, el libro es una
        // página alta (D2-F, `-duo.tall top` lo pone solo arriba también ahí).
        // A medio abrir ya no se parte arriba/abajo (3 dic 2026): el libro ocupa la pantalla entera.
        if Duo.bookAboveFold && flow == .paged, let fold = window.fold, fold.axis == .horizontal {
            bottom = window.size.height - fold.position + window.spineHalf
        }
        return .init(leading: sides.leading, trailing: sides.trailing, bottom: bottom, toolsAbove: window.readerToolsAbove, clockRow: clockRow, columns: spread.pages, spine: spread.spine)
    }

    /// Tus subrayados del capítulo que lees, para la página de margen: los del mismo documento del
    /// libro (la parte del CFI antes de «!»), en el orden del texto.
    private var chapterNotes: [Annotation] {
        guard let bookID, let here = controller.location?.cfi.map(Self.section) else { return [] }
        return annotations.annotations(forBook: bookID)
            .filter { $0.cfi.map(Self.section) == here }
            .prefix(Theme.Lists.marginNotes)
            .map { $0 }
    }

    private static func section(_ cfi: String) -> Substring { cfi.split(separator: "!").first ?? "" }

    /// La página donde van las herramientas (la tarjeta, la barra de lo elegido, la del subrayado),
    /// en un pliego: la derecha con dos páginas, o la de margen con una. `nil`: todo el ancho.
    private var toolsPage: ToolsPage? {
        let marginOnRight = textPageOnly != nil && !Duo.marginOnLeft
        if spread.pages == 2 || marginOnRight { return ToolsPage(.trailing, in: window) }
        if textPageOnly != nil { return ToolsPage(.leading, in: window) }
        return nil
    }

    /// La página y lo que se le pone encima mientras lees.
    private var page: some View {
        ZStack {
            palette.background.ignoresSafeArea()
                // El alto de arriba y la forma de la ventana en una sola medida: con dos, el orden no estaba
                // garantizado y se quedaba con el alto de la forma anterior (ronda 8, C2).
                .onGeometryChange(for: TopInset.self) { TopInset(shape: .init(width: $0.size.width, height: $0.size.height), top: $0.safeAreaInsets.top) } action: {
                    safeTop = $0.top
                    // Con los controles a la vista, la hora también: ese es el alto de verdad de esta forma.
                    // Escondidos, se queda el que ya tenía; en una forma nueva (doblar o girar con los
                    // controles escondidos), el mayor de las formas de su mismo tipo ya vistas, así no
                    // brinca al mostrarlos (ronda 9, C3).
                    if showsChrome {
                        pageTops[$0.shape] = $0.top
                    } else if pageTops[$0.shape] == nil {
                        // Solo de una forma del mismo tipo (de pie o acostada, baja o alta): el Duo cerrado
                        // acostado no lleva hora arriba y tomaba el alto de pie (ronda 9, C1).
                        let kind = $0.shape.kind
                        let kin = pageTops.filter { pair in pair.key.kind == kind }.values.max()
                        pageTops[$0.shape] = max($0.top, kin ?? $0.top)
                    }
                    pageTop = pageTops[$0.shape] ?? $0.top
                }
            // Tu página entra con un fundido corto cuando el libro ya se acomodó.
            // En continuo el texto corre hasta la orilla de arriba de la pantalla. A los lados llega
            // a la orilla de la ventana: el aire de cada lado lo pone el pliego (`pageBox`), igual a
            // los dos lados, y así el lomo cae en el pliegue aunque aparezca la franja de la hora.
            ReaderWebView(controller: controller)
                // El renglón (LG-A): raya verde bajo el renglón y lo demás apenas aclarado, en las medidas del libro.
                .overlay {
                    if let band = controller.guideBand {
                        GuideShade(band: band, paper: palette.background)
                            .ignoresSafeArea(edges: flow == .scrolled ? [.top, .bottom, .horizontal] : [.bottom, .horizontal])
                            .transition(.opacity)
                    }
                }
                // MK-A: tocar la cinta de continuo pone «Mover» y «Quitar» a su lado.
                .overlay(alignment: .topTrailing) {
                    if let menu = controller.markMenu, flow == .scrolled {
                        BookmarkMenu(moving: controller.movingMark,
                                     move: { controller.moveMarkOnTap(menu.cfi) },
                                     remove: {
                                         controller.markMenu = nil
                                         if let bookID, let mark = library.bookmarks(for: bookID).first(where: { $0.cfi == menu.cfi }) {
                                             removeBookmark(mark)
                                         }
                                     },
                                     cancel: { controller.moveMarkOnTap(nil); controller.markMenu = nil })
                            .padding(.trailing, Theme.Reader.markMenuTrailing)
                            .offset(y: max(Theme.Size.collapsed, menu.y - Theme.Space.s))
                            .transition(.opacity)
                    }
                }
                .animation(Theme.Motion.standard, value: controller.markMenu)
                .animation(Theme.Motion.standard, value: controller.movingMark)
                // Con una sola página en un pliego, la otra es su margen: el capítulo y cuánto llevas.
                .overlay {
                    if let tools = toolsPage, textPageOnly != nil, controller.isSettled {
                        ReaderMarginPage(title: title, location: controller.folioLocation, ink: palette.textColor,
                                         notes: chapterNotes) { controller.goTo(target: $0) }
                            // Con el margen del texto, como la página del libro.
                            .onToolsPage(ToolsPage(tools.edge == .leading ? .leading : .trailing, in: window,
                                                   inset: Theme.Reader.textMargin))
                    }
                }
                // La página y lo de encima empiezan en `pageTop`, no en la franja de la hora de ahora (B3).
                .padding(.top, flow == .scrolled ? Theme.Space.joined : pageTop)
                .ignoresSafeArea(edges: [.top, .bottom, .horizontal])
                .animation(Theme.Motion.standard, value: controller.guideBand == nil)
                .opacity(controller.isSettled ? Theme.Emphasis.full : 0)
            // Hasta que aparece la primera página: que se note que está trabajando.
            if !controller.isSettled && controller.errorMessage == nil, !download.waitingWiFi, let size = download.size {
                FirstDownloadArt(text: download.text(size), done: download.done, tone: palette.textColor)
                    .transition(.opacity)
            } else if !controller.isSettled && controller.errorMessage == nil {
                VStack(spacing: Theme.Space.s) {
                    LoadingLine(text: download.waitingWiFi ? OpeningWords.waitingWiFi
                                    : download.size.map(download.text) ?? OpeningWords.opening,
                                tone: palette.textColor)
                    // Esperar al Wi-Fi no es para siempre: cambias de idea y lo bajo ya (P1).
                    if download.waitingWiFi {
                        TextAction(title: OpeningWords.downloadNow, tone: palette.textColor) { download.downloadNow() }
                    }
                }
                .transition(.opacity)
            }
        }
        .animation(Theme.Motion.standard, value: controller.isSettled)
        .question("Este libro pesa \(download.heavyAsk.map(CloudFiles.sizeText) ?? "")", item: $download.heavyAsk) { _ in
            Button("Bajarlo ahora") { download.answerHeavy(true) }
            Button("Esperar al Wi-Fi", role: .cancel) { download.answerHeavy(false) }
        } message: { _ in
            Text("Estás con datos móviles. Puedo esperar al Wi-Fi y abrirlo en cuanto lo tengas.")
        }
        // Cerrar la pregunta sin elegir es esperar al Wi-Fi.
        .onChange(of: download.heavyAsk) { _, asking in if asking == nil { download.answerHeavy(false) } }
        .onChange(of: controller.isSettled) { _, settled in
            if settled, LaunchOptions.hidesReaderChrome { showsChrome = false }
        }
        .overlay(alignment: .topTrailing) {
            // Con los controles a la vista, la barra de estado ocupa el borde y la cinta
            // tapaba la batería: ahí lo dice el ícono relleno del marcador.
            // En continuo no: ahí el marcador es el hilo y la cinta junto a su renglón.
            if currentBookmark != nil && !showsChrome && controller.isSettled && flow != .scrolled {
                BookmarkRibbon()
                    .padding(.trailing, Theme.Space.gutter)
                    // Mantener el dedo sobre la cinta de la esquina la quita, con «Deshacer» (PA1).
                    .contentShape(Rectangle())
                    .onLongPressGesture { if let mark = currentBookmark { removeBookmark(mark) } }
                    .ignoresSafeArea(edges: .top)
                    .transition(Theme.Motion.slide(.move(edge: .top)))
                    .accessibilityHidden(true)
            }
        }
        // Ni botones ni números hasta que el libro sabe en qué página estás.
        .overlay {
            if controller.isSettled { chrome.transition(.opacity) }
        }
        .animation(Theme.Motion.standard, value: controller.isSettled)
    }

    /// La página con su barra de búsqueda, la tarjeta de la sesión y sus hojas.
    private var withOverlays: some View {
        page
        // Con «Aa» o las herramientas abiertas se ve la página como al leer: sin botones encima (ni otra
        // «Aa»); los círculos de cerrar y del marcador se asomaban tras la hoja (ronda 5, A18).
        // Al cerrarla, el pie con tu avance regresa: la tarjeta lo tapaba, no lo quitaba (Fernando, 9 dic 2026).
        .onChange(of: showsAppearance || tools != nil || showsGuide) { _, shown in
            if shown { withAnimation(Theme.Motion.standard) { showsChrome = false } }
            else if guideFloats { withAnimation(Theme.Motion.standard) { showsChrome = true } }
        }
        #if os(iOS)
        // Con el Duo abierto, sin la hora (L-3, 1 dic 2026): ahí no hay isla que reserve su lugar, y al salir
        // con los controles el libro se rearmaba 77 pt más abajo, con la página derecha a medias.
        .statusBarHidden(!showsChrome || window.fold != nil)
        #endif
        // Siempre un modo, nunca `nil`: con `nil` iOS deja puesto el último y el lector se
        // quedaba en claro (o en oscuro) aunque cambiara el sistema (UX-1b).
        .preferredColorScheme(palette.scheme)
        .environment(\.plainSurfaces, ink.plainSurfaces)
        // Índice, buscar y marcas: en un pliego, en la página derecha con el libro a la vista; abierto
        // y de pie, en la mitad de abajo con el libro arriba (D4-B). Buscar no: ahí el teclado tapaba la
        // mitad de abajo entera y no se veía ni un resultado (ronda 1); va en la de arriba y el teclado
        // abajo (`typing`, ronda 8, C3). En una ventana
        // baja sin pliegue (el Duo cerrado acostado), las tres junto al libro: Buscar iba en hoja completa
        // e Índice y Marcas en su página (ronda 6, A6).
        .sidePanel(item: panelTools, lowerHalf: true, beside: true, typing: tools == .search || (tools == nil && toolsTyping)) { part in
            ReaderToolsSheet(controller: controller, bookID: bookID, part: part)
        }
        .onChange(of: tools, initial: true) { _, now in if let now { toolsTyping = now == .search } }
        // En continuo, «Siguiente capítulo» se llena mientras jalas en la orilla.
        .overlay { if flow == .scrolled { ChapterPullHint(pull: controller.pull, paper: palette.background) } }
        // Al empezar a jalar se esconden los controles, como al leer: el aviso (CB-1) nunca queda encima de
        // la barra de abajo. Solo escucha cuándo empiezas, no cada milímetro.
        .onReceive(controller.pull.$dir.removeDuplicates()) { dir in
            if dir != 0, showsChrome { withAnimation(Theme.Motion.standard) { showsChrome = false } }
        }
        // Tras ir a un resultado: anterior y siguiente sin abrir otra vez la lista.
        .overlay(alignment: .bottom) {
            if let index = controller.searchIndex, !showsChrome, !showsSession, tools == nil,
               !controller.searchResults.isEmpty {
                let count = controller.searchResults.count
                SearchStepper(position: "\(index + 1) de \(count)", query: controller.searchedQuery,
                              canGoBack: index > 0, canGoForward: index < count - 1,
                              onBack: { controller.goToResult(index - 1) },
                              onForward: { controller.goToResult(index + 1) },
                              onList: { tools = .search },
                              onClose: { withAnimation(Theme.Motion.standard) { controller.clearSearch() } })
                    .padding(.horizontal, Theme.Reader.chromeInset)
                    .padding(.bottom, Theme.Reader.chromeInset)
                    .onToolsPage(toolsPage)
                    .transition(Theme.Motion.slide(.move(edge: .bottom).combined(with: .opacity)))
            }
        }
        .animation(Theme.Motion.sheet, value: controller.searchIndex == nil)
        .overlay(alignment: .bottom) {
            if showsSession, let session = controller.session {
                ZStack(alignment: .bottom) {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { showsSession = false }
                        .accessibilityHidden(true)
                    SessionCard(tracker: session, bookTitle: catalogTitle) { showsSession = false }
                        .onToolsPage(toolsPage)
                        // Entra donde estaba la tarjeta, creciendo apenas desde abajo; se va bajando.
                        .transition(Theme.Motion.slide(.asymmetric(
                            insertion: .opacity.combined(with: .scale(scale: Theme.Scale.pressed, anchor: .bottom))
                                .animation(Theme.Motion.sheet.delay(Theme.Motion.exitDuration)),
                            removal: .move(edge: .bottom).combined(with: .opacity))))
                }
            }
        }
        .animation(Theme.Motion.sheet, value: showsSession)
        // Con la guía puesta, tocar avanza el renglón; esto la quita. Arriba a la izquierda, donde
        // cierra todo lo del lector (el libro y la hendidura): antes iba abajo a la derecha y la
        // hendidura arriba a la izquierda. El texto ya empieza debajo (`Reader.pageMarginTop`).
        .overlay(alignment: .topLeading) {
            if controller.guiding && !showsChrome {
                CloseButton(label: "Terminar el renglón", style: .glass) {
                    withAnimation(Theme.Motion.standard) { controller.stopGuide() }
                }
                .padding(.horizontal, Theme.Reader.chromeInset)
                #if os(iOS)
                .padding(.top, chromeTop)
                #else
                .padding(.top, Theme.Space.s)
                #endif
                .transition(.opacity)
            }
        }
        .overlay {
            if slitting {
                SlitScreen(controller: controller, paper: palette.background, ink: palette.textColor, chromeTop: chromeTop,
                           opening: slitOpening) {
                    withAnimation(Theme.Motion.standard) { slitting = false }
                    slitOpening = nil
                }
                // El verde y los controles siguen al papel del libro, no al modo del iPhone: en papel
                // oscuro con el iPhone en claro, el verde hondo casi no se veía (8 dic 2026).
                .environment(\.colorScheme, palette.scheme)
                .transition(.opacity)
            }
        }
        .animation(Theme.Motion.standard, value: slitting)
        #if os(iOS)
        // Solo el botón de arriba cierra el libro: deslizar de la orilla pasa la hoja.
        .interactiveDismissDisabled()
        #endif
    }

    /// «Guiada» en la tarjeta (EN-1): el renglón o la hendidura, por frase o por palabra.
    private func guide(_ choice: GuideChoice) {
        withAnimation(Theme.Motion.standard) { showsChrome = false }
        switch choice {
        case .line:
            controller.startGuide()
        case .slit(let unit):
            controller.stopGuide()
            UserDefaults.standard.set(unit.rawValue, forKey: ReaderKeys.slitUnit)
            Task { await openSlit(unit: unit) }
        }
    }

    /// HR1: «Empezar» en la hoja. El renglón arranca ya; la hendidura espera a que toques la palabra
    /// donde quieres empezar (si ya habías elegido una, empieza ahí sin preguntar).
    private func start(_ mode: GuideMode) {
        guard case .slit(let unit) = mode.choice, !controller.hasSelection else { return guide(mode.choice) }
        // Nada encima de la página mientras eliges: «Esta sesión» se comía el primer toque (8 dic 2026).
        withAnimation(Theme.Motion.standard) { showsChrome = false; showsSession = false; pickingStart = unit }
        controller.pickSlitStart(true)
    }

    private func cancelPick() {
        controller.pickSlitStart(false)
        withAnimation(Theme.Motion.standard) { pickingStart = nil }
    }

    /// LR1 y AR2: trae el capítulo entero, busca dónde empezar (la palabra elegida o la primera oración
    /// completa de la página), marca esa oración en la página un momento y luego la tapa la hendidura.
    private func openSlit(unit: Slit.Unit) async {
        let opening = await controller.slitText()
        if let opening {
            let chunks = Slit.chunks(opening.text, unit: unit, markers: opening.markers)
            let start = Slit.startIndex(atOffset: opening.start, in: chunks, selection: opening.chosen)
            let sentence = Slit.sentence(at: start, in: chunks)
            if let first = sentence.first, let last = sentence.last.map({ chunks[$0] }) {
                controller.slitMark(from: chunks[first].offset, to: last.endOffset)
                try? await Task.sleep(for: Theme.Reader.slitMarkHold)
            }
        }
        slitOpening = opening
        slitting = true
    }
}

extension ReaderView {
    /// Lo último del cuerpo del lector: subrayados, selección, notas y avisos.
    fileprivate func tail(_ content: some View) -> some View {
        content
        // «Aa»: en un pliego, en la página derecha; abierto y de pie, en la mitad de abajo. El libro
        // cambia a la vista mientras eliges.
        // En la página, el papel del tema que lees (Noche, Negro), como la hoja: antes quedaba el de la app.
        // En el iPhone, tarjeta en lugar del pie (que regresa al cerrarla); en el Duo abierto, en su mitad.
        .sidePanel(isPresented: Binding(get: { showsGuide && !guideFloats }, set: { showsGuide = $0 }), lowerHalf: true) {
            GuideSheet(onStart: { start($0) })
        }
        .overlay(alignment: .bottom) {
            if pickingStart != nil {
                PickStartHint(onCancel: cancelPick)
                    .transition(Theme.Motion.slide(.move(edge: .bottom).combined(with: .opacity)))
            }
        }
        .sidePanel(isPresented: $showsAppearance, lowerHalf: true,
                   paper: PanelPaper(readingCard: true, color: palette.background, scheme: palette.scheme)) {
            ReaderAppearanceSheet(spreadOnly: ReaderFlow.spreadOnly(in: window))
        }
        .overlay(alignment: .bottom) {
            if showsEnd, let bookID {
                ZStack(alignment: .bottom) {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { showsEnd = false }
                        .accessibilityHidden(true)
                    EndOfBookCard(
                        title: catalogTitle,
                        rating: Binding(
                            get: { library.book(id: bookID)?.rating },
                            set: { rating in
                                guard var book = library.book(id: bookID) else { return }
                                book.rating = rating
                                _ = try? library.update(book)
                            }),
                        closeBook: { showsEnd = false; dismiss() },
                        stay: { showsEnd = false })
                        .onToolsPage(toolsPage)
                        .transition(Theme.Motion.slide(.move(edge: .bottom).combined(with: .opacity)))
                }
            }
        }
        .animation(Theme.Motion.standard, value: showsEnd)
        .sensoryFeedback(.success, trigger: showsEnd) { _, shown in shown }
        // Llegar a la última página es terminar el libro: queda leído solo, sin botón.
        .onChange(of: controller.reachedEnd) { _, atEnd in
            guard atEnd, let bookID, var book = library.book(id: bookID), book.readingStatus != .finished else { return }
            book.readingStatus = .finished
            _ = try? library.update(book)
            showsChrome = false
            showsEnd = true
        }
        .overlay(alignment: .bottom) {
            if let annotation = controller.tappedAnnotation {
                ZStack(alignment: .bottom) {
                    // Tocar fuera cierra la tarjeta.
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { controller.tappedHighlight = nil }
                        .accessibilityHidden(true)
                    HighlightCard(annotation: annotation) { action in
                        act(on: annotation, action)
                    }
                    .onToolsPage(toolsPage)
                    .transition(Theme.Motion.slide(.move(edge: .bottom).combined(with: .opacity)))
                }
            }
        }
        .overlay(alignment: .bottom) {
            if controller.hasSelection && controller.tappedAnnotation == nil {
                SelectionBar { action in
                    switch action {
                    case .underline: controller.highlightSelection()
                    case .lookUp: controller.lookUpSelection()
                    case .note: controller.highlightSelection(withNote: true)
                    case .toNote: controller.highlightSelection(toNote: true)
                    case .copy: controller.copySelection()
                    case .bookmark: bookmarkSelection()
                    }
                }
                .onToolsPage(toolsPage)
                .transition(Theme.Motion.slide(.move(edge: .bottom).combined(with: .opacity)))
            }
        }
        .overlay(alignment: .bottom) {
            if let term = controller.lookup {
                ZStack(alignment: .bottom) {
                    // Tocar fuera cierra la tarjeta, como la del subrayado.
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { controller.lookup = nil }
                        .accessibilityHidden(true)
                    LookupCard(term: term, bookLanguage: controller.language) { controller.lookup = nil }
                        .id(term)
                        // En un pliego, en la página de las herramientas: acostado cruzaba el pliegue.
                        .onToolsPage(toolsPage)
                        .transition(Theme.Motion.slide(.move(edge: .bottom).combined(with: .opacity)))
                }
            }
        }
        .animation(Theme.Motion.standard, value: controller.lookup)
        .onChange(of: controller.lookup) { _, term in
            if term != nil { showsChrome = false }
        }
        .animation(Theme.Motion.standard, value: controller.hasSelection)
        .sensoryFeedback(.selection, trigger: controller.hasSelection)
        .onChange(of: controller.hasSelection) { _, selecting in
            if selecting { showsChrome = false }
        }
        .animation(Theme.Motion.standard, value: controller.tappedHighlight)
        // La tarjeta del subrayado va sola: sin los controles encima.
        .onChange(of: controller.tappedHighlight) { _, cfi in
            if cfi != nil { showsChrome = false }
        }
    }

    /// Notas, avisos y errores.
    fileprivate func alerts(_ content: some View) -> some View {
        content
        .sidePanel(item: $controller.noteLinkTarget, typing: true) { annotation in
            NoteLinkSheet(annotation: annotation, bookTitle: catalogTitle) { saved in
                controller.notice = "Quedó en «\(saved.title.isolated)»."
            }
        }
        .onChange(of: controller.noteTarget?.id, initial: true) { _, _ in
            passageEditor = controller.noteTarget
        }
        .onChange(of: passageEditor?.id) { previous, current in
            if current == nil, previous == controller.noteTarget?.id { controller.noteTarget = nil }
        }
        .pageAlert("Tu nota sobre el pasaje", item: $passageEditor) { target in
            TextField("Escribe tu nota", text: $controller.noteDraft)
            Button("Guardar la nota") { controller.saveNote(for: target) }
            Button("Descartar la nota", role: .cancel) { controller.noteDraft = "" }
        } message: { target in
            Text("«\(target.quote.isolated)»")
        }
        .errorAlert("No pude guardar la nota", message: $controller.noteError, back: "Seguir editando") {
            controller.resumeNote()
        }
        .errorAlert("No pude abrir el libro", message: $controller.errorMessage, back: "Volver a la biblioteca",
                    retry: controller.canRetry ? ReaderOpening.retry : nil, onRetry: { controller.retryOpen() },
                    onBack: { dismiss() })
        .errorAlert("No pude guardar el subrayado", message: $controller.saveError, back: "Seguir leyendo")
        // Con los controles a la vista, arriba de la barra de abajo: nunca la tapa.
        .undoNotice($removedBookmark, lasts: Theme.Motion.readingUndoWindow, symbol: "bookmark.slash", lift: noticeLift,
                    text: { _ in "Quité el marcador." }) { library.restoreBookmark($0) }
        .undoNotice($controller.removedHighlight, lasts: Theme.Motion.readingUndoWindow, symbol: "highlighter", lift: noticeLift,
                    text: { _ in "Quité el subrayado." }) { controller.undoRemove($0) }
        .oneNoticeAtATime($removedBookmark, $controller.removedHighlight)
        .noticeAlert("Llevé el pasaje a tu nota", message: $controller.notice, back: "Seguir leyendo")
    }

    /// Dónde está ahora el archivo de este libro en la biblioteca (nil si no es de la biblioteca).
    private var currentFile: URL? {
        bookID.flatMap { library.book(id: $0) }.flatMap { library.readingURL(for: $0) }
    }

    /// Al abrir y cuando cambia la letra, el tema o el modo: se lo dice al libro.
    fileprivate func lifecycle(_ content: some View) -> some View {
        content
        .onAppear {
            SystemAppearance.shared.start()
            applyStyle()
            // Sin capturar la vista: el controlador no debe retenerse a sí mismo.
            let chrome = $showsChrome
            let reader = controller
            reader.onSlitPick = {
                guard let unit = pickingStart else { return }
                withAnimation(Theme.Motion.standard) { pickingStart = nil }
                guide(.slit(unit))
            }
            reader.onTap = { [weak reader] x in
                // Con la guía del renglón: tocar avanza; en la orilla izquierda, regresa.
                if reader?.guiding == true {
                    reader?.stepGuide(forward: x >= Theme.Reader.edgeZone)
                    return
                }
                // En continuo, como en Libros de Apple, tocar solo muestra u oculta los controles.
                if reader?.scrolls == true {
                    withAnimation(Theme.Motion.standard) { chrome.wrappedValue.toggle() }
                } else if x < Theme.Reader.edgeZone {
                    reader?.previous()
                } else if x > Theme.Reader.nextZone {
                    reader?.next()
                } else {
                    withAnimation(Theme.Motion.standard) { chrome.wrappedValue.toggle() }
                }
            }
            controller.annotations = annotations
            if let bookID {
                let library = library
                controller.onPositionSettled = { location in
                    library.savePosition(
                        .init(cfi: location.cfi, fraction: location.fraction, excerpt: location.excerpt),
                        for: bookID)
                }
            }
            let saved = bookID.flatMap { library.position(for: $0) }
            let resume = startCFI ?? saved?.cfi
            // Solo el avance (de un libro que se juntó con este): se abre a esa altura.
            let resumeFraction = resume == nil ? saved?.fraction : nil
            // En iCloud Drive el libro puede no estar en el dispositivo: primero se baja.
            opening = Task { @MainActor in
                // Mientras bajaba, el libro pudo cambiar de carpeta (lo ordenaste o lo identificaste):
                // se abre el de ahora, no la ruta de antes de esperar (auditoría 9, B1).
                var file = currentFile ?? bookFile
                // AL1: mientras baja, dice cuánto pesa (un cómic de 300 MB tarda; que no parezca trabado).
                defer { download.finish() }
                guard await download.prepare(file) else { return }
                for _ in 0..<Theme.Reader.followAttempts {
                    guard await CloudFiles.ensureDownloaded(file) else {
                        controller.errorMessage = "No pude bajar el libro de iCloud. Revisa tu conexión y vuelve a abrirlo desde la biblioteca."
                        return
                    }
                    let now = currentFile ?? bookFile
                    if now == file { break }
                    file = now
                }
                // Ya bajado, si no acomoda la primera página el controlador lo dice y ofrece
                // «Intentar de nuevo» (su vigilante, `Theme.Reader.openWait`).
                controller.open(bookFile: file, bookID: bookID, lastCFI: resume, fraction: resumeFraction)
            }
        }
        // El libro que lees sigue abierto aunque cambie de carpeta (auditoría 8, A1): lo identificas,
        // cambias su autor, ordenas o mueves el Gabinete. Su contenido ya está cargado y la página se
        // guarda por su ID; si el lector vuelve a pedir el archivo, se lo doy de su carpeta nueva.
        .onChange(of: currentFile) { _, file in
            if let file { controller.follow(bookFile: file) }
        }
        #if DEBUG
        // Capturas: `-screenshot.demo errorAlert` enseña el aviso de error para revisarlo en claro, oscuro y letra grande.
        .task {
            guard LaunchOptions.demo == "errorAlert" else { return }
            try? await Task.sleep(for: .seconds(4))
            controller.errorMessage = ReaderOpening.message(for: nil, fileExists: false)
        }
        #endif
        // Capturas automáticas: el índice o una búsqueda, ya con el libro abierto.
        .onChange(of: controller.contents) { _, contents in
            guard tools == nil, !contents.isEmpty else { return }
            switch LaunchOptions.screen {
            case "contents": tools = .contents
            case "marks": tools = .highlights
            case "appearance": showsAppearance = true
            // `-screenshot.screen slitWord` o `slitPhrase`: la lectura rápida ya abierta, en pausa.
            case "slitWord": Task { await openSlit(unit: .word) }
            case "slitPhrase": Task { await openSlit(unit: .phrase) }
            case "booksearch":
                controller.search(UserDefaults.standard.string(forKey: "screenshot.query") ?? "Mancha")
                tools = .search
            default: break
            }
            #if DEBUG
            runDemo()
            #endif
            runBench()
        }
        .onChange(of: bookmarkCFIs, initial: true) { _, cfis in controller.setBookmarks(cfis) }
        // En continuo la cinta se arrastra a otro renglón: al soltar se guarda ahí, con un toque ligero.
        .onAppear {
            controller.onBookmarkMoved = { from, to, excerpt in moveBookmark(from: from, to: to, excerpt: excerpt) }
            // Mantener el dedo sobre una cinta sin moverla la quita, con «Deshacer» (QT1).
            controller.onBookmarkLongPressed = { cfi in
                guard let bookID, let mark = library.bookmarks(for: bookID).first(where: { $0.cfi == cfi }) else { return }
                removeBookmark(mark)
            }
        }
    }

    /// Marcadores y estilo, aparte de `lifecycle`: en una sola cadena el Xcode de GitHub no alcanzaba a
    /// revisarla a tiempo y la compilación fallaba (8 dic 2026).
    fileprivate func marksAndStyle(_ content: some View) -> some View {
        content
        .sensoryFeedback(.impact(weight: .light), trigger: bookmarkMoves)
        .sensoryFeedback(.impact(weight: .medium), trigger: bookmarkRemovals)
        .accessibilityAction(named: "Quitar marcador") { if let mark = currentBookmark { removeBookmark(mark) } }
        .accessibilityAction(named: "Subir el marcador") { nudgeBookmark(by: -1) }
        .accessibilityAction(named: "Bajar el marcador") { nudgeBookmark(by: 1) }
        // Con VoiceOver se llega a cualquier marcador: ir a él lo deja a la vista y las acciones de arriba
        // lo quitan o lo mueven (antes solo servían con el que ya estaba en pantalla).
        .accessibilityAction(named: "Ir al marcador siguiente") { goToBookmark(forward: true) }
        .accessibilityAction(named: "Ir al marcador anterior") { goToBookmark(forward: false) }
        .onChange(of: palette) { _, _ in applyStyle() }
        .onChange(of: font) { _, _ in applyStyle() }
        .onChange(of: scale) { _, _ in applyStyle() }
        .onChange(of: dynamicTypeSize) { _, _ in applyStyle() }
        .onChange(of: flow) { _, _ in
            controller.stopGuide()
            applyStyle()
        }
        .onChange(of: turnStyle) { _, _ in applyStyle() }
        .onChange(of: lineSpacing) { _, _ in applyStyle() }
        .onChange(of: justifyMode) { _, _ in applyStyle() }
        .onChange(of: textWidth) { _, _ in applyStyle() }
        .onChange(of: bookDesign) { _, _ in applyStyle() }
        .onChange(of: inkOn) { _, _ in applyStyle() }
        // Otra forma de ventana (abrir o cerrar el Duo, girar): el pliego se rehace.
        // El aire de los lados es el de ahora: el libro guardaba lo más que había ocupado la franja de
        // la hora, y con el Duo cerrado se quedaba con 76 pt de una franja que ya no está (ronda 4, A10:
        // una columna de 250 de 466 pt). El libro apaga la columna de iOS (`bookBars()`) y, abierto, la hora (L-3).
        .onChange(of: window) { _, _ in applyStyle() }
        .onChange(of: clockRow) { _, _ in applyStyle() }
    }

    /// Controles de vidrio al tocar el centro (los dos estilos). Sin controles,
    /// el Editorial deja a la vista el capítulo y el porcentaje en pequeño.
    @ViewBuilder
    private var chrome: some View {
        ZStack {
            // En continuo el texto corre hasta la orilla de abajo: el pie y su fundido tapaban dos renglones
            // todo el tiempo. Ahí salen solo al tocar, con los controles, que ya dicen dónde vas (decisión L-2,
            // 1 dic 2026, como Libros de Apple en desplazamiento).
            if !showsChrome && flow != .scrolled && !controller.hasSelection && !showsEnd {
                ReadingFolio(title: title, location: controller.folioLocation, footerText: footerText, footerShorter: footerShorter,
                             color: palette.textColor,
                             paper: nil,
                             pagePaper: palette.background,
                             options: footerOptions, footer: $footer, footerPage: folioPage) { EmptyView() }
                .transition(.opacity)
            }
            VStack(spacing: 0) {
                // A medio abrir sobre la mesa, cerrar y el marcador van con lo demás en la mitad de abajo,
                // la que se toca; arriba solo se lee (R2-D4-B, ronda 4, C4).
                if showsChrome && !window.tabletop {
                    TopControls(clockRow: clockRow, tools: window.readerToolsAbove ? BookTools(
                        onSearch: { tools = .search }, onAppearance: { showsAppearance = true },
                        onGuideSheet: { withAnimation(Theme.Motion.sheet) { showsGuide = true } }) : nil,
                        bookmarked: currentBookmark != nil, onBookmark: toggleBookmark, onClose: { dismiss() })
                        #if os(iOS)
                        .padding(.top, chromeTop)
                        #else
                        // En la Mac, debajo de la barra de la ventana, no junto a sus botones.
                        .padding(.top, Theme.Space.s)
                        #endif
                        // En continuo el texto corre bajo los botones: detrás va la misma
                        // franja de papel que usa el capítulo al leer, y se desvanece.
                        .background(alignment: .top) {
                            if flow == .scrolled {
                                VStack(spacing: 0) {
                                    palette.background
                                    paperFade(palette.background, toward: .bottom)
                                }
                                .padding(.bottom, -Theme.Reader.folioFade)
                                .ignoresSafeArea(edges: .top)
                                .allowsHitTesting(false)
                            }
                        }
                        .offset(y: clockRow ? -Theme.Reader.clockLift : 0)
                        .transition(.opacity)
                }
                Spacer(minLength: 0)
                if showsChrome && window.tabletop {
                    TopControls(bookmarked: currentBookmark != nil, onBookmark: toggleBookmark, onClose: { dismiss() })
                        .padding(.bottom, Theme.Space.s)
                        .transition(.opacity)
                }
                if showsGuide && guideFloats {
                    FloatingCard(close: { withAnimation(Theme.Motion.sheet) { showsGuide = false } }) {
                        GuideSheet(onStart: { start($0) }, floating: true)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Theme.Space.s)
                    .padding(.bottom, Theme.Space.s)
                    .transition(Theme.Motion.slide(.move(edge: .bottom).combined(with: .opacity)))
                }
                if searchFloats {
                    FloatingCard(close: closeSearchCard) {
                        BookSearchCard(controller: controller, bookID: bookID,
                                       height: window.size.height * Theme.Reader.searchCardShare,
                                       typingHeight: window.size.height * Theme.Reader.searchCardTypingShare,
                                       close: closeSearchCard,
                                       onTyping: { searchTyping = $0 })
                    }
                    .padding(.horizontal, Theme.Space.s)
                    // Con el teclado, pegada a él: un margen dejaba asomar un renglón cortado del libro.
                    .padding(.bottom, searchTyping ? 0 : Theme.Space.s)
                    .transition(Theme.Motion.slide(.move(edge: .bottom).combined(with: .opacity)))
                }
                if showsChrome && !cardCoversFooter {
                    BottomPanel(title: title, location: controller.location,
                                toolsAbove: window.readerToolsAbove,
                                compact: window.readerToolsAbove || (window.isShort || (dynamicTypeSize.isAccessibilitySize && window.size.height < Theme.Window.roomyHeight)) && !Duo.footerCard,
                                session: showsCounter ? controller.session : nil,
                                onSession: openSession,
                                onContents: { tools = .contents },
                                onSearch: { tools = .search },
                                onAppearance: { showsAppearance = true },
                                onGuideSheet: { withAnimation(Theme.Motion.sheet) { showsGuide = true } },
                                marks: bookmarkFractions,
                                onSeek: { controller.goTo(fraction: $0) },
                                onReturn: { origin in
                                    if let cfi = origin.cfi { controller.goTo(target: cfi) } else { controller.goTo(fraction: origin.fraction) }
                                })
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { bottomPanelHeight = $0 }
                        // Sube al aparecer; al irse se desvanece rápido en su lugar: así, al
                        // volverse «Esta sesión», nunca se leen las dos tarjetas encimadas.
                        .onToolsPage(toolsPage)
                        .transition(Theme.Motion.slide(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity),
                                                removal: .opacity.animation(Theme.Motion.exit))))
                }
            }
        }
    }

    /// La lectura guiada sube como tarjeta en lugar del pie (que regresa al cerrarla): en el
    /// iPhone y en todo lo que no sea un pliego (9 dic 2026).
    private var guideFloats: Bool { window.fold == nil && !window.tabletop }

    /// BU-A (Fernando, 9 dic 2026): buscar sube como media tarjeta en lugar del pie, con el libro arriba; tocar un
    /// resultado lleva ahí y la tarjeta se queda. Índice y Marcas siguen en su hoja; en un pliego, todo en su página.
    /// Lo que abre en hoja o en su página: todo menos buscar cuando sube como tarjeta.
    private var panelTools: Binding<ReaderToolsSheet.Part?> {
        Binding(get: { searchFloats ? nil : tools }, set: { tools = $0 })
    }

    private func closeSearchCard() { withAnimation(Theme.Motion.sheet) { tools = nil } }

    private var searchFloats: Bool { guideFloats && !window.isShort && tools == .search }

    /// Búsqueda, «Aa» y lectura guiada suben en lugar del pie, no encima de él: mientras están abiertas el pie
    /// se va, y al cerrarlas regresa (Fernando, 9 dic 2026: «que no sea como la lectura rápida… apilada»). En un
    /// pliego van en su propia página y el pie se queda.
    private var cardCoversFooter: Bool { guideFloats && (showsGuide || showsAppearance || tools != nil) }

    /// Dónde va el pie del libro en un pliego: bajo la página del texto (una sola) o bajo la de la
    /// derecha (dos), nunca al centro, sobre el pliegue.
    private var folioPage: ToolsPage? {
        if textPageOnly != nil {
            return Duo.marginOnLeft ? ToolsPage(.trailing, in: window) : ToolsPage(.leading, in: window)
        }
        return toolsPage
    }

    /// Lo que diría el pie con cada opción: el dato grande y su leyenda
    /// («9 min» · «para terminar el capítulo»). `nil` si aún no hay con qué calcularlo.
    private func footerParts(_ kind: ReaderFooter) -> (value: String, caption: String)? {
        let fraction = controller.folioLocation?.fraction ?? 0
        switch kind {
        case .chapterTime:
            guard let words = controller.folioLocation?.chapterWordsLeft else { return nil }
            let perMinute = sessions.usualWordsPerMinute ?? SessionStore.defaultWordsPerMinute
            let seconds = Double(words) / perMinute * 60
            return (seconds < 60 ? "Menos de 1 min" : ReadingFormat.duration(seconds), "para terminar el capítulo")
        case .bookTime:
            // Con tus sesiones en este libro, a tu ritmo en él; mientras no hay, por su largo.
            let estimate = controller.folioLocation?.bookWordsLeft.map { words in
                Double(words) / (sessions.usualWordsPerMinute ?? SessionStore.defaultWordsPerMinute) * 60
            }
            guard let seconds = bookID.flatMap({ sessions.remaining(forBook: $0, progress: fraction) }) ?? estimate
            else { return nil }
            return (seconds < 60 ? "Menos de 1 min" : ReadingFormat.duration(seconds), "para terminar el libro")
        case .page:
            guard let page = controller.folioLocation?.page, let count = controller.folioLocation?.pageCount, count > 0 else { return nil }
            return ("Página \(page)", "de \(count)")
        case .percent:
            return (fraction.percentText, "del libro")
        }
    }

    /// Las opciones del pie, cada una con lo que diría ahora mismo.
    private var footerOptions: [FooterOption] {
        ReaderFooter.allCases.map { kind in
            guard let parts = footerParts(kind) else {
                return FooterOption(kind: kind, text: "Calculando…", available: false)
            }
            // En la muestra, la versión corta del pie: cabe entera en medio panel.
            let short = parts.caption.replacingOccurrences(of: "para terminar", with: "para")
            return FooterOption(kind: kind, text: kind == .percent ? parts.value : "\(parts.value) \(short)",
                                available: true)
        }
    }

    /// El pie más corto cuando el entero no cabe (con la letra más grande se cortaba en
    /// «3 min para termin…»): primero «3 min para el capítulo», luego solo «3 min».
    private var footerShorter: [String] {
        guard footer != .percent, let parts = footerParts(footer) else { return [] }
        return ["\(parts.value) \(parts.caption.replacingOccurrences(of: "para terminar", with: "para"))", parts.value]
    }

    /// El pie según lo que elegiste; si no hay con qué calcularlo, el porcentaje.
    private var footerText: String {
        if footer == .percent { return (controller.folioLocation?.fraction ?? 0).percentText }
        guard let parts = footerParts(footer) else { return (controller.folioLocation?.fraction ?? 0).percentText }
        return "\(parts.value) \(parts.caption)"
    }

    /// El marcador de la página que se ve, si tiene: el que reader.js ve dentro
    /// de la página, o el recién puesto mientras reader.js contesta.
    private var currentBookmark: Bookmark? {
        guard let bookID, let location = controller.location else { return nil }
        return library.bookmarks(for: bookID).first {
            controller.bookmarksOnPage.contains($0.cfi) || $0.cfi == location.cfi
        }
    }

    /// Los CFI de los marcadores del libro, para mandarlos a reader.js.
    private var bookmarkCFIs: [String] {
        bookID.map { library.bookmarks(for: $0).map(\.cfi).filter { Bookmark.approximateFraction($0) == nil } } ?? []
    }

    /// Guarda en su renglón nuevo el marcador que se arrastró (o se movió con VoiceOver).
    private func moveBookmark(from: String, to: String, excerpt: String?) {
        guard let bookID, var mark = library.bookmarks(for: bookID).first(where: { $0.cfi == from }) else { return }
        mark.cfi = to
        mark.excerpt = excerpt ?? mark.excerpt
        library.addBookmark(mark)
        bookmarkMoves += 1
    }

    /// Con VoiceOver, en continuo: el marcador a la vista sube o baja un renglón.
    private func goToBookmark(forward: Bool) {
        guard let bookID, let here = controller.location?.fraction else { return }
        let marks = library.bookmarks(for: bookID).filter { $0.id != currentBookmark?.id }
        guard let mark = Bookmark.next(after: here, in: marks, forward: forward) else { return }
        controller.goTo(target: mark.cfi)
    }

    private func nudgeBookmark(by lines: Int) {
        guard flow == .scrolled, let mark = currentBookmark else { return }
        controller.nudgeBookmark(mark.cfi, by: lines)
    }

    /// Quita un marcador y deja «Deshacer» unos segundos: vuelve el mismo, en su renglón.
    private func removeBookmark(_ mark: Bookmark) {
        library.removeBookmark(id: mark.id)
        bookmarkRemovals += 1
        withAnimation(Theme.Motion.standard) { removedBookmark = mark }
    }

    /// «Marcar aquí» en la barra de selección: el marcador va al renglón donde empieza lo seleccionado.
    /// En páginas marca la hoja, como la cinta de arriba.
    private func bookmarkSelection() {
        guard let bookID, let location = controller.location else { return }
        guard flow == .scrolled else {
            controller.clearSelection()
            if currentBookmark == nil { toggleBookmark() }
            return
        }
        controller.selectionLine { cfi, excerpt in
            guard !library.bookmarks(for: bookID).contains(where: { $0.cfi == cfi }) else { return }
            library.addBookmark(Bookmark(bookID: bookID, cfi: cfi, fraction: location.fraction, excerpt: excerpt ?? location.excerpt))
        }
    }

    /// Dónde están los marcadores del libro (0 a 1), para sus rayitas en la barra de avance (BA1).
    private var bookmarkFractions: [Double] {
        bookID.map { library.bookmarks(for: $0).map(\.fraction) } ?? []
    }

    /// El botón de arriba: en continuo suma un marcador en el renglón que lees; si ya hay uno a la
    /// vista, lo quita (con «Deshacer»). Así caben muchos en un libro (MC1, 8 dic 2026).
    private func toggleBookmark() {
        guard let bookID, let location = controller.location else { return }
        if let mark = currentBookmark {
            removeBookmark(mark)
        } else if flow == .scrolled {
            // En continuo se marca el renglón que lees arriba: ahí cuelgan el hilo y la cinta.
            controller.readingLine { cfi, excerpt in
                library.addBookmark(Bookmark(bookID: bookID, cfi: cfi, fraction: location.fraction,
                                             excerpt: excerpt ?? location.excerpt))
            }
        } else if let cfi = location.cfi {
            library.addBookmark(Bookmark(bookID: bookID, cfi: cfi, fraction: location.fraction, excerpt: location.excerpt))
        }
    }

    private func act(on annotation: Annotation, _ action: HighlightCard.Action) {
        controller.tappedHighlight = nil
        guard let cfi = annotation.cfi else { return }
        switch action {
        case .note:
            controller.noteDraft = annotation.note ?? ""
            controller.noteTarget = annotation
        case .toNote:
            controller.sendToNote(cfi: cfi)
        case .copy:
            #if os(iOS)
            UIPasteboard.general.string = annotation.quote
            #else
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(annotation.quote, forType: .string)
            #endif
        case .delete:
            controller.removeHighlight(cfi: cfi)
        case .close:
            break
        }
    }

    /// La prueba de velocidad (`scripts/rendimiento`, `-screenshot.demo bench`): espera a que el libro
    /// se acomode y pasa 20 páginas, una cada `Theme.Reader.benchStep`. También en Release, para
    /// medir la app como la usas.
    private func runBench() {
        guard !demoStarted, LaunchOptions.demo == "bench" else { return }
        demoStarted = true
        Task { @MainActor in
            while !controller.isSettled { try? await Task.sleep(for: Theme.Reader.benchStep) }
            for index in 0..<Theme.Reader.benchTurns {
                index % 5 == 4 ? controller.previous() : controller.next()
                try? await Task.sleep(for: Theme.Reader.benchStep)
            }
        }
    }

    #if DEBUG
    /// Para revisar animaciones en video (`-screenshot.demo turns|flow|aa|guide|slit|slitWord|contents|lookup|selection`): pasa
    /// páginas o cambia de modo solo, sin tocar la pantalla. Solo en Debug.
    private func runDemo() {
        guard !demoStarted, let demo = LaunchOptions.demo else { return }
        demoStarted = true
        Task { @MainActor in
            // Que el libro termine de pintarse antes de empezar.
            try? await Task.sleep(for: .seconds(6))
            switch demo {
            case "turns":
                for forward in [true, true, true, false, true, false] {
                    forward ? controller.next() : controller.previous()
                    try? await Task.sleep(for: .seconds(1.5))
                }
            case "screens":
                // Baja dos pantallas sin guardar la posición: en continuo, el pie y la marca
                // «—— N ——» deben decir el mismo número.
                controller.demoScreenDown(Double(UserDefaults.standard.string(forKey: "screenshot.query") ?? "") ?? 0.6)
            case "pull", "pullFull":
                // CB-1: el paso de capítulo a medio jalar (o lleno), para revisarlo en cada pantalla.
                controller.pull.title = "Capítulo 4. El viaje al norte"
                controller.pull.dir = 1
                controller.pull.progress = demo == "pull" ? 0.6 : 1
            case "aa":
                showsAppearance = true
            case "guide":
                // El renglón: se pone y baja tres renglones.
                guide(.line)
                for _ in 0..<3 {
                    try? await Task.sleep(for: .seconds(1.2))
                    controller.stepGuide(forward: true)
                }
            case "slit", "slitWord":
                guide(.slit(demo == "slit" ? .phrase : .word))
            case "contents":
                tools = .contents
            case "selection":
                // La barra de selección, sin tener que elegir texto con el dedo.
                controller.hasSelection = true
            case "lookup":
                // «Consultar» con la palabra de `-screenshot.query` (por omisión, «agency»).
                controller.lookup = UserDefaults.standard.string(forKey: "screenshot.query") ?? "agency"
            case "bookmark":
                // Marca el renglón de arriba (en continuo, hilo y cinta) y lo deja a la vista.
                if currentBookmark == nil { toggleBookmark() }
            case "bookmarkOff":
                // Con el marcador ya puesto: lo quita a los tres segundos (para ver cómo se recoge).
                while !controller.isSettled { try? await Task.sleep(for: .seconds(0.5)) }
                try? await Task.sleep(for: .seconds(3))
                if currentBookmark != nil { toggleBookmark() }
            case "stepper":
                // Busca, va al cuarto resultado (barrita en la página) y luego abre Buscar vacío (recientes).
                withAnimation(Theme.Motion.standard) { showsChrome = false }
                controller.search(UserDefaults.standard.string(forKey: "screenshot.query") ?? "imperio")
                try? await Task.sleep(for: .seconds(8))
                controller.goToResult(UserDefaults.standard.integer(forKey: "screenshot.result"))
                try? await Task.sleep(for: .seconds(6))
                controller.clearSearch()
                tools = .search
            case "session":
                withAnimation(Theme.Motion.standard) { showsChrome = true }
                try? await Task.sleep(for: .seconds(1.5))
                openSession()
                try? await Task.sleep(for: .seconds(2))
                showsSession = false
            case "flow":
                showsAppearance = true
                for _ in 0..<4 {
                    try? await Task.sleep(for: .seconds(2.5))
                    chosenFlow = chosenFlow == .paged ? .scrolled : .paged
                }
            default: break
            }
        }
    }
    #endif

    /// Lo que la letra del libro crece con la de iOS en esta ventana: en una página baja, con tope, así el
    /// libro sigue teniendo renglones que leer (ronda 6, B3). La misma cuenta decide si se justifica.
    private var systemScale: Double {
        window.tabletop || window.isShort ? min(Self.systemTextScale, Theme.Reader.shortTextScale) : Self.systemTextScale
    }

    /// Cuánto agranda iOS el texto normal (1 con el tamaño de siempre).
    private static var systemTextScale: Double {
        #if os(iOS)
        let base = Theme.Reader.textBase
        return UIFontMetrics(forTextStyle: .body).scaledValue(for: base) / base
        #else
        1
        #endif
    }

    /// La tarjeta de abajo se vuelve «Esta sesión»: una se desvanece en su lugar y,
    /// ya ida, la otra crece apenas desde abajo.
    private func openSession() {
        guard pickingStart == nil else { return }
        withAnimation(Theme.Motion.sheet) { showsChrome = false; showsSession = true }
    }

    private func applyStyle() {
        #if os(iOS)
        controller.pageBox = pageBox
        #endif
        controller.setColors(text: palette.text, link: palette.link)
        // Con la letra de accesibilidad, a la izquierda: justificado dejaba huecos enormes entre
        // palabras en un renglón de tres o cuatro (auditoría 8). Y en una columna angosta, también
        // (el Duo cerrado de pie, ronda 3, A16).
        controller.setFont(family: font.css, scale: scale * systemScale,
                           justify: justifyMode.justifies(wideColumn: justifies, largeText: dynamicTypeSize.isAccessibilitySize),
                           lineHeight: lineSpacing.lineHeight,
                           measureShare: ReaderTextWidth.isShown(wideLayout: wideLayout) ? textWidth.share : 1,
                           bookDesign: bookDesign, ink: ink.enabled)
        controller.setScrolled(flow == .scrolled)
        #if os(iOS)
        controller.pageBackground = UIColor(palette.background)
        // El modo tinta cambia la página al instante sin tocar lo que elegiste (ET1).
        controller.turnStyle = ink.turnIsInstant(chosenIsInstant: turnStyle == .none) ? .none : turnStyle
        #endif
    }

    /// Sobra ancho para elegir el ancho del renglón: la Mac y el Duo abierto (AN1).
    private var wideLayout: Bool {
        #if os(iOS)
        window.fold != nil
        #else
        true
        #endif
    }
}

extension WindowLayout {
    var readerToolsAbove: Bool {
        isShort && size.width > size.height && fold == nil && !tabletop
    }
}

private struct BookTools: View {
    let onSearch: () -> Void
    let onAppearance: () -> Void
    let onGuideSheet: () -> Void

    var body: some View {
        HStack(spacing: Theme.Space.s) {
            Button(action: onSearch) {
                Image(systemName: "magnifyingglass")
                    .roundInGlass()
            }
            .accessibilityLabel(SearchWording.inBook)
            Button(action: onAppearance) {
                Text("Aa").roundInGlass()
            }
            .accessibilityLabel("Apariencia")
            // Lectura guiada (EN-1): el renglón o la hendidura.
            // HR1: una hoja que explica y enseña cada modo, no un menú de nombres sueltos.
            // Unos lentes: con el renglón y su flecha se confundía con el índice (ronda 7, A10).
            Button(action: onGuideSheet) {
                Image(systemName: "eyeglasses").roundInGlass()
            }
            .accessibilityLabel("Lectura guiada")
        }
    }
}

private struct TopControls: View {
    var clockRow = false
    var tools: BookTools? = nil
    let bookmarked: Bool
    let onBookmark: () -> Void
    let onClose: () -> Void

    var body: some View {
        // En horizontal las herramientas dejan libre la barra de avance.
        HStack(spacing: clockRow ? Theme.Reader.clockGap : nil) {
            // En la Mac el libro se cierra con el botón rojo de su ventana (o ⌘W): la flecha
            // de iOS chocaba con los botones de la ventana.
            #if os(iOS)
            CloseButton(label: "Cerrar libro", style: .glass, mark: .down, action: onClose)
            #endif
            if !clockRow { Spacer() }
            if let tools { tools }
            Button {
                withAnimation(Theme.Motion.standard) { onBookmark() }
            } label: {
                BookmarkGlyph(on: bookmarked)
                    .glassCircle()
            }
            .accessibilityLabel(bookmarked ? "Quitar marcador" : "Añadir marcador")
            if clockRow { Spacer() }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, Theme.Reader.chromeInset)
    }
}

/// Lo que se elige en «Guiada».
enum GuideChoice {
    case line
    case slit(Slit.Unit)
}

/// Panel de abajo al tocar el centro: el capítulo (abre el índice), buscar y «Aa»,
/// la barra para saltar y la página con la sesión. No se sube: qué dice el pie se
/// elige tocando el pie mientras lees (26 nov 2026).
private struct BottomPanel: View {
    let title: String
    let location: ReaderController.Location?
    /// En una ventana baja (un iPhone acostado, el Duo cerrado acostado), un solo renglón: la
    /// tarjeta de tres tapaba un tercio de la página, y con la letra más grande, casi toda.
    var toolsAbove = false
    var compact = false
    let session: SessionTracker?
    let onSession: () -> Void
    let onContents: () -> Void
    let onSearch: () -> Void
    let onAppearance: () -> Void
    let onGuideSheet: () -> Void
    /// Dónde hay marcadores, para sus rayitas en la barra.
    let marks: [Double]
    let onSeek: (Double) -> Void
    let onReturn: (ReaderController.Location) -> Void
    @State private var dragValue: Double?
    /// Dónde estabas antes de saltar con la barra: un toque de más ya no te pierde.
    @State private var origin: ReaderController.Location?


    private var fraction: Double { dragValue ?? location?.fraction ?? 0 }

    /// La página a la que apunta la barra (la de ahora o la del arrastre).
    private var page: Int? {
        guard let count = location?.pageCount, count > 0 else { return nil }
        guard let dragValue else { return location?.page }
        return min(count, max(1, Int((dragValue * Double(count)).rounded(.up))))
    }

    private var position: String {
        guard let page, let count = location?.pageCount else { return fraction.percentText }
        return dragValue == nil ? "Pág. \(page) de \(count)" : "Pág. \(page) · \(fraction.percentText)"
    }

    /// La página en cifras, cuando «Pág. 1 de 300» no cabe junto a la barra.
    private var positionShort: String {
        guard let page, let count = location?.pageCount else { return fraction.percentText }
        return "\(page)/\(count)"
    }

    private func returnTitle(_ origin: ReaderController.Location) -> String {
        if let page = origin.page { return "Volver a la pág. \(page)" }
        return "Volver al \(origin.fraction.percentText)"
    }

    /// «1. Ulcinj, Albania…» → «Capítulo 1» encima y «Ulcinj, Albania…» como título; «PRIMERA PARTE Equipo…»
    /// → «Primera parte» encima (`ChapterHeading.split`).
    /// Si el capítulo no trae número, encima va el libro.
    private var heading: (eyebrow: String, title: String) {
        guard let chapter = location?.chapter, !ChapterHeading.repeatsTitle(chapter: chapter, title: title) else { return ("", title) }
        // «Capítulo 3» o «Primera parte»: una parte nunca se presenta como capítulo.
        if let split = ChapterHeading.split(chapter) { return (split.kicker, split.title) }
        return (title, chapter)
    }

    var body: some View {
        Group {
            if compact { slim } else { card }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.ink)
        // Vidrio a `chromeInset` de la orilla y lo de adentro a `Reader.panelInset` del vidrio, parejo
        // por los cuatro lados.
        .padding(.horizontal, Theme.Reader.panelInset)
        .padding(.vertical, compact ? 0 : Theme.Reader.panelInset)
        // Lo de adentro no se asoma fuera del vidrio mientras la tarjeta crece.
        .glassPanel(cornerRadius: Theme.Radius.panel, clipped: true)
        // Todo el panel es suyo: un toque en su aire no llega a la página de abajo
        // (que lo tomaría como «ocultar controles»).
        .contentShape(Rectangle())
        .onTapGesture {}
        // En una ventana ancha, del ancho de la columna del libro y centrada.
        .frame(maxWidth: Theme.Size.readingPanel)
        .dynamicTypeSize(...Theme.Letter.readerChromeLargest)
        .padding(.horizontal, Theme.Reader.chromeInset)
    }

    /// Un renglón: el capítulo, la barra, la página y las herramientas (`ReaderFooter` delgado).
    private var slim: some View {
        HStack(spacing: Theme.Space.l) {
            Button(action: onContents) {
                // El capítulo entero; si no cabe, lo que lo distingue («primero», «12»: sin «Capítulo», que
                // es igual en todos, ronda 5, C8); si ni eso, el dibujo del índice: nunca «Capítulo pr…»
                // (ronda 1) ni «C…», que no dice nada (ronda 4, A33).
                ViewThatFits(in: .horizontal) {
                    Text(heading.title).lineLimit(1)
                    Text(heading.title.droppingFirstWord).lineLimit(1)
                    Image(systemName: "list.bullet").font(.icon)
                }
                .font(.rowTitle)
                .frame(minHeight: Theme.Size.tapTarget)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Índice")
            .accessibilityValue(location?.chapter ?? title)
            .layoutPriority(1)
            // La barra siempre se puede arrastrar: con la letra más grande se quedaba en 40 pt junto a «Pág. 1
            // de 300»; antes de apretarla, la página dice solo sus cifras («1/300», ronda 7, A9).
            scrubber.frame(minWidth: Theme.Size.scrubberMin)
            ViewThatFits(in: .horizontal) {
                Text(position)
                Text(positionShort)
            }
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(Theme.ink.opacity(Theme.Emphasis.glass))
                .lineLimit(1)
                .layoutPriority(2)
            if !toolsAbove { tools }
        }
    }

    private var card: some View {
        // Entre el capítulo y la barra, un paso de aire: antes la barra iba pegada al título.
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            // El capítulo, completo y con la letra del libro; encima, su número (o el
            // libro, si el capítulo no lo trae). Tocarlo abre el índice. Con la letra más
            // grande, buscar, «Aa» y «Guiada» bajan bajo el capítulo (antes «Aa» era «…»).
            AdaptiveStack(spacing: Theme.Space.s) {
            Button(action: onContents) {
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    SectionLabel(text: heading.eyebrow, tone: Theme.ink.opacity(Theme.Emphasis.glass))
                    // Un capítulo largo cabe en dos renglones; si no, se achica un poco antes de cortarse,
                    // y el corte va al final («…»): el principio es lo que lo distingue.
                    Text(heading.title)
                        .font(.rowTitle)
                        .lineLimit(Theme.Size.labelLines)
                        .minimumScaleFactor(Theme.Reader.titleShrink)
                        .truncationMode(.tail)
                        .multilineTextAlignment(.leading)
                        .contentTransition(.opacity)
                }
                .frame(maxWidth: .infinity, minHeight: Theme.Size.tapTarget, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Índice")
            .accessibilityValue(location?.chapter ?? title)

                tools
            }

            scrubber

            // La página (arrastrando: a cuál vas) y, a la derecha, las palabras de la
            // sesión. Todo en gris y sin íconos: lo que manda es el capítulo.
            // Con la letra más grande, una bajo otra («Pág. 1…» y «0 pal…» se cortaban).
            positionLine

            // «Escuchar» llega con el audiolibro; la lectura guiada ya está arriba, junto a «Aa».
            if Features.audiobook {
                ReaderPillButton(title: "Escuchar", systemImage: "headphones", prominent: true) {}
                    .padding(.top, Theme.Space.s)
            }
        }
    }

    /// Buscar, letra y lectura guiada, junto al capítulo: al alcance del pulgar.
    private var tools: some View {
        BookTools(onSearch: onSearch, onAppearance: onAppearance, onGuideSheet: onGuideSheet)
    }

    /// Barra propia, fina y editorial: lo leído en tinta, una perilla chica.
    private var scrubber: some View {
            ScrubberBar(value: fraction, enabled: location != nil, marks: marks,
                        onChange: { dragValue = $0 },
                        onEnd: {
                            if let value = dragValue {
                                if origin == nil { origin = location }
                                onSeek(value)
                            }
                            dragValue = nil
                        })
                .zIndex(1)
                .sensoryFeedback(.selection, trigger: fraction.percentText) { _, _ in dragValue != nil }
                .accessibilityLabel("Avance en el libro")
                .accessibilityValue(position)
    }

    private var positionLine: some View {
            AdaptiveStack(spacing: 0) {
                Text(position)
                    .monospacedDigit()
                    .foregroundStyle(dragValue == nil ? Theme.ink.opacity(Theme.Emphasis.glass) : Theme.ink)
                    .contentTransition(.numericText())
                    .animation(Theme.Motion.press, value: position)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                // Tras saltar con la barra, volver a donde ibas (como en Libros de Apple).
                if let origin, dragValue == nil {
                    Button {
                        onReturn(origin)
                        withAnimation(Theme.Motion.standard) { self.origin = nil }
                    } label: {
                        Label(returnTitle(origin), systemImage: "arrow.uturn.backward")
                            .lineLimit(1)
                            .frame(minHeight: Theme.Size.tapTarget)
                            .contentShape(Rectangle())
                    }
                    .transition(.opacity)
                } else if let session {
                    SessionLine(tracker: session, compact: true, action: onSession)
                }
            }
            .animation(Theme.Motion.standard, value: origin == nil)
            .font(.footnote)
            .frame(minHeight: Theme.Size.tapTarget)
            // La página va pegada a su barra, no a media fila de ella; y su fila de toque no suma aire
            // abajo: el borde del vidrio queda a 16 del texto, igual que arriba.
            .padding(.vertical, -Theme.Size.tapBleed)
    }
}

/// Al tocar un subrayado: una tarjeta de vidrio con la cita y cuatro acciones
/// (nota, llevar a una nota, copiar, borrar), en lugar del menú del sistema.
private struct HighlightCard: View {
    enum Action { case note, toNote, copy, delete, close }
    let annotation: Annotation
    let perform: (Action) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            // La cita y la ✕ en un renglón, sin aire de sobra: la ✕ conserva su
            // área de toque pero no empuja la tarjeta hacia abajo.
            HStack(alignment: .center, spacing: Theme.Space.l) {
                QuoteBlock(text: annotation.quote, note: annotation.note, italic: true)
                    .lineLimit(Theme.Reader.highlightLines)
                Spacer(minLength: 0)
                CloseButton(label: "Cerrar el subrayado") { perform(.close) }
                    .padding(.vertical, -Theme.Space.s)
            }
            AdaptiveStack(spacing: Theme.Space.s) {
                action(.note, annotation.note == nil ? SelectionAction.note.title : "Editar nota", SelectionAction.note.symbol)
                action(.toNote, SelectionAction.toNote.title, SelectionAction.toNote.symbol)
                action(.copy, SelectionAction.copy.title, SelectionAction.copy.symbol)
                action(.delete, "Borrar", "trash")
            }
        }
        .padding(Theme.Space.l)
        .glassPanel(cornerRadius: Theme.Radius.panel)
        .frame(maxWidth: Theme.Size.readingPanel)
        .dynamicTypeSize(...Theme.Letter.readerChromeLargest)
        .padding(.horizontal, Theme.Reader.chromeInset)
        .padding(.bottom, Theme.Reader.chromeInset)
    }

    private func action(_ kind: Action, _ title: String, _ symbol: String) -> some View {
        Button { perform(kind) } label: {
            IconTile(symbol: symbol, title: title)
        }
        .buttonStyle(PressableStyle())
    }
}

/// S1. Seis acciones equivalentes y una lista si la letra necesita más ancho.
private struct SelectionBar: View {
    enum Action { case underline, lookUp, note, toNote, copy, bookmark }
    let perform: (Action) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ViewThatFits(in: .horizontal) {
            Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow { divided(underline); divided(lookup); note }
                separator
                GridRow { divided(toNote); divided(copy); bookmark }
            }
            .frame(minWidth: Theme.Reader.selectionWideWidth)
            if !typeSize.isAccessibilitySize {
                Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                    GridRow { divided(underline); lookup }
                    separator
                    GridRow { divided(note); toNote }
                    separator
                    GridRow { divided(copy); bookmark }
                }
            }
            ViewThatFits(in: .vertical) {
                rows.padding(.horizontal, Theme.Space.l).fixedSize(horizontal: false, vertical: true)
                ScrollView { rows.screenContent(card: true) }
                    .scrollBounceBehavior(.basedOnSize)
            }
        }
        .padding(Theme.Space.s)
        .readingCardSurface()
        .frame(maxWidth: Theme.Size.readingPanel)
        .dynamicTypeSize(...Theme.Letter.readerChromeLargest)
        .padding(.horizontal, Theme.Reader.chromeInset)
        .padding(.bottom, Theme.Reader.chromeInset)
    }

    private var rows: some View {
        VStack(spacing: 0) {
            underline
            Hairline()
            lookup
            Hairline()
            note
            Hairline()
            toNote
            Hairline()
            copy
            Hairline()
            bookmark
        }
        .environment(\.selectionList, true)
    }

    private var underline: some View { item(.underline, SelectionAction.highlight.title, SelectionAction.highlight.symbol) }
    private var lookup: some View { item(.lookUp, SelectionAction.lookup.title, SelectionAction.lookup.symbol) }
    private var note: some View { item(.note, "Anotar", SelectionAction.note.symbol) }
    private var toNote: some View { item(.toNote, "Citar en nota", SelectionAction.toNote.symbol) }
    private var copy: some View { item(.copy, SelectionAction.copy.title, SelectionAction.copy.symbol) }
    private var bookmark: some View { item(.bookmark, "Marcar página", "bookmark").accessibilityHint("Marcar aquí") }

    private func divided(_ cell: some View) -> some View {
        cell.overlay(alignment: .trailing) {
            Rectangle().fill(Theme.track)
                .frame(width: Theme.Size.hairline)
                .padding(.vertical, Theme.Space.l)
                .allowsHitTesting(false)
        }
    }

    private var separator: some View {
        Hairline().padding(.horizontal, Theme.Space.s).gridCellUnsizedAxes(.horizontal)
    }

    private func item(_ kind: Action, _ title: String, _ symbol: String) -> some View {
        Button { perform(kind) } label: {
            SelectionLabel(title: title, symbol: symbol)
                .foregroundStyle(Theme.ink)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }
}

private extension EnvironmentValues {
    @Entry var selectionList = false
}

private struct SelectionLabel: View {
    let title: String
    let symbol: String
    @Environment(\.selectionList) private var list
    @ScaledMetric(relativeTo: .title2) private var iconSize = Theme.Size.iconColumn

    var body: some View {
        if list {
            HStack(spacing: Theme.Space.l) {
                icon
                Text(title).font(.subheadlineMedium).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: Theme.Reader.selectionRow, alignment: .leading)
        } else {
            VStack(spacing: Theme.Space.s) {
                icon
                ZStack {
                    Text("Marcar página").hidden().accessibilityHidden(true)
                    Text(title)
                }
                .font(.subheadlineMedium)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: true)
            }
            .padding(.horizontal, Theme.Space.s)
            .padding(.vertical, Theme.Space.s)
            .frame(maxWidth: .infinity, minHeight: Theme.Reader.selectionCell)
        }
    }

    private var icon: some View {
        Image(systemName: symbol)
            .resizable()
            .scaledToFit()
            .frame(width: iconSize, height: iconSize)
            .foregroundStyle(Theme.highlight)
            .accessibilityHidden(true)
    }
}

/// Una opción del pie con lo que diría ahora («9 min» · «para terminar el capítulo»).
struct FooterOption: Identifiable {
    let kind: ReaderFooter
    /// El pie tal como se leerá en la página.
    let text: String
    /// Falso mientras no hay con qué calcularlo (tiempo del libro al empezar).
    let available: Bool
    var id: ReaderFooter { kind }
}

/// Editorial sin controles: arriba nada (el papel se desvanece) y, abajo, el pie que elijas
/// (tiempo para terminar el capítulo o el libro, página o porcentaje). Tocando
/// el pie se abre un globo con las cuatro muestras, cada una como se leerá (no la tarjeta).
/// En páginas, el texto deja aire arriba y abajo (`Reader.pageMarginTop` y `pageMarginBottom`): el folio
/// queda sobre papel limpio. En continuo, el texto pasa por debajo: una franja
/// de papel sólido tapa lo que queda detrás y solo su orilla se desvanece.
private struct ReadingFolio<Counter: View>: View {
    let title: String
    let location: ReaderController.Location?
    let footerText: String
    /// Lo mismo, más corto, por si el entero no cabe en un renglón.
    var footerShorter: [String] = []
    /// El color del texto del libro: el folio se lee sobre cualquier fondo
    /// (papel, noche cálida, negro), no con el gris de la app.
    let color: Color
    /// En continuo, el papel: va detrás del folio para que el texto no se cruce.
    var paper: Color? = nil
    /// El papel del libro (en los dos modos): de él sale el desvanecido de arriba.
    let pagePaper: Color
    /// Tocar el pie abre un globo con sus opciones, sin la tarjeta: la página sigue a la vista.
    let options: [FooterOption]
    @Binding var footer: ReaderFooter
    /// En un pliego, la página bajo la que va el pie (nunca al centro, sobre el pliegue).
    var footerPage: ToolsPage? = nil
    @State private var choosing = false
    /// El contador de palabras, en el mismo renglón que el pie.
    @ViewBuilder var counter: Counter

    var body: some View {
        VStack(spacing: 0) {
            // Arriba no hay capítulo: solo el papel que se desvanece desde la orilla de
            // la pantalla. En continuo el texto llega hasta arriba y ahí se va; en
            // páginas el texto empieza justo debajo de la isla.
            Color.clear
                .frame(height: paper == nil ? Theme.Reader.pageMarginTop : Theme.Reader.topFade)
                .background {
                    paperFade(paper ?? pagePaper, toward: .bottom, height: nil)
                        .ignoresSafeArea(edges: .top)
                }
                .allowsHitTesting(false)
            Spacer()
            ZStack {
                Button { choosing = true } label: {
                    VStack(spacing: Theme.Space.xs) {
                        // El más largo que quepa entero en un renglón, nunca cortado.
                        ViewThatFits(in: .horizontal) {
                            Text(footerText)
                            ForEach(Array(footerShorter.enumerated()), id: \.offset) { Text($0.element) }
                        }
                        .monospacedDigit()
                        .lineLimit(1)
                        // En continuo, dónde vas en el capítulo: sin barra ni punto en la orilla.
                        if paper != nil, let done = location?.chapterDone {
                            ChapterLine(done: done, ink: color)
                        }
                    }
                        .padding(.horizontal, Theme.Space.l)
                        .frame(minHeight: Theme.Size.tapTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .animation(Theme.Motion.standard, value: footerText)
                .contentTransition(.opacity)
                .accessibilityLabel("Pie de página")
                .accessibilityValue(footerText)
                .accessibilityHint("Elige qué dice")
                #if DEBUG
                .task {
                    // Demo «footer»: abre el globo del pie para capturarlo sin tocar la pantalla.
                    guard UserDefaults.standard.string(forKey: "screenshot.demo") == "footer" else { return }
                    try? await Task.sleep(for: .seconds(4))
                    choosing = true
                }
                #endif
                // Con el Duo abierto y acostado, al centro de su página: colgado del pie cruzaba el pliegue.
                .pagePopover(isPresented: $choosing, arrowEdge: .bottom) {
                    FooterPicker(options: options, selection: $footer, paper: pagePaper, ink: color) { choosing = false }
                }
                .onToolsPage(footerPage)
                HStack {
                    counter
                    Spacer()
                }
                .padding(.leading, Theme.Reader.chromeInset)
            }
            .frame(maxWidth: .infinity, minHeight: Theme.Reader.pageMarginBottom)
            .background { band(.bottom) }
        }
        // La hoja llega hasta abajo: el pie va en su margen, hasta la orilla.
        .ignoresSafeArea(.container, edges: .bottom)
        .font(.captionMedium)
        .foregroundStyle(color.opacity(Theme.Emphasis.folio))
    }

    /// Papel sólido detrás del folio (hasta la orilla de la pantalla) y una
    /// orilla corta que se desvanece hacia el texto.
    @ViewBuilder
    private func band(_ edge: VerticalEdge) -> some View {
        if let paper {
            VStack(spacing: 0) {
                if edge == .bottom { paperFade(paper, toward: .top) }
                paper
                if edge == .top { paperFade(paper, toward: .bottom) }
            }
            // Sólido hasta la orilla del folio y el desvanecido ya fuera de él:
            // el texto nunca se asoma detrás del capítulo ni del pie.
            .padding(edge == .top ? .bottom : .top, -Theme.Reader.folioFade)
            // Abajo, el desvanecido baja un poco más: el sólido acaba justo arriba del pie.
            .padding(.top, edge == .bottom ? Theme.Reader.folioFadeDrop : 0)
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }

}

/// El globo del pie: cuatro recortes chicos de la parte de abajo de la página, dos por
/// renglón, cada uno como se leerá; tocar uno lo elige y cierra.
private struct FooterPicker: View {
    let options: [FooterOption]
    @Binding var selection: ReaderFooter
    let paper: Color
    let ink: Color
    let done: () -> Void

    private let columns = [GridItem(.flexible(), spacing: Theme.Space.s), GridItem(.flexible(), spacing: Theme.Space.s)]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            SectionHeader("Abajo de la página")
            LazyVGrid(columns: columns, spacing: Theme.Space.s) {
                ForEach(options) { option in
                    Button {
                        selection = option.kind
                        done()
                    } label: {
                        FooterPreview(name: option.kind.name, text: option.text, paper: paper, ink: ink,
                                      available: option.available, selected: option.kind == selection)
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityAddTraits(option.kind == selection ? .isSelected : [])
                }
            }
        }
        .padding(Theme.Space.l)
        .frame(width: Theme.Size.footerPicker)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// El papel se aclara pronto y luego despacio (curva, no recta): la letra
/// se sigue leyendo mientras se va, en vez de quedar medio tapada. Sin `height`,
/// ocupa todo el alto que le den.
private func paperFade(_ paper: Color, toward edge: VerticalEdge, height: CGFloat? = Theme.Reader.folioFade) -> some View {
    PaperFade(paper: paper, toward: edge, height: height)
}

#if os(iOS)
/// El lector dentro de sus hojas: la página se dobla con el dedo.
private struct ReaderWebView: UIViewControllerRepresentable {
    let controller: ReaderController
    func makeUIViewController(context: Context) -> ReaderPagesController {
        let pages = ReaderPagesController(webView: controller.makeWebView(), reader: controller)
        controller.pages = pages
        return pages
    }
    func updateUIViewController(_ pages: ReaderPagesController, context: Context) {}
}
#else
private struct ReaderWebView: NSViewRepresentable {
    let controller: ReaderController
    func makeNSView(context: Context) -> WKWebView { controller.makeWebView() }
    func updateNSView(_ webView: WKWebView, context: Context) {}
}
#endif

// MARK: - El pliego del lector

/// La página de un pliego donde va algo del lector: a la izquierda o a la derecha del pliegue, cuánto
/// mide (las dos iguales, como el libro: `page(_:even:)`), lo que deja de más en su orilla de afuera
/// para medir eso, y lo que deja junto al pliegue para no pisar el lomo.
struct ToolsPage: Equatable {
    let edge: HorizontalEdge
    let width: CGFloat
    /// En la orilla de afuera: la franja de la hora que la otra página sí tiene.
    let outer: CGFloat
    /// Junto al pliegue: la mitad del lomo (`Space.fold / 2`) menos el margen que ya trae lo de adentro
    /// (el de las tarjetas de vidrio, `Reader.chromeInset`; la página de margen trae el del texto).
    let clearance: CGFloat

    /// `nil` sin pliegue de arriba abajo.
    init?(_ side: WindowLayout.Side, in window: WindowLayout, inset: CGFloat = Theme.Reader.chromeInset) {
        guard let width = window.page(side, even: true) else { return nil }
        edge = side == .leading ? .leading : .trailing
        self.width = width
        outer = window.evenInset(side)
        clearance = window.spineClearance(inset: inset)
    }
}

extension View {
    /// En un pliego, lo pone en su página (la tarjeta, el pie, la barra de lo elegido, la consulta):
    /// nunca centrado sobre el pliegue tapando el pie de las dos (ronda 0, R4), ni encima del lomo.
    /// `nil`: como siempre.
    @ViewBuilder
    func onToolsPage(_ page: ToolsPage?) -> some View {
        if let page {
            let leading = page.edge == .leading
            padding(leading ? .trailing : .leading, page.clearance)
                .frame(width: page.width)
                .padding(leading ? .leading : .trailing, page.outer)
                .frame(maxWidth: .infinity, alignment: leading ? .leading : .trailing)
        } else {
            self
        }
    }
}

/// La página de margen de un pliego con el libro en una sola página (en continuo o con la letra
/// más grande): el libro y el capítulo arriba, y cuánto llevas, sobre el mismo papel. Abajo, la
/// tarjeta y el pie, que van en esta página y no tapan el texto.
private struct ReaderMarginPage: View {
    let title: String
    let location: ReaderController.Location?
    let ink: Color
    /// Tus subrayados de este capítulo, al margen como en un libro anotado: tocar uno te lleva a él.
    var notes: [Annotation] = []
    var go: (String) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                CapsText(text: title, tone: ink.opacity(Theme.Emphasis.folio))
                if let chapter = location?.chapter, !ChapterHeading.repeatsTitle(chapter: chapter, title: title) {
                    Text(chapter)
                        .font(.bookTitle)
                        .foregroundStyle(ink)
                        .lineLimit(Theme.Size.labelLines)
                }
                if let done = location?.chapterDone {
                    ChapterLine(done: done, ink: ink)
                        .padding(.top, Theme.Space.s)
                }
            }
            .allowsHitTesting(false)
            .accessibilityElement(children: .combine)
            if !notes.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Space.l) {
                    CapsText(text: "Tus subrayados aquí", tone: ink.opacity(Theme.Emphasis.folio))
                    ForEach(notes) { note in
                        Button { if let cfi = note.cfi { go(cfi) } } label: {
                            QuoteBlock(text: note.quote, note: note.note)
                                .lineLimit(Theme.Reader.highlightLines)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Te lleva a este subrayado")
                    }
                }
                .padding(.top, Theme.Space.xxl)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.Reader.textMargin)
        .padding(.top, Theme.Reader.pageMarginTop)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// El alto que ocupa arriba el sistema y la forma de la ventana, medidos juntos (`pageTop`).
private struct TopInset: Equatable {
    struct Shape: Hashable {
        var width: CGFloat
        var height: CGFloat
        /// De pie o acostada, y baja o no: las formas en las que la hora ocupa lo mismo arriba.
        var kind: [Bool] { [width > height, height < Theme.Window.shortHeight] }
    }
    var shape: Shape
    var top: CGFloat
}
