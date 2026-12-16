import LectoraCore
import SwiftUI

/// Claves de la bienvenida.
enum WelcomeKeys {
    /// Ya se vio la bienvenida en este dispositivo.
    static let seen = "bienvenida.vista"
}

/// Primer arranque, en tres pasos: dónde vive tu Gabinete, tus libros y
/// (si quieres) Readwise. Se puede saltar todo; todo se cambia luego en Ajustes.
struct WelcomeScreen: View {
    enum Step: Int, CaseIterable {
        case hello, place, books, readwise
    }

    enum Place: Equatable {
        case current, device, folder(URL)

        func target(current: URL) -> URL {
            switch self {
            case .current: current
            case .device: CabinetLocation.local
            case .folder(let url): url
            }
        }

        func change(from current: URL, hasLibrary: (URL) -> Bool) -> Change? {
            let destination = target(current: current)
            guard current.standardizedFileURL != destination.standardizedFileURL else { return nil }
            if CabinetLocation.isLocal(destination) { return .local }
            return hasLibrary(destination) ? .open(destination) : .move(destination)
        }
    }

    enum Change: Equatable {
        case local, open(URL), move(URL)

        var action: String {
            switch self {
            case .local: "Usar la carpeta de este dispositivo"
            case .open: "Abrir la biblioteca que ya está ahí"
            case .move: "Mover mi Gabinete ahí"
            }
        }

        func explanation(fromLocal: Bool) -> String {
            switch self {
            case .local: "Abro la carpeta de este dispositivo. La biblioteca actual se queda donde está."
            case .open: "Abro la biblioteca elegida. La actual se queda donde está."
            case .move:
                fromLocal ? "Copio tus libros y notas, compruebo la copia y luego borro la de este dispositivo."
                    : "Copio tus libros y notas y compruebo la copia. La biblioteca anterior se queda donde está."
            }
        }
    }

    /// Las dos salidas de cada paso, con el mismo nombre en el iPhone (en la barra) y en la Mac (al pie).
    static let skipTitle = "Ir a la biblioteca"
    static let backTitle = "Volver al paso anterior"

