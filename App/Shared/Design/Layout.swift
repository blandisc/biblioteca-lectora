import LectoraCore
import SwiftUI

// Las piezas que acomodan cada pantalla al espacio que tiene (iPhone Duo, 27 nov 2026). Ninguna
// pregunta qué aparato es: leen la forma de la ventana (`WindowLayout`, del paquete) y su propio
// lugar en ella. Con ellas la misma pantalla sirve en un iPhone de pie (no cambia nada), un iPhone
// acostado y el Duo cerrado o abierto. Ver «iPhone Duo» en docs/sistema-diseno.md.

// MARK: - La forma de la ventana

extension EnvironmentValues {
    /// La forma de la ventana: pliegue, si es baja, franja al costado. La pone `.measuresWindow()`
    /// en la raíz de lo que ocupa toda la pantalla (las pestañas, el libro, la bienvenida).
    @Entry var windowLayout = WindowLayout()
    /// Dentro de un `SidePanel`: lo que lo cierra (las hojas lo usan por `SheetDismiss`).
    @Entry var closePanel: PanelClose? = nil
    /// El alto de la ventana que abrió la hoja (`sheetWindow`): una hoja que deja ver lo de atrás
    /// («Aa» sobre el libro) no pasa de una parte de ella.
    @Entry var openerHeight: CGFloat = 0
    /// Un panel arriba, bajo la hora y el wifi: su barra deja ese lugar libre (`.sheetActions`). En la
    /// mitad de abajo no hay hora (ronda 7, C7).
    @Entry var panelBelowClock = true
}

/// Lo que cierra un `SidePanel`. Dos son iguales siempre: el panel solo cambia de visible a oculto,
/// no de cierre, y así el entorno no rehace a sus hijos en cada vuelta.
struct PanelClose: Equatable {
    let action: () -> Void
    func callAsFunction() { action() }
    static func == (_: PanelClose, _: PanelClose) -> Bool { true }
}

extension View {
    /// Mide la ventana completa (con lo que ocupa el sistema) y la deja en el entorno.
    /// Va en la raíz de lo que ocupa toda la pantalla. En la Mac no hace nada: ahí manda la ventana.
    func measuresWindow() -> some View { modifier(WindowReader()) }
}

extension View {
    /// La forma de una hoja: otra ventana, del tamaño de la hoja, sin pliegue ni columna de pestañas
    /// (`WindowLayout.ownWindow`). Sin esto heredaba la de quien la abrió: Ajustes de pie se partía en dos
    /// mitades dentro de su hoja (ronda 4, C1 y C3).
    func sheetWindow() -> some View { modifier(SheetWindow()) }
}

private struct SheetWindow: ViewModifier {
    @Environment(\.windowLayout) private var window
    @State private var size: CGSize = .zero

    func body(content: Content) -> some View {
        content
            .trimsDeadBottom()
            .environment(\.windowLayout, window.ownWindow(size: size, shortHeight: Theme.Window.shortHeight))
            .environment(\.openerHeight, window.size.height)
            // Con sus márgenes seguros, como mide la ventana `measuresWindow`: sin ellos, una hoja media de un
            // iPhone de pie quedaba «baja» y se armaba como un iPhone acostado (ronda 5, C6).
            .onGeometryChange(for: CGSize.self) { proxy in
                let insets = proxy.safeAreaInsets
                return CGSize(width: proxy.size.width + insets.leading + insets.trailing,
                              height: proxy.size.height + insets.top + insets.bottom)
            } action: { size = $0 }
    }
}

private struct WindowReader: ViewModifier {
    @State private var measured = Measured()
    @State private var screen: ScreenPlace?
    /// La bisagra a medio abrir (`UIHingeInteraction`, R2-D4-B).
    @State private var halfOpen = false
    @State private var host = PanelHost()

    /// Lo que mide la ventana completa y lo que ocupa el sistema a cada lado.
    private struct Measured: Equatable {
        var size: CGSize = .zero
        var leading: CGFloat = 0
        var trailing: CGFloat = 0
    }

    /// La forma de la ventana. El pliegue sale de la pantalla (dónde está la ventana en ella), solo si
    /// lo que dice la pantalla de la ventana coincide con lo que se midió: al girar llegan un momento
    /// distintos (ronda 3 del Duo, C32).
    private var layout: WindowLayout {
        let fits = screen.map { abs($0.window.width - measured.size.width) < 1 && abs($0.window.height - measured.size.height) < 1 } ?? false
        return WindowLayout.make(size: measured.size, leading: measured.leading, trailing: measured.trailing,
                                 foldMinSide: Theme.Window.foldMinSide, shortHeight: Theme.Window.shortHeight,
                                 foldWidth: Theme.Space.fold, stripMin: Theme.Window.stripMin,
                                 screen: fits ? screen.map { ($0.window, $0.size) } : nil,
                                 halfOpen: halfOpen)
    }

    func body(content: Content) -> some View {
        #if os(iOS)
        let layout = layout
        content
            .trimsDeadBottom()
            .environment(\.panelHost, host)
            .environment(\.cardHost, host)
            .overlay { PanelHostLayer(host: host).environment(\.windowLayout, layout) }
            .environment(\.windowLayout, layout)
            .background { ScreenProbe { screen = $0 } hinge: { halfOpen = $0 }.accessibilityHidden(true) }
            .onGeometryChange(for: Measured.self) { proxy in
                let insets = proxy.safeAreaInsets
                return Measured(size: CGSize(width: proxy.size.width + insets.leading + insets.trailing,
                                             height: proxy.size.height + insets.top + insets.bottom),
                                leading: insets.leading, trailing: insets.trailing)
            } action: { measured = $0 }
        #else
        content
        #endif
    }
}

extension View {
    /// El pie que el sistema reserva sin pintar nada (el Duo cerrado y acostado deja 82 pt; la raya de
    /// inicio ocupa `Window.homeBar`): lo que sobra vuelve a la app. Sin esto la barra de pestañas, la
    /// tarjeta del libro y «Empezar a leer» flotaban a media pantalla con una franja vacía debajo (ronda 4,
    /// A4 y A8). Lo ponen la raíz de cada ventana (`measuresWindow`) y cada hoja (`sheetWindow`).
    func trimsDeadBottom() -> some View { modifier(DeadBottom()) }
}

private struct DeadBottom: ViewModifier {
    /// Lo que pasa de la raya de inicio, medido en la ventana de UIKit (SwiftUI ya no lo ve una vez recortado).
    @State private var excess: CGFloat = 0

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            .safeAreaPadding(.bottom, excess > 0 ? Theme.Window.homeBar : 0)
            .ignoresSafeArea(.container, edges: excess > 0 ? .bottom : [])
            .background { BottomProbe { excess = $0 }.accessibilityHidden(true) }
        #else
        content
        #endif
    }
}

#if os(iOS)
/// Lee de UIKit cuánto reserva la ventana al pie de más sobre la raya de inicio.
private struct BottomProbe: UIViewRepresentable {
    let report: (CGFloat) -> Void

    func makeUIView(context: Context) -> Probe {
        let probe = Probe()
        probe.isUserInteractionEnabled = false
        probe.report = report
        return probe
    }

    func updateUIView(_ probe: Probe, context: Context) { probe.report = report }

    final class Probe: UIView {
        var report: ((CGFloat) -> Void)?
        private var last: CGFloat?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            send()
        }

        override func safeAreaInsetsDidChange() {
            super.safeAreaInsetsDidChange()
            send()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            send()
        }

        private func send() {
            guard let window else { return }
            let excess = max(0, window.safeAreaInsets.bottom - Theme.Window.homeBar)
            guard excess != last else { return }
            last = excess
            let report = report
            DispatchQueue.main.async { report?(excess) }
        }
    }
}
#endif

/// Dónde está la ventana en la pantalla y cuánto mide la pantalla (`ScreenProbe`).
private struct ScreenPlace: Equatable {
    var window: CGRect
    var size: CGSize
}

#if os(iOS)
/// Lee de UIKit dónde está la ventana en su pantalla: SwiftUI no lo dice, y el pliegue es de la
/// pantalla (C32).
private struct ScreenProbe: UIViewRepresentable {
    let report: (ScreenPlace) -> Void
    /// Si la bisagra está a medio abrir; iOS solo lo dice a quien escucha la bisagra.
    let hinge: (Bool) -> Void

    func makeUIView(context: Context) -> Probe {
        let probe = Probe()
        probe.isUserInteractionEnabled = false
        probe.report = report
        probe.hinge = hinge
        #if compiler(>=6.4)
        if #available(iOS 27.1, *) {
            probe.addInteraction(UIHingeInteraction { [weak probe] _, update in
                probe?.hinge?(update.hinge?.status == .partiallyOpen)
            })
        }
        #endif
        return probe
    }

    func updateUIView(_ probe: Probe, context: Context) {
        probe.report = report
        probe.hinge = hinge
    }

    final class Probe: UIView {
        var report: ((ScreenPlace) -> Void)?
        var hinge: ((Bool) -> Void)?
        private var last: ScreenPlace?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            send()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            send()
        }

        private func send() {
            guard let window, let screen = window.windowScene?.screen else { return }
            let place = ScreenPlace(window: window.convert(window.bounds, to: screen.coordinateSpace), size: screen.bounds.size)
            guard place != last else { return }
            last = place
            let report = report
            DispatchQueue.main.async { report?(place) }
        }
    }
}
#endif

// MARK: - Dónde está algo en la ventana

extension GeometryProxy {
    /// Dónde está esta vista en la ventana, en puntos enteros. Las piezas que se acomodan según su
    /// propio lugar (`Spread`, `ReadingColumn`, `SidePanel`, `FoldSplit`) lo miden así: con decimales,
    /// una página que dependía de dónde quedaba se corría un pedacito, se volvía a medir y nunca se
    /// quedaba quieta (la Mesa con la letra más grande y el Duo abierto salía en blanco, ronda 1).
    var windowFrame: CGRect {
        let frame = self.frame(in: .global)
        return CGRect(x: frame.minX.rounded(), y: frame.minY.rounded(),
                      width: frame.width.rounded(), height: frame.height.rounded())
    }
}

// MARK: - Spread: el pliego

