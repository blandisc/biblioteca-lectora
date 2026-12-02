import LectoraCore
import SwiftUI

/// Preferencias de lectura de la hoja «Aa».
enum ReaderKeys {
    static let font = "reader.font"
    static let scale = "reader.scale"
    static let theme = "reader.theme"
    static let autoNight = "reader.autoNight"
    static let flow = "reader.flow"
    /// Qué dice el pie de la página (tocándolo se elige).
    static let footer = "reader.footer"
    /// Una vibración muy ligera al pasar a la página siguiente.
    static let haptics = "reader.haptics"
    /// Cómo se pasa la hoja en páginas.
    static let turn = "reader.turn"
    /// La hendidura: por frase o palabra por palabra, y a cuántas palabras por minuto.
    static let slitUnit = "reader.slitUnit"
    static let slitPace = "reader.slitPace"
}

/// Cómo se pasa la hoja en páginas (se elige en «Aa»).
enum ReaderTurnStyle: String, CaseIterable, Identifiable {
    /// La hoja se dobla con el dedo, papel mate, sin brillo.
    case matte
    /// La hoja se desliza de lado, como papel sobre la mesa.
    case slide
    /// El texto se desvanece y aparece el de la página nueva.
    case fade
    /// Cambia al instante.
    case none
    var id: Self { self }

    var name: String {
        switch self {
        case .matte: "Hoja"
        case .slide: "Deslizar"
        case .fade: "Fundido"
        case .none: "Sin animación"
        }
    }

    var symbol: String {
        switch self {
        case .matte: "rectangle.portrait"
        case .slide: "rectangle.portrait.on.rectangle.portrait"
        case .fade: "circle.lefthalf.filled"
        case .none: "bolt"
        }
    }
}

/// Lo que dice abajo, en el pie de la página, mientras lees.
enum ReaderFooter: String, CaseIterable, Identifiable {
    case chapterTime, bookTime, page, percent
    var id: Self { self }

    /// Cómo se llama en el menú del pie.
    var name: String {
        switch self {
        case .chapterTime: "Tiempo del capítulo"
        case .bookTime: "Tiempo del libro"
        case .page: "Página"
        case .percent: "Porcentaje"
        }
    }
}

/// Cómo se avanza en el libro: de página en página (deslizando de lado) o
/// continuo, hacia abajo y sin cortes, de un capítulo al siguiente.
enum ReaderFlow: String, CaseIterable, Identifiable {
    case paged, scrolled
    var id: Self { self }

    var name: String {
        switch self {
        case .paged: "Páginas"
        case .scrolled: "Continuo"
        }
    }

    var detail: String {
        switch self {
        case .paged: "Deslizas de lado"
        case .scrolled: "Bajas sin cortes"
        }
    }

    var symbol: String {
        switch self {
        case .paged: "doc.plaintext"
        case .scrolled: "scroll"
        }
    }

    /// Leer el modo fuera de una vista.
    static var current: ReaderFlow {
        UserDefaults.standard.string(forKey: ReaderKeys.flow).flatMap(ReaderFlow.init) ?? .paged
    }

    /// Si la ventana pone el libro en dos páginas sin preguntar: el Duo abierto y acostado (el pliegue
    /// de arriba abajo). Ahí continuo era una columna con la otra página vacía (decisión L-1, 1 dic 2026).
    static func spreadOnly(in window: WindowLayout) -> Bool { window.fold?.axis == .vertical }

    /// El modo que se ve: el elegido, o páginas donde la ventana pone el libro abierto.
    static func shown(_ chosen: ReaderFlow, in window: WindowLayout) -> ReaderFlow {
        spreadOnly(in: window) ? .paged : chosen
    }
}

/// Pocas tipografías y buenas, todas incluidas en iOS y macOS.
enum ReaderFont: String, CaseIterable, Identifiable {
    case newYork, charter, iowan, sans
    var id: Self { self }