    @EnvironmentObject private var model: AppModel
    @ObservedObject private var connectors = ConnectorsStore.shared
    @AppStorage(WelcomeKeys.seen) private var seen = false
    @Environment(\.dismiss) private var dismiss
    @State private var step: Step = {
        #if DEBUG
        // Capturas: `-screenshot.step place|books|readwise` abre la bienvenida en ese paso.
        if let name = LaunchOptions.welcomeStep, let step = ["place": Step.place, "books": .books, "readwise": .readwise][name] { return step }
        #endif
        return .hello
    }()
    #if os(macOS)
    /// En la Mac la hoja mide lo que mide su paso, sin pasar de la ventana más chica.
    @State private var contentHeight: CGFloat = Theme.Mac.sheetMax
    #endif
    @State private var place: Place = .current
    @State private var confirming: Change?
    private var chosen: String? {
        let destination = place.target(current: model.library.cabinet)
        return CabinetLocation.isLocal(destination) ? nil : CabinetLocation.displayName(destination)
    }
    @State private var choosingFolder = false
    @State private var migratingCalibre = false
    @State private var importingBooks = false
    @State private var connectingReadwise = false
    @State private var working = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            content
                .disabled(working)
                // Adentro de su pila también: la pila de navegación vuelve a pedir el pie que el Duo cerrado
                // acostado reserva sin pintar, y el pie de cada paso flotaba con 110 pt vacíos debajo
                // (ronda 11, A3 y A4).
                .trimsDeadBottom()
            #if os(macOS)
            .frame(width: Theme.Mac.welcome, height: min(contentHeight, Theme.Mac.sheetMax))
            #endif
            #if os(iOS)
            // Sin barra: las salidas van en el contenido, alineadas con el margen (las cápsulas de iOS
            // no lo seguían y «Ir a la biblioteca» cambiaba de lugar y de forma en cada paso, ronda 3, A3 y A4).
            .pushedScreen(bar: false)
            #else
            .pushedScreen()
            #endif
            .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { result in
                switch result {
                case .success(let folder): place = .folder(folder)
                case .failure(let error): errorMessage = error.localizedDescription
                }
            }
            .sidePanel(isPresented: $migratingCalibre) { CalibreMigrationScreen(finishTitle: "Seguir con la bienvenida").environmentObject(model) }
            .sidePanel(isPresented: $connectingReadwise, closeLabel: "Volver a la bienvenida", typing: true) {
                NavigationStack { ConnectorScreen(connector: .readwise) }
            }
            .question("¿Cambiar la carpeta del Gabinete?", item: $confirming) { change in
                Button(change.action) { apply(change) }
                Button("Volver a elegir", role: .cancel) {}
            } message: { change in
                Text(change.explanation(fromLocal: model.library.isLocal))
            }
            .errorAlert("No pude usar esa carpeta", message: $errorMessage, back: "Elegir otra carpeta")
        }
        .interactiveDismissDisabled(working)
    }

    /// Cada paso en dos partes: la pregunta (el paso, su título y qué es) y la respuesta (las opciones
    /// y su botón). En un iPhone de pie van una bajo otra, como siempre; acostado, lado a lado, así el
    /// botón se ve sin desplazar; con el Duo abierto, cada una en su página (`Spread`).
    @ViewBuilder private var content: some View {
        #if os(iOS)
        // El botón del paso e «Ir a la biblioteca» van fijos al pie de la respuesta, siempre en el mismo
        // lugar: debajo de las tarjetas «Usar esta carpeta» no se veía sin desplazar (ronda 3, A2).
        Spread {
            stepView(.question)
        } trailing: {
            stepView(.answer)
        } footer: {
            VStack(spacing: Theme.Space.xs) {
                if let main { WelcomeMainButton(main: main) }
                // En tinta, como toda acción: en gris parecía apagado (ronda 3, A3). Con Readwise
                // conectado, «Ir a mi Gabinete» ya hace lo mismo.
                if !(step == .readwise && connectors.isConnected(.readwise)) {
                    TextAction(title: Self.skipTitle) { finish() }
                }
            }
        }
        #else
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.xl) {
                stepView(.whole)
                if let main { WelcomeMainButton(main: main) }
                // La hoja de la Mac no enseña los botones de la barra: saltar y volver van al pie.
                WelcomeExits(back: step == .hello ? nil : goBack) { finish() }
            }
            .screenContent()
            // Una hoja no tiene la barra de la ventana que deja su aire arriba.
            .padding(.top, Theme.Space.screenTopInSheet)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        #endif
    }

    /// Volver, arriba a la izquierda y en el margen de la pregunta (en la Mac va al pie).
    @ViewBuilder private var stepBack: some View {
        #if os(iOS)
        TextAction(title: Self.backTitle, action: goBack)
        #endif
    }

    private var stepCount: some View {
        Text("Paso \(step.rawValue) de \(Step.allCases.count - 1)")
            .font(.footnote)
            .foregroundStyle(Theme.tertiaryInk)
    }

    @ViewBuilder private func stepView(_ part: WelcomePart) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.xl) {
            if step != .hello, part != .answer {
                // Volver y el paso en un renglón si caben: uno bajo otro, la tarjeta de abajo quedaba
                // cortada por la raya del pie con el Duo cerrado (ronda 5, A8).
                #if os(iOS)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: Theme.Space.l) { stepBack; Spacer(minLength: 0); stepCount }
                    VStack(alignment: .leading, spacing: 0) { stepBack; stepCount }
                }
                #else
                // En la Mac «Volver» va al pie: el paso se queda a la izquierda, donde estaba (ronda 6, C15).
                stepCount
                #endif
            }
            switch step {
            case .hello: HelloStep(part: part)
            case .place:
                PlaceStep(part: part, place: $place, chosen: chosen,
                          working: working, inAppCloud: !model.library.isLocal && CabinetLocation.isAppCloud(model.library.cabinet),
                          chooseFolder: { choosingFolder = true })
            case .books:
                BooksStep(part: part, count: model.library.books.count,
                          importing: model.library.progressLine,
                          importFraction: model.library.progressFraction,
                          blocked: model.addBooksBlocked,
                          calibre: { migratingCalibre = true },
                          add: { if model.addBooksBlocked == nil { importingBooks = true } }) {
                    step = .readwise
                }
                // Un selector de archivos por vista: este va aquí y el de la carpeta, en la raíz.
                .fileImporter(isPresented: part == .question ? .constant(false) : $importingBooks,
                              allowedContentTypes: LibraryStore.importableTypes,
                              allowsMultipleSelection: true) { model.finishImport($0) }
            case .readwise:
                ReadwiseStep(part: part, connected: connectors.isConnected(.readwise),
                             connect: { connectingReadwise = true })
            }
        }
    }

    /// El botón principal del paso, si lo tiene: en el iPhone, fijo al pie; en la Mac, bajo el paso.
    private var main: WelcomeMain? {
        switch step {
        case .hello: WelcomeMain(title: "Preparar mi Gabinete", action: { step = .place })
        case .place: WelcomeMain(title: "Usar esta carpeta", disabled: working, action: confirmPlace)
        case .books: model.library.books.isEmpty ? nil : WelcomeMain(title: "Seguir con mis libros", action: { step = .readwise })
        case .readwise: connectors.isConnected(.readwise) ? WelcomeMain(title: "Ir a mi Gabinete", action: { finish() }) : nil
        }
    }

    /// Toda salida cierra la bienvenida (auditoría 5): se anota que ya la viste y se cierra aquí
    /// mismo. Antes se cerraba solo si «vista» cambiaba, y al volver a ella desde el vacío (ya vista)
    /// ninguna salida la cerraba.
    private func finish() {
        seen = true
        dismiss()
    }

    private func goBack() { step = Step(rawValue: step.rawValue - 1) ?? .hello }

    private func confirmPlace() {
        guard !working else { return }
        confirming = place.change(from: model.library.cabinet, hasLibrary: CabinetLocation.hasLibrary(in:))
        if confirming == nil { step = .books }
    }

    private func apply(_ change: Change) {
        guard !working else { return }
        working = true
        Task {
            defer { working = false }
            do {
                switch change {
                case .local: try model.library.useLocalCabinet()
                case .open(let folder): try model.library.use(cabinet: folder)
                case .move(let folder): try await model.library.move(toCabinet: folder)
                }
                place = .current
                step = .books
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

/// Qué parte de un paso se pinta: la pregunta, la respuesta o todo (la Mac).
private enum WelcomePart { case question, answer, whole }

/// «Gabinete»: qué es, en dos frases.
private struct HelloStep: View {
    var part: WelcomePart = .whole
    @Environment(\.windowLayout) private var window

    /// Con el pliegue de lado a lado (el Duo abierto de pie), las dos frases van con su título en la mitad
    /// de arriba: solas abajo, arriba quedaba un título con 200 pt vacíos (ronda 6, B17). En una ventana baja
    /// (el Duo cerrado acostado) también: a la derecha, el párrafo quedaba arriba y el título abajo a la
    /// izquierda, y se leía al revés (ronda 8, A23; ronda 9, A3).
    private var textWithTitle: Bool { window.fold?.axis == .horizontal || window.isShort }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            // La marca y el título juntos, en la pregunta: lado a lado, la marca sola quedaba 30 pt más
            // abajo que el título de la otra columna (ronda 3, A5). En el margen, como el título: centrada
            // sobre un título a la izquierda no se alineaba con nada (ronda 4, A22).
            if part != .answer {
                BrandMark(alignment: .leading)
                    .padding(.bottom, Theme.Space.xxl)
                Text("Para leer y pensar")
                    .screenTitleFont()
            }
            if part == .whole || (part == .question) == textWithTitle {
                Text("Tus libros, tus subrayados y tus notas, juntos en una carpeta tuya. Sin servidor: lo que guardas se queda en tus dispositivos y lo abres también con Calibre y Obsidian.")
                    .font(.body)
                    .foregroundStyle(Theme.secondaryInk)
            }
        }
    }
}

/// Dónde vive tu Gabinete.
private struct PlaceStep: View {
    var part: WelcomePart = .whole
    @Binding var place: WelcomeScreen.Place
    /// Nombre de la carpeta elegida, si ya se eligió una.
    let chosen: String?
    let working: Bool
    /// IC1: la biblioteca ya se pasó sola a iCloud Drive › Gabinete; no hay nada que elegir.
    var inAppCloud = false
    let chooseFolder: () -> Void
    private let device = DeviceKind.current

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            if part != .answer {
                Text("¿Dónde vive tu Gabinete?").screenTitleFont()
                Text("Una carpeta con dos partes: Biblioteca, con la forma de Calibre, y Notas, que abre también Obsidian.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryInk)
            }
            if part != .question { answer }
        }
    }

    @ViewBuilder private var answer: some View {
        if inAppCloud { cloudAnswer } else { choices }
    }

    /// Ya vive en iCloud: lo explico en vez de preguntar.
    @ViewBuilder private var cloudAnswer: some View {
        CloudTripArt()
        OptionRow(systemImage: "icloud", title: "En iCloud Drive › Gabinete",
                  detail: "Ya está ahí, sin que hagas nada. Tu \(device.name) y tu \(device.partner.name) ven los mismos libros, notas y subrayados.",
                  selected: true)
        OptionRow(systemImage: "arrow.down.circle", title: "Cada libro baja cuando lo abres",
                  detail: "Ves toda tu biblioteca, pero solo ocupa espacio lo que lees. La nube en la portada dice cuánto pesa.")
        OptionRow(systemImage: "pencil", title: "Lo que cambias llega a todos lados",
                  detail: "Si corriges un título aquí, tu \(device.partner.name) lo ve también. Sin AirDrop ni cables.")
    }

    @ViewBuilder private var choices: some View {
        Button { place = .device } label: {
            OptionRow(systemImage: device.symbol, title: device.here,
                      detail: "\(device.localFolder). Puedes moverlo a iCloud Drive después.",
                      selected: chosen == nil)
        }
        .buttonStyle(.plain)
        Button(action: chooseFolder) {
            OptionRow(systemImage: "icloud", title: chosen ?? "En iCloud Drive",
                      detail: "Elige o crea una carpeta «Gabinete». Si tu \(device.partner.name) ya tiene uno ahí, uso ese: así tu \(device.name) y tu \(device.partner.name) comparten todo.",
                      selected: chosen != nil)
        }
        .buttonStyle(.plain)
        .disabled(working)
        if working {
            LoadingLine(text: "Preparando la carpeta…")
        }
    }
}

