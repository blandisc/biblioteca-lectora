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
}

/// Cuenta, conexiones y apariencia. Se abre desde el Cuaderno.
struct SettingsScreen: View {
    @EnvironmentObject private var model: AppModel
    /// Cierra la hoja o, en un pliego, su panel (`SidePanel`).
    private let dismiss = SheetDismiss()
    @ObservedObject private var connectors = ConnectorsStore.shared
    @AppStorage(SessionKeys.counter) private var showsCounter = true
    @AppStorage(SessionKeys.summary) private var showsSummary = true
    @AppStorage(AppearanceKeys.mode) private var mode: AppearanceMode = .system
    @AppStorage(MetadataKeys.googleKey) private var googleKey = ""
    @State private var choosingFolder = false
    @State private var migratingCalibre = false
    @State private var chosenFolder: URL?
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
        .sidePanel(isPresented: $migratingCalibre) {
            CalibreMigrationScreen().environmentObject(model)
        }
        // Todo Ajustes en su papel hondo: el lomo del pliego (ronda 11, B2) y el panel de Calibre, su marco
        // y lo de adentro (ronda 12, C3).
        .environment(\.formPaper, Theme.sunken)
        .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { result in
            switch result {
            case .success(let url): chosenFolder = url
            case .failure(let error): errorMessage = error.localizedDescription
            }
        }
        .question(dialogTitle, item: $chosenFolder) { folder in
            if CabinetLocation.hasLibrary(in: folder) {
                Button("Abrir la biblioteca que ya está ahí") { run { try model.library.use(cabinet: folder) } }
            } else {
                Button("Mover mi Gabinete ahí") { run { try await model.library.move(toCabinet: folder) } }
            }
            Button("Dejar el Gabinete donde está", role: .cancel) {}
        } message: { _ in
            Text(dialogMessage)
        }
        .noticeAlert(model.library.tidyReport?.notDone == nil ? "Ordené tu biblioteca" : "No ordené tu biblioteca", message: Binding(
            // El informe vive en la biblioteca: si saliste de Ajustes mientras ordenaba, sale al volver.
            get: { model.library.tidyReport.map(describe) }, set: { if $0 == nil { model.library.tidyReport = nil } }
        ), back: "Volver a Ajustes")
        .errorAlert("No pude mover tu Gabinete", message: $errorMessage, back: "Volver a Ajustes")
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
            tab("Apariencia", "circle.lefthalf.filled") { appearanceCard }.tag(0)
            tab("Lectura", "book") { readingCard }.tag(1)
            tab("Gabinete", "archivebox") { cabinetSection }.tag(2)
            tab("Datos", "info.circle") { bookDataCard }.tag(3)
            tab("Conexiones", "point.3.connected.trianglepath.dotted") {
                connectionsCard
                Colophon(version: Self.version)
                    .padding(.top, Theme.Space.xl)
            }
            .tag(4)
        }
        .sheet(item: $macPage) { page in
            NavigationStack {
                Group {
                    switch page {
                    case .rules: RulesScreen()
                    case .connector(let connector): ConnectorScreen(connector: connector)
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
        // Con el Duo abierto, su propio pliego (D1-B) con la lista | detalle de iOS (D-10C): los ajustes a
        // la izquierda y Tu Gabinete a la derecha, donde también se abre lo que tocas (Reglas, una
        // conexión). Si va en dos columnas se lee adentro del pliego (`InsideFold`): «Tu Gabinete» no se
        // repite a la izquierda.
        NativeSplit(path: $path) {
            InsideFold { _, split in
            ScrollViewReader { scroller in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // La ✕ va junto al título y se va con él al deslizar (UX-6b): en la barra, la
                    // cápsula «Cerrar Ajustes» flotaba sobre las tarjetas y apretaba el título. En el
                    // pliego va en el renglón del título de la página derecha (y en Reglas o una conexión
                    // abiertas ahí): junto a este título quedaba a media hoja, pegada al pliegue.
                    ScreenHeading(title: "Ajustes") {
                        if !split { closesSettings }
                    }
                    // AJ-D: cada grupo en su tarjeta, con el dibujo de lo que controla.
                    appearanceCard
                    readingCard
                    if !split { cabinetSection }
                    bookDataCard
                    connectionsCard
                    if !split {
                        Colophon(version: Self.version)
                            .padding(.top, Theme.Space.xl)
                            .id(Self.colophon)
                    }
                }
                .screenContent()
            }
            // Al doblar o desdoblar, los ajustes siguen donde ibas.
            .keepsScroll()
            #if DEBUG
            // Capturas: `-screenshot.demo settingsEnd` abre Ajustes ya al final; `settingsMiddle`, a media hoja;
            // `settingsCabinet`, en Tu Gabinete.
            .task {
                guard let demo = LaunchOptions.demo, demo.hasPrefix("settings") else { return }
                try? await Task.sleep(for: .seconds(1))
                if demo == "settingsEnd" { scroller.scrollTo(split ? Self.connections : Self.colophon, anchor: .bottom) }
                if demo == "settingsMiddle" { scroller.scrollTo(Self.bookData, anchor: .center) }
                if demo == "settingsCabinet" || demo == "settingsTidy" { scroller.scrollTo(Self.cabinet, anchor: .center) }
                // `settingsTidy` pide confirmar «Ordenar la biblioteca».
                if demo == "settingsTidy" { confirmingTidy = true }
                if demo == "settingsRules" { path.append(SettingsPage.rules) }
                if demo == "settingsConnection", let first = Connector.allCases.first { path.append(SettingsPage.connector(first)) }
                if demo == "settingsCalibre" { migratingCalibre = true }
            }
            #endif
            }
            }
            // Las tarjetas sobre un papel un poco más hondo que el de la app (AJ-8).
            .background(Theme.sunken.ignoresSafeArea())
            .settingsPages()
            .pushedScreen(bar: false)
        } placeholder: {
            // La página derecha del pliego: Tu Gabinete y el colofón, nunca un aviso vacío.
            ScrollViewReader { scroller in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        // La ✕ en el renglón del título, a la orilla de su página: así las dos páginas
                        // empiezan a la misma altura y la ✕ no cae bajo la hora y el wifi (ronda 5, B6,
                        // B13); junto al título de la izquierda quedaba pegada al pliegue (ronda 3, B5).
                        ScreenHeading(title: "") { closesSettings }
                        cabinetSection
                        Colophon(version: Self.version)
                            .padding(.top, Theme.Space.xl)
                    }
                    .screenContent()
                }
                #if DEBUG
                .task {
                    guard LaunchOptions.demo == "settingsCabinet" || LaunchOptions.demo == "settingsTidy" else { return }
                    try? await Task.sleep(for: .seconds(1))
                    scroller.scrollTo(Self.cabinet, anchor: .center)
                }
                #endif
            }
            .background(Theme.sunken.ignoresSafeArea())
            // Reglas o una conexión abiertas aquí siguen con la ✕ de Ajustes: son la primera pantalla de la
            // derecha, sin «atrás», y Ajustes se quedaba sin salida (ronda 6, B6).
            .settingsPages(closing: { dismiss() })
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
                     help: "Anoto cada sesión en tu carpeta. Nada sale de tus dispositivos.",
                     more: "Gabinete anota el tiempo, las palabras y cuánto sostuviste la atención en cada sesión.") {
            ReadingArt(counter: showsCounter, summary: showsSummary)
        } content: {
            ToggleRow(title: "Contador de palabras", isOn: $showsCounter)
            ToggleRow(title: "Resumen al cerrar el libro", isOn: $showsSummary)
        }
    }

    private var bookDataCard: some View {
        SettingsCard(title: "Datos de los libros",
                     help: "Portadas, sinopsis y datos salen de Open Library.",
                     more: "Google Books sin clave casi siempre está saturado; con una clave gratuita de Google Cloud también busco ahí.") {
            BookDataArt(source: googleKey.isEmpty ? "Open Library" : "Open Library y Google")
                .id(Self.bookData)
        } content: {
            LinkRow(title: "Fuente", value: googleKey.isEmpty ? "Open Library" : "Open Library y Google Books", chevron: false)
            FieldRow(title: "Clave de Google Books", prompt: "Pega tu clave", text: $googleKey)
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
            ConnectionsArt(services: Connector.allCases.map {
                .init(letter: String($0.title.prefix(1)), name: $0.title, connected: connectors.isConnected($0))
            })
            .id(Self.connections)
        } content: {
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
        SettingsCard(title: "Tu Gabinete",
                     help: "Tus libros con la forma de Calibre y tus notas como texto que abre también Obsidian.",
                     more: "Dentro hay dos carpetas: Biblioteca, con la misma forma que una de Calibre (puedes abrirla en Calibre y restaurar la base de datos), y Notas, en texto que abre también Obsidian. En iCloud Drive, tu iPhone y tu Mac usan la misma.") {
            CabinetArt(place: place,
                       folder: model.library.isLocal ? "Gabinete" : model.library.cabinet.lastPathComponent,
                       books: model.library.books.count,
                       notes: model.notes.notes.count,
                       moving: model.library.moving || LaunchOptions.cabinet == "moving")
                .id(Self.cabinet)
        } content: {
            if model.library.moving {
                LoadingLine(text: "Moviendo tu Gabinete…")
                    .frame(minHeight: Theme.Size.row)
            } else {
                Button { choosingFolder = true } label: { LinkRow(title: "Mover a otra carpeta o a iCloud Drive") }
                    .disabled(busy || model.cabinetChangeBlocked != nil)
                if !model.library.isLocal {
                    Button { run { try model.library.useLocalCabinet() } } label: { LinkRow(title: "Volver a la carpeta de este dispositivo") }
                        .disabled(busy || model.cabinetChangeBlocked != nil)
                }
            }
            Button { migratingCalibre = true } label: { LinkRow(title: "Traer mi biblioteca de Calibre") }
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

    private var dialogTitle: String {
        guard let folder = chosenFolder else { return "" }
        return CabinetLocation.hasLibrary(in: folder) ? "Ya hay un Gabinete aquí" : "¿Mover tu Gabinete a «\(folder.lastPathComponent.isolated)»?"
    }

    private var dialogMessage: String {
        guard let folder = chosenFolder else { return "" }
        if CabinetLocation.hasLibrary(in: folder) {
            return "Uso esa biblioteca (por ejemplo, la de tu Mac). La de este dispositivo se queda donde está."
        }
        return "Copio tus libros y notas, compruebo la copia y luego borro la de este dispositivo."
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
    case connector(Connector)

    var id: String {
        switch self {
        case .rules: "reglas"
        case .connector(let connector): connector.rawValue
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
    case connector(Connector)
}

extension View {
    /// Dónde se arma cada `SettingsPage`: en la lista y en la página derecha. En la derecha (`closing`)
    /// cada página lleva la ✕ que cierra Ajustes, a la orilla de su barra.
    func settingsPages(closing: (() -> Void)? = nil) -> some View {
        navigationDestination(for: SettingsPage.self) { page in
            Group {
                switch page {
                case .rules: RulesScreen()
                case .connector(let connector): ConnectorScreen(connector: connector)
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
