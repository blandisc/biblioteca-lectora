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
    // La pestaña donde estabas sobrevive si iOS cierra la app en el fondo (14 dic 2026).
    @SceneStorage("pestaña") private var place: Place = {
        switch LaunchOptions.tab {
        case "library": .library
        case "notebook": .notebook
        case "search": .search
        default: .desk
        }
    }()

    var body: some View {
        tabs
            #if os(iOS)
            // Ajustes cuelga de la pantalla entera, una sola vez: colgado del engrane (y uno por pestaña)
            // se abría del tamaño del botón en el iPhone, una ventanita que no dejaba hacer nada.
            .settingsSheet(isPresented: $model.settingsShown)
            #endif
            #if os(iOS)
            // «Buscar libros en internet» desde cualquier lado: la pestaña Buscar, con «Internet» elegido.
            .onChange(of: model.findingBooks) { _, asked in
                guard asked else { return }
                place = .search
                model.findingBooks = false
            }
            #endif
            .modifier(MiniPlayerAccessory(book: model.listening))
            .environmentObject(model)
            .environment(\.bookOpeningNamespace, opening)
            .preferredColorScheme(mode.colorScheme)
            .task {
                await model.seedForScreenshotsIfNeeded()
                if LaunchOptions.arrival > 0 {
                    let deadline = ContinuousClock.now + Theme.Reader.benchWait
                    while model.library.books.isEmpty, ContinuousClock.now < deadline { try? await Task.sleep(for: Theme.Reader.benchStep) }
                    let wanted = LaunchOptions.book.map { title in model.library.books.filter { $0.title.contains(title) } } ?? model.library.books
                    model.arrival = Arrival(books: wanted.prefix(LaunchOptions.arrival).map(\.id),
                                           notes: LaunchOptions.book == nil ? [] : ["«Dune.pdf» ya estaba en tu biblioteca."])
                }
                // Abre un libro al arrancar (capturas y la prueba de velocidad): espera a que tu
                // biblioteca esté leída, sin detener lo demás del arranque.
                if LaunchOptions.opensFirstBook {
                    Task {
                        let deadline = ContinuousClock.now + Theme.Reader.benchWait
                        while model.shelf.isEmpty, ContinuousClock.now < deadline { try? await Task.sleep(for: Theme.Reader.benchStep) }
                        if let first = LaunchOptions.book.flatMap({ title in model.shelf.first { $0.title.contains(title) } }) ?? model.currentBook {
                            model.open(first)
                        }
                    }
                }
                // IC1: tu Gabinete vive en iCloud Drive para llegar a tus otros aparatos.
                if !LaunchOptions.frozen, !LaunchOptions.seed { await model.library.joinAppCloud() }
                // Primer arranque, con el Gabinete vacío (no en las capturas automáticas).
                // Con tu biblioteca todavía en iCloud no es un Gabinete vacío: no sale la bienvenida.
                showsWelcome = (!welcomeSeen && !LaunchOptions.seed && model.library.books.isEmpty && !model.library.waitingForCloud)
                    || LaunchOptions.screen == "welcome"
                // Capturas y pruebas: `-screenshot.screen findbooks` abre «Buscar libros».
                if LaunchOptions.screen == "findbooks" || LaunchOptions.screen == "fuente-personal" { model.findBooks() }
                #if DEBUG
                // Capturas: `-screenshot.screen summary` enseña «Sesión terminada» con una sesión de muestra.
                if LaunchOptions.frozen { RecentSearches.freeze(LaunchOptions.frozenSearches) }
                // Capturas del aviso de «Deshacer» (14 dic 2026): `-screenshot.demo undo` lo enseña como tras borrar un libro.
                if LaunchOptions.demo == "undo" { model.library.justDeleted = [UUID()] }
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
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
                model.daily.refreshDay()
            }
            // Al volver a la app: lo que cambió en tus otros dispositivos (iCloud).
            .onChange(of: scenePhase) { _, phase in
                if LaunchOptions.frozen { return }
                if phase == .active {
                    model.daily.refreshDay()
                    model.library.refreshFromCloud()
                    model.notes.refreshFromCloud()
                    model.annotations.refreshFromCloud()
                    sessions.refreshFromCloud()
                    ConnectorsStore.shared.start()
                } else {
                    // Lo que esperaba su turno en `.lectora/` se escribe ya: al abrir el selector de apps (inactiva)
                    // ya se puede cerrar a la fuerza, así que no esperamos al fondo (AU-2, 9 dic 2026).
                    model.library.flushWrites()
                    if phase == .background { ConnectorsStore.shared.stop() }
                }
            }
            .fileImporter(isPresented: $model.importing, allowedContentTypes: LibraryStore.importableTypes,
                          allowsMultipleSelection: true) { result in
                model.finishImport(result)
            }
            // «Abrir en Gabinete» (Compartir, Archivos, AirDrop): el libro entra a tu biblioteca.
            .onOpenURL { url in
                guard url.isFileURL else { return }
                Task { await model.importOpened(url) }
            }
            // Primer arranque: dónde vive tu Gabinete, tus libros y Readwise.
            .modifier(WelcomeCover(isPresented: $showsWelcome, model: model))
            .onChange(of: welcomeSeen) { _, seen in if seen { showsWelcome = false } }
            // Si tus libros llegan de iCloud con la bienvenida abierta, no era un Gabinete vacío: se quita sola.
            .onChange(of: model.library.books.isEmpty) { _, empty in
                if !empty, LaunchOptions.screen != "welcome" { showsWelcome = false }
            }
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
            // AL1: lo que entró sube en una tarjeta; desde ella se abre su ficha o «Por revisar».
            .sidePanel(item: $model.arrival) { arrival in
                ArrivalCard(arrival: arrival).environmentObject(model)
            }
            .onChange(of: model.libraryRequest) { _, request in if request != nil { place = .library } }
            // Siri o Spotlight abren una nota: al Cuaderno, que la abre.
            .onChange(of: model.requestedNote) { _, note in if note != nil { place = .notebook } }
            // Un archivo de `.lectora` que no pude leer: lo digo una vez, en el iPhone y en la Mac.
            .modifier(LibraryNotice(library: model.library))
            #if os(iOS)
            .fullScreenCover(item: $model.openBook) { book in
                BookReader(bookFile: book.url, bookID: book.bookID, startCFI: book.startCFI)
                    .bookOpeningDestination(in: opening, enabled: book.fromCover)
                    .bookBars()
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
            // La forma de la ventana (pliegue, baja, franja), para todo lo de adentro y sus hojas.
            .measuresWindow()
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
/// Las pestañas del iPhone: la `TabView` de iOS, la misma en un iPhone y en el Duo, cerrado o abierto
/// (T-1, 1 dic 2026). iOS no deja ponerla a un costado en el iPhone: va abajo, al centro.
private struct RootTabs: View {
    @Binding var place: RootView.Place
    @EnvironmentObject private var model: AppModel

    /// El nombre y el dibujo de cada pestaña se escriben una vez, aquí (ronda 4, C12).
    private static let items: [TabItem<RootView.Place>] = [
        TabItem(title: "Mesa", systemImage: "book", value: .desk),
        TabItem(title: "Biblioteca", systemImage: "books.vertical", value: .library),
        TabItem(title: "Cuaderno", systemImage: "note.text", value: .notebook),
        TabItem(title: SearchWording.title, systemImage: "magnifyingglass", value: .search),
    ]

    var body: some View {
        tabView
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
        // El aviso de «Deshacer» va en cada página, no sobre las pestañas: así queda justo arriba del
        // dock, nunca encima (14 dic 2026: al borrar un libro salía sobre la barra).
        .modifier(LibraryUndo(library: model.library))
    }
}
#endif

/// Bienvenida a pantalla completa en el iPhone y como hoja en el Mac.
private struct WelcomeCover: ViewModifier {
    @Binding var isPresented: Bool
    let model: AppModel

    func body(content: Content) -> some View {
        #if os(iOS)
        content.fullScreenCover(isPresented: $isPresented) { WelcomeScreen().environmentObject(model).measuresWindow() }
        #else
        // Mide lo que mide su paso (`Theme.Mac.welcome` de ancho), sin pasar de la ventana más chica.
        content.sheet(isPresented: $isPresented) { WelcomeScreen().environmentObject(model) }
        #endif
    }
}

/// «Deshacer» de la biblioteca (borrar un libro, lo que se completó al agregar), observando la biblioteca.
/// Uno a la vez: el que llega reemplaza al otro. En la Mac va en el contenido de la ventana, arriba de
/// la barra de «Añadiendo» o «Buscando datos» (nunca encima).
struct LibraryUndo: ViewModifier {
    @ObservedObject var library: LibraryStore

    func body(content: Content) -> some View {
        content.undoDeletedBooks(library).undoFilledOnAdd(library)
            .oneNoticeAtATime(Binding(get: { library.justDeleted.isEmpty ? nil : library.justDeleted },
                                      set: { library.justDeleted = $0 ?? [] }),
                              Binding(get: { library.justFilled }, set: { library.justFilled = $0 }))
    }
}

/// El aviso de la biblioteca (`LibraryStore.notice`): se observa la biblioteca misma, así el
/// aviso sale en cuanto lo pone, sin esperar a que cambie otra cosa.
private struct LibraryNotice: ViewModifier {
    @ObservedObject var library: LibraryStore

    func body(content: Content) -> some View {
        content
            .noticeAlert(library.noticeTitle, message: $library.notice, back: "Volver a mi biblioteca")
    }
}
