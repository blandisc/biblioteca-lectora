import LectoraCore
import SwiftUI
import UniformTypeIdentifiers

/// Claro, oscuro o lo que diga el sistema.
enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: Self { self }

    var title: String {
        switch self {
        case .system: "Sistema"
        case .light: "Claro"
        case .dark: "Oscuro"
        }
    }

    /// La hojita de muestra en Ajustes › Apariencia.
    var tone: PageTone {
        switch self {
        case .system: .both
        case .light: .light
        case .dark: .dark
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

enum AppearanceKeys {
    static let mode = "appearance.mode"
}

enum MetadataKeys {
    /// Clave propia de Google Books (opcional): sin ella solo se usa Open Library.
    static let googleKey = "metadata.googleBooksKey"

    /// La clave vive en el Llavero de iCloud: la pones en la Mac y llega al iPhone.
    /// Si quedó de antes en este aparato, se pasa al Llavero una vez.
    static var google: String? {
        get {
            if let old = UserDefaults.standard.string(forKey: googleKey), !old.isEmpty {
                ConnectorKeychain.set(old, googleKey)
                UserDefaults.standard.removeObject(forKey: googleKey)
            }
            return ConnectorKeychain.value(googleKey)
        }
        set { ConnectorKeychain.set(newValue ?? "", googleKey) }
    }
}

/// Cuenta, conexiones y apariencia. Se abre desde el Cuaderno.
struct SettingsScreen: View {
    @State private var space: SpaceUsage?
    @State private var removalError: String?
    @State private var remainingCopies: [URL] = []
    @State private var removingCopies = false
    @EnvironmentObject private var model: AppModel
    /// Cierra la hoja o, en un pliego, su panel (`SidePanel`).
    private let dismiss = SheetDismiss()
    @ObservedObject private var connectors = ConnectorsStore.shared
    @AppStorage(SessionKeys.counter) private var showsCounter = true
    @AppStorage(SessionKeys.summary) private var showsSummary = true
    @AppStorage(AppearanceKeys.mode) private var mode: AppearanceMode = .system
    @State private var googleKey = MetadataKeys.google ?? ""
    @State private var migratingCalibre = false
    #if os(macOS)
    @Environment(\.openWindow) private var openWindow
    #endif
    /// «Ordenar la biblioteca» mueve carpetas: primero dice qué va a hacer (UX-6a).
    @State private var confirmingTidy = false
    @State private var errorMessage: String?
    #if os(macOS)
    /// La pestaña de Ajustes en la Mac. Capturas: `-screenshot.demo settingsReading`, `settingsCabinet`,
    /// `settingsMiddle` (Datos) o `settingsEnd` (Conexiones) abren en esa pestaña; `settingsRules`
    /// abre Datos › Reglas y `settingsConnection`, Conexiones › la primera conexión.
    @State private var macTab = ["settingsReading", "settingsCabinet", "settingsMiddle", "settingsEnd"]
        .firstIndex(of: ["settingsRules": "settingsMiddle", "settingsConnection": "settingsEnd"][LaunchOptions.demo ?? ""] ?? LaunchOptions.demo ?? "")
        .map { $0 + 1 } ?? 0
    /// Reglas o una conexión, en una hoja sobre Ajustes: empujadas dentro de una pestaña, la
    /// flecha de regreso se metía entre las pestañas y marcaba otra (27 nov 2026).
    @State private var macPage: MacSettingsPage?
    #elseif DEBUG
    /// Capturas en el iPhone: `-screenshot.demo settingsRules` entra a Reglas y `settingsConnection`,
    /// a la primera conexión (`settingsCalibre` abre «Traer mi biblioteca de Calibre»).
    #endif
    #if os(iOS)
    @Environment(\.windowLayout) private var window
    /// Lo que se abre adentro (Reglas, una conexión): en un pliego, en la página derecha.
    @State private var path = NavigationPath()
    #endif

    var body: some View {
        pages
        // La clave se cambia en «Fuentes de datos»: al volver, la tarjeta dice la de ahora.
        .onAppear { googleKey = MetadataKeys.google ?? "" }
        .sidePanel(isPresented: $migratingCalibre) {
            CalibreMigrationScreen().environmentObject(model)
        }
        // Todo Ajustes en su papel hondo: el lomo del pliego (ronda 11, B2) y el panel de Calibre, su marco
        // y lo de adentro (ronda 12, C3).
        .environment(\.formPaper, Theme.sunken)
        .noticeAlert(model.library.tidyReport?.notDone == nil ? "Ordené tu biblioteca" : "No ordené tu biblioteca", message: Binding(
            // El informe vive en la biblioteca: si saliste de Ajustes mientras ordenaba, sale al volver.
            get: { model.library.tidyReport.map(describe) }, set: { if $0 == nil { model.library.tidyReport = nil } }
        ), back: "Volver a Ajustes")
        .errorAlert("No pude mover tu Gabinete", message: $errorMessage, back: "Volver a Ajustes")
        .errorAlert("Quedaron copias en este dispositivo", message: $removalError, back: "Volver a Ajustes",
                    retry: "Intentar de nuevo", onRetry: { freeSpace(remainingCopies) },
                    onBack: { remainingCopies = [] })
        .preferredColorScheme(mode.colorScheme)
    }
}

extension SettingsScreen {
    /// En el iPhone, una hoja con todas las tarjetas; en la Mac, una pestaña por tarjeta (MX-B),
    /// como los Ajustes de toda app de Mac. Las tarjetas son las mismas.
    @ViewBuilder
    private var pages: some View {
        #if os(macOS)
        TabView(selection: $macTab) {
            tab("Gabinete", "archivebox") { cabinetSection }.tag(2)
            tab("Lectura", "book") { readingCard }.tag(1)
            tab("Apariencia", "circle.lefthalf.filled") { appearanceCard }.tag(0)
            tab("Datos", "info.circle") { bookDataCard }.tag(3)
            tab("Conexiones", "point.3.connected.trianglepath.dotted") {
                connectionsCard
                Colophon(version: Self.version)
                    .padding(.top, Theme.Space.xl)
            }
            .tag(4)
        }
        .sheet(item: $macPage, onDismiss: { googleKey = MetadataKeys.google ?? "" }) { page in
            NavigationStack {
                Group {
                    switch page {
                    case .rules: RulesScreen()
                    case .sources: DataSourcesScreen()
                    case .connector(let connector): ConnectorScreen(connector: connector)
                    case .location: CabinetLocationScreen()
                    case .recentlyDeleted: RecentlyDeletedScreen()
                    case .personal(let name): Edition.personalSources.first { $0.source.title == name }?.accountScreen(close: nil)
                    }
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { CloseButton(label: "Volver a Ajustes", style: .bar, mark: .back) { macPage = nil } }
                }
            }
            .environmentObject(model)
            .frame(width: Theme.Mac.settings, height: Theme.Mac.settingsPage)
        }
        #if DEBUG
        // Capturas: `-screenshot.demo settingsRules` abre Reglas y `settingsConnection`, la primera conexión.
        .task {
            try? await Task.sleep(for: .seconds(1))
            switch LaunchOptions.demo {
            case "settingsRules": macPage = .rules
            case "settingsConnection": macPage = Connector.allCases.first.map(MacSettingsPage.connector)
            default: break
            }
        }
        #endif
        #else
        // Una sola columna en una hoja de iOS, en todo aparato (2 dic 2026): Ajustes dentro de un pliego de
        // dos columnas (NativeSplit) subido a mano a la raíz se rehacía al cambiar quien lo abrió, perdía lo
        // que abrías adentro y dejaba el destello gris. Como los Ajustes de toda app de Apple: una lista y
        // lo que tocas encima, con su «atrás».
        NavigationStack(path: $path) {
            ScrollViewReader { scroller in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ScreenHeading(title: "Ajustes") { closesSettings }
                    // Lo que cuida tus libros primero (AO2), luego cómo lees y cómo se ve.
                    cabinetSection
                    readingCard
                    appearanceCard
                    bookDataCard
                    connectionsCard
                    Colophon(version: Self.version)
                        .padding(.top, Theme.Space.xl)
                        .id(Self.colophon)
                }
                .screenContent()
            }
            // Al doblar o desdoblar, los ajustes siguen donde ibas.
            .keepsScroll()
            #if DEBUG
            .task {
                guard let demo = LaunchOptions.demo, demo.hasPrefix("settings") else { return }
                try? await Task.sleep(for: .seconds(1))
                if demo == "settingsEnd" { scroller.scrollTo(Self.colophon, anchor: .bottom) }
                if demo == "settingsMiddle" { scroller.scrollTo(Self.bookData, anchor: .center) }
                if demo == "settingsCabinet" || demo == "settingsTidy" { scroller.scrollTo(Self.cabinet, anchor: .center) }
                if demo == "settingsTidy" { confirmingTidy = true }
                if demo == "settingsRules" { path.append(SettingsPage.rules) }
                if demo == "settingsSources" { path.append(SettingsPage.sources) }
                if demo == "settingsConnection", let first = Connector.allCases.first { path.append(SettingsPage.connector(first)) }
                if demo == "settingsCalibre" { migratingCalibre = true }
            }
            #endif
            }
            // Las tarjetas sobre un papel un poco más hondo que el de la app (AJ-8).
            .background(Theme.sunken.ignoresSafeArea())
            .settingsPages()
            .pushedScreen(bar: false)
        }
        #endif
    }

    private var closesSettings: some View {
        SettingsClose { dismiss() }
    }

    #if os(macOS)
    /// Una pestaña de Ajustes en la Mac: su tarjeta sobre el papel hondo, con lugar para
    /// entrar a Reglas o a una conexión. Sin «Listo»: la ventana se cierra con ⌘W.
    private func tab(_ title: String, _ symbol: String, @ViewBuilder _ card: () -> some View) -> some View {
        // Sin desplazarse: la ventana toma el alto de cada pestaña, como en toda app de Mac.
        NavigationStack {
            VStack(alignment: .leading, spacing: 0) { card() }
                .screenContent()
                .background(Theme.sunken.ignoresSafeArea())
                .pushedScreen()
        }
        .tabItem { Label(title, systemImage: symbol) }
    }
    #endif

    private var appearanceCard: some View {
        SettingsCard(title: "Apariencia") {
            PageSwatchPicker(options: AppearanceMode.allCases, selection: $mode, title: \.title, tone: \.tone)
                .padding(.vertical, Theme.Space.l)
        }
    }

    private var readingCard: some View {
        SettingsCard(title: "Lectura",
                     help: "Anoto tu tiempo y tus palabras de cada sesión en tu carpeta. Nada sale de tus aparatos.") {
            ReadingArt(counter: showsCounter, summary: showsSummary)
        } content: {
            ToggleRow(title: "Contador de palabras", detail: "Las palabras que llevas, al pie.", isOn: $showsCounter)
            ToggleRow(title: "Resumen al cerrar el libro", detail: "Tiempo, avance y subrayados de la sesión.", isOn: $showsSummary)
        }
    }

    private var bookDataCard: some View {
        SettingsCard(title: "Datos de los libros",
                     help: "Busco portadas y datos en Open Library; con tus reglas los dejo como te gustan.") {
            BookDataArt(source: googleKey.isEmpty ? "Open Library" : "Open Library y Google")
                .id(Self.bookData)
        } content: {
            let rules = LinkRow(title: "Reglas de autores y etiquetas",
                                value: model.library.rules.isEmpty ? "Ninguna" : "\(model.library.rules.authors.count + model.library.rules.tags.count)")
            #if os(macOS)
            Button { macPage = .rules } label: { rules }
                .buttonStyle(.plain)
            #else
            NavigationLink(value: SettingsPage.rules) { rules }
                .buttonStyle(.plain)
            #endif
        }
    }

    private var connectionsCard: some View {
        SettingsCard(title: "Conexiones",
                     help: "Cada servicio con tu propia llave, en tu Llavero de iCloud. Gabinete no tiene servidor.") {
            ConnectionsArt(services: [.init(letter: "G", name: "Google", connected: !googleKey.isEmpty)]
                + Edition.personalSources.map { .init(letter: String($0.source.title.prefix(1)), name: $0.source.title, connected: $0.isConnected) }
                + Connector.allCases.map {
                    .init(letter: String($0.title.prefix(1)), name: $0.title, connected: connectors.isConnected($0))
                })
            .id(Self.connections)
        } content: {
            // Toda llave en un solo lugar (AG2): Google Books junto a Readwise y Hardcover.
            let google = LinkRow(title: "Google Books", value: googleKey.isEmpty ? "Sin conectar" : "Conectado", status: !googleKey.isEmpty)
            #if os(macOS)
            Button { macPage = .sources } label: { google }
                .buttonStyle(.plain)
            #else
            NavigationLink(value: SettingsPage.sources) { google }
                .buttonStyle(.plain)
            #endif
            // Lo personal (Z-Library) también aquí, junto a las demás conexiones, no solo en Buscar.
            ForEach(Edition.personalSources, id: \.source.title) { personal in
                let row = LinkRow(title: personal.source.title, value: personal.isConnected ? "Conectada" : "Sin conectar", status: personal.isConnected)
                #if os(macOS)
                Button { macPage = .personal(personal.source.title) } label: { row }
                    .buttonStyle(.plain)
                #else
                NavigationLink(value: SettingsPage.personal(personal.source.title)) { row }
                    .buttonStyle(.plain)
                #endif
            }
            ForEach(Connector.allCases) { connector in
                let connected = connectors.isConnected(connector)
                let row = LinkRow(title: connector.title, value: connected ? "Conectado" : "Sin conectar", status: connected)
                #if os(macOS)
                Button { macPage = .connector(connector) } label: { row }
                    .buttonStyle(.plain)
                #else
                NavigationLink(value: SettingsPage.connector(connector)) { row }
                    .buttonStyle(.plain)
                #endif
            }
        }
    }

    /// «Tu Gabinete» (TG-1): el dibujo de la carpeta con dónde vive y sus cifras, y lo
    /// que se hace con ella.
    private var cabinetSection: some View {
        // Sin nota (AM2): el dibujo ya dice dónde vive y qué hay dentro.
        SettingsCard(title: "Tu Gabinete") {
            CabinetArt(place: place,
                       folder: model.library.isLocal ? "Gabinete" : model.library.cabinet.lastPathComponent,
                       books: model.library.books.count,
                       notes: model.notes.notes.count,
                       moving: model.library.moving || LaunchOptions.cabinet == "moving")
                .id(Self.cabinet)
        } content: {
            // TG1: dónde se guarda, una pantalla adentro.
            let location = LinkRow(title: "Dónde se guarda", value: model.library.moving ? "Moviendo…" : placeName)
            #if os(macOS)
            Button { macPage = .location } label: { location }
            #else
            NavigationLink(value: SettingsPage.location) { location }
            #endif
            if !model.library.isLocal { spaceRows }
            // B2: lo que borraste, 30 días, por si lo quieres de vuelta.
            if !model.library.recentlyDeleted.isEmpty {
                let deleted = LinkRow(title: RecentlyDeletedCopy.title, value: "\(model.library.recentlyDeleted.count)")
                #if os(macOS)
                Button { macPage = .recentlyDeleted } label: { deleted }
                #else
                NavigationLink(value: SettingsPage.recentlyDeleted) { deleted }
                #endif
            }
            Button {
                #if os(macOS)
                // En la Mac, en su propia ventana: dentro de Ajustes el selector de carpetas salía
                // recortado, sin «Abrir» a la vista (migración de Calibre, 3 dic 2026).
                openWindow(id: CalibreMigrationScreen.windowID)
                #else
                migratingCalibre = true
                #endif
            } label: { LinkRow(title: "Traer mi biblioteca de Calibre") }
                .disabled(busy || model.addBooksBlocked != nil)
            // Mientras bajo tu biblioteca de iCloud no muevo el Gabinete, no cambio de carpeta ni
            // traigo nada de Calibre (auditorías 6 y 8): una sola razón para las tres.
            if let blocked = model.cabinetChangeBlocked ?? model.addBooksBlocked, !busy {
                ReasonLine(blocked)
                    .padding(.vertical, Theme.Space.s)
            }
            // Un trabajo de toda la biblioteca a la vez (auditoría 4): te digo por qué lo demás espera.
            if let reason = model.library.busyReason, !model.library.moving, !model.library.tidying {
                ReasonLine(reason)
                    .padding(.vertical, Theme.Space.s)
            }
            if model.library.tidying {
                LoadingLine(text: "Ordenando tu biblioteca…")
                    .frame(minHeight: Theme.Size.row)
            } else {
                Button { confirmingTidy = true } label: { LinkRow(title: "Ordenar la biblioteca") }
                    // Mientras bajo tu biblioteca de iCloud, apagado; su razón va arriba, con las demás.
                    .disabled(busy || model.cabinetChangeBlocked != nil)
                    // Toda pregunta es un aviso al centro con su botón para quedarse a la vista (regla 7):
                    // como globo (`confirmationDialog` en iOS 26) escondía «Dejarla como está» (auditoría 8).
                    .question("¿Ordenar tu biblioteca como Calibre?", isPresented: $confirmingTidy) {
                        Button("Ordenar la biblioteca") { Task { await model.library.tidy() } }
                        Button("Dejarla como está", role: .cancel) {}
                    } message: {
                        Text("Reviso cada libro y muevo a su carpeta de Calibre (autor y título) los que no están donde deben. Solo muevo: no borro nada, y lo que no esté en el catálogo se queda donde está.")
                    }
            }
        }
        .buttonStyle(.plain)
    }

    /// AL1 · Espacio: lo que pesa en iCloud, lo que ocupa aquí y un botón para liberar.
    @ViewBuilder private var spaceRows: some View {
        let here = DeviceKind.current.thisOne
        if let space {
            FactRow(label: "Tu biblioteca en iCloud", value: CloudFiles.sizeText(space.total))
            FactRow(label: "En \(here)", value: "\(CloudFiles.sizeText(space.here)) · \(space.booksHere) \(space.booksHere == 1 ? "libro" : "libros")")
            // EX6: lo que está bajando, cuánto lleva y cómo pararlo.
            ForEach(DownloadCenter.shared.active, id: \.file) { item in
                HStack {
                    FactRow(label: "Bajando · \(title(of: item.file))", value: item.done.percentText)
                    DownloadButton(file: item.file)
                }
            }
            if !space.finishedHere.isEmpty {
                Button { freeSpace(space.finishedHere) } label: {
                    LinkRow(title: "Quitar de \(here) los que ya leíste · \(CloudFiles.sizeText(space.finishedBytes))")
                }
                .disabled(removingCopies)
                .accessibilityHint("Siguen en tu biblioteca de iCloud y se vuelven a bajar al abrirlos.")
            }
        } else {
            LoadingLine(text: "Midiendo tu biblioteca…")
                .frame(minHeight: Theme.Size.row)
                .task(id: model.library.books.count) { space = await model.library.measureSpace() }
        }
    }

    /// El título del libro de ese archivo (o el nombre del archivo, si no está en el catálogo).
    private func title(of file: URL) -> String {
        model.library.books.first { model.library.fileURL(for: $0)?.standardizedFileURL == file }?.title
            ?? file.deletingPathExtension().lastPathComponent
    }

    private func freeSpace(_ files: [URL]) {
        guard !removingCopies else { return }
        let cabinet = model.library.cabinet
        removingCopies = true
        Task {
            defer { removingCopies = false }
            let usage = await model.library.measureSpace()
            guard cabinet == model.library.cabinet else { return }
            let pending = files.filter(Set(usage.finishedHere).contains)
            let failed = await Task.detached(priority: .utility) {
                LocalCopies.failures(in: pending, remove: CloudFiles.removeFromDevice)
            }.value
            self.space = nil
            model.library.objectWillChange.send()
            guard cabinet == model.library.cabinet, let first = failed.first else { return }
            remainingCopies = failed
            removalError = LocalCopies.message(total: pending.count, failed: failed.count, title: title(of: first))
        }
    }

    /// Otro trabajo de toda la biblioteca está corriendo: mover, traer de Calibre y ordenar esperan.
    private var busy: Bool { model.library.busyReason != nil }

    /// Dónde vive el Gabinete: este dispositivo, iCloud Drive (con sus carpetas de en
    /// medio) u otra carpeta.
    private var place: CabinetArt.Place {
        #if DEBUG
        switch LaunchOptions.cabinet {
        case "icloud": return .iCloud(path: nil)
        case "icloudNested": return .iCloud(path: "Libros › Lectura")
        case "folder": return .folder("Dropbox")
        default: break
        }
        #endif
        if model.library.isLocal { return .device(.current) }
        let parent = model.library.cabinet.deletingLastPathComponent().standardizedFileURL.path
        if let range = parent.range(of: "com~apple~CloudDocs") {
            let middle = parent[range.upperBound...].split(separator: "/").joined(separator: " › ")
            return .iCloud(path: middle.isEmpty ? nil : middle)
        }
        if parent.contains("Mobile Documents") { return .iCloud(path: nil) }
        return .folder(model.library.cabinet.deletingLastPathComponent().lastPathComponent)
    }

    /// Dónde vive, en pocas palabras, para la fila «Dónde se guarda».
    private var placeName: String {
        switch place {
        case .iCloud: "iCloud"
        case .device: "Solo \(DeviceKind.current.thisOne)"
        case .folder(let name): name
        }
    }

    private static let colophon = "colofon"
    private static let bookData = "datos"
    private static let cabinet = "gabinete"
    private static let connections = "conexiones"

    /// «0.1.0 · 310»: la versión y el número de compilación (los commits de `main`, lo pone `scripts/instalar-iphone.sh`),
    /// para saber qué compilación tienes instalada (Fernando, 1 dic 2026).
    static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? ""
        guard let build = info?["CFBundleVersion"] as? String, !build.isEmpty else { return short }
        return "\(short) · \(build)"
    }

    private func run(_ action: @escaping () async throws -> Void) {
        Task {
            do {
                try await action()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func describe(_ report: LibraryStore.TidyReport) -> String {
        // No ordené nada: digo por qué (auditoría 9, B5).
        if let notDone = report.notDone { return notDone }
        var lines = ["Revisé \(report.checked.counted("libro", "libros")); \(report.relocated.counted("cambió", "cambiaron")) de carpeta para quedar como en Calibre."]
        if !report.missing.isEmpty {
            lines.append("Sin archivo: \(report.missing.prefix(Theme.Lists.preview).joined(separator: ", "))\(report.missing.count > Theme.Lists.preview ? "…" : "").")
        }
        if !report.strays.isEmpty {
            lines.append("Carpetas que no están en el catálogo: \(report.strays.count). No borré nada.")
        }
        return lines.joined(separator: "\n")
    }
}

#if os(macOS)
/// Lo que se abre en una hoja sobre los Ajustes de la Mac.
enum MacSettingsPage: Identifiable {
    case rules
    case sources
    case connector(Connector)
    case location
    case recentlyDeleted
    case personal(String)

    var id: String {
        switch self {
        case .rules: "reglas"
        case .sources: "fuentes"
        case .location: "ubicacion"
        case .recentlyDeleted: "borrados"
        case .connector(let connector): connector.rawValue
        case .personal(let name): name
        }
    }
}
#endif

#if os(iOS)
/// Lo que se abre desde Ajustes (Reglas, una conexión) como valor de la pila: en el pliego va a la
/// página derecha, como Traer de Calibre. Con un enlace a una vista se empujaba en la lista, y la
/// derecha se quedaba en blanco (ronda 3 del Duo, B3 y B4).
enum SettingsPage: Hashable {
    case rules
    case sources
    case connector(Connector)
    case location
    case recentlyDeleted
    /// Una fuente de la edición personal (Z-Library), por su nombre.
    case personal(String)
}

extension View {
    /// Dónde se arma cada `SettingsPage`: en la lista y en la página derecha. En la derecha (`closing`)
    /// cada página lleva la ✕ que cierra Ajustes, a la orilla de su barra.
    func settingsPages(closing: (() -> Void)? = nil) -> some View {
        navigationDestination(for: SettingsPage.self) { page in
            Group {
                switch page {
                case .rules: RulesScreen()
                case .sources: DataSourcesScreen()
                case .connector(let connector): ConnectorScreen(connector: connector)
                case .location: CabinetLocationScreen()
                case .recentlyDeleted: RecentlyDeletedScreen()
                case .personal(let name): Edition.personalSources.first { $0.source.title == name }?.accountScreen(close: nil)
                }
            }
            .id(page)
            .openedPage()
            .modifier(SettingsPageClose(closing: closing))
            // El papel hondo de Ajustes también en sus páginas (ronda 10, A7).
            .environment(\.formPaper, Theme.sunken)
        }
    }
}

/// La ✕ de Ajustes en una página abierta a la derecha (Reglas, una conexión): a la orilla de su barra o,
/// a medio abrir, en la franja bajo el pliegue (ronda 7, C5).
private struct SettingsPageClose: ViewModifier {
    let closing: (() -> Void)?
    @Environment(\.bridgeBelow) private var bridgeBelow
    @Environment(\.panelCovers) private var covered

    func body(content: Content) -> some View {
        content.toolbar {
            if let closing, !(covered && bridgeBelow != nil) {
                // En la franja, a la derecha como todo cierre: sola iba al centro (ronda 9, B7).
                if bridgeBelow != nil, #available(iOS 26.0, *) { ToolbarSpacer(.flexible, placement: .bottomBar) }
                ToolbarItem(placement: bridgeBelow != nil ? .bottomBar : .topBarTrailing) {
                    CloseButton(label: "Cerrar Ajustes", style: .bar) { closing() }
                }
            }
        }
    }
}
#endif

/// La ✕ de Ajustes junto al título; a medio abrir sobre la mesa baja a la franja bajo el pliegue,
/// con el «atrás» de lo de arriba: arriba se ve, abajo se toca (R2-D7-B; ronda 7, C5).
private struct SettingsClose: View {
    let close: () -> Void
    @Environment(\.bridgeBelow) private var bridgeBelow
    @Environment(\.panelCovers) private var covered

    var body: some View {
        #if os(iOS)
        if bridgeBelow != nil {
            // Tapada por un panel (Traer de Calibre), la franja no la ofrece: asomaba como media luna (ronda 10, B9).
            Color.clear.frame(width: Theme.Size.collapsed, height: Theme.Size.collapsed).toolbar {
                if !covered {
                    if #available(iOS 26.0, *) { ToolbarSpacer(.flexible, placement: .bottomBar) }
                    ToolbarItem(placement: .bottomBar) { CloseButton(label: "Cerrar Ajustes", style: .bar, action: close) }
                }
            }
        } else {
            CloseButton(label: "Cerrar Ajustes", style: .glass, action: close)
        }
        #else
        CloseButton(label: "Cerrar Ajustes", style: .glass, action: close)
        #endif
    }
}

#if os(iOS)
extension View {
    /// Abre Ajustes, de una sola columna, desde donde sea (2 dic 2026): la hoja de iOS, o una página con el
    /// Duo abierto. Nunca a lo ancho de las dos páginas con dos columnas adentro: ahí no se podía entrar a
    /// nada y salía el destello gris.
    func settingsSheet(isPresented: Binding<Bool>) -> some View {
        modifier(SettingsSheet(isPresented: isPresented))
    }
}

/// El engrane de Ajustes: el mismo, arriba a la derecha, en las cuatro pestañas (AJ1, 2 dic 2026), antes
/// del acento verde de la pantalla. Abre Ajustes por su cuenta; ninguna pantalla lo arma a mano.
struct SettingsButton: View {
    /// Capturas automáticas: `-screenshot.screen settings` abre Ajustes (una vez, desde el Cuaderno).
    var opensForCapture = false
    @EnvironmentObject private var model: AppModel

    var body: some View {
        IconButton(systemImage: "gearshape", label: "Ajustes") { model.settingsShown = true }
            .onAppear { if opensForCapture, LaunchOptions.screen == "settings" { model.settingsShown = true } }
    }
}

private struct SettingsSheet: ViewModifier {
    @Binding var isPresented: Bool
    @EnvironmentObject private var model: AppModel

    func body(content: Content) -> some View {
        // La hoja de iOS; con el Duo abierto, en una página (nunca sobre el pliego ni a lo ancho de las dos).
        content.sidePanel(isPresented: $isPresented) {
            SettingsScreen().environmentObject(model)
        }
    }
}
#endif

/// Quitar una copia local puede fallar sin afectar a las demás.
enum LocalCopies {
    static func failures(in files: [URL], remove: (URL) throws -> Void) -> [URL] {
        files.filter { file in
            do { try remove(file); return false }
            catch { return true }
        }
    }

    static func message(total: Int, failed: Int, title: String) -> String {
        let removed = (total - failed).counted("copia", "copias")
        let rest = failed == 1 ? "Queda «\(title.isolated)»." : "Quedan \(failed.counted("copia", "copias")), entre ellas «\(title.isolated)»."
        return "Quité \(removed). \(rest) Los originales siguen en iCloud."
    }
}