/// Una pantalla en dos partes: lo principal (`leading`) y su acompañante (`trailing`). La pieza
/// decide sola cómo van:
/// - **a cada lado del pliegue** si el pliegue de arriba abajo la cruza (el Duo abierto y acostado):
///   cada parte en su página, con su propio desplazamiento, y nada sobre el lomo;
/// - **una en cada mitad** si el pliegue de lado a lado la cruza (el Duo abierto y de pie): lo
///   principal arriba del pliegue y su acompañante abajo, al alcance del pulgar, cada una con su
///   desplazamiento, aunque lo principal no quepa entero arriba o la letra sea la más grande;
/// - **lado a lado** en una ventana baja (un iPhone acostado, el Duo cerrado acostado): la primera
///   con `Window.sideBySideShare` del ancho; con la letra más grande, una bajo otra;
/// - **una bajo otra**, en un solo desplazamiento, en todo lo demás: el iPhone de pie no cambia.
/// Entre las dos partes, una bajo otra, el aire que tenía cada pantalla antes de ser pliego:
/// `Space.spreadGap` (16) en la bienvenida, el Diario y la ficha, y `Space.deskGap` (32) en la Mesa.
/// Al girar o doblar, cada parte sigue donde ibas (`keepsScroll`) y el cambio se anima.
/// Mesa, ficha, Diario y bienvenida la usan; lista | detalle es `FoldSplit`.
/// `footer`: lo que se queda fijo al pie de la respuesta (`BottomBar`), siempre a la vista: al pie de la
/// pantalla si van una bajo otra, al pie de la segunda parte si no (la bienvenida: su botón quedaba
/// fuera de la vista bajo las tarjetas, ronda 3, A2).
struct Spread<Leading: View, Trailing: View, Footer: View>: View {
    /// El renglón cómodo (`ReadingColumn`) cuando van una bajo otra; `false` donde mandan las portadas.
    var measured = true
    /// El aire entre las dos partes cuando van una bajo otra: `Space.spreadGap`, o `Space.deskGap` en la Mesa.
    var gap: CGFloat = Theme.Space.spreadGap
    /// Con el pliegue de lado a lado (el Duo abierto de pie), una parte en cada mitad. La Mesa no: ahí
    /// eran dos pantallas pegadas, cada una con su desplazamiento, y la de arriba se cortaba en el pliegue
    /// (decisión M-2, 1 dic 2026); va en un solo desplazamiento, como en el iPhone.
    var halves = true
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing
    @ViewBuilder var footer: Footer
    @Environment(\.windowLayout) private var window
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var frame: CGRect = .zero
    /// Dónde iba cada parte, para seguir ahí cuando la pieza se rearma al girar o doblar.
    @State private var scroll = ScrollMemory()

    private enum Arrangement: Equatable {
        case stacked
        case pages(left: CGFloat)
        case halves(top: CGFloat)
        case sideBySide(first: CGFloat)
    }

    private var arrangement: Arrangement {
        #if os(iOS)
        if let pages = window.pages(of: frame, minPage: Theme.Window.minPage) {
            return .pages(left: pages.left.width)
        }
        // Con el pliegue de lado a lado, siempre una por mitad, aunque lo de arriba no quepa entero o la
        // letra sea la más grande: cada mitad se desplaza sola y nada cae en la arista (ronda 7, B6, B7, B9:
        // el mes del Diario y la Mesa con letra grande cruzaban el pliegue).
        if halves, let halves = window.halves(of: frame, minHalf: Theme.Window.minPage) {
            return .halves(top: halves.top.height)
        }
        if window.isShort, !typeSize.isAccessibilitySize, frame.width >= Theme.Window.minSideBySide {
            return .sideBySide(first: (frame.width * Theme.Window.sideBySideShare).rounded())
        }
        #endif
        return .stacked
    }

    var body: some View {
        Group {
            switch arrangement {
            case .stacked:
                ScrollView {
                    VStack(alignment: .leading, spacing: gap) {
                        VStack(alignment: .leading, spacing: 0) { leading }
                        VStack(alignment: .leading, spacing: 0) { trailing }
                    }
                    .screenContent(wide: !measured)
                }
                .keepsScroll("leading", in: scroll)
                .modifier(SpreadFooter(footer: footer))
            case .pages(let left):
                // Cada página usa lo suyo: la columna de pestañas de iOS va a la derecha y copiarla a la
                // izquierda dejaba 84 pt de aire muerto (1 dic 2026). Solo el libro empareja sus páginas.
                HStack(alignment: .top, spacing: 0) {
                    page("leading") { leading }.frame(width: left)
                    page("trailing") { trailing }.modifier(SpreadFooter(footer: footer, inPage: true)).frame(maxWidth: .infinity)
                }
            case .halves(let top):
                // Cada mitad deja libre su mitad del lomo, como las páginas: con la de arriba hasta el
                // pliegue mismo, al desplazarse un renglón quedaba en la arista (ronda 3, B26, B28).
                VStack(spacing: window.fold?.width ?? Theme.Space.joined) {
                    page("leading") { leading }.frame(height: max(Theme.Size.collapsed, top - window.spineHalf))
                    page("trailing") { trailing }.modifier(SpreadFooter(footer: footer)).frame(maxHeight: .infinity)
                }
            case .sideBySide(let first):
                HStack(alignment: .top, spacing: 0) {
                    page("leading") { leading }.frame(width: first)
                    page("trailing") { trailing }.modifier(SpreadFooter(footer: footer, inPage: true)).frame(maxWidth: .infinity)
                }
            }
        }
        // Al girar o doblar, el cambio de forma se anima en vez de saltar.
        .animation(Theme.Motion.standard, value: arrangement)
        .onGeometryChange(for: CGRect.self) { $0.windowFrame } action: { frame = $0 }
    }

    /// Una página: su desplazamiento (que recuerda dónde ibas), sus márgenes y, adentro, el renglón cómodo.
    private func page(_ key: String, @ViewBuilder _ content: () -> some View) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) { content() }
                .screenContent(wide: true)
        }
        .keepsScroll(key, in: scroll)
    }
}

extension Spread where Footer == EmptyView {
    init(measured: Bool = true, gap: CGFloat = Theme.Space.spreadGap, halves: Bool = true,
         @ViewBuilder leading: () -> Leading, @ViewBuilder trailing: () -> Trailing) {
        self.init(measured: measured, gap: gap, halves: halves, leading: leading, trailing: trailing, footer: { EmptyView() })
    }
}

extension View {
    /// Un botón fijo al pie de la pantalla («Mantener los datos de N libros»): en una `BottomBar`, y a
    /// medio abrir en la franja bajo el pliegue, como el de un `Spread` (R2-D7-B; ronda 9, B5).
    func pinnedFooter(shown: Bool = true, @ViewBuilder _ footer: () -> some View) -> some View {
        modifier(SpreadFooter(footer: footer(), shown: shown))
    }
}

/// El pie fijo de un `Spread` o de `.pinnedFooter` (`BottomBar`), si lo tiene.
struct SpreadFooter<Footer: View>: ViewModifier {
    let footer: Footer
    /// En una página junto a otra: la raya empieza en su columna (`BottomBar(inPage:)`).
    var inPage = false
    /// Solo mientras hace falta («Mantener los datos» mientras eliges).
    var shown = true
    @Environment(\.bridgeBelow) private var bridgeBelow
    @Environment(\.panelCovers) private var covered

    func body(content: Content) -> some View {
        // `shown` decide adentro de cada rama: cambiar de rama rehacía la lista de «Por revisar», que
        // volvía arriba al tocar «Elegir varios» (ronda 10, C5).
        if Footer.self == EmptyView.self {
            content
        } else if bridgeBelow != nil {
            // A medio abrir, lo principal («Empezar a leer») baja a la franja bajo el pliegue (R2-D7-B), con
            // el mismo tope de letra que `BottomBar` y sin la cápsula de vidrio de iOS: es el botón de la
            // pantalla, no uno de la barra (ronda 6, C9).
            #if os(iOS)
            content.toolbar {
                if shown && !covered {
                    if #available(iOS 26.0, *) {
                        ToolbarItem(placement: .bottomBar) { cappedFooter }
                            .sharedBackgroundVisibility(.hidden)
                    } else {
                        ToolbarItem(placement: .bottomBar) { cappedFooter }
                    }
                }
            }
            #else
            content
            #endif
        } else {
            content.safeAreaInset(edge: .bottom, spacing: 0) { if shown { BottomBar(inPage: inPage) { footer } } }
        }
    }

    private var cappedFooter: some View { footer.dynamicTypeSize(...Theme.Letter.readerChromeLargest) }
}

// MARK: - Dónde ibas: el desplazamiento que sobrevive a girar o doblar

/// Dónde iba cada desplazamiento de una pieza que se rearma al girar o al doblar (`Spread`,
/// `FoldSplit`): al cambiar de forma, la pantalla nueva empieza donde ibas y no hasta arriba.
/// No es observable: se lee solo al aparecer, así desplazarse no rehace nada.
final class ScrollMemory {
    var offsets: [String: CGFloat] = [:]
}

extension EnvironmentValues {
    /// Donde guarda su desplazamiento la raíz de una pestaña (`FoldSplit`, `keepsScroll()`).
    @Entry var scrollMemory: ScrollMemory? = nil
}

extension View {
    /// Este desplazamiento recuerda dónde ibas en `memory` (o en la de su `FoldSplit`) y vuelve ahí
    /// cuando la pantalla se rearma al girar o doblar.
    func keepsScroll(_ key: String = "raíz", in memory: ScrollMemory? = nil) -> some View {
        modifier(KeepsScroll(key: key, memory: memory))
    }
}

private struct KeepsScroll: ViewModifier {
    let key: String
    let memory: ScrollMemory?
    @Environment(\.scrollMemory) private var shared

    func body(content: Content) -> some View {
        if #available(iOS 18.0, macOS 15.0, *), let memory = memory ?? shared {
            content.modifier(ScrollRecall(key: key, memory: memory))
        } else {
            content
        }
    }
}

@available(iOS 18.0, macOS 15.0, *)
private struct ScrollRecall: ViewModifier {
    let key: String
    let memory: ScrollMemory
    @State private var position = ScrollPosition(edge: .top)
    /// La clave que ya volvió a su lugar: hasta entonces no se anota nada (al cambiar de clave, lo de
    /// la anterior se anotaba en la nueva).
    @State private var restored: String?

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, offset in
                if restored == key { memory.offsets[key] = offset }
            }
            // Después de que la lista se mida: antes de medir una `LazyVStack` el desplazamiento no
            // llegaba y se quedaba arriba (ronda 3 del Duo, C15). Y al cambiar de clave (Notas y
            // Subrayados del Cuaderno), cada una vuelve a lo suyo.
            .task(id: key) {
                await Task.yield()
                if let offset = memory.offsets[key], offset > 0 { position.scrollTo(y: offset) } else { position.scrollTo(edge: .top) }
                restored = key
            }
    }
}

// MARK: - ReadingColumn: el renglón cómodo

/// Lo más ancho que crece un texto (con su margen): unas 68 letras del texto normal (`Size.readingLine`),
/// que crecen con el tamaño de texto de iOS, desde el margen de la izquierda (como toda pantalla). Si
/// así cruzaría el pliegue (el Duo abierto y acostado), se queda en la página izquierda. Ningún iPhone de pie llega a la medida; en la Mac no
/// cambia nada (ahí la ventana ya mide lo suyo).
struct ReadingColumn: ViewModifier {
    /// `false`: todo el ancho (las portadas de Mesa y Biblioteca, cada página de un pliego).
    var active = true
    /// Prosa (una nota): siempre el renglón cómodo, también en una ventana baja; de orilla a orilla el Duo
    /// cerrado acostado corría unas 110 letras por renglón (ronda 7, A16).
    var prose = false
    /// El renglón con el margen de pantalla a cada lado (`Size.screenMeasure`), que crece con la letra.
    @ScaledMetric(relativeTo: .body) private var measure = Theme.Size.screenMeasure
    @Environment(\.windowLayout) private var window
    @State private var span: ClosedRange<CGFloat> = 0...0

    init(active: Bool = true, prose: Bool = false) { self.active = active; self.prose = prose }

    func body(content: Content) -> some View {
        #if os(iOS)
        if active { column(content) } else { content }
        #else
        content
        #endif
    }