/// Tus libros: traerlos de Calibre, añadir archivos o empezar sin nada.
private struct BooksStep: View {
    var part: WelcomePart = .whole
    let count: Int
    /// «Añadiendo 3 de 32…» si hay una importación en curso.
    let importing: String?
    let importFraction: Double?
    /// Por qué no puedo traer ni añadir libros ahora (bajo tu biblioteca de iCloud, auditoría 6).
    let blocked: String?
    let calibre: () -> Void
    let add: () -> Void
    let next: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            if part != .answer { question }
            if part != .question { answer }
        }
    }

    @ViewBuilder private var question: some View {
        Text("Tus libros").screenTitleFont()
        if let importing {
            // Se ve que trabaja: puedes seguir y los libros terminan de llegar solos.
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                Text(importing)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryInk)
                ThinProgress(value: importFraction ?? 0)
            }
        } else {
            Text(count == 0 ? "EPUB, PDF, MOBI y cómics propios, sin DRM." : "Ya hay \(count.counted("libro", "libros")) en tu Gabinete.")
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryInk)
        }
    }

    @ViewBuilder private var answer: some View {
        Group {
            Button(action: calibre) {
                // Traer, no un estante: con el dibujo de los estantes decía dos cosas (ronda 7, A30).
                OptionRow(systemImage: "square.and.arrow.down", title: "Traer mi biblioteca de Calibre",
                          detail: "Libros, datos, portadas, series y subrayados. No toco Calibre.")
            }
            Button(action: add) {
                OptionRow(systemImage: "plus", title: "Añadir archivos",
                          detail: "Desde \(DeviceKind.current.files), iCloud Drive o donde los tengas.")
            }
        }
        .buttonStyle(.plain)
        .disabled(blocked != nil)
        if let blocked {
            ReasonLine(blocked)
        }
        // Sin libros, la salida es discreta: lo importante es traerlos. Con libros, «Seguir con mis
        // libros» es el botón del paso, al pie.
        if count == 0 {
            QuietButton(title: "Empezar sin libros", action: next)
        }
    }
}