    var name: String {
        switch self {
        case .newYork: "New York"
        case .charter: "Charter"
        case .iowan: "Iowan"
        case .sans: "San Francisco"
        }
    }

    /// Nombre corto para el mosaico.
    var short: String {
        switch self {
        case .sans: "SF"
        default: name
        }
    }

    var detail: String {
        switch self {
        case .newYork: "La serif de Apple"
        case .charter: "Clásica y compacta"
        case .iowan: "Cálida, de libro"
        case .sans: "Sin serifas, nítida"
        }
    }

    /// Pila de fuentes CSS para el WebView.
    var css: String {
        switch self {
        case .newYork: "ui-serif, 'New York', Georgia, serif"
        case .charter: "Charter, 'Bitstream Charter', Georgia, serif"
        case .iowan: "'Iowan Old Style', Georgia, serif"
        case .sans: "-apple-system, system-ui, sans-serif"
        }
    }

    /// La muestra «Aa» de cada letra, del mismo tamaño en las cuatro: `fixedSize` porque una
    /// fuente propia con `size:` crece con la letra de iOS y la del sistema no.
    func preview(size: CGFloat) -> Font {
        switch self {
        case .newYork: .system(size: size, design: .serif) // ds-exception: fuente del lector
        case .charter: .custom("Charter", fixedSize: size) // ds-exception: fuente del lector
        case .iowan: .custom("Iowan Old Style", fixedSize: size) // ds-exception: fuente del lector
        case .sans: .system(size: size) // ds-exception: fuente del lector
        }
    }
}

/// Fondo de la página. «Auto» sigue el modo claro u oscuro de la app.
enum ReaderTheme: String, CaseIterable, Identifiable {
    case auto, paper, white, night, black
    var id: Self { self }

    var title: String {
        switch self {
        case .auto: "Auto"
        case .paper: "Papel"
        case .white: "Blanco"
        case .night: "Noche cálida"
        case .black: "Negro"
        }
    }
}

/// Colores resueltos de la página para un tema.
struct ReaderPalette: Equatable {
    var background: Color
    var text: String
    var link: String
    /// Modo de la interfaz sobre la página (los botones y las hojas del lector).
    var scheme: ColorScheme

    /// El color del texto para pintarlo en la app (muestras de «Aa»).
    var textColor: Color { Color(hex: UInt32(text.dropFirst(), radix: 16) ?? 0) } // ds-exception: paleta del lector

    static let paper = ReaderPalette(background: Color(hex: Theme.Paper.light), text: Theme.Paper.css(Theme.Paper.inkLight), link: Theme.Green.css(dark: false), scheme: .light) // ds-exception: paleta del lector
    static let white = ReaderPalette(background: Color(hex: 0xFFFFFF), text: Theme.Paper.css(Theme.Paper.inkLight), link: Theme.Green.css(dark: false), scheme: .light) // ds-exception: paleta del lector
    static let darkPaper = ReaderPalette(background: Color(hex: Theme.Paper.dark), text: "#DAD6CE", link: Theme.Green.css(dark: true), scheme: .dark) // ds-exception: paleta del lector
    static let night = ReaderPalette(background: Color(hex: 0x2B2420), text: "#E8D9C4", link: Theme.Green.css(dark: true), scheme: .dark) // ds-exception: paleta del lector
    static let black = ReaderPalette(background: Color(hex: 0x000000), text: "#BDB8AE", link: Theme.Green.css(dark: true), scheme: .dark) // ds-exception: paleta del lector

    /// `appIsDark` es el modo que manda (`SystemAppearance.isDark(mode:)`). Los fondos de día
    /// (Papel y Blanco) siguen al modo oscuro con su par de noche, como en Libros de Apple:
    /// antes, con «Papel» elegido, el libro se quedaba en claro con iOS en oscuro (UX-1b).
    /// Noche cálida y Negro son de noche siempre.
    static func resolve(_ theme: ReaderTheme, autoNight: Bool, appIsDark: Bool, now: Date = Date()) -> ReaderPalette {
        switch theme {
        case .paper: return appIsDark ? .darkPaper : .paper
        case .white: return appIsDark ? .black : .white
        case .night: return .night
        case .black: return .black
        case .auto:
            let hour = Calendar.current.component(.hour, from: now)
            if autoNight && (hour >= 20 || hour < 7) { return .night }
            return appIsDark ? .darkPaper : .paper
        }
    }
}