    @ViewBuilder
    private func column(_ content: Content) -> some View {
        let beforeFold = window.widthBeforeFold(from: span.lowerBound, to: span.upperBound, minPage: Theme.Window.minPage)
        // Pegado al margen de la izquierda, nunca centrado: centrada, una pantalla de texto ponía su
        // título a 45 pt y la de portadas a 24, y cambiaba al pasar de pestaña (ronda 3 del Duo, A9, A10).
        // En una ventana baja sin pliegue, un poco más ancha (`Window.shortMeasure`): con el renglón cómodo
        // el Duo cerrado acostado dejaba una franja vacía a la derecha y las acciones del encabezado a
        // media pantalla (ronda 4, A18); de orilla a orilla, la prosa de un iPhone grande acostado corría
        // 800 pt (ronda 5, C2).
        let cap = prose ? measure : window.columnCap(measure: measure, shortMeasure: Theme.Window.shortMeasure)
        content
            .frame(maxWidth: min(cap, beforeFold ?? .infinity))
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: ClosedRange<CGFloat>.self) { proxy in
                let frame = proxy.windowFrame
                return frame.minX...max(frame.minX, frame.maxX)
            } action: { span = $0 }
    }
}

extension View {
    /// El renglón cómodo (ver `ReadingColumn`).
    func readingColumn(prose: Bool = false) -> some View { modifier(ReadingColumn(prose: prose)) }
}

// MARK: - SidePanel: una hoja en una página

/// Lo que el panel o el aviso subido a la raíz se lleva del entorno de quien lo abrió: solo lo que
/// cambia cómo se lee (su letra, su idioma). Con el entorno entero (`\.self`) se llevaba también su
/// `dismiss`, su `isPresented` y su modo claro u oscuro, que pisaba el del papel del panel; y leerlo
/// entero rehacía cada aviso con cualquier cambio (ronda 3 del Duo, C12 y C13).
struct CarriedEnvironment: Equatable {
    var typeSize: DynamicTypeSize
    var locale: Locale
}

private struct CarriesEnvironment: ViewModifier {
    let carried: CarriedEnvironment

    func body(content: Content) -> some View {
        content
            .environment(\.dynamicTypeSize, carried.typeSize)
            .environment(\.locale, carried.locale)
    }
}

/// Lo que en un iPhone es una hoja (Aa, Índice, Resumen, Editar datos, Ajustes…), con el Duo abierto
/// y acostado se abre en una página: si lo que la abre ocupa las dos páginas, en la de `side`, con la
/// otra a la vista (atenuada; tocarla cierra); si ocupa una sola, en esa misma. Nunca encima del
/// pliegue, y el libro sigue vivo al lado mientras cambias la letra o saltas entre resultados.
/// En cualquier otra ventana, la hoja de siempre. Lo de adentro se cierra con `SheetDismiss`.
/// Lo que escribes adentro vive en su `PanelDraft`, fuera del panel: al doblar o girar con el panel
/// abierto, la hoja pasa a panel (o al revés) y no se pierde nada. Con `keep`, el borrador vive en el
/// `FoldKeep` del pliego, fuera también de quien lo abre (la ficha se rehace al doblar, C1).
private struct SidePanelModifier<Panel: View>: ViewModifier {
    @Binding var isPresented: Bool
    let side: WindowLayout.Side
    /// Para lo que como hoja se cierra deslizando y no trae botón («Aa»): su ✕ en el panel.
    var closeLabel: String? = nil
    /// Se abre en la página `side` de la ventana entera aunque quien lo abre ocupe una sola (Ajustes
    /// desde la lista del Cuaderno: en la página de la lista quedaba angosto y la tapaba).
    var spansWindow = false
    /// Con `spansWindow`: ocupa las dos páginas, sin nada atenuado (Ajustes como su propio pliego, D1-B).
    var wholeWindow = false
    /// Las herramientas del libro y «Aa»: en una ventana baja sin pliegue, en la mitad derecha junto al libro
    /// (`sideBySide`, ronda 5, A6); con `-duo.half sheet`, de pie como hoja alta (D4-A). Abierto y de pie
    /// todo panel va en una mitad, este también (D4-B).
    var lowerHalf = false
    /// En una ventana baja sin pliegue, en la mitad derecha junto a lo que lo abrió (`sideBySide`): ahí
    /// iOS abre toda hoja casi a todo lo alto y el resumen de la sesión quedaba con 40 % vacío (ronda 5,
    /// A15). Lo que va en la mitad de abajo (`lowerHalf`) también.
    var beside = false
    /// Se escribe en él (un campo, un formulario): con el pliegue de lado a lado va en la mitad de arriba y
    /// el teclado en la de abajo, como una laptop. En la de abajo el teclado lo tapaba entero (ronda 8, C3).
    var typing = false
    /// El papel del panel cuando no es el de la app («Aa» en Noche o Negro): como hoja lo pone la hoja
    /// (`presentationBackground`); en una página, el panel.
    var paper: PanelPaper? = nil
    /// Dónde guarda su borrador en el `FoldKeep` del pliego (ver arriba).
    var keep: String? = nil
    @ViewBuilder let panel: () -> Panel
    @Environment(\.windowLayout) private var window
    @Environment(\.panelHost) private var host
    @Environment(\.foldKeep) private var foldKeep
    /// Empujada (la ficha en lista | detalle): ahí una pila dentro de la pila hacía que iOS regresara
    /// a la lista al abrir el panel (ronda 1), así que el panel sube a la raíz (`PanelHost`).
    @Environment(\.isPresented) private var pushed
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale
    @Environment(\.formPaper) private var formPaper
    @Environment(\.colorScheme) private var scheme
    @State private var frame: CGRect = .zero
    @State private var lifted = false
    @State private var ownDraft = PanelDraft()
    /// Dónde iba cada desplazamiento de adentro (Ajustes): al doblar, el panel se rehace y seguía
    /// arriba (C10). Propio del panel: el de la lista de atrás tiene las mismas claves.
    @State private var scroll = ScrollMemory()

    private var draft: PanelDraft {
        if let keep, let foldKeep { return foldKeep.draft(keep) }
        return ownDraft
    }

    /// Dónde se abre (`PanelPlacement`, del paquete, con su prueba): regla 9, nada sobre el pliegue.
    private var placement: PanelPlacement {
        #if os(iOS)
        PanelPlacement.choose(fold: window.fold?.axis,
                              sideBySide: window.sideBySide(of: frame, minPage: Theme.Window.minPage) != nil,
                              lowerHalf: lowerHalf, beside: beside, typing: typing,
                              toolsTallSheet: Duo.toolsTallSheet, toolsAsSheets: Duo.toolsAsSheets)
        #else
        .sheet
        #endif
    }

    private var inPage: Bool { placement != .sheet }
    /// El papel del panel en una página: el suyo, o el de quien lo abre si no es el de la app (Calibre
    /// dentro de Ajustes, en su papel hondo). Sin esto el panel era una franja clara sobre lo hondo (ronda 11, B8).
    private var pagePaper: PanelPaper? {
        paper ?? (formPaper == Theme.paper ? nil : PanelPaper(color: formPaper, scheme: scheme))
    }

    private var lifts: Bool { (pushed || spansWindow || outsideHalves) && host != nil }

    /// Va en una mitad pero quien lo abre no cruza el pliegue (la lista del Cuaderno, abajo; el resumen de
    /// la sesión): sube a la raíz para ir en su mitad. Si no, llenaba la de abajo bajo el teclado (ronda 9, C1, C2).
    private var outsideHalves: Bool {
        #if os(iOS)
        (placement == .upperHalf || placement == .lowerHalf)
            && window.halves(of: frame, minHalf: Theme.Window.minPage) == nil
        #else
        false
        #endif
    }

    /// Dónde se abre: lo que ocupa quien lo abre, o la ventana entera (`spansWindow`).
    /// Subido a la raíz, cubre la página de arriba abajo: desde donde empieza su contenido dejaba a la
    /// vista la barra de quien lo abrió («Editar» encima de «Editar datos», ronda 2).
    private var panelFrame: CGRect {
        if spansWindow { return CGRect(origin: .zero, size: window.size) }
        return CGRect(x: frame.minX, y: 0, width: frame.width, height: max(frame.maxY, window.size.height))
    }

    /// Lo de adentro, con su borrador y su desplazamiento (que viven aquí, no en el panel). Nada de la
    /// lista de un pliego se hereda adentro: Ajustes abierto desde el Cuaderno se armaba como lista (C9).
    private var inside: some View {
        panel()
            .environment(\.panelDraft, draft)
            .environment(\.scrollMemory, scroll)
            .environment(\.inFoldList, false)
    }

    /// Lo de adentro subido a la raíz: con la letra y el idioma de quien lo abrió (`CarriedEnvironment`),
    /// su cierre y sin volver a subir lo que abra adentro.
    private var liftedContent: AnyView {
        AnyView(inside
            .environment(\.closePanel, PanelClose(action: close))
            .environment(\.inFoldDetail, false)
            .environment(\.bridgeBelow, nil)
            .environment(\.panelHost, nil)
            .modifier(CarriesEnvironment(carried: CarriedEnvironment(typeSize: typeSize, locale: locale))))
    }

    func body(content: Content) -> some View {
        let inPage = inPage
        content
            // Mientras el panel tapa a quien lo abrió, la franja bajo el pliegue no ofrece sus botones
            // («Editar», «Empezar a leer» de una ficha que no se ve; ronda 9, B2 y B9; ronda 10, B3 y B9).
            // Se suma: con dos paneles en la misma pantalla, el cerrado no apaga al abierto.
            .transformEnvironment(\.panelCovers) { if isPresented && inPage { $0 = true } }
            // Y hacia arriba: la pestaña esconde su barra mientras el panel tapa una página (`TabPage`).
            .transformPreference(PanelCoversKey.self) { if isPresented && inPage { $0 = true } }
            // Al pasar de hoja a panel (doblar, girar), iOS cierra la hoja y avisa «ya no está»: eso no
            // cierra el panel (C19).
            .sheet(isPresented: Binding(get: { isPresented && !inPage }, set: { if $0 || !inPage { isPresented = $0 } })) {
                // Una hoja es otra ventana: sus avisos van en ella, no en la raíz de atrás (C3).
                // Y su propia forma: sin el pliegue ni la mitad de quien la abrió (ronda 4, C1 y C3).
                inside.sheetWindow().environment(\.inFoldDetail, false).environment(\.cardHost, nil)
                    // Sin la franja bajo el pliegue de quien la abrió (ronda 6, C1).
                    .environment(\.bridgeBelow, nil)
            }
            .overlay {
                if isPresented && inPage && !lifts {
                    PanelPage(frame: frame, side: side, whole: false, upperHalf: placement == .upperHalf, closeLabel: closeLabel, paper: pagePaper, close: close) {
                        // Un panel es su propia página: sin la franja de quien lo abrió (ronda 7, C6).
                        inside.environment(\.bridgeBelow, nil)
                    }
                        .transition(.opacity)
                }
            }
            // Subido a la raíz, lo de adentro se rehace cada vez que quien lo abrió cambia.
            .background { if lifted, let host { PanelFeed(host: host, content: liftedContent) } }
            .animation(Theme.Motion.sheet, value: isPresented && inPage)
            .onGeometryChange(for: CGRect.self) { $0.windowFrame } action: { frame = $0 }
            .onChange(of: isPresented && inPage && lifts, initial: true) { _, show in
                if show { lift() } else { drop() }
            }
            // Abierto antes de medirse (las capturas lo abren al aparecer): sigue a su presentador.
            .onChange(of: frame) { _, _ in if lifted { host?.shown?.frame = panelFrame } }
            // Al volver a quien lo abrió (otra pestaña y de regreso), el panel abierto vuelve a verse:
            // antes se quedaba abierto sin verse y «Editar» ya no respondía.
            .onAppear { if isPresented && inPage && lifts && !lifted { lift() } }
            .onDisappear(perform: drop)
            // Lo escrito se olvida solo al cerrar, no al pasar de hoja a panel.
            .onChange(of: isPresented) { _, open in
                if open { if keep != nil { foldKeep?.adopt() } } else { draft.clear() }
            }
    }

