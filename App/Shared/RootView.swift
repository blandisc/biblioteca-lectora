import LectoraCore
import SwiftUI

/// Raíz: dock nativo (Mesa, Biblioteca, Cuaderno) con la búsqueda aparte, el
/// mini reproductor encima y el lector a pantalla completa.
struct RootView: View {
    enum Place: String, Hashable {
        case desk, library, notebook, search
    }

    @ObservedObject var model: AppModel
    #if os(macOS)
    @Environment(\.openWindow) private var openWindow
    #endif
    @ObservedObject private var sessions = SessionStore.shared
    @AppStorage(WelcomeKeys.seen) private var welcomeSeen = false
    /// Se decide al arrancar: la bienvenida no se cierra sola si a media bienvenida llegan libros.
    @State private var showsWelcome = false
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppearanceKeys.mode) private var mode: AppearanceMode = .system
    @Namespace private var opening
    @State private var place: Place = {
        switch LaunchOptions.tab {
        case "library": .library
        case "notebook": .notebook
        case "search": .search
        default: .desk
        }
    }()

    var body: some View {
        tabs
            .duoBars()
            .modifier(MiniPlayerAccessory(book: model.listening))
            .environmentObject(model)
            .environment(\.bookOpeningNamespace, opening)
            .preferredColorScheme(mode.colorScheme)
            .task {
                await model.seedForScreenshotsIfNeeded()
                if LaunchOptions.opensFirstBook,
                   let first = LaunchOptions.book.flatMap({ title in model.shelf.first { $0.title.contains(title) } }) ?? model.currentBook {
                    model.open(first)
                }
                // Primer arranque, con el Gabinete vacío (no en las capturas automáticas).
                // Con tu biblioteca todavía en iCloud no es un Gabinete vacío: no sale la bienvenida.
                showsWelcome = (!welcomeSeen && !LaunchOptions.seed && model.library.books.isEmpty && !model.library.waitingForCloud)
                    || LaunchOptions.screen == "welcome"
                #if DEBUG
                // Capturas: `-screenshot.screen summary` enseña «Sesión terminada» con una sesión de muestra.
                if LaunchOptions.frozen { RecentSearches.freeze(LaunchOptions.frozenSearches) }
                if LaunchOptions.screen == "summary" {
                    // En el estudio congelado, la sesión empieza siempre a las 8:15.
                    let now = LaunchOptions.frozen
                        ? Calendar.current.date(bySettingHour: 8, minute: 15 + 26 * 65 / 60, second: 0, of: Date()) ?? Date() : Date()
                    let start = now.addingTimeInterval(-26 * 65)
                    let pages = (0..<26).map { index in
                        PageView(start: start.addingTimeInterval(Double(index) * 65), end: start.addingTimeInterval(Double(index + 1) * 65),
                                 words: 250, fraction: 0.31 + Double(index) * 0.002)
                    }
                    sessions.justFinished = SessionClassifier().session(bookID: model.currentBook?.bookID ?? UUID(), device: AnnotationStore.deviceID, pages: pages)
                }
                #endif
                // El estudio congelado no busca nada afuera: los datos son los de la semilla.
                guard !LaunchOptions.frozen else { return }
                // Readwise y Hardcover, si están conectados.
                ConnectorsStore.shared.start()
                // Los que se importaron sin internet se buscan ahora.
                await model.library.retryPendingLookups()
            }
            #if DEBUG && os(iOS)
            // Capturas: `-screenshot.turn landscape` gira la pantalla (y `-screenshot.turnAfter 8`, ya abierta).
            .task {
                guard let turn = LaunchOptions.turn else { return }
                try? await Task.sleep(for: .seconds(LaunchOptions.turnAfter))
                let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
                scene?.requestGeometryUpdate(.iOS(interfaceOrientations: turn == "landscape" ? .landscapeRight : .portrait))
            }
            #endif
            // Al volver a la app: lo que cambió en tus otros dispositivos (iCloud).
            .onChange(of: scenePhase) { _, phase in
                if LaunchOptions.frozen { return }
                if phase == .active {
                    model.library.refreshFromCloud()
                    model.notes.refreshFromCloud()
                    sessions.refreshFromCloud()
                    ConnectorsStore.shared.start()
                } else if phase == .background {
                    ConnectorsStore.shared.stop()
                }
            }
            .fileImporter(isPresented: $model.importing, allowedContentTypes: LibraryStore.importableTypes,
                          allowsMultipleSelection: true) { result in
                model.finishImport(result)
            }
            // Primer arranque: dónde vive tu Gabinete, tus libros y Readwise.
            .modifier(WelcomeCover(isPresented: $showsWelcome, model: model))
            .onChange(of: welcomeSeen) { _, seen in if seen { showsWelcome = false } }
            // Tu biblioteca no bajó de iCloud: desde el vacío puedes volver a la bienvenida (auditoría 4).
            .onChange(of: model.welcomeRequested) { _, asked in
                guard asked else { return }
                model.welcomeRequested = false
                showsWelcome = true
            }
            // Al cerrar el libro, el resumen de la sesión.
            // En un pliego, en la página derecha, con la Mesa a la vista; acostado sin pliegue, en la mitad
            // derecha (como hoja iOS la abría a todo lo alto, con 40 % vacío: ronda 5, A15).
            .sidePanel(item: $sessions.justFinished, beside: true) { session in
                SessionSummarySheet(session: session).environmentObject(model)
            }
            .noticeAlert("No añadí todos tus libros", message: $model.importReport, back: "Ver mis libros")
            // Un archivo de `.lectora` que no pude leer: lo digo una vez, en el iPhone y en la Mac.
            .modifier(LibraryNotice(library: model.library))
            #if os(iOS)
            .fullScreenCover(item: $model.openBook) { book in
                ReaderView(bookFile: book.url, bookID: book.bookID, startCFI: book.startCFI)
                    .bookOpeningDestination(in: opening, enabled: book.fromCover)
                    .duoBars()
                    .measuresWindow()
            }
            #else
            // El libro se abre en su propia ventana (MG-1).
            .onChange(of: model.openBook) { _, book in
                guard let book else { return }
                model.openedWindows.insert(book)
                openWindow(id: MacReaderWindow.id, value: book)
                model.openBook = nil
            }
            #endif
            // La forma de la ventana (pliegue, baja, franja), para todo lo de adentro y sus hojas, con la
            // columna de pestañas abierto y acostado (R2-D2-B).
            .measuresWindow(rail: Theme.Window.rail)
            // Otra vez por fuera: el panel que sube a la raíz (`PanelHostLayer`) se pinta encima de
            // todo, fuera de lo de adentro, y Editar datos y Portada lo necesitan (sin él, la app se
            // cerraba al abrirlos desde la ficha con el Duo abierto, ronda 1).
            .environmentObject(model)
    }

    @ViewBuilder
    private var tabs: some View {
        #if os(macOS)
        // En la Mac, una app de Mac: barra lateral, tabla y ficha (MG-1).
        MacLibraryWindow()
        #else
        RootTabs(place: $place)
        #endif
    }
}