/// El claro u oscuro que manda en el lector: el de Ajustes › Apariencia o, con «Sistema», el
/// de iOS (o de la Mac). Se lee de la escena o del sistema y no de la vista: el lector le pone su
/// modo a su pantalla y, leído de ahí, se quedaba pegado en claro aunque iOS pasara a oscuro (UX-1b).
@MainActor
final class SystemAppearance: ObservableObject {
    static let shared = SystemAppearance()
    @Published private(set) var isSystemDark = false
    #if os(iOS)
    private var registration: (any UITraitChangeRegistration)?
    #else
    private var observer: NSObjectProtocol?
    #endif

    private init() {}

    /// Oscuro según lo que elegiste en Apariencia.
    func isDark(mode: AppearanceMode) -> Bool {
        switch mode {
        case .light: false
        case .dark: true
        case .system: isSystemDark
        }
    }

    /// Empieza a seguir al sistema (una vez; el lector lo llama al abrir).
    func start() {
        #if os(iOS)
        guard registration == nil,
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        isSystemDark = scene.traitCollection.userInterfaceStyle == .dark
        registration = scene.registerForTraitChanges([UITraitUserInterfaceStyle.self]) { [weak self] (scene: UIWindowScene, _: UITraitCollection) in
            self?.isSystemDark = scene.traitCollection.userInterfaceStyle == .dark
        }
        #else
        guard observer == nil else { return }
        read()
        observer = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("AppleInterfaceThemeChangedNotification"), object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.read() }
        }
        #endif
    }

    #if os(macOS)
    private func read() {
        isSystemDark = UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"
    }
    #endif
}

/// Hoja «Aa»: tipografía, páginas o continuo, tamaño, fondo y noche cálida automática.
struct ReaderAppearanceSheet: View {
    /// El libro va en dos páginas sin preguntar (el Duo abierto y acostado): en vez de elegir entre
    /// páginas y continuo, la hoja lo dice (decisión L-1).
    let spreadOnly: Bool

    init(spreadOnly: Bool = false) {
        self.spreadOnly = spreadOnly
        _turnsShown = State(initialValue: ReaderFlow.current == .paged || spreadOnly)
    }
    @AppStorage(ReaderKeys.font) private var font: ReaderFont = .newYork
    @AppStorage(ReaderKeys.scale) private var scale = 1.0
    @AppStorage(ReaderKeys.theme) private var theme: ReaderTheme = .auto
    @AppStorage(ReaderKeys.autoNight) private var autoNight = true
    @AppStorage(ReaderKeys.flow) private var flow: ReaderFlow = .paged
    @AppStorage(ReaderKeys.haptics) private var haptics = true
    @AppStorage(ReaderKeys.turn) private var turnStyle: ReaderTurnStyle = .matte
    /// El modo de la app: con «Automático», el tema sigue al claro u oscuro de iOS.
    @AppStorage(AppearanceKeys.mode) private var mode: AppearanceMode = .system
    @ObservedObject private var system = SystemAppearance.shared
    @Environment(\.dynamicTypeSize) private var typeSize
    /// El alto de la hoja «Aa»: el de su contenido. Para cambiarlo animado se pasa
    /// de un alto al otro (como al arrastrarla); asignado directo, iOS lo cambia de golpe.
    /// Abierta como panel en una página (`SidePanel`), no como hoja.
    @Environment(\.closePanel) private var inPanel
    /// En una página o la mitad de arriba la hora y el wifi caen sobre el renglón de «Letra» y su ✕.
    @Environment(\.panelBelowClock) private var panelBelowClock
    /// Se abre como hoja o como panel: `SheetDismiss` cierra los dos (ronda 11, C5).
    private let dismiss = SheetDismiss()
    @Environment(\.openerHeight) private var openerHeight
    /// Si el contenido pasa de `Window.peekSheetShare` de la ventana: entonces se desplaza.
    @State private var tall = false
    @State private var detent = PresentationDetent.height(Theme.Size.appearanceSheet)
    @State private var detents: Set<PresentationDetent> = [.height(Theme.Size.appearanceSheet)]
    @State private var measured = false
    /// Ya se abrió la hoja: lo que aparezca de aquí en adelante entra animado.
    @State private var opened = false
    /// La fila de la hoja ocupa su lugar / ya se desvaneció (se va en dos tiempos).
    @State private var turnsShown: Bool
    @State private var turnsFaded = false