    private func lift() {
        guard let host else { return }
        lifted = true
        host.show(PanelHost.Shown(frame: panelFrame, side: side, whole: whole, upperHalf: placement == .upperHalf, closeLabel: closeLabel,
                                  paper: pagePaper, close: close, content: liftedContent))
    }

    private func drop() {
        guard lifted else { return }
        lifted = false
        host?.shown = nil
    }

    private func close() { isPresented = false }

    /// Las dos páginas (D1-B); con `-duo.settings page`, en la de `side` (D1-C).
    private var whole: Bool { wholeWindow && spansWindow && !Duo.wholePanelsInPage }
}

/// Algún panel tapa una página: sube hasta la pestaña, que esconde su barra (`TabPage`).
struct PanelCoversKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// El papel de un panel que no es el de la app: su color y si es claro u oscuro.
struct PanelPaper: Equatable {
    var color: Color
    var scheme: ColorScheme
}

/// Lo que llevas escrito en un panel (lo buscado, el título nuevo, los datos que editas). Vive en
/// quien lo abre: al doblar o girar con el panel abierto, la hoja se vuelve panel (o al revés) y se
/// rehace, pero esto se queda. Se olvida al cerrar. Se usa con `.keepsDraft`.
final class PanelDraft {
    private var values: [String: Any] = [:]

    func value<T>(_ key: String) -> T? { values[key] as? T }
    func set(_ key: String, _ value: Any) { values[key] = value }
    func clear() { values = [:] }
}

extension EnvironmentValues {
    /// El borrador del panel donde está esta vista (ver `PanelDraft`).
    @Entry var panelDraft: PanelDraft? = nil
}

extension View {
    /// Lo escrito en `value` sobrevive a que el panel se rehaga al doblar o girar (`PanelDraft`).
    func keepsDraft<T: Equatable>(_ value: Binding<T>, as key: String) -> some View {
        modifier(KeepsDraft(value: value, key: key))
    }
}

private struct KeepsDraft<T: Equatable>: ViewModifier {
    @Binding var value: T
    let key: String
    @Environment(\.panelDraft) private var draft

    func body(content: Content) -> some View {
        content
            .onAppear { if let saved: T = draft?.value(key), saved != value { value = saved } }
            .onChange(of: value) { _, new in draft?.set(key, new) }
    }
}

/// Lo que un `SidePanel` empujado sube a la raíz: lo pinta `.measuresWindow()` encima de todo, en
/// el mismo lugar de la ventana que tendría el panel. También el aviso o el globo de una página
/// (`card`), encima del panel.
@Observable
final class PanelHost {
    struct Shown {
        var frame: CGRect
        var side: WindowLayout.Side
        var whole: Bool
        var upperHalf: Bool
        var closeLabel: String?
        var paper: PanelPaper?
        var close: () -> Void
        var content: AnyView
    }

    /// Un aviso, una pregunta o un globo en la página de quien lo abre (`PageCard`).
    struct Card {
        /// La página donde va, en puntos de la ventana.
        var page: CGRect
        /// Un globo se cierra tocando fuera; un aviso pide que elijas.
        var closesOutside: Bool
        var close: () -> Void
        var content: AnyView
    }

    var shown: Shown?
    var card: Card?

    func show(_ panel: Shown) { shown = panel }
}

extension EnvironmentValues {
    /// Dónde sube un `SidePanel` empujado (ver `PanelHost`).
    @Entry var panelHost: PanelHost? = nil
    /// Dónde sube un aviso o un globo (`PageCard`): el mismo `PanelHost`, pero también desde dentro de
    /// un panel subido (ahí `panelHost` es `nil`, para no subir otro panel). Dentro de un panel el
    /// aviso se dibujaba en la fila que lo abrió (el de «Ordenar como Calibre», en 52 pt, C3). `nil`
    /// dentro de una hoja de verdad: es otra ventana, encima de la raíz.
    @Entry var cardHost: PanelHost? = nil
}

/// Le pasa al panel subido a la raíz lo de adentro cada vez que quien lo abrió se vuelve a pintar:
/// armado una sola vez, se quedaba con los datos del momento en que se abrió. Escribe solo cuando quien
/// lo abrió se pinta (es cuando lo de adentro pudo cambiar; una vista no se compara, así que no hay
/// cambio «de verdad» más fino que ese) y solo si el panel sigue abierto (`shown?`): no se repinta solo
/// ni repinta a quien lo abrió (ronda 4, C10, revisado).
private struct PanelFeed: View {
    let host: PanelHost
    let content: AnyView

    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            .task(id: UUID()) { host.shown?.content = content }
    }
}

/// La ✕ que cierra un panel o un pliego que ocupa la ventana: a la orilla de su página, a la altura del
/// título, en su propio renglón (encima del contenido tapaba la segunda letra de «Aa»). Una sola receta
/// para el panel y para Ajustes: el de Ajustes iba en otro lugar, sobre la hora, y se encimaba con «Tu
/// Gabinete» (ronda 3 del Duo, B5 y C18).
struct PanelCloseBar: View {
    let label: String
    let action: () -> Void

    var body: some View {
        CloseButton(label: label, style: .glass, action: action)
            .padding(.horizontal, Theme.Reader.chromeInset)
            .padding(.top, Theme.Reader.chromeInset)
            .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

/// La página del panel y, si lo que lo abrió ocupa las dos, la otra atenuada (tocarla cierra).
private struct PanelPage<Panel: View>: View {
    let frame: CGRect
    let side: WindowLayout.Side
    /// Las dos páginas, sin nada atenuado (Ajustes como su propio pliego).
    let whole: Bool
    /// De pie, en la mitad de arriba: el teclado ocupa la de abajo (`PanelPlacement.upperHalf`).
    var upperHalf = false
    let closeLabel: String?
    var paper: PanelPaper? = nil
    let close: () -> Void
    @ViewBuilder let content: () -> Panel
    @Environment(\.windowLayout) private var window

    var body: some View {
        if whole {
            sheet
        } else if let halves = window.halves(of: frame, minHalf: Theme.Window.minPage) {
            // Abierto y de pie: arriba lo que lo abrió, atenuado; el panel en la mitad de abajo.
            // El panel empieza donde acaba el pliegue: la mitad de arriba llega a la línea del pliegue y el
            // panel caía en medio del lomo, con «Volver al libro» sobre la arista (ronda 7, B1).
            if upperHalf {
                // Lo que se escribe, arriba hasta el lomo; abajo, lo de atrás atenuado y luego el teclado.
                VStack(spacing: 0) {
                    sheet.frame(height: halves.top.height - window.spineHalf)
                    shade
                }
            } else {
                VStack(spacing: 0) {
                    shade.frame(height: halves.top.height + window.spineHalf)
                    sheet.environment(\.panelBelowClock, false)
                }
            }
        } else if let pages = window.pages(of: frame, minPage: Theme.Window.minPage)
                    ?? window.sideBySide(of: frame, minPage: Theme.Window.minPage) {
            HStack(spacing: 0) {
                if side == .trailing { shade.frame(width: pages.left.width) }
                sheet
                if side == .leading { shade.frame(width: pages.right.width) }
            }
        } else {
            sheet
        }
    }

    /// El velo de la página de al lado: la sombra de la app (`Theme.shade`), que oscurece en los dos
    /// modos; con la tinta, en oscuro aclaraba.
    private var shade: some View {
        Theme.shade.opacity(Theme.Emphasis.panelShade)
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture(perform: close)
            .accessibilityLabel("Cerrar el panel")
            .accessibilityAddTraits(.isButton)
    }

    private var sheet: some View {
        content()
            .environment(\.closePanel, PanelClose(action: close))
            // Lo de adentro se cierra con su botón, no con el «atrás» del pliego.
            .environment(\.inFoldDetail, false)
            .environment(\.inFoldList, false)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .modifier(KeepsOffWindowEdges())
            .background((paper?.color ?? Theme.paper).ignoresSafeArea())
            .safeAreaInset(edge: .top, spacing: 0) {
                if let closeLabel { PanelCloseBar(label: closeLabel, action: close) }
            }
            .environment(\.colorScheme, paper?.scheme ?? colorScheme)
            // Como una hoja para VoiceOver: lo de atrás no se lee, el foco va a lo primero de adentro
            // (no al contenedor, donde VoiceOver no entraba, C33) y el gesto de escapar (la Z con dos
            // dedos) lo cierra.
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
            .accessibilityAction(.escape, close)
            .onAppear { AccessibilityNotification.ScreenChanged(nil).post() }
    }

    @Environment(\.colorScheme) private var colorScheme
}

/// Un panel abierto sobre algo que ignora los márgenes del sistema (el libro) los recupera en la orilla de
/// la ventana que toca: con el Duo cerrado acostado, la cámara caía sobre «Continuo» en «Aa» (ronda 8, A15;
/// ronda 9, A2). Solo pone lo que falta: donde el sistema ya deja su margen, no suma otro.
private struct KeepsOffWindowEdges: ViewModifier {
    @Environment(\.windowLayout) private var window
    @State private var missing = EdgeInsets()

    func body(content: Content) -> some View {
        content
            .padding(.leading, missing.leading)
            .padding(.trailing, missing.trailing)
            .onGeometryChange(for: EdgeInsets.self) { proxy in
                let frame = proxy.windowFrame
                let inset = proxy.safeAreaInsets
                let system = (leading: window.leading, trailing: window.trailing)
                return EdgeInsets(top: 0,
                                  leading: frame.minX.rounded() <= 0 ? max(0, system.leading - inset.leading) : 0,
                                  bottom: 0,
                                  trailing: frame.maxX.rounded() >= window.size.width.rounded()
                                      ? max(0, system.trailing - inset.trailing) : 0)
            } action: { missing = $0 }
    }
}

/// Pinta encima de todo el panel que subió un `SidePanel` empujado, en su lugar de la ventana, y
/// encima de él el aviso o el globo de una página. Respeta el teclado: un aviso con campo quedaba
/// debajo de él (C6).
private struct PanelHostLayer: View {
    let host: PanelHost

    var body: some View {
        GeometryReader { proxy in
            let origin = proxy.windowFrame.origin
            if let shown = host.shown {
                PanelPage(frame: shown.frame, side: shown.side, whole: shown.whole, upperHalf: shown.upperHalf, closeLabel: shown.closeLabel,
                          paper: shown.paper, close: shown.close) { shown.content }
                    .frame(width: shown.frame.width, height: shown.frame.height)
                    .offset(x: shown.frame.minX - origin.x, y: shown.frame.minY - origin.y)
                    .transition(.opacity)
            }
            if let card = host.card {
                // Lo que la página deja a la vista arriba del teclado.
                let bottom = min(card.page.maxY, origin.y + proxy.size.height)
                ZStack(alignment: .topLeading) {
                    CardShade(closesOutside: card.closesOutside, close: card.close)
                    card.content
                        .padding(Theme.Space.gutter)
                        .frame(width: card.page.width, height: max(Theme.Size.collapsed, bottom - card.page.minY))
                        .offset(x: card.page.minX - origin.x, y: card.page.minY - origin.y)
                }
                .transition(.opacity)
            }
        }
        .ignoresSafeArea(.container)
        .animation(Theme.Motion.sheet, value: host.shown != nil)
        .animation(Theme.Motion.standard, value: host.card != nil)
    }
}

/// `SidePanel` con un elemento (como `.sheet(item:)`).
private struct SidePanelItem<Item: Identifiable, Panel: View>: ViewModifier {
    @Binding var item: Item?
    let side: WindowLayout.Side
    var lowerHalf = false
    var beside = false
    var typing = false
    var paper: PanelPaper? = nil
    @ViewBuilder let panel: (Item) -> Panel
    @State private var shown: Item?

    func body(content: Content) -> some View {
        content.modifier(SidePanelModifier(isPresented: Binding(get: { item != nil }, set: { if !$0 { item = nil } }),
                                           side: side, closeLabel: nil, lowerHalf: lowerHalf, beside: beside, typing: typing, paper: paper) {
            if let current = item ?? shown { panel(current) }
        })
        // Lo último que se enseñó, mientras el panel se va.
        .onChange(of: item?.id) { _, _ in if let item { shown = item } }
    }
}

extension View {
    /// Una hoja que, con el Duo abierto y acostado, se abre en una página (ver `SidePanelModifier`).
    /// `wholeWindow` (con `spansWindow`): las dos páginas. `lowerHalf`: en una ventana baja, junto a quien lo
    /// abre. `typing`: se escribe en él; abierto de pie, en la mitad de arriba con el teclado abajo.
    /// `paper`: el papel del panel cuando no es el de la app («Aa» en Noche). `keep`: dónde guarda su
    /// borrador en el pliego, para lo que se abre desde una pantalla que se rehace al doblar (la ficha).
    func sidePanel(isPresented: Binding<Bool>, side: WindowLayout.Side = .trailing, closeLabel: String? = nil,
                   spansWindow: Bool = false, wholeWindow: Bool = false, lowerHalf: Bool = false,
                   typing: Bool = false, paper: PanelPaper? = nil, keep: String? = nil,
                   @ViewBuilder content: @escaping () -> some View) -> some View {
        modifier(SidePanelModifier(isPresented: isPresented, side: side, closeLabel: closeLabel,
                                   spansWindow: spansWindow, wholeWindow: wholeWindow, lowerHalf: lowerHalf,
                                   typing: typing, paper: paper, keep: keep, panel: content))
    }

    func sidePanel<Item: Identifiable>(item: Binding<Item?>, side: WindowLayout.Side = .trailing, lowerHalf: Bool = false,
                                       beside: Bool = false, typing: Bool = false, paper: PanelPaper? = nil,
                                       @ViewBuilder content: @escaping (Item) -> some View) -> some View {
        modifier(SidePanelItem(item: item, side: side, lowerHalf: lowerHalf, beside: beside, typing: typing, paper: paper, panel: content))
    }
}

/// Cierra lo que se abrió: la hoja (`dismiss`) o el panel de una página (`SidePanel`). Lo usan las
/// hojas que pueden abrirse como panel, en vez de `@Environment(\.dismiss)`.
struct SheetDismiss: DynamicProperty {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.closePanel) private var closePanel

    func callAsFunction() {
        if let closePanel { closePanel() } else { dismiss() }
    }
}

// MARK: - PageCard: avisos, preguntas y globos en su página

extension View {
    /// Un aviso o una pregunta. Con pliegue (el Duo abierto, acostado o de pie) va al centro de la
    /// página de quien lo abre (o de su mitad), con lo demás a la vista y atenuado: el aviso del
    /// sistema caía justo sobre el pliegue (B7). En lo demás, el aviso del sistema. Lo usan
    /// `.question`, `.errorAlert`, `.noticeAlert` y los avisos de estantes; ninguna pantalla escribe `.alert`.
    func pageAlert<A: View, M: View>(_ title: String, isPresented: Binding<Bool>,
                                     @ViewBuilder actions: @escaping () -> A,
                                     @ViewBuilder message: @escaping () -> M) -> some View {
        modifier(PageAlert(title: title, isPresented: isPresented, actions: actions, message: message))
    }