/// Readwise, si lo usas.
private struct ReadwiseStep: View {
    var part: WelcomePart = .whole
    let connected: Bool
    let connect: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            if part != .answer {
                Text("¿Usas Readwise?").screenTitleFont()
                Text("Tus subrayados van y vienen: los de Gabinete van a Readwise, y llegan los de Kindle y tus otras fuentes. Hardcover y lo demás está en Ajustes › Conexiones.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryInk)
            }
            if part != .question { answer }
        }
    }

    @ViewBuilder private var answer: some View {
        Button(action: connect) {
            // El eslabón de las conexiones, como en Ajustes (ronda 7, A29).
            OptionRow(systemImage: "link", title: connected ? "Readwise conectado" : "Conectar Readwise",
                      detail: "Con tu llave de readwise.io/access_token.", selected: connected)
        }
        .buttonStyle(.plain)
        // Sin conectar, la salida es una sola: «Ir a la biblioteca», al pie. «Ahora no» hacía lo
        // mismo sin decirlo (auditoría 8). Conectado, «Ir a mi Gabinete» es el botón del paso.
    }
}

/// El botón principal de un paso: qué dice, si se puede tocar y qué hace.
private struct WelcomeMain {
    let title: String
    var disabled = false
    let action: () -> Void
}

/// El único botón oscuro de cada paso.
private struct WelcomeMainButton: View {
    let main: WelcomeMain

    var body: some View {
        PrimaryButton(title: main.title, fillsWidth: true, action: main.action)
            .disabled(main.disabled)
    }
}

#if os(macOS)
/// Las salidas de la bienvenida en la Mac, al pie de cada paso: la hoja de la Mac no enseña los
/// botones de la barra, y sin ellas no había cómo saltarla ni volver (auditoría 2).
private struct WelcomeExits: View {
    let back: (() -> Void)?
    let skip: () -> Void

    var body: some View {
        VStack(spacing: Theme.Space.s) {
            Hairline()
            ButtonPair {
                if let back { QuietButton(title: WelcomeScreen.backTitle, action: back) }
                QuietButton(title: WelcomeScreen.skipTitle, action: skip)
            }
        }
    }
}
#endif