    private var palette: ReaderPalette {
        ReaderPalette.resolve(theme, autoNight: autoNight, appIsDark: system.isDark(mode: mode))
    }

    var body: some View {
        sized
            // Toda la hoja toma el tema que eliges: papel, tinta y mosaicos.
            .environment(\.colorScheme, palette.scheme)
            .presentationBackground(palette.background)
            .animation(Theme.Motion.standard, value: theme)
            .animation(Theme.Motion.standard, value: font)
            .sensoryFeedback(.selection, trigger: scale)
            .sensoryFeedback(.selection, trigger: theme)
            .sensoryFeedback(.selection, trigger: font)
            .sensoryFeedback(.selection, trigger: turnStyle)
            .onAppear { opened = true }
            .presentationDragIndicator(.visible)
    }

    /// Lo que ocupa la hora arriba de la ventana (su margen seguro de UIKit).
    private static var clockInset: CGFloat {
        #if os(iOS)
        let window = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows).first(where: \.isKeyWindow)
        return window?.safeAreaInsets.top ?? 0
        #else
        0
        #endif
    }

    @ViewBuilder
    private var sized: some View {
        if inPanel != nil {
            // En una página (o en la mitad de abajo) el alto es el que hay: siempre se desplaza. Sin
            // desplazarse, lo de abajo se cortaba en la mitad de abajo del Duo abierto de pie. Con aire al
            // final: la última fila tocaba la orilla y la raya de inicio pasaba encima (ronda 5, B28).
            // Sin barra propia: su ✕ va en el renglón de «Letra», como en la hoja; la barra vacía dejaba
            // 40 pt de aire muerto arriba (1 dic 2026).
            // Sin su barra, el panel empieza en la orilla de arriba (el libro no deja márgenes): la ✕ quedaba
            // bajo la hora y se cortaba con el Duo abierto de pie (1 dic 2026). Baja lo que ocupa la hora.
            ScrollView { content }
                .onGeometryChange(for: CGSize.self) { $0.size } action: { panelSize = $0 }
                .contentMargins(.top, panelBelowClock ? Self.clockInset : 0, for: .scrollContent)
                // Abajo ya está el margen de la raya de inicio: con 24 pt más sobraban ~80 pt vacíos (1 dic 2026).
                .contentMargins(.bottom, Theme.Space.s, for: .scrollContent)
                .background(palette.background.ignoresSafeArea())
        } else if typeSize.isAccessibilitySize {
            // Con la letra más grande no cabe en una hoja a su medida: va a todo lo alto y se desplaza.
            ScrollView { content }
                .presentationDetents([.large])
        } else {
            // Pegado arriba, aunque la hoja aún no tenga su alto nuevo: lo de arriba nunca baja; al
            // crecer, la hoja sube y lo nuevo aparece desde abajo. Si no cabe en
            // `Window.peekSheetShare` de la ventana, abre a esa altura y se desplaza (A15).
            ScrollView {
                content
                    // Nunca se aprieta: mientras la hoja cambia de alto, los textos que se
                    // encogen para caber (los de «Fondo») se achicaban y volvían a crecer.
                    .fixedSize(horizontal: false, vertical: true)
                    // La hoja mide lo que mide su contenido: sin espacio muerto abajo.
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { resize(to: $0) }
            }
            .scrollDisabled(!tall)
            .scrollBounceBehavior(.basedOnSize)
            .frame(minHeight: Theme.Size.collapsed, maxHeight: .infinity, alignment: .top)
            .presentationDetents(detents, selection: $detent)
        }
    }

    private func resize(to height: CGFloat) {
        let peek = WindowLayout.peekSheet(content: height, opener: openerHeight, share: Theme.Window.peekSheetShare)
        tall = peek.tall
        let target = PresentationDetent.height(peek.height)
        // Más alta que su tope, también se puede subir a todo lo alto.
        let settled: Set<PresentationDetent> = tall ? [target, .large] : [target]
        // Ya la subiste a todo lo alto: se queda ahí.
        guard target != detent, !(tall && detent == .large) else { detents = settled; return }
        // Al abrir, sin animación: la hoja sale ya con su alto.
        guard measured else { measured = true; detents = settled; detent = target; return }
        detents = settled.union([detent])
        Task { @MainActor in
            withAnimation(Theme.Motion.sheet) { detent = target }
            try? await Task.sleep(for: .seconds(Theme.Motion.sheetSettle))
            if detent == target { detents = settled }
        }
    }

    /// Dos tiempos, para que nada se cruce: al irse, la fila se desvanece en su
    /// lugar y después se cierra el hueco (y la hoja «Aa» se acorta) con la misma
    /// curva; al volver, se abre el hueco y los mosaicos entran solos en cascada.
    private func moveTurns(_ shows: Bool) {
        if shows {
            turnsFaded = false
            withAnimation(Theme.Motion.sheet) { turnsShown = true }
            return
        }
        withAnimation(Theme.Motion.exit) { turnsFaded = true }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Theme.Motion.exitDuration))
            guard !showsTurns else { return }
            withAnimation(Theme.Motion.sheet) { turnsShown = false }
            turnsFaded = false
        }
    }

    private var showsTurnsHere: Bool {
        #if os(iOS)
        true
        #else
        false
        #endif
    }

    private var showsTurns: Bool {
        #if os(iOS)
        flow == .paged || spreadOnly
        #else
        false
        #endif
    }


    /// Dos columnas de letras; con la letra más grande, una sola («Ne…», «Sa…» se cortaban). En
    /// renglones de una `Grid`: los dos mosaicos de un renglón miden lo mismo aunque uno diga más
    /// (Iowan y San Francisco salían de alto distinto, ronda 3, A23).
    private var fontRows: [[ReaderFont]] {
        let count = typeSize.isAccessibilitySize ? 1 : wide ? ReaderFont.allCases.count : Theme.Size.fontColumns
        let fonts = ReaderFont.allCases
        return stride(from: 0, to: fonts.count, by: count).map { Array(fonts[$0..<min($0 + count, fonts.count)]) }
    }

    /// Un mosaico de «Letra»: su muestra, su nombre y qué la hace distinta. Llena el alto de su
    /// renglón, así los dos de un renglón miden lo mismo.
    private func fontTile(_ item: ReaderFont) -> some View {
        Button { font = item } label: {
            // Cuatro en un renglón (`wide`): la muestra arriba y el nombre debajo, entero; junto a ella,
            // «San Francisco» se cortaba en «San Francis…». Dos por renglón: lado a lado, sin medio mosaico
            // vacío (Fernando, 1 dic 2026).
            fontLayout {
                fontSample(item); fontNames(item)
            }
            .padding(.horizontal, Theme.Space.l)
            .padding(.vertical, Theme.Space.s)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous)
                    .strokeBorder(item == font ? Theme.ink : .clear, lineWidth: Theme.Size.quoteRule)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.name)
        .accessibilityAddTraits(item == font ? .isSelected : [])
    }

    private var fontLayout: AnyLayout {
        wide || twoColumns ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.xs)) : AnyLayout(HStackLayout(spacing: Theme.Space.s))
    }

    private var fontGrid: some View {
        Grid(horizontalSpacing: Theme.Space.s, verticalSpacing: Theme.Space.s) {
            ForEach(fontRows, id: \.self) { row in
                GridRow {
                    ForEach(row) { item in fontTile(item) }
                }
            }
        }
    }

    /// La muestra mide lo mismo en los cuatro mosaicos: el mismo tamaño en la misma caja, crezca o no
    /// el nombre de al lado.
    private func fontSample(_ item: ReaderFont) -> some View {
        Text("Aa")
            .font(item.preview(size: Theme.Space.xl))
            .lineLimit(1)
            // Alineada con su nombre: centrada en su caja de 44 quedaba más adentro que él.
            .frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget, alignment: .leading)
    }

    /// Nombre y detalle en dos renglones si no caben («Clásica y compa…»).
    private func fontNames(_ item: ReaderFont) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(item.name).font(.subheadlineMedium).lineLimit(Theme.Size.labelLines)
            Text(item.detail).font(.caption).foregroundStyle(Theme.secondaryInk).lineLimit(Theme.Size.labelLines)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// Una sola columna siempre; en un panel ancho (la mitad de abajo del Duo abierto de pie) se
    /// extiende: las cuatro letras en un renglón. Dos columnas partían la hoja en dos (Fernando, 1 dic 2026).
    private var wide: Bool { inPanel != nil && !twoColumns && panelWidth >= Theme.Size.appearanceWide }
    @State private var panelWidth: CGFloat = 0
    /// El alto y ancho del panel en su página o su mitad.
    @State private var panelSize: CGSize = .zero
    /// En un panel más ancho que alto (la mitad de abajo del Duo abierto de pie) va en dos columnas: en una
    /// sola medía ~650 pt en ~430 y había que desplazarse (Fernando, 1 dic 2026). La ✕ sigue arriba a la
    /// derecha: Letra va a la derecha.
    private var twoColumns: Bool {
        inPanel != nil && !typeSize.isAccessibilitySize && panelSize.width > panelSize.height
            && panelSize.width >= Theme.Size.appearanceWide
    }

    private var content: some View {
        // Más aire entre secciones (Letra, Página, Fondo) que dentro de cada una.
        Group {
            if twoColumns {
                // Repartido para que las dos columnas midan casi lo mismo (Fondo a la derecha se salía).
                HStack(alignment: .top, spacing: Theme.Space.xl) {
                    VStack(alignment: .leading, spacing: Theme.Space.l) { pageSection; backgroundSection }
                    VStack(alignment: .leading, spacing: Theme.Space.l) { letterSection; togglesSection }
                }
            } else {
                VStack(alignment: .leading, spacing: Theme.Space.xl) {
                    letterSection; pageSection; backgroundSection; togglesSection
                }
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, Theme.Space.xl)
        .padding(.top, Theme.Space.xl)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { panelWidth = $0 }
    }

    private var letterSection: some View {
            // Letra: cuatro mosaicos 2×2 con su «Aa», su nombre y qué la hace distinta.
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                // Siempre trae su ✕, en hoja y en su página: solo se cerraba arrastrándola (ronda 10, A4).
                // En el lugar de la derecha de su rótulo, como toda acción de una sección (ronda 11, C4).
                SectionHeader(title: "Letra") {
                    CloseButton(label: "Volver al libro", style: .glass) { dismiss() }
                }
                // El renglón mide lo que la ✕: colgaba 18 pt bajo el rótulo y casi tocaba los mosaicos con
                // el Duo abierto (1 dic 2026). Así su aire de abajo es el de siempre.
                .frame(minHeight: Theme.Size.tapTarget)
                .padding(.bottom, Theme.Space.s)
                // La muestra junto al nombre, siempre: arriba dejaba medio mosaico vacío a la derecha
                // (Fernando, 1 dic 2026). El nombre usa dos renglones si no cabe; con la letra más grande,
                // un mosaico por renglón.
                fontGrid
                sizeRow
            }
    }

    private var pageSection: some View {
            // Página: páginas o continuo y, en páginas, cómo se pasa la hoja. La
            // hoja «Aa» cambia de alto con la misma curva que se abre o cierra el
            // hueco, así lo de abajo no se mueve en la pantalla. Al irse, la fila se
            // desvanece rápido, antes de que el carril le pase encima; al volver,
            // primero se abre su lugar y luego entran los mosaicos en cascada.
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                SectionHeader("Página")
                    // En dos columnas, a la altura de «Letra», cuyo renglón mide lo que su ✕.
                    .frame(minHeight: twoColumns ? Theme.Size.tapTarget : nil)
                    .padding(.bottom, twoColumns ? Theme.Space.s : 0)
                if spreadOnly {
                    Text("Abierto, el libro va en dos páginas, como un libro. Continuo vuelve al doblarlo o girarlo.")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    SegmentedChoice(options: ReaderFlow.allCases, selection: $flow) { item in
                        Label(item.name, systemImage: item.symbol)
                    }
                }
                VStack(spacing: 0) {
                    if turnsShown && showsTurnsHere {
                        TurnStylePicker(selection: $turnStyle, entering: opened)
                            .opacity(turnsFaded ? 0 : Theme.Emphasis.rest)
                            .transition(.identity)
                    }
                }
            }
            .onChange(of: showsTurns) { _, shows in moveTurns(shows) }
    }

    private var backgroundSection: some View {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
            SectionHeader("Fondo")
            // Con la letra más grande, un fondo bajo otro, con su nombre al lado. Lado a lado, los
            // círculos van arriba y un nombre de dos renglones («Noche cálida») crece hacia abajo.
            AdaptiveStack(rowAlignment: .top) {
                ForEach(ReaderTheme.allCases) { item in
                    Button { theme = item } label: {
                        swatchLayout {
                            swatch(for: item)
                                // El «Aa» cabe en su círculo de 44: con AX5 salía «…» (auditoría 8).
                                .dynamicTypeSize(...Theme.Letter.fixedShapeLargest)
                                .frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget)
                                .overlay {
                                    Circle().strokeBorder(item == theme ? Theme.ink : Theme.track,
                                                          lineWidth: item == theme ? Theme.Size.quoteRule : Theme.Size.hairline)
                                }
                            Text(item.title)
                                .font(.caption)
                                .foregroundStyle(item == theme ? Theme.ink : Theme.secondaryInk)
                                // Dos renglones antes que achicarse: «Noche cálida» salía más chica que las demás.
                                .lineLimit(Theme.Size.labelLines)
                                .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .center)
                        }
                        .frame(maxWidth: .infinity, alignment: typeSize.isAccessibilitySize ? .leading : .center)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(item == theme ? .isSelected : [])
                }
            }

            }
    }

    private var togglesSection: some View {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
            Toggle("Noche cálida al atardecer", isOn: $autoNight)
                .disabled(theme != .auto)
                .font(.subheadline)
                .tint(Theme.accent)
            #if os(iOS)
            Toggle("Vibrar al pasar de página", isOn: $haptics)
                .font(.subheadline)
                .tint(Theme.accent)
            #endif
            }
    }


    private var swatchLayout: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(HStackLayout(spacing: Theme.Space.l)) : AnyLayout(VStackLayout(spacing: Theme.Space.s))
    }

    private var sizeRow: some View {
            HStack(spacing: Theme.Space.l) {
                Button { scale = max(Self.scales.lowerBound, scale - Self.scaleStep) } label: { Text("A").font(.footnote).sizeTarget() }
                    .accessibilityLabel("Letra más chica")
                sizeSlider
                    .accessibilityLabel("Tamaño de letra")
                Button { scale = min(Self.scales.upperBound, scale + Self.scaleStep) } label: { Text("A").font(.largeGlyph).sizeTarget() }
                    .accessibilityLabel("Letra más grande")
            }
            .buttonStyle(.plain)
    }

    /// Los tamaños de letra: nueve niveles, cada uno con su marca en la barra (`Theme.Reader`).
    private static let scales = Theme.Reader.fontScales
    private static let scaleStep = Theme.Reader.fontScaleStep

    /// La barra del tamaño, con una marca por nivel (iOS 26 las dibuja en la
    /// raya; antes, la barra sola).
    @ViewBuilder
    private var sizeSlider: some View {
        if #available(iOS 26, macOS 26, *) {
            Slider(value: $scale, in: Self.scales, step: Self.scaleStep) {
                Text("Tamaño de letra")
            } tick: { value in
                SliderTick(value)
            }
        } else {
            Slider(value: $scale, in: Self.scales, step: Self.scaleStep)
        }
    }

    @ViewBuilder
    private func swatch(for item: ReaderTheme) -> some View {
        switch item {
        case .auto:
            // Mitad papel de día, mitad papel de noche, con su «Aa» en cada tinta:
            // dice que sigue al claro u oscuro de iOS.
            let day = ReaderPalette.paper, night = ReaderPalette.darkPaper
            ZStack {
                Circle().fill(day.background)
                Text("Aa").font(.rowTitleMedium).foregroundStyle(day.textColor)
                ZStack {
                    Circle().fill(night.background)
                    Text("Aa").font(.rowTitleMedium).foregroundStyle(night.textColor)
                }
                .mask { HStack(spacing: 0) { Spacer(minLength: 0).frame(maxWidth: .infinity); Rectangle() } }
            }
        default:
            let palette = ReaderPalette.resolve(item, autoNight: false, appIsDark: false)
            Circle().fill(palette.background)
                .overlay {
                    Text("Aa").font(.rowTitleMedium)
                        .foregroundStyle(palette.textColor)
                }
        }
    }
}