    /// El aviso que solo pregunta, sin texto de apoyo.
    func pageAlert<A: View>(_ title: String, isPresented: Binding<Bool>,
                            @ViewBuilder actions: @escaping () -> A) -> some View {
        pageAlert(title, isPresented: isPresented, actions: actions) { EmptyView() }
    }

    /// El aviso sobre algo en particular (el lote de «Por revisar»): sin `data`, no sale.
    func pageAlert<T, A: View, M: View>(_ title: String, isPresented: Binding<Bool>, presenting data: T?,
                                        @ViewBuilder actions: @escaping (T) -> A,
                                        @ViewBuilder message: @escaping (T) -> M) -> some View {
        pageAlert(title, isPresented: Binding(get: { isPresented.wrappedValue && data != nil }, set: { isPresented.wrappedValue = $0 })) {
            if let data { actions(data) }
        } message: {
            if let data { message(data) }
        }
    }

    /// Un globo colgado de lo que lo abre (el pie del libro). Con pliegue va al centro de la página de
    /// quien lo abre (tocar fuera lo cierra), nunca cruzando el pliegue.
    func pagePopover<C: View>(isPresented: Binding<Bool>, arrowEdge: Edge = .top,
                              @ViewBuilder content: @escaping () -> C) -> some View {
        modifier(PagePopover(isPresented: isPresented, arrowEdge: arrowEdge, popover: content))
    }
}

/// Si lo que se abre al centro (un aviso, un globo) va en una página: con cualquier pliegue (de pie,
/// el del sistema quedaba partido por él, B7).
private func opensInPage(_ window: WindowLayout) -> Bool {
    #if os(iOS)
    window.fold != nil
    #else
    false
    #endif
}

private struct PageAlert<A: View, M: View>: ViewModifier {
    let title: String
    @Binding var isPresented: Bool
    let actions: () -> A
    let message: () -> M
    @Environment(\.windowLayout) private var window

    func body(content: Content) -> some View {
        let inPage = opensInPage(window)
        content
            // Al doblar, iOS cierra su aviso y dice «ya no está»: eso no cierra la pregunta, que pasa a
            // la página (C19).
            // Sus botones en tinta, como toda acción: con el verde de la app, «Volver a mi biblioteca»
            // parecía decir «aquí estás» (ronda 7, A12). iOS pinta el aviso con el color de quien lo
            // presenta, no con el de sus botones (ronda 8, A7): lo presenta una vista vacía en tinta, y la
            // pantalla conserva su verde.
            .background {
                Color.clear
                    .alert(title, isPresented: Binding(get: { isPresented && !inPage }, set: { if $0 || !inPage { isPresented = $0 } })) {
                        actions()
                    } message: {
                        message()
                    }
                    .tint(Theme.ink)
            }
            .modifier(PageCard(isPresented: Binding(get: { isPresented && inPage }, set: { if !$0, inPage { isPresented = false } }),
                               closesOutside: false) {
                AlertCard(title: title, close: { isPresented = false }, actions: actions, message: message)
            })
    }
}

private struct PagePopover<C: View>: ViewModifier {
    @Binding var isPresented: Bool
    let arrowEdge: Edge
    let popover: () -> C
    @Environment(\.windowLayout) private var window

    func body(content: Content) -> some View {
        let inPage = opensInPage(window)
        content
            .popover(isPresented: Binding(get: { isPresented && !inPage }, set: { if $0 || !inPage { isPresented = $0 } }),
                     arrowEdge: arrowEdge) {
                popover().presentationCompactAdaptation(.popover)
            }
            .modifier(PageCard(isPresented: Binding(get: { isPresented && inPage }, set: { if !$0, inPage { isPresented = false } }),
                               closesOutside: true) {
                popover().clipShape(RoundedRectangle(cornerRadius: Theme.Radius.panel, style: .continuous))
            })
    }
}

/// Lo que se abre al centro de una página (`pageAlert`, `pagePopover`): subido a la raíz, encima de
/// todo (también de un panel) y en la página de quien lo abre (`WindowLayout.page(holding:)`). Sin
/// raíz a la que subir (dentro de una hoja de verdad), encima de quien lo abre pero igual en su página.
private struct PageCard<Card: View>: ViewModifier {
    @Binding var isPresented: Bool
    let closesOutside: Bool
    @ViewBuilder let card: () -> Card
    @Environment(\.windowLayout) private var window
    @Environment(\.cardHost) private var host
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale
    @State private var frame: CGRect = .zero
    @State private var lifted = false

    private var lifts: Bool { host != nil }

    private var page: CGRect {
        window.page(holding: frame, minPage: Theme.Window.minPage) ?? CGRect(origin: .zero, size: window.size)
    }

    /// La página, en puntos de quien lo abre (sin subir): solo lo que de ella cae sobre él.
    private var localPage: CGRect {
        let shared = page.intersection(frame)
        guard !shared.isNull, shared.width > 0, shared.height > 0 else { return CGRect(origin: .zero, size: frame.size) }
        return shared.offsetBy(dx: -frame.minX, dy: -frame.minY)
    }

    private var liftedCard: AnyView {
        AnyView(card()
            .environment(\.panelHost, nil)
            .environment(\.cardHost, nil)
            .modifier(CarriesEnvironment(carried: CarriedEnvironment(typeSize: typeSize, locale: locale))))
    }

    func body(content: Content) -> some View {
        content
            .overlay {
                if isPresented && !lifts {
                    ZStack(alignment: .topLeading) {
                        CardShade(closesOutside: closesOutside, close: close)
                        card()
                            .padding(Theme.Space.gutter)
                            .frame(width: localPage.width, height: localPage.height)
                            .offset(x: localPage.minX, y: localPage.minY)
                    }
                    .transition(.opacity)
                }
            }
            .background { if lifted, let host { CardFeed(host: host, content: liftedCard) } }
            .animation(Theme.Motion.standard, value: isPresented)
            .onGeometryChange(for: CGRect.self) { $0.windowFrame } action: { frame = $0 }
            .onChange(of: isPresented && lifts, initial: true) { _, show in if show { lift() } else { drop() } }
            .onChange(of: frame) { _, _ in if lifted { host?.card?.page = page } }
            .onAppear { if isPresented && lifts && !lifted { lift() } }
            .onDisappear(perform: drop)
    }

    private func lift() {
        guard let host else { return }
        lifted = true
        host.card = PanelHost.Card(page: page, closesOutside: closesOutside, close: close, content: liftedCard)
    }

    private func drop() {
        guard lifted else { return }
        lifted = false
        host?.card = nil
    }

    private func close() { isPresented = false }
}

/// Como `PanelFeed`, para el aviso o el globo subido a la raíz.
private struct CardFeed: View {
    let host: PanelHost
    let content: AnyView

    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            .task(id: UUID()) { host.card?.content = content }
    }
}

/// Lo de atrás de un aviso o un globo, atenuado con la sombra de la app. Un globo se cierra tocándolo.
private struct CardShade: View {
    let closesOutside: Bool
    let close: () -> Void

    var body: some View {
        Theme.shade.opacity(Theme.Emphasis.panelShade)
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture { if closesOutside { close() } }
            .accessibilityHidden(!closesOutside)
            .accessibilityLabel("Cerrar el globo")
            .accessibilityAddTraits(.isButton)
    }
}