#if os(iOS)
/// Las pestañas del iPhone. Con el Duo abierto y acostado van en la columna de la app a la izquierda
/// (`FoldRail`, R2-D2-B): la página izquierda navega y la derecha lee; en lo demás, la barra de iOS
/// abajo (R2-D1-B, R2-D3-C). La ventana dice cuál (`WindowLayout.rail`), nunca el aparato.
private struct RootTabs: View {
    @Binding var place: RootView.Place
    @Environment(\.windowLayout) private var window

    /// El nombre y el dibujo de cada pestaña se escriben una vez, aquí: la columna y la barra de iOS
    /// salen de la misma lista (ronda 4, C12).
    private static let items: [RailItem<RootView.Place>] = [
        RailItem(title: "Mesa", systemImage: "book", value: .desk),
        RailItem(title: "Biblioteca", systemImage: "books.vertical", value: .library),
        RailItem(title: "Cuaderno", systemImage: "note.text", value: .notebook),
        RailItem(title: SearchWording.title, systemImage: "magnifyingglass", value: .search),
    ]

    /// Cuántas veces se tocó otra vez cada pestaña en la columna: su `FoldSplit` vuelve al principio.
    @State private var returns: [RootView.Place: Int] = [:]

    /// En una ventana baja sin pliegue (el Duo cerrado o un iPhone acostado), la barra de la app pegada
    /// al pie: la de iOS flotaba a media pantalla sobre el contenido (ronda 4, A4).
    private var strip: Bool { window.tabsAtFoot }
    /// El teclado arriba: la barra del pie se esconde debajo de él, como la de iOS. En un
    /// `safeAreaInset` subía con el teclado y en Buscar acostado se apilaban teclado, pestañas y campo
    /// (ronda 5, C3).
    @State private var typing = false

    var body: some View {
        let own = window.rail > 0 || strip
        HStack(spacing: 0) {
            if window.rail > 0 {
                FoldRail(items: Self.items, selection: $place) { returns[$0, default: 0] += 1 }
                    .frame(width: window.rail)
            }
            tabView
                .environment(\.ownTabs, own)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if strip && !typing {
                        FoldRail(items: Self.items, selection: $place, axis: .horizontal) { returns[$0, default: 0] += 1 }
                    }
                }
        }
        #if os(iOS)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in typing = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in typing = false }
        #endif
    }

    @ViewBuilder
    private var tabView: some View {
        if #available(iOS 18.0, *) {
            TabView(selection: $place) {
                ForEach(Self.items) { item in
                    Tab(item.title, systemImage: item.systemImage, value: item.value, role: item.value == .search ? .search : nil) {
                        page(item.value)
                    }
                }
            }
        } else {
            TabView(selection: $place) {
                ForEach(Self.items) { item in
                    page(item.value).tabItem { Label(item.title, systemImage: item.systemImage) }.tag(item.value)
                }
            }
        }
    }

    @ViewBuilder
    private func page(_ place: RootView.Place) -> some View {
        Group {
            switch place {
            case .desk: MesaScreen()
            case .library: LibraryScreen()
            case .notebook: NotebookScreen()
            case .search: SearchScreen()
            }
        }
        .tabPage()
        .environment(\.tabReturn, returns[place, default: 0])
    }
}
#endif

/// Bienvenida a pantalla completa en el iPhone y como hoja en el Mac.
private struct WelcomeCover: ViewModifier {
    @Binding var isPresented: Bool
    let model: AppModel

    func body(content: Content) -> some View {
        #if os(iOS)
        content.fullScreenCover(isPresented: $isPresented) { WelcomeScreen().environmentObject(model).duoBars().measuresWindow() }
        #else
        // Mide lo que mide su paso (`Theme.Mac.welcome` de ancho), sin pasar de la ventana más chica.
        content.sheet(isPresented: $isPresented) { WelcomeScreen().environmentObject(model).duoBars() }
        #endif
    }
}

/// El aviso de la biblioteca (`LibraryStore.notice`): se observa la biblioteca misma, así el
/// aviso sale en cuanto lo pone, sin esperar a que cambie otra cosa.
private struct LibraryNotice: ViewModifier {
    @ObservedObject var library: LibraryStore

    func body(content: Content) -> some View {
        content.noticeAlert(library.noticeTitle, message: $library.notice, back: "Volver a mi biblioteca")
    }
}