/// Cómo se pasa la hoja: cuatro mosaicos con una hoja chiquita; la elegida pasa
/// en bucle con su estilo, para verlo sin leer. Si la fila aparece con la hoja ya
/// abierta (al volver a «Páginas»), los mosaicos suben un poco y aparecen uno tras
/// otro, igual que los del pie, y la muestra elegida empieza a pasar cuando ya
/// están quietos: nunca se mueven dos cosas a la vez en el mismo mosaico.
private struct TurnStylePicker: View {
    @Binding var selection: ReaderTurnStyle
    @State private var appeared: Bool
    @State private var settled: Bool

    init(selection: Binding<ReaderTurnStyle>, entering: Bool) {
        _selection = selection
        _appeared = State(initialValue: !entering)
        _settled = State(initialValue: !entering)
    }

    var body: some View {
        // Con la letra más grande, un estilo bajo otro, cada uno con su nombre entero.
        AdaptiveStack(spacing: Theme.Space.s) {
            ForEach(Array(ReaderTurnStyle.allCases.enumerated()), id: \.element) { index, item in
                Button { selection = item } label: {
                    IconTile(title: item.name, selected: item == selection) {
                        TurnPreview(style: item, active: item == selection && settled)
                            // Al elegirla (o al quedar quieta), empieza su vuelta desde cero.
                            .id([item == selection, settled])
                    }
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Pasar la hoja: \(item.name)")
                .accessibilityAddTraits(item == selection ? .isSelected : [])
                .opacity(appeared ? Theme.Emphasis.rest : 0)
                .offset(y: appeared ? 0 : Theme.Space.s)
                .animation(Theme.Motion.sheet.delay(Theme.Motion.cascade(index)),
                           value: appeared)
            }
        }
        .animation(Theme.Motion.select, value: selection)
        .onAppear { appeared = true }
        .task {
            guard !settled else { return }
            try? await Task.sleep(for: .seconds(Theme.Motion.enterSettle))
            settled = true
        }
    }
}