/// Lo que hace el botón para quedarse (`role: .cancel`) de un aviso: el gesto de escapar de VoiceOver
/// lo corre antes de cerrar (C8: cerraba sin hacer lo suyo).
private final class CancelAction {
    var run: (() -> Void)?
}

/// El aviso de una página: su título, por qué, y sus botones uno bajo otro, como el del sistema; el
/// que te deja como estabas (`role: .cancel`) en seminegrita. Tocar uno hace lo suyo y cierra. Sobre
/// la tarjeta de la app con su filo finísimo (en oscuro, papel sobre papel no se distinguía, C7); si
/// con la letra más grande no cabe, el texto se desplaza y los botones quedan a la vista (C5).
private struct AlertCard<A: View, M: View>: View {
    let title: String
    let close: () -> Void
    let actions: () -> A
    let message: () -> M
    @State private var cancel = CancelAction()
    @AccessibilityFocusState private var focused: Bool

    var body: some View {
        VStack(spacing: Theme.Space.l) {
            ViewThatFits(in: .vertical) {
                words
                ScrollView { words }.scrollBounceBehavior(.basedOnSize)
            }
            VStack(spacing: 0) { actions() }
                .buttonStyle(AlertCardButtonStyle(close: close, cancel: cancel))
                .textFieldStyle(PaperFieldStyle())
        }
        .foregroundStyle(Theme.ink)
        .padding(Theme.Space.xl)
        .frame(maxWidth: Theme.Size.pageCard)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.panel, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.panel, style: .continuous)
                .strokeBorder(Theme.track, lineWidth: Theme.Size.hairline)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) {
            cancel.run?()
            close()
        }
        .onAppear { focused = true }
    }

    private var words: some View {
        VStack(spacing: Theme.Space.s) {
            Text(title)
                .font(.bodyStrong)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($focused)
            message()
                .font(.footnote)
                .foregroundStyle(Theme.secondaryInk)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}

/// Un botón del aviso de una página: a lo ancho, en 44, con su línea finísima arriba.
private struct AlertCardButtonStyle: PrimitiveButtonStyle {
    let close: () -> Void
    let cancel: CancelAction

    func makeBody(configuration: Configuration) -> some View {
        Button(role: configuration.role) {
            configuration.trigger()
            close()
        } label: {
            configuration.label
                .font(configuration.role == .cancel ? .bodyStrong : .body)
                .frame(maxWidth: .infinity, minHeight: Theme.Size.tapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .foregroundStyle(Theme.ink)
        .overlay(alignment: .top) { Hairline() }
        .onAppear { if configuration.role == .cancel { cancel.run = configuration.trigger } }
    }
}

// MARK: - FoldSplit: lista | detalle

/// La raíz de una pestaña. En un iPhone es una pila de pantallas como siempre (tocar empuja la
/// siguiente). Con el Duo abierto y acostado es un pliego: la lista en la página izquierda y lo que
/// tocas (la ficha, la nota, el resultado) en la derecha, sin ir y volver; `placeholder` dice qué
/// hay en la derecha mientras no tocas nada.
///
/// Son dos pilas lado a lado, cada una del ancho de su página (`WindowLayout`), y la lista es siempre
/// la misma pila: al doblar o desdoblar no se rehace (sigue donde ibas, con lo que abriste en ella) y
/// lo empujado pasa de una pila a la otra. Con `NavigationSplitView` iOS decidía el ancho de la lista
/// (la encogía a 190 pt y la ficha cruzaba el pliegue) y al doblar se rehacía todo (ronda 3 del Duo,
/// B1, B2, B14, C1, C11). Lo que una pantalla empujada tiene abierto (una hoja, lo que escribes en
/// ella) vive en el `FoldKeep` del pliego, que no se rehace.
struct FoldSplit<Root: View, Placeholder: View>: View {
    /// Lo empujado: en un iPhone, encima de la lista; en el pliego, en la página derecha.
    @Binding var path: NavigationPath
    /// Lo que abre la página derecha al llegar, para que no se quede vacía (D2-B, ronda 1): la ficha
    /// del libro que lees, tu nota más reciente. Solo en el pliego y una vez por llegada; es de
    /// cortesía: al salir del pliego se quita si sigue intacta (en un iPhone no quedaba como pantalla
    /// empujada), y deja de serlo en cuanto tocas algo o empiezas a editar ahí (`FoldCourtesy`).
    var opens: ((inout NavigationPath) -> Void)? = nil
    /// Lo que se abre en un panel de ventana entera (Ajustes): con D1-C ese panel va en una página y
    /// aquí es una pila.
    var wholePanel = false
    /// Lo que la lista enseña (el filtro, Notas o Subrayados): si cambia, la página derecha vuelve a su
    /// aviso; seguía con la ficha de algo que ya no estaba en la lista (B21).
    var listing: AnyHashable? = nil
    /// Si abierto de pie va en dos mitades (R2-D3-C). La Mesa no: ahí su `Spread` ya pone el libro que
    /// lees arriba y tu semana abajo, y lo que abres se empuja encima, como en el iPhone.
    var halves = true
    /// Se escribe en la lista (Buscar): de pie, la lista sí se encoge con el teclado, o la tapaba entera
    /// con el campo y los resultados (ronda 11, C1). Lo demás se escribe arriba y el teclado tapa la lista.
    var typesInList = false
    @ViewBuilder var root: Root
    @ViewBuilder var placeholder: Placeholder
    @Environment(\.windowLayout) private var window
    @Environment(\.formPaper) private var formPaper
    /// Lo de arriba se está escribiendo (`WritingAbove`).
    @State private var writingAbove = false
    /// Dónde está el pliego en la ventana.
    @State private var frame: CGRect = .zero
    /// Lo de cortesía, lo que tienen abierto las pantallas empujadas y lo que escriben.
    @State private var keep = FoldKeep()
    /// Si la última vez que se miró iba como pliego: lo de cortesía se abre solo al llegar.
    @State private var wasSplit: Bool?
    /// A dónde vuelve el «atrás» de cada pantalla empujada.
    @State private var trail = FoldTrail()
    @State private var scroll = ScrollMemory()
    /// La memoria de desplazamiento de quien la tenga arriba (Ajustes abierto como panel trae la suya).
    @Environment(\.scrollMemory) private var inherited

    /// Cómo van las dos pilas: lo cuenta la ventana (`WindowLayout.pair`) con dónde empieza el pliego,
    /// una sola cuenta para la pieza y sus pruebas (ronda 4, C7).
    private var pair: FoldPair { Self.pair(window, in: frame, wholePanel: wholePanel, halves: halves) }

    /// Cómo van las dos pilas en esta ventana, en una vista que empieza en `frame` (también lo pregunta
    /// Ajustes, que cambia lo que pone a cada lado).
    static func pair(_ window: WindowLayout, in frame: CGRect, wholePanel: Bool, halves: Bool = true) -> FoldPair {
        #if os(iOS)
        // Sin su lugar medido, el de una pestaña: la ventana entera, como el `FoldSplit` que sí se mide
        // (ronda 5, C10).
        let frame = frame.isEmpty ? CGRect(origin: .zero, size: window.size) : frame
        return window.pair(in: frame, minPage: Theme.Window.minPage,
                           sideBySide: !(wholePanel && Duo.wholePanelsInPage), halves: halves)
        #else
        .alone
        #endif
    }

    /// La pila de la lista en el pliego: siempre vacía; lo que se toca en ella va a la página derecha,
    /// en lugar de lo que había (como en una lista | detalle).
    private var listPath: Binding<NavigationPath> {
        Binding(get: { NavigationPath() }, set: { if !$0.isEmpty { path = $0 } })
    }

    /// En dos mitades, cada una es una ventana baja (unos 400 de alto) con el alto de su mitad:
    /// encabezado de un renglón, la ficha con la portada junto a sus datos y su «Empezar a leer» a la
    /// vista, portadas por alto (ronda 4, C2).
    private func half(_ height: CGFloat) -> WindowLayout {
        window.pane(height: height, shortHeight: Theme.Window.shortHeight)
    }

    var body: some View {
        let pair = pair
        // A medio abrir sobre la mesa, lo que abres arriba baja sus botones («atrás», «Editar», «Empezar a
        // leer») a una franja bajo el pliegue, al pulgar: arriba se ve, abajo se toca (R2-D7-B).
        let bridge = window.tabletop && pair.isStacked
        // Cada pila mide lo que de verdad ocupa: con la franja, la lista tiene `bridgeBar` menos (ronda 6, C2).
        let placed = bridge ? pair.bridged(Theme.Size.bridgeBar) : pair
        let paired = pair.isPaired
        let split = pair.isSideBySide
        let listWindow: WindowLayout, detailWindow: WindowLayout
        // La de arriba mide su mitad visible, sin la franja que le toca abajo: con ella pasaba de 451 a 559
        // y dejaba de ser ventana baja (portada grande, título sin tope; ronda 7, C1).
        if case .stacked(let top, _, _) = pair, case .stacked(_, _, let bottom) = placed {
            (listWindow, detailWindow) = (half(bottom), half(top))
        } else {
            (listWindow, detailWindow) = (window, window)
        }
        // Las dos pilas siempre en el mismo orden (la lista primero): al doblar o girar no se rehace la
        // lista; la pieza solo cambia dónde va cada una (`FoldPairLayout`).
        return FoldPairLayout(pair: placed) {
            // La misma pila en las tres formas: al doblar no se rehace la lista.
            NavigationStack(path: paired ? listPath : $path) {
                root
                    // Los títulos de las dos páginas a la misma altura: la lista lleva la barra (vacía)
                    // que trae lo empujado a la derecha.
                    .environment(\.inFoldList, split)
                    // iOS le da a la lista el margen de su columna de pestañas (84 pt a la derecha) aunque la
                    // lista termina en el pliegue, lejos de ella: quedaba un hueco entre las portadas y el
                    // pliegue (1 dic 2026). Junto a la ficha, la lista llega a su mitad del lomo.
                    .ignoresSafeArea(.container, edges: split ? .trailing : [])
            }
            // Mientras escribes arriba (una nota), la mitad de abajo es del teclado: queda en papel. Con el
            // teclado de la Mac o una barra de atajos, iOS corría la lista de abajo a media escritura
            // (ronda 12, B1); en pantalla, el teclado la tapaba de todos modos.
            .opacity(pair.isStacked && writingAbove ? 0 : Theme.Emphasis.rest)
            .allowsHitTesting(!(pair.isStacked && writingAbove))
            .accessibilityHidden(pair.isStacked && writingAbove)
            .environment(\.foldDepth, paired ? 0 : path.count)
            .environment(\.windowLayout, listWindow)
            // Al armarse el pliego, lo que estaba empujado en la lista pasa a su página sin animar: con una
            // nota escribiéndose, la lista se quedaba a medio regresar, corrida y con un hueco blanco
            // (ronda 6, B1).
            .transaction(value: paired) { $0.disablesAnimations = true }
            if paired {
                NavigationStack(path: $path) { placeholder.screen() }
                    .environment(\.inFoldDetail, true)
                    .environment(\.foldListPlace, split ? .beside : .below)
                    .environment(\.bridgeBelow, bridge ? window.fold?.width : nil)
                    .environment(\.windowLayout, detailWindow)
                    .environment(\.foldDepth, path.count)
                    // De pie, lo de arriba termina en el pliego aunque siga: al abrirse, su barra de
                    // desplazamiento se asoma un momento y dice que hay más (ronda 12, B4 y B8).
                    .scrollIndicatorsFlash(onAppear: pair.isStacked)
            }
        }
        // De pie, las dos mitades no se mueven con el teclado: el teclado tapa la lista de abajo. Sin esto,
        // la mitad de arriba se estiraba más allá del pliegue y la lista quedaba aplastada bajo las pestañas
        // al escribir una nota (ronda 10, B5).
        .ignoresSafeArea(pair.isStacked && !typesInList ? .keyboard : [], edges: .bottom)
        // El papel de orilla a orilla: entre la lista y el pliegue se veía el gris del sistema (B1). El de
        // quien lo arma (`formPaper`): en Ajustes, su papel hondo también en el lomo (ronda 11, B2).
        .background(formPaper.ignoresSafeArea())
        .onPreferenceChange(WritingAbove.self) { writingAbove = $0 }
        .environment(\.foldTrail, trail)
        .environment(\.foldKeep, keep)
        .environment(\.scrollMemory, inherited ?? scroll)
        // Dónde empieza y acaba el pliego, sin el teclado: con el Duo abierto de pie, escribir en la nota
        // de arriba subía el teclado, la mitad de abajo dejaba de caber, el pliego se deshacía a media
        // escritura y la lista empujaba la nota sobre la mitad de abajo (ronda 5, B1 y B2). El teclado
        // tapa la lista; el pliego se queda.
        .background {
            Color.clear
                .ignoresSafeArea(.keyboard)
                .onGeometryChange(for: CGRect.self) { $0.windowFrame } action: { frame = $0 }
        }
        // Sin animar el cambio: dos pilas atadas a la misma ruta, animadas, empujaban de más (C11).
        .onChange(of: pair.isPaired, initial: true) { _, isPaired in arrive(split: isPaired) }
        // Lo que tocas tú deja de ser de cortesía.
        .onChange(of: path) { _, now in
            keep.courtesy.changed(to: now)
            // Sin nada empujado, nada queda abierto para cuando vuelvas.
            if now.isEmpty { keep.reset() }
        }
        .onChange(of: listing) { _, _ in if pair.isPaired, !path.isEmpty { path = NavigationPath() } }
    }

    /// Al llegar al pliego, la página derecha abre lo de cortesía (una vez); al salir, lo quita si
    /// sigue ahí tal cual, para que en un iPhone no quede como pantalla empujada.
    private func arrive(split isSplit: Bool) {
        defer { wasSplit = isSplit }
        if isSplit {
            guard wasSplit != true, !Duo.rightAsks, let opens else { return }
            let path = $path, keep = keep
            Task { @MainActor in
                // Después de lo que abren las capturas al aparecer: solo si la derecha sigue vacía.
                await Task.yield()
                guard path.wrappedValue.isEmpty else { return }
                opens(&path.wrappedValue)
                keep.courtesy.opened(path.wrappedValue)
            }
        } else if keep.courtesy.leave(path) {
            path = NavigationPath()
        }
    }
}

/// Dónde van las dos pilas de un `FoldSplit`: la lista (la primera) sola, la lista a la izquierda y lo
/// que abres a la derecha, o lo que abres arriba del pliegue y la lista abajo (R2-D3-C), dejando el
/// lomo libre. Es una sola pieza para las tres formas, así al girar o doblar la lista no se rehace.
/// Lo que se abre en un pliego avisa que se está escribiendo en él: de pie, la lista de abajo se
/// queda en papel mientras tanto, como bajo el teclado (`FoldSplit`, ronda 12, B1).
struct WritingAbove: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

struct FoldPairLayout: Layout {
    var pair: FoldPair

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let list = subviews.first else { return }
        let detail = subviews.count > 1 ? subviews[1] : nil
        switch pair {
        case .sideBySide(let listWidth) where detail != nil:
            let width = min(listWidth, bounds.width)
            list.place(at: bounds.origin, proposal: ProposedViewSize(width: width, height: bounds.height))
            detail?.place(at: CGPoint(x: bounds.minX + width, y: bounds.minY),
                          proposal: ProposedViewSize(width: bounds.width - width, height: bounds.height))
        case .stacked(let detailHeight, let gap, _) where detail != nil:
            let top = min(detailHeight, bounds.height)
            detail?.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: top))
            let listTop = min(bounds.height, top + gap)
            list.place(at: CGPoint(x: bounds.minX, y: bounds.minY + listTop),
                       proposal: ProposedViewSize(width: bounds.width, height: bounds.height - listTop))
        default:
            list.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }
}

// MARK: - NativeSplit: lista | detalle con la pieza de Apple (D-9B)

/// La raíz de una pestaña con la lista | detalle de Apple (`NavigationSplitView`), en lugar de nuestras
/// dos pilas (`FoldSplit`). D-9B (1 dic 2026): dejamos de mantener nuestra pieza y usamos la de iOS,
/// pantalla por pantalla, empezando por la Biblioteca. iOS decide cuándo van dos columnas (la ventana
/// ancha, el Duo abierto) y cuándo una pila (un iPhone, el Duo cerrado): no la armamos con el pliegue.
/// Lo que sí le decimos:
/// - la lista mide su página: hasta el pliegue si lo hay, la mitad si no (`listWidth`); con el ancho
///   que iOS escogía, la lista medía 190 pt y la ficha cruzaba el pliegue (ronda 3 del Duo);
/// - las dos columnas siempre a la vista: sin el botón de esconder la lista, como un pliego abierto;
/// - en una columna (un iPhone, el Duo cerrado), la pila de siempre: la lista y lo abierto encima,
///   como antes; la pieza de Apple plegada dejaba el aviso de la derecha al volver de un libro;
/// - lo de cortesía (`opens:`, la ficha del libro que lees) y el aviso cuando cambia la lista
///   (`listing:`), igual que en `FoldSplit`.
/// Las barras son las de iOS: la de la lista vacía (así su título va a la altura del de la derecha) y en
/// la derecha el «atrás» de `FoldBack` desde la segunda pantalla.
struct NativeSplit<Root: View, Placeholder: View>: View {
    @Binding var path: NavigationPath
    /// Lo que abre la derecha al llegar a dos columnas, para que no se quede vacía (D2-B).
    var opens: ((inout NavigationPath) -> Void)? = nil
    /// Lo que la lista enseña (el filtro): si cambia, la derecha vuelve a su aviso (B21).
    var listing: AnyHashable? = nil
    @ViewBuilder var root: Root
    @ViewBuilder var placeholder: Placeholder
    @Environment(\.windowLayout) private var window
    @Environment(\.formPaper) private var formPaper
    @Environment(\.scrollMemory) private var inherited
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    #endif
    @State private var keep = FoldKeep()
    @State private var trail = FoldTrail()
    @State private var scroll = ScrollMemory()
    @State private var wasSplit: Bool?

    /// Si iOS la pone en dos columnas: con la ventana ancha (`regular`). Lo mismo pregunta la pantalla
    /// que la arma para saber si su lista termina junto al pliegue.
    static func isSplit(_ sizeClass: UserInterfaceSizeClass?) -> Bool { sizeClass == .regular }

    /// La lista termina en el pliegue (abierto y acostado): lo que va a su orilla deja la mitad del lomo.
    /// Con un pliegue de arriba abajo la ventana siempre es ancha, así que iOS ya puso dos columnas: la
    /// forma de la ventana basta y la pantalla no pregunta el aparato.
    static func listBesideFold(_ window: WindowLayout) -> Bool { window.verticalFold != nil }

    /// El ancho de la lista: su página, hasta el pliegue; sin pliegue de arriba abajo, la mitad.
    static func listWidth(_ window: WindowLayout) -> CGFloat {
        window.verticalFold?.position ?? window.size.width / 2
    }

    /// La pila de la lista: siempre vacía; lo que se toca en ella reemplaza lo de la derecha.
    private var listPath: Binding<NavigationPath> {
        Binding(get: { NavigationPath() }, set: { if !$0.isEmpty { path = $0 } })
    }

    private var split: Bool {
        #if os(iOS)
        Self.isSplit(sizeClass)
        #else
        false
        #endif
    }

    var body: some View {
        content
            .background(formPaper.ignoresSafeArea())
            .environment(\.foldTrail, trail)
            .environment(\.foldKeep, keep)
            .environment(\.scrollMemory, inherited ?? scroll)
            .onChange(of: split, initial: true) { _, isSplit in arrive(split: isSplit) }
            .onChange(of: path) { _, now in
                keep.courtesy.changed(to: now)
                if now.isEmpty { keep.reset() }
            }
            .onChange(of: listing) { _, _ in if split, !path.isEmpty { path = NavigationPath() } }
    }

    @ViewBuilder
    private var content: some View {
        #if os(iOS)
        if split {
            columns
        } else {
            // En una columna (un iPhone, el Duo cerrado), la pila de siempre: la lista y lo abierto encima.
            // Con la pieza de Apple plegada, volver de un libro dejaba el aviso «Elige un libro» en lugar
            // de la lista (Duo cerrado, D-9B).
            NavigationStack(path: $path) { root }
                .environment(\.foldDepth, path.count)
        }
        #else
        NavigationStack(path: $path) { root }
            .environment(\.foldDepth, path.count)
        #endif
    }

    #if os(iOS)
    private var columns: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            // La lista en su pila, que nunca crece: lo que se toca en ella va a la pila de la derecha (`path`).
            // Sin ella iOS ponía lo tocado en la derecha por fuera de `path`, y lo que se abría desde ahí
            // («Por revisar» › un libro) no hacía nada.
            NavigationStack(path: listPath) {
                root
                    // Los títulos de las dos columnas a la misma altura: la lista lleva su barra (vacía).
                    .environment(\.inFoldList, true)
            }
            // Sin el botón de esconder la lista: abierto, las dos páginas siempre a la vista.
            .toolbar(removing: .sidebarToggle)
            // Fijo en su página: con un ancho «ideal» iOS la dejaba en 320 pt, lejos del pliegue.
            .navigationSplitViewColumnWidth(Self.listWidth(window))
        } detail: {
            NavigationStack(path: $path) { placeholder.screen() }
                // La derecha acepta medir una página: si no, iOS no cabía las dos lado a lado y ponía la
                // lista encima de la ficha, atenuándola.
                .navigationSplitViewColumnWidth(min: Theme.Window.minPage, ideal: window.size.width - Self.listWidth(window))
        }
        // Las dos columnas lado a lado; con el estilo automático, la lista tapaba la derecha y la atenuaba.
        .navigationSplitViewStyle(.balanced)
        // En las dos columnas: iOS arma lo que se abre con lo que declara la lista (`.screen()`), y ahí
        // también tiene que saber que va en la derecha (la ficha traía el «atrás» de iOS hacia el aviso).
        .environment(\.inFoldDetail, true)
        .environment(\.foldDepth, path.count)
    }
    #endif

    /// Al llegar a dos columnas, la derecha abre lo de cortesía (una vez); al volver a una, lo quita si
    /// sigue ahí tal cual, para que en un iPhone no quede como pantalla empujada.
    private func arrive(split isSplit: Bool) {
        defer { wasSplit = isSplit }
        if isSplit {
            guard wasSplit != true, !Duo.rightAsks, let opens else { return }
            let path = $path, keep = keep
            Task { @MainActor in
                await Task.yield()
                guard path.wrappedValue.isEmpty else { return }
                opens(&path.wrappedValue)
                keep.courtesy.opened(path.wrappedValue)
            }
        } else if keep.courtesy.leave(path) {
            path = NavigationPath()
        }
    }
}

/// Lo que guarda un pliego para las pantallas que se rehacen al doblar (lo empujado pasa de una pila a
/// la otra): qué tienen abierto (`Kept`), lo que escriben en sus paneles y lo de cortesía. Así doblar
/// con «Editar datos» abierto y a medio escribir lo deja abierto y escrito (C1).
@Observable
final class FoldKeep {
    private var flags: [String: Bool] = [:]
    @ObservationIgnored private var drafts: [String: PanelDraft] = [:]
    @ObservationIgnored var courtesy = FoldCourtesy<NavigationPath>()
    /// Lo que las pantallas de esta pila guardan fuera (lo que llevas en una nota abierta): al vaciarse
    /// la pila se olvida; si no, se quedaba guardado para siempre (C16).
    @ObservationIgnored private var forgets: [UUID: () -> Void] = [:]

    /// Al vaciarse la pila, `forget` borra lo que la pantalla `token` guardó fuera.
    func forgetOnReset(_ token: UUID, _ forget: @escaping () -> Void) { forgets[token] = forget }

    func flag(_ key: String) -> Bool { flags[key] ?? false }

    /// Abrir algo en lo de cortesía lo vuelve tuyo: ya no se quita al doblar.
    func set(_ key: String, _ value: Bool) {
        flags[key] = value
        if value { adopt() }
    }

    func draft(_ key: String) -> PanelDraft {
        if let draft = drafts[key] { return draft }
        let draft = PanelDraft()
        drafts[key] = draft
        return draft
    }

    func adopt() { courtesy.adopt() }

    func reset() {
        flags = [:]
        drafts = [:]
        for forget in forgets.values { forget() }
        forgets = [:]
    }
}

extension EnvironmentValues {
    /// Lo que guarda el pliego donde está esta vista (`FoldKeep`); `nil` fuera de un `FoldSplit`.
    @Entry var foldKeep: FoldKeep? = nil
}

/// Un «está abierto» de una pantalla empujada que sobrevive a que se rehaga al doblar: vive en el
/// `FoldKeep` del pliego (fuera de él, en la pantalla, como un `@State`).
@propertyWrapper
struct Kept: DynamicProperty {
    let key: String
    @Environment(\.foldKeep) private var keep
    @State private var local = false

    init(_ key: String) { self.key = key }

    var wrappedValue: Bool {
        get { keep?.flag(key) ?? local }
        nonmutating set {
            if let keep { keep.set(key, newValue) } else { local = newValue }
        }
    }

    var projectedValue: Binding<Bool> {
        Binding(get: { wrappedValue }, set: { wrappedValue = $0 })
    }
}

/// A dónde vuelve cada pantalla empujada: el nombre de cada una por su lugar en la pila (1 es la
/// primera). Lo llena `FoldBack` al aparecer cada pantalla, en el pliego y fuera de él: al pasar de una
/// pila a la otra, las de abajo no vuelven a aparecer y el «atrás» decía «la pantalla anterior» (C17).
@Observable
final class FoldTrail {
    var names: [Int: String] = [:]
}

extension EnvironmentValues {
    /// En la página derecha de un pliego (`FoldSplit`): ahí lo empujado trae su propio «atrás»
    /// arriba a la izquierda de su página (D13-B), no el de iOS en la franja de la hora.
    @Entry var inFoldDetail = false
    /// En la lista de un pliego (`FoldSplit`): lleva la barra vacía que trae la página derecha, así
    /// los títulos de las dos páginas quedan a la misma altura (`.screen()`).
    @Entry var inFoldList = false
    /// Dónde está la lista de un pliego, para lo que la nombra (`FoldPlaceholder`).
    @Entry var foldListPlace = FoldListPlace.beside
    /// Los nombres de lo empujado (`FoldTrail`); `nil` fuera de un `FoldSplit`.
    @Entry var foldTrail: FoldTrail? = nil
    /// Cuántas pantallas hay empujadas en la pila de esta vista.
    @Entry var foldDepth = 0
    /// La pantalla tiene una sola salida mientras la usas (una nota mientras la escribes): sin «atrás».
    @Entry var hidesBack = false
    /// En una pantalla empujada con la barra y sin título propio: su `ScreenHeading`, en una ventana baja,
    /// va junto al «atrás» (ronda 8, A4).
    @Entry var headingBesideBack = false
    /// A medio abrir sobre la mesa, lo que abres arriba pone sus botones en la franja bajo el pliegue
    /// (R2-D7-B): el ancho del lomo, que su contenido deja libre abajo; `nil` en lo demás.
    @Entry var bridgeBelow: CGFloat? = nil
    /// Un panel abierto tapa esta pantalla (`.sidePanel`): sus botones de la franja no se ofrecen.
    @Entry var panelCovers = false
}

/// Lee la ventana y el lugar de un pliego desde adentro de él: `FoldSplit` le pone a cada pila su
/// ventana (la mitad, de pie) y su lugar, y la pantalla que arma el pliego los leía desde afuera (la
/// Mesa repetía tu semana, ronda 10, B11; la Biblioteca de abajo se armaba como ventana alta, ronda 11, C2).
struct InsideFold<Content: View>: View {
    @Environment(\.windowLayout) private var window
    @Environment(\.inFoldList) private var inFoldList
    @ViewBuilder let content: (WindowLayout, Bool) -> Content
    var body: some View { content(window, inFoldList) }
}

/// Lo de arriba del pliego a medio abrir se queda arriba del lomo: su pila llega hasta la franja de
/// botones bajo el pliegue y su contenido deja libre el lomo (R2-D7-B).
struct BridgeGap: ViewModifier {
    @Environment(\.bridgeBelow) private var bridgeBelow
    /// El papel de la pantalla: en Ajustes, el hondo; con el de la app, el lomo y la franja salían de
    /// otro tono (ronda 11, C6).
    @Environment(\.formPaper) private var formPaper
    /// Lo que ya ocupa abajo la barra de botones de la pantalla (0 si no trae ninguno).
    @State private var barInset: CGFloat = 0

    func body(content: Content) -> some View {
        if let bridgeBelow {
            // La pila llega hasta el pie de la franja: sin botones abajo, el aire de la franja también
            // se deja libre, o el contenido bajaba hasta el lomo (ronda 7, C4). Con relleno y no con
            // margen seguro: lo que se desplaza pasa bajo un margen seguro, y las filas se veían sobre el
            // pliegue y bajo la franja (ronda 8, B1). El papel cubre el lomo.
            content
                .padding(.bottom, bridgeBelow + max(0, Theme.Size.bridgeBar - barInset))
                .background(formPaper.ignoresSafeArea())
                .background {
                    Color.clear.onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { barInset = $0 }
                }
        } else {
            content
        }
    }
}

/// El «atrás» de lo empujado en la página derecha de un pliego (D13-B, ronda 1): arriba a la
/// izquierda de su página, donde lo buscas, y no en la franja de la hora del otro lado de la pantalla.
/// La primera pantalla de la derecha no lo trae (atrás solo había una página vacía); las demás dicen a
/// dónde vuelves («Volver a «Rayuela»»). A medio abrir va en la franja bajo el pliegue (R2-D7-B). Una
/// pantalla de toda la ventana (el Diario) deja el de iOS arriba: abajo van las pestañas, y ahí no se
/// veía (ronda 10, B4). `-duo.back system` deja el de iOS (D13-A).
struct FoldBack: ViewModifier {
    /// Sin barra (la raíz de Ajustes) no hay nada a dónde volver.
    var bar = true
    /// Cómo se llama esta pantalla, para el «atrás» de la que se abra encima.
    var name = ""
    @Environment(\.inFoldDetail) private var inFoldDetail
    @Environment(\.foldTrail) private var trail
    @Environment(\.foldDepth) private var count
    @Environment(\.dismiss) private var dismiss
    /// Su lugar en la pila, fijo desde que aparece.
    @State private var depth: Int?

    /// Si la pila se acortó debajo de ella (se rearmó al doblar), su lugar es el de ahora.
    private var place: Int { min(depth ?? count, count) }

    /// La primera pantalla de la derecha no vuelve a nada; fuera de un `FoldSplit` (la Mesa), siempre.
    private var showsBack: Bool { !hidesBack && (trail == nil || place > 1) }
    @Environment(\.hidesBack) private var hidesBack
    @Environment(\.bridgeBelow) private var bridgeBelow

    /// A medio abrir, su «atrás» en la franja bajo el pliegue (R2-D7-B).
    private var below: Bool { bridgeBelow != nil }
    /// Un panel tapa esta pantalla: la franja no ofrece su «atrás» (ronda 10, B3).
    @Environment(\.panelCovers) private var covered

    private var label: String {
        if let previous = trail?.names[place - 1], !previous.isEmpty { return "Volver a «\(previous.isolated)»" }
        return "Volver a la pantalla anterior"
    }

    func body(content: Content) -> some View {
        #if os(iOS)
        if bar, inFoldDetail, !Duo.systemBack {
            content
                .navigationBarBackButtonHidden(true)
                .toolbar {
                    if showsBack && !(covered && below) {
                        ToolbarItem(placement: below ? .bottomBar : .topBarLeading) {
                            CloseButton(label: label, style: .bar, mark: .back) { dismiss() }
                        }
                        // En la franja, a la izquierda como arriba: solo iba al centro, un «‹» suelto (ronda 12, B7).
                        if below, #available(iOS 26.0, *) { ToolbarSpacer(.flexible, placement: .bottomBar) }
                    }
                }
                .onAppear(perform: remember)
        } else {
            content.onAppear(perform: remember)
        }
        #else
        content
        #endif
    }

    /// Anota su nombre en su lugar de la pila, para el «atrás» de la que se abra encima.
    private func remember() {
        let here = depth.map { min($0, count) } ?? count
        depth = here
        if here > 0, !name.isEmpty { trail?.names[here] = name }
    }
}

/// Dónde está la lista de un pliego: a la izquierda (abierto y acostado) o abajo (de pie, R2-D3-C).
enum FoldListPlace {
    case beside, below

    /// Cómo se dice en el aviso de la página de lo que abres.
    var words: String {
        switch self {
        case .beside: "a la izquierda"
        case .below: "abajo"
        }
    }
}

/// Lo que dice la página derecha de un pliego mientras no tocas nada a la izquierda.
struct FoldPlaceholder: View {
    let title: String
    /// Lo que dice, con dónde está la lista («a la izquierda» o «abajo», R2-D3-C): de pie decía «a la
    /// izquierda» con la lista abajo.
    let message: (String) -> String
    @Environment(\.foldListPlace) private var place

    init(title: String, message: @escaping (String) -> String) {
        self.title = title
        self.message = message
    }

    var body: some View {
        let text = self.message(place.words)
        // Si con la letra más grande no cabe, se desplaza: cortado a lo alto terminaba en «…a la vis…» (ronda 1).
        ViewThatFits(in: .vertical) {
            framed(EmptyState(title: title, message: text))
            ScrollView { framed(EmptyState(title: title, message: text)) }
        }
    }

    private func framed(_ state: some View) -> some View {
        state
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .gutter()
    }
}
