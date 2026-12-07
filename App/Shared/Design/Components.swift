import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño. Cada pantalla se arma solo con estos
// componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

// MARK: - Pantalla

extension View {
    /// Receta de pantalla raíz: papel de fondo, margen lateral simétrico y sin
    /// barra de navegación (el título va en el contenido con `ScreenHeading`).
    func screen() -> some View {
        self
            // El papel de la app; dentro de Ajustes, su papel hondo (`formPaper`), también bajo la barra.
            .modifier(FormPaper())
            // A medio abrir, arriba del lomo; sus botones bajan a la franja bajo el pliegue (R2-D7-B).
            .modifier(BridgeGap())
            // Cada destino lleva la identidad de lo que abre (`.id`): en dos columnas, tocar otra nota u otro
            // libro de la lista cambia la página de la derecha, y si iOS reusaba la pantalla, seguía la de
            // antes con su texto (Cuaderno, D-10C). Y cada uno, `openedPage()`.
            .navigationDestination(for: ShelfBook.self) { BookDetailScreen(book: $0).id($0.id).openedPage() }
            .navigationDestination(for: SeriesRef.self) { SeriesScreen(series: $0).id($0).openedPage() }
            .navigationDestination(for: ShelfRef.self) { SavedShelfScreen(ref: $0).id($0).openedPage() }
            .navigationDestination(for: ReviewInboxRef.self) { _ in ReviewScreen().openedPage() }
            .navigationDestination(for: CandidatesRef.self) { CandidatesScreen(bookID: $0.bookID, searchesFirst: $0.searchesFirst).id($0).openedPage() }
            .navigationDestination(for: FilledRef.self) { FilledScreen(bookID: $0.bookID).id($0).openedPage() }
            .navigationDestination(for: NoteRef.self) { NoteScreen(ref: $0).id($0).openedPage() }
            .navigationDestination(for: DiaryRef.self) { _ in DiaryScreen().openedPage() }
            .navigationDestination(for: SessionRef.self) { SessionScreen(ref: $0).id($0).openedPage() }
            // Sin barra; en la lista de un pliego, con la barra vacía que trae la página derecha, así los
            // títulos de las dos páginas quedan a la misma altura (`inFoldList`).
            .modifier(ScreenBar())
            // Todo lo que se abre desde aquí (sus barras, sus hojas) lleva sus acciones en tinta:
            // el «Editar» de la ficha y del estante salía en verde (regla 1). La pestaña elegida
            // sigue en verde: la pinta el dock, que está afuera.
            .tint(Theme.ink)
            .toggleStyle(AccentSwitchStyle())
    }

    /// Lo que se abre en una pila: sin el botón de iOS para esconder la lista. En dos columnas, lo que se
    /// toca en la lista pasa un instante por su pila antes de ir a la derecha, y al irse dejaba ese botón
    /// en la barra de la lista (D-10C); se quita aquí, en cada pantalla que se abre.
    func openedPage() -> some View {
        #if os(iOS)
        toolbar(removing: .sidebarToggle)
        #else
        self
        #endif
    }

    /// El libro sin la columna de iOS (L-3, 1 dic 2026). Toda la app deja que iOS ponga sus barras en el
    /// Duo, como Centavo: la `TabView` y la hora en una columna a la derecha. El libro no: es de pantalla
    /// completa y sin pestañas, la hora sale y se va con sus controles, y si salía en columna la página
    /// cambiaba de ancho y el libro se rearmaba con la página derecha vacía. Así la hora va arriba.
    @ViewBuilder
    func bookBars() -> some View {
        #if os(iOS) && compiler(>=6.4)
        if #available(iOS 27.1, *) { toolbarVerticalBehavior(.disabled) } else { self }
        #else
        self
        #endif
    }

    /// Margen lateral de pantalla, igual a ambos lados.
    func gutter() -> some View {
        padding(.horizontal, Theme.Space.gutter)
    }

    /// Receta de formulario (Ajustes, Conexiones, Reglas, Editar datos): el papel de la app
    /// (`formPaper`; dentro de Ajustes, su papel hondo), no el gris frío del sistema. Sus botones en tinta, como toda
    /// acción (regla 1: «Elegir de Fotos» y «Elegir archivo» salían en verde); los interruptores
    /// prendidos sí en verde, porque dicen lo tuyo (`AccentSwitchStyle`).
    func formScreen() -> some View {
        self
            // En la Mac, agrupado como la ficha: con el estilo de columnas, Reglas y las conexiones
            // se salían de la ventana de Ajustes y cortaban sus nombres (27 nov 2026).
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            #if os(iOS)
            // Las tarjetas en el margen de toda la app (`gutter`), no en el de iOS: el título de la hoja iba
            // 8 pt más adentro que sus tarjetas y, al entrar de Ajustes a una conexión, todo brincaba
            // (ronda 8, A18, A19, A30).
            .modifier(FormMargins())
            #endif
            // En una pantalla ancha (el Duo abierto), los campos en el renglón cómodo, nunca sobre el pliegue.
            .readingColumn()
            .modifier(FormPaper())
            .tint(Theme.ink)
            .toggleStyle(AccentSwitchStyle())
            // Empujado en un pliego (Reglas, una conexión): su «atrás» arriba a la izquierda (D13-B).
            .modifier(FoldBack())
            .modifier(BridgeGap())
    }

    /// El rótulo (`header:`) o la nota (`footer:`) de una sección de `formScreen()`, a la orilla de su
    /// tarjeta, alineado con el título de la pantalla (ronda 5 del Duo, A16).
    @ViewBuilder
    func formEdge() -> some View {
        #if os(iOS)
        if #available(iOS 26.0, *) { listRowInsets(.horizontal, Theme.Space.formEdge) } else { self }
        #else
        self
        #endif
    }

    /// Receta de pantalla empujada u hoja (ficha, serie, nota, Lector › herramientas…):
    /// papel de fondo, título en línea y controles del contenido en tinta (los interruptores,
    /// en verde: `AccentSwitchStyle`). Los botones
    /// de la barra de vidrio («Listo», «Cancelar», «Editar») van en tinta, como en iOS 26;
    /// antes unas hojas los forzaban a verde y otras no (22 nov 2026).
    /// `sheet: true` en una hoja con dos botones de texto en la barra (ver `sheetTitle`).
    /// `bar: false` en una hoja que se cierra con la ✕ de su encabezado (Ajustes, UX-6b): sin
    /// barra, nada flota sobre el contenido al deslizar.
    /// `name`: cómo se llama esta pantalla para el «atrás» de la que se abra encima en la página derecha
    /// de un pliego («Volver a «Rayuela»»); sin él, su título.
    @ViewBuilder
    func pushedScreen(_ title: String = "", sheet: Bool = false, bar: Bool = true, name: String? = nil) -> some View {
        let screen = self
            // Dentro de Ajustes, el título también en su papel hondo: la franja de arriba de Reglas y de
            // Traer de Calibre iba clara sobre lo hondo (ronda 12, A6).
            .modifier(FormPaper())
            .barTitle(title, large: sheet)
            .tint(Theme.ink)
            .toggleStyle(AccentSwitchStyle())
            // En la página derecha de un pliego, su «atrás» arriba a la izquierda de su página (D13-B).
            .modifier(FoldBack(bar: bar, name: name ?? title))
            .modifier(BridgeGap())
        #if os(iOS)
        if bar { screen.environment(\.headingBesideBack, title.isEmpty) } else { screen.toolbar(.hidden, for: .navigationBar) }
        #else
        screen
        #endif
    }

    /// Título en el renglón de la barra, siempre a la izquierda y en la serif de los títulos (pantallas
    /// empujadas, hojas y formularios). Centrado, iOS lo ponía al centro acostado y a la izquierda de pie
    /// (ronda 5, A18; ronda 6, A21 y B13); dentro de un botón de la barra lo cortaba en «Do…» (ronda 6, A5).
    /// En la Mac, sin título no se pone uno vacío: el de `ScreenHeading` ya va en la barra (MX-B).
    func inlineTitle(_ title: String) -> some View { barTitle(title, large: false) }

    /// Título de una hoja con dos botones de texto en la barra («Dejar como está» y «Guardar
    /// cambios»): va debajo de ellos, en grande, porque en medio no cabe y iOS lo escondía
    /// (UX-3a, 26 nov 2026: «Editar datos» no se veía).
    func sheetTitle(_ title: String) -> some View { barTitle(title, large: true) }

    @ViewBuilder
    fileprivate func barTitle(_ title: String, large: Bool) -> some View {
        #if os(iOS)
        if large {
            modifier(LargeSheetTitle(title: title))
        } else {
            // Sin título, el renglón normal de la barra: con `inlineLarge` vacío iOS guardaba el lugar del
            // título grande y la ficha y la nota empezaban 75 a 100 pt más abajo (ronda 7, A7 y A13).
            self
                .navigationTitle(title)
                .toolbarTitleDisplayMode(title.isEmpty ? .inline : .inlineLarge)
        }
        #else
        if title.isEmpty { self } else { self.navigationTitle(title) }
        #endif
    }

    /// El título de pantalla en serif, que crece con el tamaño de texto de iOS (antes fijo en 30).
    func screenTitleFont() -> some View {
        modifier(ScreenTitleFont())
    }

    /// Lo de adentro de una hoja que mide lo que su contenido (`fitsSheet`): dice cuánto mide.
    func measuresSheet(_ height: Binding<CGFloat>) -> some View {
        onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height.wrappedValue = $0 }
    }

    /// Una hoja que abre a la altura de su contenido, sin espacio muerto abajo, y se puede subir a todo lo
    /// alto; con la letra más grande abre a todo lo alto. A media pantalla fija, «Sesión terminada»
    /// dejaba un tercio vacío bajo sus botones (ronda 7). Va en el `ScrollView` de la hoja, que sabe lo
    /// que ocupan su barra y la raya de inicio. `content`: lo que midió `measuresSheet`.
    func fitsSheet(content height: CGFloat) -> some View {
        modifier(FitsSheet(content: height))
    }

    /// Contenedor de una pantalla con scroll: margen, aire arriba y abajo.
    /// En una pantalla ancha del iPhone (el Duo abierto, un iPhone acostado) el texto no corre
    /// de orilla a orilla: se queda en el renglón cómodo (`ReadingColumn`, unas 68 letras),
    /// centrado, y nunca sobre el pliegue. `wide: true` solo donde mandan las portadas (Mesa y
    /// Biblioteca) y en cada página de un pliego (`Spread`): ahí se usa todo el ancho.
    /// En una ventana baja (un iPhone acostado, el Duo cerrado acostado) arriba deja menos aire.
    func screenContent(wide: Bool = false, prose: Bool = false) -> some View {
        modifier(ScreenContent(wide: wide, prose: prose))
    }
}

/// La barra de una pantalla raíz (`.screen()`): escondida; en la lista de un pliego (`NativeSplit`),
/// visible y vacía, como la de lo empujado a la derecha: sin ella, el título de la izquierda quedaba más
/// arriba que el de la derecha.
private struct ScreenBar: ViewModifier {
    @Environment(\.inFoldList) private var inFoldList

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            .toolbar(inFoldList ? .visible : .hidden, for: .navigationBar)
            .modifier(ClockFade(shown: !inFoldList))
        #else
        content
        #endif
    }
}

private struct FitsSheet: ViewModifier {
    let content: CGFloat
    /// Lo que la hoja ocupa además del contenido: su barra arriba, si la trae.
    @State private var chrome: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var typeSize

    func body(content view: Content) -> some View {
        #if os(iOS)
        view
            // Sin la raya de inicio: iOS 26 deja la hoja a media altura flotando sobre ella, y sumarla dejaba
            // 100 pt vacíos bajo los botones del resumen (ronda 12, A2).
            .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { chrome = $0 }
            .presentationDetents(detents)
        #else
        view
        #endif
    }

    #if os(iOS)
    private var detents: Set<PresentationDetent> {
        if typeSize.isAccessibilitySize { return [.large] }
        // Antes de medirse, a media pantalla; ya medida, a su altura (iOS no la pasa de todo lo alto).
        guard content > 0 else { return [.medium, .large] }
        return [.height(content + chrome), .large]
    }
    #endif
}

private struct ScreenContent: ViewModifier {
    let wide: Bool
    /// Prosa: el renglón cómodo también en una ventana baja (`ReadingColumn`).
    var prose = false
    @Environment(\.windowLayout) private var window

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(Theme.ink)
            .gutter()
            .modifier(ReadingColumn(active: !wide, prose: prose))
            .padding(.top, window.isShort ? Theme.Space.l : Theme.Space.screenTop)
            .padding(.bottom, Theme.Space.screenBottom)
    }
}

#if os(iOS)
/// El título grande de una hoja con dos botones de texto (`sheetTitle`): va bajo la barra, en el margen
/// de la app y en la letra de los títulos. Con una franja del sistema al costado (el Duo cerrado), iOS no
/// dibujaba su título grande y la hoja se quedaba sin nombre («Editar datos», «Portada», ronda 0); y donde
/// sí lo dibujaba, lo ponía en su margen, unos puntos antes que el contenido: dos orillas (ronda 6, A25,
/// A27). Siempre el mismo, en todas las ventanas.
private struct LargeSheetTitle: ViewModifier {
    let title: String
    /// El papel de quien la abre: en Ajustes, el hondo (la franja del título iba clara, ronda 12, A6 y B2).
    @Environment(\.formPaper) private var paper
    @Environment(\.inFoldDetail) private var inFoldDetail
    @Environment(\.foldListPlace) private var listPlace
    @Environment(\.windowLayout) private var window

    /// En la página derecha de un pliego, a la altura del título de la lista de la izquierda, que lleva el
    /// aire de arriba de `screenContent` (iba unos 30 pt más arriba, ronda 12, B3).
    private var top: CGFloat {
        guard inFoldDetail, listPlace == .beside else { return 0 }
        return window.isShort ? Theme.Space.l : Theme.Space.screenTop
    }

    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .principal) { Color.clear.frame(width: Theme.Size.collapsed, height: Theme.Size.collapsed).accessibilityHidden(true) } }
            .safeAreaInset(edge: .top, spacing: 0) {
                Text(title)
                    .screenTitleFont()
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .gutter()
                    .padding(.top, top)
                    .padding(.bottom, Theme.Space.s)
                    .background(paper)
                    .accessibilityAddTraits(.isHeader)
            }
    }
}
#endif

private struct ScreenTitleFont: ViewModifier {
    @ScaledMetric(relativeTo: .largeTitle) private var regular = Theme.Letter.screenTitle
    @ScaledMetric(relativeTo: .title2) private var short = Theme.Letter.screenTitleShort
    @Environment(\.windowLayout) private var window

    /// En una ventana baja (un iPhone acostado, el Duo cerrado acostado) el título
    /// es más chico: el encabezado se comía media pantalla y no se veía ni un libro entero.
    func body(content: Content) -> some View {
        let size = window.isShort ? short : regular
        return content.font(.screenTitle(size))
    }
}

/// Título de pantalla en serif, con acciones a la derecha y una línea finísima debajo:
/// la cabecera de una hoja de libreta (SD-3, 26 nov 2026).
struct ScreenHeading<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: Trailing
    @Environment(\.windowLayout) private var window
    @Environment(\.headingBesideBack) private var besideBack
    @Environment(\.dynamicTypeSize) private var typeSize

    // En su renglón, en el margen de la lista: como título de la barra, iOS no lo dejaba junto al «atrás»
    // sino en un renglón grande propio, unos puntos antes que la lista (ronda 7, A24).
    var body: some View {
        #if os(iOS)
        if besideBack && !title.isEmpty && window.isShort && !typeSize.isAccessibilitySize {
            besideBackHeading
        } else {
            heading
        }
        #else
        heading
        #endif
    }

    #if os(iOS)
    /// En una ventana baja (el Duo cerrado acostado, a medio abrir sobre la mesa), una pantalla empujada
    /// lleva su nombre junto al «atrás», como texto y no como botón: el «atrás» solo en su renglón y el
    /// título grande en otro se comían ~220 pt y quedaban una o dos filas (ronda 8, A4). Sus acciones, en
    /// su renglón a la derecha.
    @ViewBuilder
    private var besideBackHeading: some View {
        Group {
            if Trailing.self == EmptyView.self {
                Color.clear.frame(height: Theme.Size.collapsed).accessibilityHidden(true)
            } else {
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    trailing
                }
                .font(.icon)
                .foregroundStyle(Theme.ink)
                .buttonStyle(.plain)
            }
        }
        .toolbar {
            if #available(iOS 26.0, *) {
                ToolbarItem(placement: .topBarLeading) { barName }
                    .sharedBackgroundVisibility(.hidden)
            } else {
                ToolbarItem(placement: .topBarLeading) { barName }
            }
        }
    }

    private var barName: some View {
        Text(title)
            .screenTitleFont()
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
            // Su ancho entero hasta `barTitleShare` de la ventana, y de ahí «…»: la barra lo encogía a «P…»
            // cuando no hay «atrás» a su lado, y entero, el nombre largo de una serie se salía (ronda 8, C7).
            .modifier(IdealWidthUpTo(cap: window.size.width * Theme.Size.barTitleShare))
            .accessibilityAddTraits(.isHeader)
    }
    #endif

    @ViewBuilder
    private var heading: some View {
        #if os(macOS)
        // En la Mac el nombre de la pantalla va una sola vez, en la barra de la ventana, y sus
        // acciones suben a ella, como en toda app de Mac (MX-B, 26 nov 2026).
        Color.clear
            .frame(maxWidth: .infinity, maxHeight: Theme.Size.collapsed)
            .accessibilityHidden(true)
            .navigationTitle(title)
            .toolbar { ToolbarItemGroup(placement: .primaryAction) { trailing } }
        #else
        VStack(alignment: .leading, spacing: window.isShort ? Theme.Space.s : Theme.Space.l) {
            // Con la letra más grande el título se queda con todo el ancho y las acciones bajan
            // a su renglón: antes se partía a media palabra («Bibliotec / a»).
            AdaptiveStack(rowAlignment: .center) {
                // Siempre el alto de una acción (44), la tenga o no: sin acciones (Buscar) el título
                // quedaba 10 pt más arriba que en las demás pestañas (ronda 3 del Duo, A9).
                Text(title)
                    .screenTitleFont()
                    .frame(maxWidth: .infinity, minHeight: Theme.Size.tapTarget, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                    // Sin título (la página derecha de Ajustes, que solo lleva su ✕) no hay encabezado que
                    // anunciar: VoiceOver decía «encabezado» vacío (ronda 6, C11).
                    .accessibilityHidden(title.isEmpty)
                // Cada acción ya mide 44 (`IconButton`, `AccentIconButton`): van juntas, sin aire de más.
                HStack(spacing: 0) { trailing }
                    .font(.icon)
                    .foregroundStyle(Theme.ink)
                    .buttonStyle(.plain)
            }
            Hairline()
        }
        #endif
    }
}

/// Lo que va lado a lado y, con la letra de accesibilidad de iOS (AX1 a AX5), se apila uno bajo
/// otro **si no cabe**: títulos con sus acciones, un conteo y su orden, un nombre y su campo, las
/// opciones de una fila. Así nada se sale de la pantalla ni se corta a media palabra (SD-4), y en
/// una pantalla ancha (el Duo abierto, un iPhone acostado) lo que sí cabe sigue en su renglón: antes
/// se apilaba por el tamaño de letra aunque sobraran 600 puntos (ronda 0). Con el tamaño de siempre
/// (y en la Mac) es un `HStack` igual al de antes.
struct AdaptiveStack<Content: View>: View {
    var rowAlignment: VerticalAlignment = .center
    var columnAlignment: HorizontalAlignment = .leading
    var spacing: CGFloat? = nil
    /// `false`: siempre lado a lado (lo de la derecha es tan corto que solo nunca va: «4 ›»).
    var stacks = true
    @ViewBuilder var content: Content
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize, stacks {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: rowAlignment, spacing: spacing) { content }
                    VStack(alignment: columnAlignment, spacing: spacing) { content }
                }
            } else {
                HStack(alignment: rowAlignment, spacing: spacing) { content }
            }
        }
        // Mide lo que su parte más alta: los mosaicos de una fila (`IconTile`) la llenan y miden lo mismo.
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Dos o más botones de texto lado a lado, todos del mismo ancho y en un renglón; si alguno no
/// cabe entero en su parte, van uno bajo otro, a lo ancho. Con `AdaptiveStack` el más largo se
/// partía en dos renglones junto a uno de un renglón («Cerrar el / resumen», auditoría 3).
struct ButtonPair: Layout {
    var spacing: CGFloat = Theme.Space.s

    private func side(_ width: CGFloat, _ subviews: Subviews) -> CGFloat? {
        guard !subviews.isEmpty else { return nil }
        let part = (width - spacing * CGFloat(subviews.count - 1)) / CGFloat(subviews.count)
        return subviews.allSatisfy { $0.sizeThatFits(.unspecified).width <= part } ? part : nil
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? subviews.map { $0.sizeThatFits(.unspecified).width }.reduce(0, +)
        if let part = side(width, subviews) {
            let height = subviews.map { $0.sizeThatFits(ProposedViewSize(width: part, height: nil)).height }.max() ?? 0
            return CGSize(width: width, height: height)
        }
        let heights = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
        return CGSize(width: width, height: heights.reduce(0, +) + spacing * CGFloat(max(subviews.count - 1, 0)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        if let part = side(bounds.width, subviews) {
            var x = bounds.minX
            for view in subviews {
                view.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: part, height: bounds.height))
                x += part + spacing
            }
            return
        }
        var y = bounds.minY
        for view in subviews {
            let size = ProposedViewSize(width: bounds.width, height: nil)
            view.place(at: CGPoint(x: bounds.minX, y: y), proposal: size)
            y += view.sizeThatFits(size).height + spacing
        }
    }
}

/// Ícono de acción en tinta que se toca en 44 aunque se dibuje chico (SB-4): las acciones de
/// `ScreenHeading` (el engrane del Cuaderno, lista o portadas en la Biblioteca). Antes solo
/// respondía el dibujo, de unos 20 pt, junto a un «+» que sí medía 44.
struct IconButton: View {
    let systemImage: String
    let label: String
    let action: () -> Void
    /// Apagado se ve apagado (ronda 3 del Duo, A38: el «+» seguía verde mientras bajaba iCloud).
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.icon)
                .foregroundStyle(isEnabled ? Theme.ink : Theme.tertiaryInk)
                .dynamicTypeSize(...Theme.Letter.fixedShapeLargest)
                .sizeTarget()
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
    }
}

// MARK: - Columna de pestañas

/// Una pestaña de la app: su nombre, su dibujo y el lugar al que lleva.
struct TabItem<Value: Hashable>: Identifiable {
    let title: String
    let systemImage: String
    let value: Value
    var id: Value { value }
}

extension View {
    /// Lo de adentro de una pestaña del iPhone: esconde la
    /// barra de pestañas mientras un panel tapa una página.
    func tabPage() -> some View { modifier(TabPage()) }
}

private struct TabPage: ViewModifier {
    @Environment(\.panelHost) private var host
    /// Un panel de esta pestaña tapa una página (`PanelCoversKey`).
    @State private var covered = false

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            // Con un panel en una página, la barra de pestañas se hace a un lado, como con una hoja de iOS:
            // si no, media barra quedaba en la página atenuada, cortada por el pliegue (#6).
            .toolbar(covered || host?.shown != nil ? .hidden : .automatic, for: .tabBar)
            .onPreferenceChange(PanelCoversKey.self) { covered = $0 }
        #else
        content
        #endif
    }
}

extension View {
    /// Lo que se ve chico pero se toca en 44 × 44 (SB-4): las «A» del tamaño de letra, la ✕ de buscar.
    func sizeTarget() -> some View {
        frame(minWidth: Theme.Size.tapTarget, minHeight: Theme.Size.tapTarget).contentShape(Rectangle())
    }
}

extension ScreenHeading where Trailing == EmptyView {
    init(title: String) {
        self.init(title: title) { EmptyView() }
    }
}

// MARK: - Marca

/// «GABINETE» en mayúsculas romanas, centrado arriba de la Mesa.
struct BrandMark: View {
    var alignment: Alignment = .center

    var body: some View {
        Text("GABINETE")
            .font(.brandMark)
            .spaced(Theme.Tracking.brandMark, "GABINETE")
            .foregroundStyle(Theme.ink)
            // La marca es una palabra: si no cabe se achica un poco, nunca se parte.
            .lineLimit(1)
            .minimumScaleFactor(Theme.Emphasis.labelMinScale)
            .frame(maxWidth: .infinity, alignment: alignment)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Encabezado de la Mesa (MT-F, 25 nov 2026): el nombre a la izquierda, la fecha de hoy
/// a la derecha y, debajo, una línea finísima que acaba en un trazo verde. El encabezado
/// de una libreta fina, vuelto pantalla.
struct DeskHeader: View {
    var date = Date()

    /// «MIÉ · 25 NOV».
    private var dateLine: String {
        let day = date.es(.dateTime.weekday(.abbreviated))
        let month = date.es(.dateTime.day().month(.abbreviated))
        return "\(day) · \(month)".replacingOccurrences(of: ".", with: "").uppercased()
    }

    var body: some View {
        #if os(macOS)
        // En la Mac la Mesa ya se llama así en la barra de la ventana: sin encabezado repetido (MX-B).
        EmptyView()
        #else
        VStack(spacing: Theme.Space.s) {
            HStack(alignment: .center, spacing: Theme.Space.s) {
                // Con la letra más grande, la fecha baja bajo el nombre (antes «GABI / NETE»); y si en una
                // columna angosta no caben los dos, también: la marca nunca se corta («GABINE…», ronda 3, A6).
                ViewThatFits(in: .horizontal) {
                    AdaptiveStack(rowAlignment: .firstTextBaseline, spacing: Theme.Space.s) {
                        BrandMark(alignment: .leading)
                        CapsText(text: dateLine)
                            .layoutPriority(1)
                    }
                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        BrandMark(alignment: .leading)
                        CapsText(text: dateLine)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                // El engrane de Ajustes, como en las otras pestañas (AJ1).
                SettingsButton()
            }
            Hairline()
                .overlay(alignment: .trailing) {
                    Capsule()
                        .fill(Theme.accent)
                        .frame(width: Theme.Size.deskMark.width, height: Theme.Size.deskMark.height)
                }
        }
        // La marca nunca más chica que la fecha (ronda 5, A5).
        .dynamicTypeSize(...Theme.Letter.headerLargest)
        #endif
    }
}

/// Rótulo de sección en mayúsculas romanas pequeñas («EN LA MESA»).
struct SectionLabel: View {
    let text: String
    /// Sobre el vidrio del lector va en tinta tenue; en las pantallas, el gris de siempre.
    var tone: Color = Theme.secondaryInk

    var body: some View {
        Text(lettered)
            .font(.sectionLabel)
            .spaced(Theme.Tracking.sectionLabel, text)
            .foregroundStyle(tone)
            // Un título largo (o la letra más grande) no se vuelve una columna de versalitas.
            .lineLimit(Theme.Size.labelLines)
            .accessibilityAddTraits(.isHeader)
            .dynamicTypeSize(...Theme.Letter.headerLargest)
    }

    /// Las letras en romanas y las cifras en la letra de la interfaz: en Cinzel «Nº 1» se leía «Nº I».
    /// Las cifras y el «Nº» van juntos, sin el espaciado de las letras: «Nº 11» se leía «N º 1 1»
    /// (ronda 6, A10). Lo que dice el texto manda sobre `.spaced`.
    private var lettered: AttributedString {
        var whole = FigureRuns.split(text.uppercased()).reduce(into: AttributedString()) { whole, run in
            var part = AttributedString(run.text)
            if run.isFigure {
                part.font = .sectionFigures
                part.tracking = Theme.Tracking.none
            }
            whole += part
        }
        if let number = whole.range(of: "Nº") { whole[number].tracking = Theme.Tracking.none }
        return whole
    }
}

extension View {
    /// Letras espaciadas, solo si la escritura lo aguanta (`String.isSpaceable`). Todo
    /// espaciado de la app pasa por aquí: un título en árabe queda junto, como se escribe.
    func spaced(_ amount: CGFloat, _ text: String) -> some View {
        tracking(text.isSpaceable ? amount : 0)
    }
}

/// Versalitas de interfaz: mayúsculas chicas, espaciadas, con cifras del mismo ancho
/// para que nada baile («32 LIBROS · 32 EN ESTE IPHONE», «MIÉ · 25 NOV»). Toda versalita
/// de la app sale de aquí.
struct CapsText: View {
    let text: String
    var tone: Color = Theme.secondaryInk
    /// Un conteo que puede crecer («Buscando datos en internet…») baja a otro renglón.
    var lines = 1
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Text(text.uppercased())
            .font(.captionMedium)
            .spaced(Theme.Tracking.caps, text)
            .monospacedDigit()
            .foregroundStyle(tone)
            // Con la letra más grande baja de renglón en vez de cortarse.
            .lineLimit(typeSize.isAccessibilitySize ? nil : lines)
            // Un rótulo crece hasta AX1: con AX5 «18 LIBROS», «TÍTULO» y «LETRA» llenaban la pantalla de
            // la Biblioteca y no se veía ningún libro (ronda 5, A5).
            .dynamicTypeSize(...Theme.Letter.headerLargest)
    }
}

/// Cómo se anuncia toda sección (regla 3): versalitas, una línea finísima hasta la orilla y,
/// si hace falta, lo que va a la derecha: una acción, una cifra o cerrar («NOTAS ——— Nota
/// nueva»). Separa sin cajas. Antes había tres maneras (Cinzel sin línea, versalitas con
/// línea y texto gris a mano) y en la misma Mesa se veían dos (SD-2, 26 nov 2026).
struct SectionHeader<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: Trailing
    @Environment(\.dynamicTypeSize) private var typeSize

    /// La acción de la derecha no se parte en renglones: si no cabe junto al rótulo,
    /// baja a su propio renglón («Darlos por buenos» se partía en tres). Junto al rótulo no lo
    /// empuja hacia abajo: su toque (44 pt) cuelga sobre el renglón sin hacerlo más alto, así el
    /// rótulo de una página queda a la altura del título de la otra («ESTA SEMANA» caía 13 pt más
    /// abajo que «GABINETE» en la Mesa del Duo abierto, ronda 1).
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Theme.Space.l) {
                heading
                // Aparta su ancho; se dibuja encima, centrada en el renglón.
                trailing.fixedSize(horizontal: true, vertical: false).hidden().frame(height: Theme.Size.collapsed)
            }
            .overlay(alignment: .trailing) { trailing.fixedSize(horizontal: true, vertical: false) }
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                heading
                trailing
            }
        }
    }

    /// Con la letra más grande el rótulo ocupa dos renglones y la raya de al lado quedaba en un
    /// pedacito (auditoría 6): ahí va debajo, a todo lo ancho.
    @ViewBuilder
    private var heading: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                CapsText(text: title)
                    .accessibilityAddTraits(.isHeader)
                Hairline()
                    .accessibilityHidden(true)
            }
        } else {
            HStack(spacing: Theme.Space.l) {
                CapsText(text: title)
                    .layoutPriority(1)
                    .accessibilityAddTraits(.isHeader)
                Hairline()
                    .accessibilityHidden(true)
            }
        }
    }
}

extension SectionHeader where Trailing == EmptyView {
    init(_ title: String) {
        self.init(title: title) { EmptyView() }
    }
}

// MARK: - Botones

/// Mosaico chico de una acción u opción: ícono arriba (todos del mismo alto) y
/// nombre abajo; elegido, con borde de tinta. Estilo de la hoja y acciones de un subrayado.
struct IconTile<Icon: View>: View {
    let title: String
    var selected = false
    /// La acción principal: en tinta, letras claras («Subrayar»).
    var prominent = false
    @ViewBuilder var icon: Icon
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Con la letra más grande, el ícono va al lado de su nombre y el nombre crece
        // (antes se achicaba y se cortaba: «Su…», «Co…»).
        let large = typeSize.isAccessibilitySize
        let layout = large ? AnyLayout(HStackLayout(spacing: Theme.Space.l)) : AnyLayout(VStackLayout(spacing: Theme.Space.s))
        layout {
            icon.frame(height: Theme.Space.xl)
            Text(title)
                .font(.captionMedium)
                // Dos renglones antes que «…»: en la columna angosta de «Aa» salía «Sin anim…» (A-1).
                .lineLimit(Theme.Size.labelLines)
                .multilineTextAlignment(large ? .leading : .center)
                .fixedSize(horizontal: false, vertical: true)
                .minimumScaleFactor(large ? Theme.Emphasis.rest : Theme.Emphasis.labelMinScale)
        }
        .foregroundStyle(prominent ? Theme.onInk : Theme.ink)
        // Los mosaicos de una fila miden lo mismo, con el ícono arriba a la misma altura, aunque un
        // nombre vaya en dos renglones («Sin animación», A-1). Quien los pone en fila fija su alto.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: large ? .leading : .top)
        // Su nombre nunca toca la orilla del mosaico («Sin animación», ronda 3, A23).
        .padding(.horizontal, large ? Theme.Space.l : Theme.Space.s)
        .padding(.vertical, Theme.Space.l)
        .background(prominent ? Theme.ink : Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous)
                .strokeBorder(selected ? Theme.ink : .clear, lineWidth: Theme.Size.quoteRule)
        }
    }
}

extension IconTile where Icon == AnyView {
    /// El mosaico con un símbolo de SF.
    init(symbol: String, title: String, selected: Bool = false, prominent: Bool = false) {
        self.init(title: title, selected: selected, prominent: prominent) { AnyView(Image(systemName: symbol).font(.body)) }
    }
}

/// Cómo se mueve una hoja que pasa: un resorte sin rebote (amortiguado justo). Sale
/// de quieta sin tirón y, si la soltaste con el dedo, sigue con tu misma velocidad.
/// Lo usan la hoja de verdad (`ReaderPagesController`) y su muestra en «Aa».
enum TurnMotion {
    /// Dónde va (0 → 1) a los `t` segundos, saliendo de quieta.
    static func position(at t: Double, stiffness: Double) -> Double {
        let (x, _) = step(offset: -1, velocity: 0, stiffness: stiffness, dt: t)
        return 1 + x
    }

    /// Un paso del resorte: `offset` es cuánto falta (con signo) y `velocity` en
    /// unidades por segundo. Exacto para cualquier `dt`: no se descompone si un cuadro tarda.
    static func step(offset: Double, velocity: Double, stiffness: Double, dt: Double) -> (Double, Double) {
        let w = stiffness, decay = exp(-w * dt), carry = velocity + w * offset
        return ((offset + carry * dt) * decay, (velocity - w * carry * dt) * decay)
    }

    /// Fundido como relevo: el texto de antes se va en la primera parte…
    static func fadeOut(_ p: Double) -> Double { smooth(p / Theme.Reader.fadeSpan) }
    /// …y el nuevo llega en la última, sin que se lean los dos a la vez.
    static func fadeIn(_ p: Double) -> Double { smooth(1 - (1 - p) / Theme.Reader.fadeSpan) }

    private static func smooth(_ x: Double) -> Double {
        let c = min(max(x, 0), 1)
        return c * c * (3 - 2 * c)
    }
}

/// La esquina de abajo a la derecha de una hoja, doblada por la recta x + y = `line`:
/// lo que queda de la hoja o, con `flap`, la parte doblada (en espejo sobre la recta).
private struct PageCorner: Shape {
    var line: CGFloat
    var flap = false

    func path(in rect: CGRect) -> Path {
        let corners = [CGPoint(x: 0, y: 0), CGPoint(x: rect.width, y: 0),
                       CGPoint(x: rect.width, y: rect.height), CGPoint(x: 0, y: rect.height)]
        // Qué tan adentro de la parte buscada está un punto (recorte de un polígono por una recta).
        func inside(_ point: CGPoint) -> CGFloat { (point.x + point.y - line) * (flap ? 1 : -1) }
        var kept: [CGPoint] = []
        for (index, a) in corners.enumerated() {
            let b = corners[(index + 1) % corners.count]
            let sa = inside(a), sb = inside(b)
            if sa >= 0 { kept.append(a) }
            if (sa >= 0) != (sb >= 0) {
                let t = sa / (sa - sb)
                kept.append(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
            }
        }
        if flap { kept = kept.map { CGPoint(x: line - $0.y, y: line - $0.x) } }
        var path = Path()
        guard kept.count > 2 else { return path }
        path.addLines(kept.map { CGPoint(x: $0.x + rect.minX, y: $0.y + rect.minY) })
        path.closeSubpath()
        return path
    }
}

/// Una hoja chiquita que pasa con el estilo elegido, en bucle, como en el libro y
/// con la misma curva que la hoja de verdad (`TurnMotion`): la de abajo es la
/// página siguiente (otros renglones, empieza con párrafo) y, al terminar, pasa a
/// ser la de arriba: el bucle nunca salta de regreso.
/// Hoja: la esquina se levanta y se dobla, con revés de papel y su sombra.
/// Deslizar: se va de lado, opaca, y la de abajo sale de la sombra. Fundido: relevo,
/// el texto se va y llega el otro. Solo se mueve la elegida, y empieza en cuanto la eliges.
struct TurnPreview: View {
    let style: ReaderTurnStyle
    let active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let size = Theme.Size.turnPreview
        let moving = active && !reduceMotion
        TimelineView(.animation(paused: !moving)) { timeline in
            let (p, odd) = moving ? progress(at: timeline.date) : (0, false)
            ZStack {
                page(next: !odd, lines: style == .fade ? TurnMotion.fadeIn(p) : Theme.Emphasis.rest)
                    .overlay { if style == .slide { Theme.ink.opacity(Theme.Reader.slideDim * (Theme.Emphasis.rest - p)) } }
                turned(page(next: odd), p, width: size.width)
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.swatch, style: .continuous))
        }
        .frame(width: size.width, height: size.height)
        .accessibilityHidden(true)
    }

    /// La primera vuelta sale casi en cuanto la eliges: no hay que esperar la pausa.
    @State private var start = Date().addingTimeInterval(-Theme.Reader.previewLead)

    /// La vuelta en bucle: quieta, pasa y la de abajo queda arriba. `odd` dice qué
    /// página va arriba en esta vuelta (se turnan).
    private func progress(at date: Date) -> (Double, Bool) {
        let pause = Theme.Reader.previewPause, period = pause + Theme.Reader.previewTurn
        let elapsed = max(date.timeIntervalSince(start), 0)
        let odd = Int(elapsed / period) % 2 == 1
        let t = elapsed.truncatingRemainder(dividingBy: period) - pause
        guard t > 0 else { return (0, odd) }
        if style == .none { return (1, odd) }
        let stiffness = style == .fade ? Theme.Reader.fadeSpring : Theme.Reader.turnSpring
        return (TurnMotion.position(at: t, stiffness: stiffness * Theme.Reader.previewPace), odd)
    }

    @ViewBuilder
    private func turned(_ content: some View, _ p: Double, width: CGFloat) -> some View {
        switch style {
        case .matte:
            // La esquina de abajo se levanta y se dobla hacia el lomo, como al pasar
            // una hoja con el dedo: el revés es papel, más oscuro junto al doblez,
            // y deja su sombra sobre la página de abajo.
            let size = Theme.Size.turnPreview
            let line = (size.width + size.height) * (1 - p)
            let flap = PageCorner(line: line, flap: true)
            content
                .mask { PageCorner(line: line) }
                .overlay {
                    flap.fill(Theme.paper)
                        .overlay {
                            flap.fill(LinearGradient(colors: [.clear, Theme.ink.opacity(Theme.Reader.previewShadow)],
                                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                        }
                        .overlay { flap.stroke(Theme.secondaryInk, lineWidth: Theme.Size.hairline) }
                        .shadow(color: Theme.ink.opacity(Theme.Reader.previewShadow), radius: Theme.Size.hairline)
                }
        case .slide:
            // Opaca, como papel: nunca se leen dos textos encimados.
            content.offset(x: -p * width)
                .shadow(color: Theme.ink.opacity(Theme.Reader.previewShadow), radius: Theme.Size.hairline)
        case .fade:
            content.opacity(Theme.Emphasis.rest - TurnMotion.fadeOut(p))
        case .none:
            content.opacity(Theme.Emphasis.rest - p)
        }
    }

    /// Una página con renglones; la siguiente empieza con sangría y termina corta.
    /// `lines`: qué tanto se ven los renglones (en el fundido llegan después del papel).
    private func page(next: Bool, lines: Double = 1) -> some View {
        RoundedRectangle(cornerRadius: Theme.Radius.swatch, style: .continuous)
            .fill(Theme.paper)
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.swatch, style: .continuous)
                    .strokeBorder(Theme.secondaryInk, lineWidth: Theme.Size.hairline)
            }
            .overlay {
                VStack(alignment: .trailing, spacing: 0) {
                    ForEach(0..<Theme.Reader.previewLines, id: \.self) { line in
                        let short = next ? line == 0 : line == Theme.Reader.previewLastLine
                        Capsule().fill(Theme.secondaryInk.opacity(lines))
                            .frame(height: Theme.Size.hairline)
                            .padding(next && line == 0 ? .leading : .trailing, short ? Theme.Space.xs : 0)
                            .frame(maxHeight: .infinity)
                    }
                }
                .padding(Theme.Space.xxs)
            }
            .compositingGroup()
    }
}

/// Dos o más opciones lado a lado, una elegida (fondo de papel sobre el carril).
/// La marca se desliza de una a otra.
struct SegmentedChoice<Option: Hashable & Identifiable, Label: View>: View {
    let options: [Option]
    @Binding var selection: Option
    @ViewBuilder var label: (Option) -> Label
    @Namespace private var mark

    var body: some View {
        // Con la letra más grande, una opción bajo otra («Pági / nas» ya no se parte).
        AdaptiveStack(spacing: 0) {
            ForEach(options) { option in
                Button { selection = option } label: {
                    label(option)
                        .font(.subheadlineMedium)
                        .foregroundStyle(option == selection ? Theme.ink : Theme.secondaryInk)
                        .frame(maxWidth: .infinity, minHeight: Theme.Size.tapTarget)
                        .background {
                            if option == selection {
                                RoundedRectangle(cornerRadius: Theme.Radius.segment, style: .continuous)
                                    .fill(Theme.paper)
                                    .matchedGeometryEffect(id: "marca", in: mark)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(option == selection ? .isSelected : [])
            }
        }
        .padding(Theme.Space.xxs)
        .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous))
        .animation(Theme.Motion.standard, value: selection)
    }
}

/// Respuesta al toque: se hunde un poco, sin cambiar de color.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? Theme.Emphasis.pressedScale : Theme.Emphasis.rest)
            .opacity(configuration.isPressed ? Theme.Emphasis.pressed : Theme.Emphasis.rest)
            .animation(Theme.Motion.press, value: configuration.isPressed)
    }
}

/// Acción principal de una pantalla. Una sola por pantalla.
struct PrimaryButton: View {
    let title: String
    var systemImage: String? = nil
    var fillsWidth = false
    let action: () -> Void
    /// Apagado se ve apagado (regla 7): sin el verde, en el gris de un campo.
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Group {
                if let systemImage {
                    Label(title, systemImage: systemImage)
                } else {
                    Text(title)
                }
            }
            .font(.bodyMedium)
            .foregroundStyle(isEnabled ? Theme.onAction : Theme.secondaryInk)
            .padding(.horizontal, Theme.Space.buttonX)
            .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: Theme.Size.control)
            .background(isEnabled ? Theme.action : Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                    .strokeBorder(Theme.ink.opacity(Theme.Emphasis.actionEdge), lineWidth: Theme.Size.hairline)
            }
        }
        .buttonStyle(PressableStyle())
    }
}

/// Acento verde y escaso: un ícono de acción («+» de la Biblioteca) en verde, sin fondo. Uno por pantalla como mucho.
struct AccentIconButton: View {
    let systemImage: String
    let label: String
    let action: () -> Void
    /// Apagado se ve apagado (ronda 3 del Duo, A38: el «+» seguía verde mientras bajaba iCloud).
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.bodyStrong)
                .foregroundStyle(isEnabled ? Theme.accent : Theme.tertiaryInk)
                // Mide 44: el dibujo crece hasta donde cabe en él.
                .dynamicTypeSize(...Theme.Letter.fixedShapeLargest)
                .frame(width: Theme.Size.accentButton, height: Theme.Size.accentButton)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
    }
}

/// Botón redondo secundario (audiolibro junto a «Seguir leyendo»).
struct RoundIconButton: View {
    let systemImage: String
    let label: String
    let action: () -> Void
    /// Apagado se ve apagado (ronda 3 del Duo, A38: el «+» seguía verde mientras bajaba iCloud).
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.icon)
                .foregroundStyle(isEnabled ? Theme.ink : Theme.tertiaryInk)
                .frame(width: Theme.Size.control, height: Theme.Size.control)
                .background(Theme.field, in: Circle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
    }
}

/// Acción de texto en tinta («Todo bien», «Ver los 12 subrayados», «Nota nueva»): las
/// acciones no van en verde (SD-1). Responde en 44 aunque se dibuje chica.
struct TextAction: View {
    let title: String
    /// Su dibujo, cuando la acción va sola sobre una lista y sin él se leía como un rótulo
    /// («Elegir varios», «Completar los muy probables»; ronda 10, A25).
    var systemImage: String? = nil
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Group {
                if let systemImage { Label(title, systemImage: systemImage) } else { Text(title) }
            }
                .font(.subheadlineMedium)
                .foregroundStyle(isEnabled ? Theme.ink : Theme.tertiaryInk)
                .frame(minHeight: Theme.Size.tapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Lo que acabo de hacer en lote, con «Deshacer» a la derecha (UX-5): una línea en tinta
/// secundaria, su acción en tinta y una línea finísima debajo. Con la letra más grande,
/// «Deshacer» baja bajo el texto.
struct UndoNotice: View {
    let text: String
    let undo: () -> Void

    var body: some View {
        AdaptiveStack(spacing: Theme.Space.l) {
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryInk)
                .frame(maxWidth: .infinity, alignment: .leading)
            TextAction(title: "Deshacer", action: undo)
        }
        .overlay(alignment: .bottom) { Hairline() }
    }
}

// MARK: - Filtros y pestañas

/// El conteo de una lista en versalitas («32 LIBROS · 32 EN ESTE IPHONE») y, a la
/// derecha, cómo se ordena si se puede elegir.
struct CountLine<Trailing: View>: View {
    let text: String
    @ViewBuilder var trailing: Trailing
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Con la letra más grande, el orden baja bajo el conteo («TÍT…» ya no se corta).
        AdaptiveStack(spacing: Theme.Space.l) {
            count.frame(maxWidth: .infinity, alignment: .leading)
            // Sus acciones juntas en un renglón: con AX5 el orden y la letra iban cada uno en el suyo
            // y la lista empezaba a media pantalla (ronda 3 del Duo, A31). Si juntas no caben, una bajo
            // otra, enteras: apretadas se partía «TÍTU-LO» con guion (ronda 4, A11).
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Space.l) { trailing }
                VStack(alignment: .leading, spacing: Theme.Space.joined) { trailing }
            }
        }
        .frame(minHeight: Theme.Size.tapTarget)
        // Con la letra más grande el conteo es más alto que su renglón de 44 y quedaba pegado a
        // los filtros de arriba: lleva su propio aire.
        .padding(.top, typeSize.isAccessibilitySize ? Theme.Space.s : 0)
    }
}

extension CountLine {
    /// Cada cifra va pegada a su palabra («3 libros» nunca se parte) y, con la letra más grande, si
    /// el conteo no cabe en un renglón cada par baja al suyo, sin el «·» colgando al final
    /// («1 SERIE · / 3 LIBROS», auditoría 3).
    static func pairs(_ text: String) -> [String] {
        text.components(separatedBy: " · ").map {
            $0.replacingOccurrences(of: #"(\d) "#, with: "$1\u{00A0}", options: .regularExpression)
        }
    }

    @ViewBuilder fileprivate var count: some View {
        let pairs = Self.pairs(text)
        if typeSize.isAccessibilitySize, pairs.count > 1 {
            ViewThatFits(in: .horizontal) {
                CapsText(text: pairs.joined(separator: " · "))
                VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                    ForEach(Array(pairs.enumerated()), id: \.offset) { CapsText(text: $0.element) }
                }
            }
        } else {
            CapsText(text: pairs.joined(separator: " · "), lines: Theme.Size.countLines)
        }
    }
}

/// Datos de un renglón separados por « · » («Fundación · libro 1»): si no caben en uno, cada
/// dato baja entero a su renglón y el punto se va. Nunca queda un «·» colgando al final
/// («Fundación ·» / «libro 1» con la letra más grande, iPhone Duo ronda 0).
struct DotLine: View {
    let parts: [String]
    var alignment: HorizontalAlignment = .leading

    var body: some View {
        let parts = parts.filter { !$0.isEmpty }
        ViewThatFits(in: .horizontal) {
            Text(parts.joined(separator: " · ")).lineLimit(1)
            VStack(alignment: alignment, spacing: Theme.Space.xxs) {
                ForEach(Array(parts.enumerated()), id: \.offset) { Text($0.element) }
            }
        }
    }
}

extension CountLine where Trailing == EmptyView {
    init(text: String) {
        self.init(text: text) { EmptyView() }
    }
}

/// Menú para elegir el orden de una lista, en versalitas de tinta con su flecha.
struct SortMenu<Option: Hashable & Identifiable>: View {
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> String

    var body: some View {
        Menu {
            Picker("Ordenar por", selection: $selection) {
                ForEach(options) { Text(title($0)).tag($0) }
            }
        } label: {
            HStack(spacing: Theme.Space.xs) {
                CapsText(text: title(selection), tone: Theme.ink)
                Image(systemName: "arrow.up.arrow.down")
                    .font(.captionMedium)
                    .foregroundStyle(Theme.ink)
            }
            // Entero, nunca partido con guion (ronda 4, A11): en un renglón y, si no cabe, un poco más
            // chico; con ancho fijo se salía de la orilla con la letra más grande (ronda 5, C9).
            .lineLimit(1)
            .minimumScaleFactor(Theme.Emphasis.labelMinScale)
            .frame(minHeight: Theme.Size.tapTarget)
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .dynamicTypeSize(...Theme.Letter.headerLargest)
        .accessibilityLabel("Ordenar: \(title(selection))")
    }
}

/// Filtros en texto (SD-3, 26 nov 2026): la elegida en tinta con un trazo verde debajo,
/// las demás en gris; sin píldoras. Filtros de la Biblioteca y partes del Cuaderno.
/// En un renglón, o el elegido con su menú si no cabe: antes corría de lado y el último se leía
/// cortado en la orilla («Si…», UX-2b), y luego el que bajaba solo parecía subtítulo (ronda 4, A37).
struct FilterBar<Item: Hashable & Identifiable>: View {
    let items: [Item]
    @Binding var selection: Item
    let title: (Item) -> String
    @Namespace private var mark
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Con la letra más grande y muchas opciones, el elegido con su menú: la fila partida llenaba
        // la pantalla y en una ventana baja no se veía ni un libro (D6-B, ronda 1).
        if typeSize.isAccessibilitySize && items.count > Theme.Lists.filtersInline {
            menu.dynamicTypeSize(...Theme.Letter.headerLargest)
        } else {
            // Un renglón o el menú, nunca dos renglones: el que bajaba solo («Posibles duplicados» con
            // el Duo cerrado) se leía como un subtítulo y no como otro filtro (ronda 4, A37).
            ViewThatFits(in: .horizontal) {
                row
                menu
            }
            .dynamicTypeSize(...Theme.Letter.headerLargest)
        }
    }

    private var menu: some View {
        Menu {
            ForEach(items) { item in
                Button { withAnimation(Theme.Motion.select) { selection = item } } label: {
                    if item == selection { Label(title(item), systemImage: "checkmark") } else { Text(title(item)) }
                }
            }
        } label: {
            HStack(spacing: Theme.Space.s) {
                Text(title(selection))
                    .font(.subheadlineMedium)
                    .foregroundStyle(Theme.ink)
                    // El trazo mide lo que la palabra: con la letra grande, uno corto quedaba bajo la
                    // primera letra como un subrayado sin querer (ronda 4, A35).
                    .frame(minHeight: Theme.Size.tapTarget)
                    .overlay(alignment: .bottom) { selectedMark }
                Image(systemName: "chevron.down")
                    .font(.footnoteStrong)
                    .foregroundStyle(Theme.secondaryInk)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Filtro: \(title(selection))")
        .accessibilityHint("Elige otro filtro")
    }

    /// El trazo verde bajo la elegida, del ancho de su palabra (ronda 4, A35).
    private var selectedMark: some View {
        Capsule()
            .fill(Theme.accent)
            .frame(maxWidth: .infinity)
            .frame(height: Theme.Size.tabMark.height)
    }

    private var row: some View {
        HStack(spacing: Theme.Space.xl) {
            ForEach(items) { item in
                let selected = item == selection
                Button { withAnimation(Theme.Motion.select) { selection = item } } label: {
                    Text(title(item))
                        .font(.subheadlineMedium)
                        .foregroundStyle(selected ? Theme.ink : Theme.secondaryInk)
                        .frame(minHeight: Theme.Size.tapTarget)
                        .overlay(alignment: .bottom) {
                            if selected { selectedMark.matchedGeometryEffect(id: "trazo", in: mark) }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}

// MARK: - Libros

/// Portada del libro: imagen real o portada tipográfica, con nube si no está descargado.
struct ShelfCover: View {
    let book: ShelfBook
    var showsRibbon = false
    /// La ficha del libro dice la descarga una vez, junto a «Empezar a leer»: en la portada
    /// también se repetía (3 dic 2026).
    var showsDownload = true

    var body: some View {
        CoverView(title: book.title, author: book.author, style: book.cover, showsRibbon: showsRibbon, image: book.coverImage)
            .overlay(alignment: .bottomTrailing) {
                if showsDownload, book.inCloud, let file = book.file, let done = DownloadCenter.shared.downloading(file) {
                    // DS1: mientras baja, la portada lleva el anillo con lo que lleva.
                    DownloadRing(done: done, lineWidth: Theme.Size.quoteRule)
                    .frame(width: Theme.Size.coverRing, height: Theme.Size.coverRing)
                    .padding(Theme.Space.xs)
                    .background(.regularMaterial, in: Circle())
                    .padding(Theme.Space.xs)
                    .accessibilityLabel("Bajando, \(done.percentNumber) por ciento")
                } else if showsDownload, book.inCloudOnly {
                    // AL1: la nube dice cuánto bajaría al abrirlo.
                    HStack(spacing: Theme.Space.xxs) {
                        Image(systemName: "icloud")
                        if let size = book.cloudSize { Text(CloudFiles.sizeText(size)).monospacedDigit() }
                    }
                    .font(.caption)
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, Theme.Space.xs)
                    .padding(.vertical, Theme.Space.xxs)
                    .background(.regularMaterial, in: Capsule())
                    .padding(Theme.Space.xs)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(book.cloudSize.map { "En iCloud, pesa \(CloudFiles.sizeText($0)); se baja al abrirlo" } ?? "En iCloud; se baja al abrirlo")
                }
            }
    }
}

/// Una serie se ve como una pila de portadas.
struct SeriesStack: View {
    let book: ShelfBook

    var body: some View {
        ShelfCover(book: book)
            .background {
                ZStack {
                    CoverView(title: "", author: "", style: book.cover).brightness(Theme.CoverArt.stackFar)
                        .offset(x: Theme.Space.s, y: -Theme.Space.s)
                    CoverView(title: "", author: "", style: book.cover).brightness(Theme.CoverArt.stackNear)
                        .offset(x: Theme.Space.xs, y: -Theme.Space.xs)
                }
                .accessibilityHidden(true)
            }
            .padding(.top, Theme.Space.s)
            .padding(.trailing, Theme.Space.s)
    }
}

/// Celda de la cuadrícula de portadas (o pila, si representa una serie).
struct CoverCell: View {
    let book: ShelfBook
    /// Texto bajo la portada; por omisión, el título.
    var caption: String? = nil
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            if let count = book.seriesCount, count > 1 {
                SeriesStack(book: book)
            } else {
                ShelfCover(book: book)
            }
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                if let caption {
                    // «Nuevo · Kahneman» en un renglón si cabe; si no, el estado arriba y el autor
                    // abajo, sin el «·» colgando ni «Nuevo ·…» (regla 9, auditoría 8).
                    ViewThatFits(in: .horizontal) {
                        Text(caption).lineLimit(1)
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(caption.components(separatedBy: " · ").enumerated()), id: \.offset) { _, part in
                                WholeWordsText(part).lineLimit(Theme.Size.labelLines)
                            }
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryInk)
                } else {
                    // El nombre de un libro va en New York, como en toda fila (ronda 3 del Duo, A35).
                    WholeWordsText(book.seriesCount != nil ? (book.series ?? book.title) : book.title)
                        .font(.rowTitle)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(typeSize.isAccessibilitySize ? Theme.Size.coverCaptionLinesLarge : Theme.Size.coverCaptionLines)
                        .multilineTextAlignment(.leading)
                }
                if let count = book.seriesCount, count > 1 {
                    Text("Serie · \(count.counted("libro", "libros"))")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryInk)
                }
                if book.possibleDuplicate {
                    DuplicateMark()
                }
            }
        }
    }
}

/// «Posible duplicado», bajo un libro que parece estar dos veces (UX-2d): el mismo nombre
/// y el mismo ícono que la sección de la Mac (regla 8).
struct DuplicateMark: View {
    var body: some View {
        // En un renglón: si no cabe, su nombre corto; partido se leía «Posible / duplicado» (A36).
        ViewThatFits(in: .horizontal) {
            Label(Duplicates.one, systemImage: Duplicates.symbol).lineLimit(1)
            Label(Duplicates.short, systemImage: Duplicates.symbol).lineLimit(1)
            // Ni el corto cabe (la portada angosta del Duo abierto de pie): solo su marca, entera, nunca
            // «¿Duplicad…» (ronda 10, B20). VoiceOver sigue diciendo «Posible duplicado».
            Image(systemName: Duplicates.symbol)
        }
        .font(.caption)
        .foregroundStyle(Theme.secondaryInk)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Duplicates.one)
    }
}

/// Cuadrícula de portadas con el espaciado del sistema.
// MARK: - Deslizar la fila (iOS 27)

// `swipeActionsContainer()` es de Apple (SDK 27): las filas de una lista que no es `List` (nuestras
// `LazyVStack` con papel) se deslizan para mostrar sus acciones, como en Mail. Cada fila pone las suyas
// con `swipeActions`; sin el contenedor no hacen nada. En Xcode 26 y en macOS 26 se queda como antes:
// lo mismo sigue a mano en la pantalla que abre la fila.

extension View {
    /// El contenedor cuyas filas se deslizan (`swipeActions` en cada fila).
    @ViewBuilder
    func swipeableRows() -> some View {
        #if compiler(>=6.4)
        if #available(iOS 27.0, macOS 27.0, *) {
            swipeActionsContainer()
        } else {
            self
        }
        #else
        self
        #endif
    }
}

/// La acción que aparece al deslizar una fila (`swipeActions` dentro de `swipeableRows()`): su dibujo y una
/// palabra. La de borrar va en el rojo del sistema; las demás en el gris de los campos, con el dibujo en
/// tinta: con la tinta de fondo el dibujo, también en tinta, no se veía.
struct SwipeRowAction: View {
    let title: String
    let systemImage: String
    var role: ButtonRole?
    let action: () -> Void

    var body: some View {
        Button(role: role, action: action) { Label(title, systemImage: systemImage) }
            .tint(role == .destructive ? nil : Theme.field)
    }
}

// MARK: - Arrastrar para ordenar (iOS 27)

// `reorderable()` y `reorderContainer(for:)` son de Apple (SDK 27): mantén apretado y arrastra para
// cambiar el orden, en cualquier cuadrícula. La máquina de GitHub aún trae Xcode 26 y ahí solo compila;
// la Mac con macOS 26 todavía no lo tiene y se queda en el orden de siempre.

extension ForEach where Data.Element: Identifiable, Content: View {
    /// Cada elemento se puede arrastrar a otro lugar del contenedor (`reorderingItems`).
    @ViewBuilder
    func reorderableItems() -> some View {
        #if compiler(>=6.4)
        if #available(iOS 27.0, macOS 27.0, *) {
            reorderable()
        } else {
            self
        }
        #else
        self
        #endif
    }
}

extension View {
    /// El contenedor que acomoda lo que arrastras: te dice qué soltaste y antes de cuál (`nil`, al final).
    @ViewBuilder
    func reorderingItems<Item: Identifiable>(of type: Item.Type, move: @escaping ([Item.ID], Item.ID?) -> Void) -> some View {
        #if compiler(>=6.4)
        if #available(iOS 27.0, macOS 27.0, *) {
            reorderContainer(for: type) { difference in
                switch difference.destination.position {
                case .before(let id): move(difference.sources, id)
                case .end: move(difference.sources, nil)
                }
            }
        } else {
            self
        }
        #else
        self
        #endif
    }
}

struct CoverGrid<Content: View>: View {
    @ViewBuilder var content: Content
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.windowLayout) private var window
    /// El ancho que tiene la cuadrícula: en una pantalla ancha caben más columnas.
    @State private var width: CGFloat = 0

    /// Con la letra más grande, dos columnas: en tres, los títulos se partían («Fic-cion…»).
    /// En una pantalla ancha (el iPhone Duo abierto) o baja (acostado), las que hagan falta para que
    /// ninguna portada pase de `Size.coverCellWidest` de ancho ni de `Window.coverHeightShare` del alto
    /// de la ventana (`Size.gridColumns(fitting:height:large:)`).
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: Theme.Space.l, alignment: .top),
              count: Theme.Size.gridColumns(fitting: width, height: window.usableHeight, large: typeSize.isAccessibilitySize))
    }

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: Theme.Space.xl) { content }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

/// Fila de libro: portada pequeña, título en serif, detalle y estado. Se usa en
/// la lista de la Biblioteca, en una serie, en Buscar y en el Cuaderno.
struct BookRow<Trailing: View>: View {
    let book: ShelfBook
    var detail: String? = nil
    @ViewBuilder var trailing: Trailing
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Con la letra más grande, título y detalle en dos renglones («Don Quijo…» se cortaba).
        let lines = typeSize.isAccessibilitySize ? Theme.Size.labelLines : 1
        HStack(spacing: Theme.Space.rowGap) {
            CoverView(title: book.title, author: book.author, style: book.cover, image: book.coverImage)
                .frame(width: Theme.Size.coverRow)
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                WholeWordsText(book.title)
                    .font(.rowTitle)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(lines)
                Text(detail ?? book.caption)
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryInk)
                    .lineLimit(lines)
                if book.possibleDuplicate { DuplicateMark() }
            }
            Spacer(minLength: 0)
            trailing
                .font(.footnote)
                .foregroundStyle(Theme.secondaryInk)
        }
        .padding(.vertical, Theme.Space.coverRowY)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { Hairline() }
    }
}

extension BookRow where Trailing == EmptyView {
    init(book: ShelfBook, detail: String? = nil) {
        self.init(book: book, detail: detail) { EmptyView() }
    }
}

/// Barra de progreso fina.
struct ThinProgress: View {
    let value: Double
    var height: CGFloat = Theme.Size.progress

    var body: some View {
        Capsule()
            .fill(Theme.track)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(Theme.accent)
                        .frame(width: proxy.size.width * min(max(value, 0), 1))
                }
            }
            .frame(height: height)
            .accessibilityElement()
            .accessibilityLabel("Progreso")
            .accessibilityValue(Text((value).percentText))
    }
}

// MARK: - Texto

/// Un título que nunca parte una palabra con guion (regla 9, auditoría 8: «Wake-/field», «Los
/// detec-/tives», «conquista-/dores» con la letra más grande). SwiftUI parte la palabra que no
/// cabe en el renglón y no deja apagarlo; aquí, si la palabra más ancha no cabe a lo ancho, la
/// letra baja un paso a la vez (el tamaño de texto de iOS, o la escala de una letra de medida
/// fija), como mucho `maxSteps` pasos y, si tu letra es de las grandes de accesibilidad, nunca por
/// debajo de `.large` (auditoría 9, M2: con AX5 el título quedaba diminuto). En el piso, si aún no
/// cabe, el título va en un renglón y termina en «…», sin guion. Lo demás lo pone quien lo usa:
/// `.font`, `.lineLimit`, la alineación. Lo usan todos los títulos de libro y de nota, bajo una
/// portada y en la portada dibujada.
struct WholeWordsText: View {
    /// El texto, con lo que lo marca (lo buscado en verde, en `NoteRow`).
    let text: AttributedString
    /// Para la letra de medida fija (la portada dibujada): la letra a cada escala.
    var fixedFont: ((CGFloat) -> Font)? = nil
    @Environment(\.dynamicTypeSize) private var typeSize
    /// El tope de renglones de quien lo usa: si no cabe, termina en «…» tras una palabra entera.
    @Environment(\.lineLimit) private var lines

    /// Cuántos pasos baja la letra como mucho: así `ViewThatFits` mide pocos candidatos, también en
    /// una lista larga (auditoría 9, B4).
    static let maxSteps = 3

    init(_ text: String, fixedFont: ((CGFloat) -> Font)? = nil) {
        self.init(AttributedString(text), fixedFont: fixedFont)
    }

    init(_ text: AttributedString, fixedFont: ((CGFloat) -> Font)? = nil) {
        self.text = text
        self.fixedFont = fixedFont
    }

    var body: some View {
        // La primera que cabe: la letra de ahora y, si su palabra más ancha no cabe, la siguiente; al
        // final, en el piso, el título en un renglón que termina en «…».
        ViewThatFits(in: .horizontal) {
            if let fixedFont {
                ForEach(Theme.CoverArt.titleScales.prefix(Self.maxSteps + 1), id: \.self) { scale in candidate.font(fixedFont(scale)) }
                floor.font(fixedFont(Theme.CoverArt.titleScales.prefix(Self.maxSteps + 1).last ?? 1))
            } else {
                let steps = Self.steps(from: typeSize)
                ForEach(steps, id: \.self) { size in candidate.dynamicTypeSize(size) }
                floor.dynamicTypeSize(steps.last ?? typeSize)
            }
        }
    }

    /// El título, que a lo ancho dice medir lo que su palabra más ancha (`WordWidthLayout`). Las
    /// palabras se miden con sus marcas (la negrita de lo buscado en `NoteRow`, auditoría 9, B3):
    /// medidas sin ellas, una palabra en negritas parecía caber y se partía.
    private var candidate: some View {
        WordWidthLayout {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(Self.words(text).enumerated()), id: \.offset) { Text($0.element) }
            }
            .fixedSize(horizontal: true, vertical: true)
            .hidden()
            if let lines { WordTailText(text, lines: lines) } else { Text(text) }
        }
    }

    /// En el piso: un renglón que termina en «…» tras una palabra entera, antes que partir una
    /// palabra con guion.
    private var floor: some View {
        WordTailText(text, lines: 1)
    }

    /// Las palabras del texto, sin repetir, cada una con sus marcas.
    static func words(_ text: AttributedString) -> [AttributedString] {
        var seen = Set<AttributedString>()
        var result: [AttributedString] = []
        let characters = text.characters
        var start: AttributedString.Index?
        var index = characters.startIndex
        func close(at end: AttributedString.Index) {
            guard let from = start else { return }
            let word = AttributedString(text[from..<end])
            if seen.insert(word).inserted { result.append(word) }
            start = nil
        }
        while index < characters.endIndex {
            if characters[index].isWhitespace { close(at: index) } else if start == nil { start = index }
            index = characters.index(after: index)
        }
        close(at: characters.endIndex)
        return result
    }

    /// Del tamaño de texto de ahora hacia abajo: como mucho `maxSteps` pasos y, desde uno de
    /// accesibilidad, nunca por debajo de `.large` (la letra normal de iOS).
    static func steps(from size: DynamicTypeSize) -> [DynamicTypeSize] {
        let lower = DynamicTypeSize.allCases.filter { $0 <= size && (!size.isAccessibilitySize || $0 >= .large) }
        return Array(lower.reversed().prefix(maxSteps + 1))
    }
}

/// Mide un texto (el segundo) como si su ancho ideal fuera el de su palabra más ancha (el
/// primero, escondido): así `ViewThatFits` sabe si cabe sin partir ninguna palabra.
private struct WordWidthLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        let width = proposal.width ?? subviews[0].sizeThatFits(.unspecified).width
        return subviews[1].sizeThatFits(ProposedViewSize(width: width, height: proposal.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        subviews[0].place(at: bounds.origin, proposal: .zero)
        subviews[1].place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }

    /// Los renglones son los del texto que se ve, no los de la palabra escondida (`WordTailLayout`).
    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize,
                           subviews: Subviews, cache: inout ()) -> CGFloat? {
        guard subviews.count == 2 else { return nil }
        return bounds.minY + subviews[1].dimensions(in: ProposedViewSize(width: bounds.width, height: bounds.height))[guide]
    }
}

/// Cita con la raya de lápiz: «Donde lo dejaste» y los subrayados del Cuaderno.
struct QuoteBlock: View {
    var label: String? = nil
    let text: String
    var note: String? = nil
    var italic = false
    /// Lo que se buscó: va en verde y negritas dentro de la cita.
    var match: String? = nil
    /// Tipográfica (Mesa, ME-2): sin raya; el rótulo en versalitas con una línea fina
    /// hasta la orilla y la comilla de apertura colgada fuera del texto, en verde.
    var hanging = false

    var body: some View {
        if hanging { hangingBody } else { ruledBody }
    }

    /// La comilla de cierre, en el mismo verde que la de apertura: salía en tinta y no hacían par (1 dic 2026).
    private static var closingQuote: AttributedString {
        var quote = AttributedString("»")
        quote.foregroundColor = Theme.highlight
        return quote
    }

    private var hangingBody: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            if let label {
                SectionHeader(label)
            }
            Text(Found.marked(text, match) + Self.closingQuote)
                .font(.quote)
                .lineSpacing(Theme.Space.xs)
                .foregroundStyle(Theme.ink)
                .overlay(alignment: .topLeading) {
                    Text("«")
                        .font(.quote)
                        .foregroundStyle(Theme.highlight)
                        .alignmentGuide(.leading) { $0[.trailing] }
                        .accessibilityHidden(true)
                }
        }
    }

    private var ruledBody: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            if let label {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryInk)
            }
            Text(Found.marked(italic ? "«\(text.isolated)»" : text, match))
                .font(italic ? .quote : .rowTitle)
                .lineSpacing(Theme.Space.xs)
            if let note {
                Label(note, systemImage: "pencil")
                    .font(.subheadline)
                    .foregroundStyle(Theme.highlight)
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(.leading, Theme.Space.rowGap)
        .overlay(alignment: .leading) {
            Rectangle().fill(Theme.highlight).frame(width: Theme.Size.quoteRule)
        }
    }
}

/// Dato del libro en una fila: etiqueta a la izquierda, valor a la derecha.
struct FactRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).foregroundStyle(Theme.secondaryInk)
            Spacer(minLength: Theme.Space.l)
            Text(value).multilineTextAlignment(.trailing).monospacedDigit()
        }
        .font(.subheadline)
        .foregroundStyle(Theme.ink)
        .padding(.vertical, Theme.Space.rowY)
        .overlay(alignment: .bottom) { Hairline() }
    }
}

/// Separador de medio punto.
struct Hairline: View {
    var body: some View {
        Rectangle().fill(Theme.track).frame(height: Theme.Size.hairline)
    }
}

/// Estado vacío: título, explicación y, si aplica, la acción para salir de él.
struct EmptyState: View {
    let title: String
    let message: String
    var actionTitle: String? = nil
    /// El símbolo de la acción, solo si dice lo mismo que ella («plus» para añadir; seguir leyendo no lleva).
    var systemImage: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            SectionHeader(title)
            Text(message)
                .font(.body)
                .foregroundStyle(Theme.secondaryInk)
            if let actionTitle, let action {
                PrimaryButton(title: actionTitle, systemImage: systemImage, action: action)
                    .padding(.top, Theme.Space.s)
            }
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, Theme.Space.xxxl)
    }
}

/// Índice A–Z al costado de una lista larga, como el de Contactos: la columna entera se
/// toca y se recorre con el dedo, en 44 de ancho (cada letra sola medía 18 × 13). En tinta:
/// es una acción, no el verde de «dónde estás» (regla 1). Cabe en el alto que le dejan: su
/// letra tiene tope y, si aun así no caben las 27, enseña una de cada dos o de cada tres
/// (el dedo sigue llegando a todas). Quien lo pone le deja libre su columna
/// (`Space.letterIndex`) y no lo enseña con la letra más grande (`shows`), donde tapaba las
/// filas de arriba abajo (auditoría 1, 27 nov 2026).
struct LetterIndex: View {
    let onSelect: (String) -> Void
    static let letters = "ABCDEFGHIJKLMNÑOPQRSTUVWXYZ".map(String.init)
    /// De cuántas en cuántas letras se enseña, de más a menos, hasta que quepa.
    private static let strides = [1, 2, 3]
    @State private var height: CGFloat = 0
    @State private var current: String?
    /// La letra en la que va VoiceOver.
    @State private var spoken: String?

    /// Con la letra más grande (AX1 a AX5) el índice no cabe sin tapar las filas.
    static func shows(at size: DynamicTypeSize) -> Bool { !size.isAccessibilitySize }

    var body: some View {
        let letters = Self.letters
        ViewThatFits(in: .vertical) {
            ForEach(Self.strides, id: \.self) { step in
                VStack(spacing: Theme.Space.hair) {
                    ForEach(Array(stride(from: 0, to: letters.count, by: step)), id: \.self) { index in
                        Text(letters[index])
                            .font(.badge) // ds-exception: índice A–Z
                            .foregroundStyle(Theme.ink)
                    }
                }
            }
        }
        .dynamicTypeSize(...Theme.Letter.fixedShapeLargest)
        .frame(width: Theme.Size.tapTarget)
        .contentShape(Rectangle())
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { touch in
                guard height > 0 else { return }
                let index = Int(touch.location.y / height * CGFloat(letters.count))
                let letter = letters[min(max(index, 0), letters.count - 1)]
                if letter != current { current = letter; onSelect(letter) }
            }
            .onEnded { _ in current = nil })
        .sensoryFeedback(.selection, trigger: current) { _, new in new != nil }
        // Para VoiceOver es un solo control que se ajusta letra por letra, las 27, aunque se
        // vea una de cada dos o tres: antes solo se alcanzaban las que se dibujaban.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Índice alfabético")
        .accessibilityValue(spoken ?? "")
        .accessibilityHint("Desliza hacia arriba o abajo para elegir una letra")
        .accessibilityAdjustableAction { direction in
            let at = spoken.flatMap(letters.firstIndex) ?? -1
            let next = direction == .increment ? at + 1 : at - 1
            guard letters.indices.contains(next) else { return }
            spoken = letters[next]
            onSelect(letters[next])
        }
    }
}

/// «Ir a la letra…»: con la letra más grande el índice A–Z no cabe a la orilla
/// (`LetterIndex.shows`); este menú junto al orden salta a cualquier letra con libros.
struct LetterJumpMenu: View {
    /// Las letras que tienen algo, en orden.
    let letters: [String]
    let onSelect: (String) -> Void

    var body: some View {
        Menu {
            ForEach(letters, id: \.self) { letter in
                Button(letter) { onSelect(letter) }
            }
        } label: {
            HStack(spacing: Theme.Space.xs) {
                // Corto y con la flecha del orden: «Ir a la letra…» se partía en dos renglones con la
                // letra más grande y su ícono de letras se dibujaba como un «Abc» enorme (auditoría 3).
                // «Letra», no «A–Z»: junto a «TÍTULO ⇅» se leía como otro orden (auditoría 4).
                CapsText(text: "Letra", tone: Theme.ink)
                Image(systemName: "chevron.down")
                    .font(.captionMedium)
                    .foregroundStyle(Theme.ink)
            }
            // Entero, nunca partido con guion (ronda 4, A11): en un renglón y, si no cabe, un poco más
            // chico; con ancho fijo se salía de la orilla con la letra más grande (ronda 5, C9).
            .lineLimit(1)
            .minimumScaleFactor(Theme.Emphasis.labelMinScale)
            .frame(minHeight: Theme.Size.tapTarget)
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .dynamicTypeSize(...Theme.Letter.headerLargest)
        .accessibilityLabel("Ir a la letra")
    }
}

extension String {
    /// ¿Se le pueden espaciar las letras? Solo a las latinas, griegas y cirílicas: el árabe, el
    /// hebreo y las escrituras que unen sus letras se rompen espaciadas («الـف لـيـلـة», UX-1c).
    var isSpaceable: Bool {
        range(of: #"[^\P{L}\p{Latin}\p{Greek}\p{Cyrillic}]"#, options: .regularExpression) == nil
    }

    /// Primera letra sin acentos, en mayúscula; la Ñ se respeta.
    var firstLetter: String {
        guard let first else { return "" }
        let letter = String(first).uppercased()
        return letter == "Ñ" ? letter : letter.folding(options: .diacriticInsensitive, locale: nil)
    }
}

// MARK: - Acciones secundarias y filas de navegación

/// Acción secundaria, a lo ancho, sobre `field`.
struct SecondaryButton: View {
    let title: String
    var systemImage: String? = nil
    let action: () -> Void
    /// Apagado se ve apagado (regla 7): en «Por revisar» seguía en tinta sin poderse tocar.
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Group {
                if let systemImage { Label(title, systemImage: systemImage) } else { Text(title) }
            }
            .font(.bodyMedium)
            .foregroundStyle(isEnabled ? Theme.ink : Theme.secondaryInk)
            .multilineTextAlignment(.center)
            // Su aire a los lados, como el principal: un texto largo llenaba el botón de orilla a orilla.
            .padding(.horizontal, Theme.Space.buttonX)
            .frame(maxWidth: .infinity, minHeight: Theme.Size.control)
            .background(isEnabled ? Theme.field : Theme.paper, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
            .overlay {
                if !isEnabled {
                    RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                        .strokeBorder(Theme.track, lineWidth: Theme.Size.hairline)
                }
            }
        }
        .buttonStyle(PressableStyle())
    }
}

/// Lo que se queda fijo abajo de una lista mientras eliges («Mantener los datos de N libros»):
/// sobre el papel, con su línea finísima arriba. Al final de una lista larga no se veía.
struct BottomBar<Content: View>: View {
    /// En una página junto a otra (la bienvenida acostada), la raya empieza en su columna: de la orilla
    /// de la página se leía como si empezara antes que el texto (ronda 5, A9). Sola, de orilla a orilla.
    var inPage = false
    @ViewBuilder let content: Content
    /// Sobre el papel de quien la pone: en Ajustes, el hondo (ronda 12, A6).
    @Environment(\.formPaper) private var paper

    var body: some View {
        content
            // Tope de letra, como lo que flota sobre el libro: con AX5 la barra llenaba media lista.
            .dynamicTypeSize(...Theme.Letter.readerChromeLargest)
            .gutter()
            // Más aire abajo que arriba: con el mismo, el botón quedaba a 8 pt de las pestañas (ronda 6, A18).
            .padding(.top, Theme.Space.s)
            .padding(.bottom, Theme.Space.l)
            .frame(maxWidth: .infinity)
            .background(paper.ignoresSafeArea(edges: .bottom))
            .overlay(alignment: .top) {
                // En su página, de margen a margen, como el texto: llegaba a la orilla (ronda 6, A19).
                if inPage { Hairline().padding(.horizontal, Theme.Space.gutter) } else { Hairline() }
            }
    }
}

/// La acción de un formulario (Reglas, una conexión): su dibujo y su nombre en tinta, como toda acción
/// (regla 1; en verde volvía lo que la auditoría de medios quitó, ronda 5, C1). Apagada sigue
/// viéndose botón, con su dibujo en gris; sin él, «Agregar regla» apagado se leía igual que la pista
/// de un campo vacío (ronda 4, A28). Debajo, `ReasonLine` dice qué falta.
struct FormButton<Label: View>: View {
    let systemImage: String
    let action: () -> Void
    @ViewBuilder let label: Label
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Space.s) {
                Image(systemName: systemImage)
                    .font(.iconMedium)
                    .symbolVariant(isEnabled ? .fill : .none)
                label
                    .font(.bodyStrong)
            }
            .foregroundStyle(isEnabled ? Theme.ink : Theme.secondaryInk)
            .frame(minHeight: Theme.Size.tapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        // La raya de abajo empieza donde las de las otras filas, no después del dibujo: iOS la alineaba
        // con el texto y quedaba una raya suelta con otra sangría (ronda 5, A19).
        #if os(iOS)
        .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
        #endif
    }
}

extension FormButton where Label == Text {
    init(_ title: String, systemImage: String, action: @escaping () -> Void) {
        self.init(systemImage: systemImage, action: action) { Text(title) }
    }
}

/// Salida discreta: solo texto en tinta secundaria, centrado. Para «seguir sin
/// hacer nada» bajo opciones que sí importan, sin competir con ellas.
struct QuietButton: View {
    let title: String
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(isEnabled ? Theme.secondaryInk : Theme.tertiaryInk)
                .frame(maxWidth: .infinity, minHeight: Theme.Size.control)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }
}

/// Fila que lleva a otra pantalla o hace algo: título, valor y flecha, con una línea
/// finísima debajo (SD, 26 nov 2026). Con `marked`, un punto verde avisa que hay algo
/// pendiente; con `status`, un punto dice si está conectado (lleno) o no (hueco).
struct LinkRow: View {
    let title: String
    var value: String? = nil
    var marked = false
    /// Su dibujo antes del nombre: un estante guardado lleva el suyo (el mismo de la Mac), así no se
    /// ve igual que «Por revisar» (ronda 3 del Duo, A34).
    var symbol: String? = nil
    var status: Bool? = nil
    var chevron = true
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Una fila apagada se ve apagada (auditoría 5): en Ajustes «Mover…», «Traer de Calibre» y
    /// «Ordenar» seguían en tinta aunque no se podían tocar.
    @Environment(\.isEnabled) private var isEnabled
    @ScaledMetric(relativeTo: .body) private var markSize = Theme.Size.statusDot
    @ScaledMetric(relativeTo: .body) private var markSlot = Theme.Size.rowMark

    var body: some View {
        // El punto va a la altura del primer renglón del nombre: con la letra más grande, centrado
        // en la fila, caía abajo a la izquierda, entre el nombre y su valor.
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
            if marked {
                // Una «X» escondida da el alto del primer renglón: el punto va en su centro, no en
                // la línea de base, donde se leía como un punto final; y crece con la letra (auditoría 3).
                Text(verbatim: "X").hidden()
                    .frame(width: markSize)
                    .overlay { StatusDot(on: true, size: markSize) }
                    // En el lugar del dibujo de un estante: los nombres empiezan igual (ronda 12, A9).
                    .frame(width: typeSize.isAccessibilitySize ? nil : markSlot, alignment: .leading)
                    .accessibilityHidden(true)
            }
            // Con la letra más grande el dibujo se quita: le comía al nombre el ancho de una palabra y
            // «Cortázar» se partía en «Cortáz / ar» (ronda 5, B7). El nombre dice qué es.
            if let symbol, !typeSize.isAccessibilitySize {
                Image(systemName: symbol)
                    .foregroundStyle(Theme.secondaryInk)
                    .frame(width: markSlot, alignment: .leading)
                    .accessibilityHidden(true)
            }
            // Con la letra más grande, un valor largo baja bajo el nombre (antes «Fuent / e  Open…»);
            // una cifra («4 ›») se queda junto al nombre, que usa dos renglones: abajo quedaba sola
            // en su renglón (ronda 3 del Duo, A31).
            AdaptiveStack(spacing: Theme.Space.s, stacks: !LinkRow.isFigure(value)) {
                Text(title).foregroundStyle(isEnabled ? Theme.ink : Theme.secondaryInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: Theme.Space.s) {
                    if let status { StatusDot(on: status) }
                    if let value {
                        Text(value).foregroundStyle(Theme.secondaryInk).monospacedDigit()
                            .lineLimit(typeSize.isAccessibilitySize ? Theme.Size.labelLines : 1)
                    }
                    // Con un valor, la flecha va pegada a él: con la letra más grande el «3» de «Por
                    // revisar» bajaba a su renglón y la flecha se quedaba arriba, lejos (auditoría 4).
                    if chevron, value != nil || status != nil { chevronMark }
                }
            }
            if chevron, value == nil, status == nil { chevronMark }
        }
        .font(.body)
        .frame(minHeight: Theme.Size.row)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { Hairline() }
    }
}

extension LinkRow {
    /// Un valor que es solo una cifra corta («4», «18»): nunca baja de renglón.
    static func isFigure(_ value: String?) -> Bool {
        guard let value, !value.isEmpty else { return false }
        return value.count <= Theme.Size.figureLetters && value.allSatisfy(\.isNumber)
    }

    fileprivate var chevronMark: some View {
        Image(systemName: "chevron.right")
            .font(.footnoteStrong)
            .foregroundStyle(Theme.tertiaryInk)
    }
}

/// Por qué un botón está apagado, a la vista y entero (auditoría 7): en Ajustes de la Mac, dentro
/// del formulario, el porqué de «Traer mi biblioteca de Calibre» se cortaba en un renglón. Baja a
/// los renglones que haga falta, en el iPhone y en la Mac.
struct ReasonLine: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(Theme.secondaryInk)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Punto de estado: lleno en verde (conectado, pendiente) o hueco en gris.
struct StatusDot: View {
    let on: Bool
    var size = Theme.Size.statusDot

    var body: some View {
        Circle()
            .strokeBorder(on ? Theme.accent : Theme.secondaryInk, lineWidth: Theme.Size.statusDotLine)
            .background(Circle().fill(on ? Theme.accent : .clear))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}


/// Campo de texto en una fila de libreta: el nombre a la izquierda y lo escrito a la derecha.
struct FieldRow: View {
    let title: String
    let prompt: String
    @Binding var text: String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Con la letra más grande, el nombre arriba y el campo abajo (antes empujaba la hoja de lado).
        AdaptiveStack(spacing: Theme.Space.l) {
            Text(title).foregroundStyle(Theme.ink).layoutPriority(1)
            // La pista en el gris que se lee (`tertiaryInk`): la del sistema casi no se veía (A46).
            // Con su fondo de campo: sin él, la pista («Pega tu clave») se leía como el valor de la fila de
            // al lado («Open Library», ronda 6, A49). Lo escrito, en tinta, como en toda ficha.
            TextField(title, text: $text, prompt: Text(prompt).foregroundStyle(Theme.tertiaryInk))
                .labelsHidden()
                .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
                .foregroundStyle(Theme.ink)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                #endif
                .padding(.horizontal, Theme.Space.s)
                .padding(.vertical, Theme.Space.xs)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
        }
        .font(.body)
        .frame(minHeight: Theme.Size.row)
        .overlay(alignment: .bottom) { Hairline() }
    }
}

/// Un dato que se escribe en un formulario, con su nombre arriba aunque ya tenga valor
/// (UX-3a): en el iPhone el campo del sistema solo enseña la pista y, lleno, no decía qué era.
struct LabeledField: View {
    let label: String
    var prompt: String? = nil
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xxs) {
            Text(label)
                .font(.caption)
                .foregroundStyle(Theme.secondaryInk)
            TextField(label, text: $text, prompt: Text(prompt ?? label).foregroundStyle(Theme.tertiaryInk))
                .labelsHidden()
                #if os(macOS)
                // En la Mac un campo sin borde se leía como texto fijo (Reglas).
                .textFieldStyle(.roundedBorder)
                #endif
                .foregroundStyle(Theme.ink)
        }
        .padding(.vertical, Theme.Space.xxs)
    }
}

extension View {
    /// Un renglón que, si no cabe, termina en «…» en vez de cortarse en seco: los campos y
    /// valores de la ficha de la Mac (regla 9, UX-3b).
    /// Lo escrito va en tinta: en la ficha de la Mac los datos y sus pistas («2016 o 2016-05-01»)
    /// salían del mismo gris y una pista se leía como un dato (auditoría 3); la pista es `.fieldPrompt`.
    func oneLine() -> some View {
        lineLimit(1).truncationMode(.tail).foregroundStyle(Theme.ink)
    }
}

extension Text {
    /// La pista de un campo, más callada que lo escrito (ver `oneLine`).
    static func fieldPrompt(_ text: String) -> Text {
        Text(text).foregroundStyle(Theme.tertiaryInk)
    }
}

/// La acción de una pantalla en su barra («Editar», «Guardar la nota», compartir). En el Duo cerrado
/// de pie iOS pone la hora y la cámara en el mismo renglón que la barra, a la derecha: la acción quedaba
/// a media barra, pegada a la hora (ronda 5, A7). Ahí va junto al «atrás», a la izquierda; en los demás
/// iPhone, acostado y en la Mac, a la derecha como siempre.
struct ScreenAction<Label: View>: ToolbarContent {
    @Environment(\.windowLayout) private var window
    @Environment(\.bridgeBelow) private var bridgeBelow
    @Environment(\.panelCovers) private var covered
    /// Mientras escribes (la nota), arriba: abajo va el teclado y la tapaba (ronda 10, C3; como los
    /// paneles, ronda 9, C5).
    var typing = false
    @ViewBuilder var label: Label

    /// A medio abrir, en la franja bajo el pliegue (R2-D7-B), salvo mientras escribes.
    private var below: Bool { !typing && bridgeBelow != nil }

    var body: some ToolbarContent {
        #if os(iOS)
        // Tapada por un panel, la franja no la ofrece; con la hora en la barra, a la izquierda.
        if !(below && covered) {
            ToolbarItem(placement: below ? .bottomBar
                        : window.clockInBar(phoneWidth: Theme.Window.phoneWidth) ? .topBarLeading : .primaryAction) { label }
                .staysInBar()
        }
        #else
        ToolbarItem(placement: .primaryAction) { label }.staysInBar()
        #endif
    }
}

extension ToolbarContent {
    /// Lo que no se va al «…» cuando la barra no alcanza (iOS 27, la prioridad de Apple): la acción de
    /// la pantalla se queda a la vista aunque el nombre largo o el Duo cerrado le quiten lugar.
    @ToolbarContentBuilder
    func staysInBar() -> some ToolbarContent {
        // `visibilityPriority` es del SDK 27: la máquina de GitHub aún trae Xcode 26 y ahí solo compila.
        #if compiler(>=6.4)
        if #available(iOS 27.0, macOS 26.1, *) {
            visibilityPriority(.high)
        } else {
            self
        }
        #else
        self
        #endif
    }
}

/// Un botón de texto de la barra («Dejar como está», «Guardar cambios», «Guardar la nota»), en
/// tinta: iOS los pintaba con el verde de la app aunque la pantalla fuera en tinta (regla 1).
struct BarButton: View {
    let title: String
    let action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(title, action: action).tint(Theme.ink)
    }
}

/// Una salida de texto de una hoja: lo que dice, si se puede tocar y qué hace.
struct SheetAction {
    let title: String
    var disabled = false
    let action: () -> Void
}

/// Las dos salidas de texto de una hoja: descartar y confirmar («Dejar como está» y «Guardar
/// cambios»). Saltar o no hacer nada no va aquí, porque la segunda sale en la cápsula llena: va en
/// `QuietButton` (ronda 10, C10). Con la letra de siempre van en la barra; con la de
/// accesibilidad (AX1–AX5) iOS guardaba la segunda en su «•••» y la hoja quedaba sin cómo
/// guardar (auditoría 3): la de salir se queda arriba y la otra baja, entera, a `BottomBar`.
struct SheetActions: ViewModifier {
    let leave: SheetAction?
    let confirm: SheetAction?
    @Environment(\.dynamicTypeSize) private var typeSize
    /// El ancho de la hoja: en una angosta (el Duo cerrado, con su franja) no caben los dos.
    @State private var width: CGFloat = 0
    /// En un panel de una página o una hoja del Duo cerrado de pie, la hora va en el renglón de la barra.
    @Environment(\.closePanel) private var panel
    @Environment(\.panelBelowClock) private var panelBelowClock
    @Environment(\.windowLayout) private var window

    #if os(iOS)
    /// Si los dos botones caben en la barra con el aire que iOS les deja (`Window.barTextSlack`):
    /// si no, iOS escondía el segundo en su «•••» aun con la letra de siempre (en el Duo cerrado,
    /// ronda 0).
    private var fitsInBar: Bool {
        guard let leave, let confirm, width > 0 else { return true }
        let font = UIFont.preferredFont(forTextStyle: .body)
        let titles = [leave.title, confirm.title].map { ($0 as NSString).size(withAttributes: [.font: font]).width }
        var room = width - Theme.Window.barTextSlack
        if (panel != nil && panelBelowClock) || window.clockInBar(phoneWidth: Theme.Window.phoneWidth) {
            room -= Theme.Window.barClock
        }
        return titles.reduce(0, +) <= room
    }
    #endif

    func body(content: Content) -> some View {
        #if os(iOS)
        let below = typeSize.isAccessibilitySize || !fitsInBar
        content
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .toolbar {
                if let leave {
                    ToolbarItem(placement: .cancellationAction) { BarButton(leave.title, action: leave.action) }
                }
                if let confirm, !below {
                    ToolbarItem(placement: .confirmationAction) {
                        // Lo que confirma pesa más que salir, como en iOS: «Guardar cambios» se leía igual
                        // que «Dejar como está» (ronda 6, A42).
                        if #available(iOS 26.0, *) {
                            // La cápsula llena del color de la acción, con la letra de `PrimaryButton`, como el
                            // «listo» de iOS 26: con la misma cápsula clara que «Dejar como está» solo la letra
                            // los distinguía (ronda 8, A20). Antes de iOS 26 no hay cápsula: va en negrita.
                            // Apagado, la cápsula se aclara: la letra va en gris de texto, que sí se lee
                            // sobre ella; en blanco casi no se veía (ronda 10, A3).
                            Button(action: confirm.action) {
                                Text(confirm.title).foregroundStyle(confirm.disabled ? Theme.secondaryInk : Theme.onAction)
                            }
                            .strongWeight(true)
                            .buttonStyle(.glassProminent)
                            .tint(Theme.action)
                            .disabled(confirm.disabled)
                        } else {
                            BarButton(confirm.title, action: confirm.action)
                                .strongWeight(true)
                                .foregroundStyle(Theme.ink)
                                .disabled(confirm.disabled)
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if let confirm, below {
                    BottomBar {
                        PrimaryButton(title: confirm.title, fillsWidth: true, action: confirm.action)
                    }
                    .disabled(confirm.disabled)
                }
            }
        #else
        content
            .toolbar {
                if let leave {
                    ToolbarItem(placement: .cancellationAction) { BarButton(leave.title, action: leave.action) }
                }
                if let confirm {
                    ToolbarItem(placement: .confirmationAction) {
                        BarButton(confirm.title, action: confirm.action).disabled(confirm.disabled)
                    }
                }
            }
        #endif
    }
}

extension View {
    /// Las dos salidas de una hoja, a la vista con cualquier letra (ver `SheetActions`).
    func sheetActions(leave: SheetAction?, confirm: SheetAction?) -> some View {
        modifier(SheetActions(leave: leave, confirm: confirm))
    }
}

/// El menú de la barra de una pantalla («Editar»), en tinta como los demás botones de la barra:
/// iOS lo pintaba con el verde de la app (regla 1).
struct BarMenu<Content: View>: View {
    let title: String
    /// Con ícono, la barra muestra el ícono y `title` queda para VoiceOver: una palabra suelta
    /// («Editar») flotaba sobre la portada de la ficha (3 dic 2026).
    var systemImage: String? = nil
    @ViewBuilder let content: Content

    var body: some View {
        Menu {
            content
        } label: {
            if let systemImage {
                Image(systemName: systemImage).foregroundStyle(Theme.ink).accessibilityLabel(title)
            } else {
                Text(title).foregroundStyle(Theme.ink)
            }
        }
        .tint(Theme.ink)
    }
}

/// Un interruptor prendido se ve en verde (lo tuyo) aunque la pantalla vaya en tinta: lo usan
/// `.formScreen()` y `.pushedScreen()`, así ningún interruptor elige su color a mano.
struct AccentSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Toggle(configuration).tint(Theme.accent)
    }
}

/// Interruptor en una fila de libreta, con el verde del sistema.
struct ToggleRow: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(title, isOn: $isOn)
            .font(.body)
            .foregroundStyle(Theme.ink)
            .tint(Theme.accent)
            // A la izquierda, como las demás filas: en la Mac la casilla quedaba al centro.
            .frame(maxWidth: .infinity, minHeight: Theme.Size.row, alignment: .leading)
            .overlay(alignment: .bottom) { Hairline() }
    }
}

/// Ayuda bajo una sección: una línea. Lo largo va detrás de «Más» (AJ-2).
struct HelpText: View {
    let text: String
    var more: String? = nil
    @State private var expanded = false

    var body: some View {
        Group {
            if let more {
                // «Más» va pegado al final de la línea; toda la ayuda se toca para abrirla.
                Button { withAnimation(Theme.Motion.standard) { expanded.toggle() } } label: {
                    Text("\(Text(expanded ? "\(text) \(more)" : text))\(Text(expanded ? "" : " Más").foregroundStyle(Theme.ink))")
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: Theme.Size.tapTarget, alignment: .topLeading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(expanded ? "" : "Muestra más sobre esto")
            } else {
                Text(text)
            }
        }
        .font(.footnote)
        .foregroundStyle(Theme.secondaryInk)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, Theme.Space.s)
    }
}

/// Elegir entre hojas de muestra que se ven como el resultado (Apariencia, AJ-1):
/// papel claro, papel oscuro o las dos mitades. La elegida lleva un filo verde.
struct PageSwatchPicker<Option: Hashable & Identifiable>: View {
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> String
    let tone: (Option) -> PageTone

    var body: some View {
        // Con la letra más grande, una hojita bajo otra: lado a lado se salían de la tarjeta.
        AdaptiveStack(rowAlignment: .top, spacing: Theme.Space.l) {
            ForEach(options) { option in
                let selected = option == selection
                Button { withAnimation(Theme.Motion.select) { selection = option } } label: {
                    VStack(spacing: Theme.Space.s) {
                        page(tone(option))
                            .frame(height: Theme.Size.pageSwatch)
                            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                                    .strokeBorder(selected ? Theme.accent : Theme.track,
                                                  lineWidth: selected ? Theme.Size.selection : Theme.Size.hairline)
                            }
                        Text(title(option))
                            .font(selected ? .subheadlineStrong : .subheadline)
                            .foregroundStyle(selected ? Theme.ink : Theme.secondaryInk)
                            // Entera: lado a lado, las hojitas cedían su ancho y salía «Sis-/tema» (Duo
                            // cerrado y acostado con AX5, ronda 1); si no caben enteras, van una bajo otra.
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(title(option))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    private func page(_ tone: PageTone) -> some View {
        ZStack {
            switch tone {
            case .light: PaperSample(dark: false)
            case .dark: PaperSample(dark: true)
            case .both:
                PaperSample(dark: false)
                PaperSample(dark: true).mask(DiagonalHalf())
            }
        }
    }
}

/// Qué papel enseña una hojita de muestra: el claro, el oscuro o las dos mitades.
enum PageTone { case light, dark, both }

/// Una hojita de papel con tres renglones, en el papel claro o el oscuro sin importar el modo.
private struct PaperSample: View {
    let dark: Bool

    var body: some View {
        let scheme: ColorScheme = dark ? .dark : .light
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            ForEach(Theme.Size.swatchLines, id: \.self) { length in
                GeometryReader { proxy in
                    Capsule().fill(Theme.secondaryInk).frame(width: proxy.size.width * length)
                }
                .frame(height: Theme.Size.swatchLine)
            }
        }
        .padding(.horizontal, Theme.Space.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.paper)
        .environment(\.colorScheme, scheme)
    }
}

/// La mitad de abajo a la derecha, partida en diagonal.
private struct DiagonalHalf: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

// MARK: - Ajustes en tarjetas ilustradas (AJ-D)

extension EnvironmentValues {
    /// El papel de un formulario: el de la app o, dentro de Ajustes, el hondo de sus tarjetas.
    @Entry var formPaper = Theme.paper
}

/// El fondo de toda pantalla (`screen()`, `pushedScreen()`, `formScreen()`): al entrar de Ajustes a
/// Readwise o a Reglas el fondo cambiaba de tono (ronda 10, A7), y su título iba claro (ronda 12, A6).
/// Lo que sube al desplazarse se pierde en el papel bajo la hora, como arriba en el lector: sin barra,
/// la portada y el título de la Mesa pasaban nítidos bajo la hora y el wifi (Fernando, 1 dic 2026). La
/// franja de la hora va en papel y debajo un fundido de `Size.clockFade`. No toca nada: solo se ve.
private struct ClockFade: ViewModifier {
    let shown: Bool
    @Environment(\.formPaper) private var paper
    /// Lo que mide la franja de la hora (el área segura de arriba).
    @State private var clock: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { clock = $0 }
            .overlay(alignment: .top) {
                if shown {
                    VStack(spacing: Theme.Space.joined) {
                        paper.frame(height: clock)
                        PaperFade(paper: paper, toward: .bottom, height: Theme.Size.clockFade)
                    }
                    .ignoresSafeArea(edges: .top)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
    }
}

/// El papel que se desvanece hacia `toward` en `height`, con una curva que se aclara pronto (la letra
/// se sigue viendo): el fundido de arriba del lector y el de bajo la hora en las pantallas.
struct PaperFade: View {
    let paper: Color
    let toward: VerticalEdge
    var height: CGFloat? = Theme.Reader.folioFade

    var body: some View {
        let steps = Theme.Reader.folioFadeSteps
        let stops = (0...steps).map { step in
            let at = Double(step) / Double(steps), left = 1 - at
            return Gradient.Stop(color: paper.opacity(left * left), location: at)
        }
        LinearGradient(stops: stops, startPoint: toward == .bottom ? .top : .bottom, endPoint: toward == .bottom ? .bottom : .top)
            .frame(height: height)
    }
}

#if os(iOS)
/// Las tarjetas de un formulario en el margen de la app (`gutter`), fuera de lo que ocupa el sistema a cada lado:
/// en la página derecha del Duo abierto la tarjeta de Readwise y la de Reglas llegaban bajo la ✕ y la columna
/// del reloj, y por la izquierda se metían bajo la lista (D-10C), porque el margen del contenido no sumaba esas
/// franjas.
private struct FormMargins: ViewModifier {
    @State private var insets = EdgeInsets()
    func body(content: Content) -> some View {
        content
            .contentMargins(.leading, Theme.Space.gutter + insets.leading, for: .scrollContent)
            .contentMargins(.trailing, Theme.Space.gutter + insets.trailing, for: .scrollContent)
            .onGeometryChange(for: EdgeInsets.self) { $0.safeAreaInsets } action: { insets = $0 }
    }
}
#endif

private struct FormPaper: ViewModifier {
    @Environment(\.formPaper) private var paper
    func body(content: Content) -> some View { content.background(paper.ignoresSafeArea()) }
}

/// Un grupo de Ajustes: su rótulo en versalitas, una tarjeta sobre el papel hondo
/// con el dibujo de lo que controla arriba y sus filas abajo, y la ayuda debajo.
struct SettingsCard<Art: View, Content: View>: View {
    let title: String
    var help: String? = nil
    var more: String? = nil
    @ViewBuilder var art: Art
    @ViewBuilder var content: Content

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous) }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            #if os(iOS)
            // En la Mac cada tarjeta es su pestaña y la pestaña ya la nombra (MX-B).
            // A la orilla de la tarjeta y del título, como los rótulos de un formulario (`formEdge`): más
            // adentro, al entrar a Readwise el texto brincaba (ronda 10, A6).
            CapsText(text: title)
                .accessibilityAddTraits(.isHeader)
            #endif
            VStack(spacing: 0) {
                art
                VStack(spacing: 0) { content }
                    .padding(.horizontal, Theme.Space.l)
                    // La raya de la última fila no se asoma en la orilla de la tarjeta.
                    .padding(.bottom, -Theme.Size.hairline)
            }
            .background(Theme.card, in: shape)
            .clipShape(shape)
            .overlay { shape.strokeBorder(Theme.track, lineWidth: Theme.Size.hairline) }
            if let help {
                HelpText(text: help, more: more)
            }
        }
        .padding(.top, Theme.Space.xl)
    }
}

extension SettingsCard where Art == EmptyView {
    init(title: String, help: String? = nil, more: String? = nil, @ViewBuilder content: () -> Content) {
        self.init(title: title, help: help, more: more, art: { EmptyView() }, content: content)
    }
}

/// El lugar del dibujo: papel, su alto y una raya que lo separa de las filas.
struct SettingsArt<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            // Es un dibujo de medida fija: su letra crece hasta donde cabe en él (lo que dice
            // también está en las filas de abajo y en lo que lee VoiceOver).
            .dynamicTypeSize(...Theme.Letter.drawingLargest)
            .frame(maxWidth: .infinity)
            .frame(height: Theme.Size.settingsArt)
            .background(Theme.paper)
            .clipped()
            .overlay(alignment: .bottom) { Hairline() }
            .accessibilityHidden(true)
    }
}

/// Lectura: una hoja con renglones; abajo el contador de palabras y, al lado, la
/// tarjetita del resumen. Apagas uno y se va del dibujo (AJ-6).
struct ReadingArt: View {
    let counter: Bool
    let summary: Bool

    var body: some View {
        SettingsArt {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                ForEach(Array(Theme.Size.artLines.enumerated()), id: \.offset) { _, length in
                    GeometryReader { proxy in
                        Capsule().fill(Theme.ink.opacity(Theme.Emphasis.ghost))
                            .frame(width: proxy.size.width * length)
                    }
                    .frame(height: Theme.Size.ghostLine)
                }
                Spacer(minLength: 0)
                Text("\(Text("1 248").foregroundStyle(Theme.accent).strongWeight())\(Text(" palabras"))")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(Theme.secondaryInk)
                    .opacity(counter ? Theme.Emphasis.rest : 0)
            }
            .padding(Theme.Space.l)
            .frame(width: Theme.Size.artPage.width, height: Theme.Size.artPage.height, alignment: .topLeading)
            .background(Theme.card)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: Theme.Radius.control, topTrailingRadius: Theme.Radius.control))
            .overlay {
                UnevenRoundedRectangle(topLeadingRadius: Theme.Radius.control, topTrailingRadius: Theme.Radius.control)
                    .strokeBorder(Theme.track, lineWidth: Theme.Size.hairline)
            }
            .overlay(alignment: .bottomTrailing) {
                VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                    CapsText(text: "Esta sesión")
                    Text("24 min").font(.rowTitle)
                    HStack(spacing: Theme.Size.stageGap) {
                        ForEach([ReadingStage.skimming, .light, .immersed, .active], id: \.self) { stage in
                            Theme.stage(stage).frame(height: Theme.Size.stageBarThin)
                        }
                    }
                }
                .padding(Theme.Space.s)
                .frame(width: Theme.Size.artSummary, alignment: .leading)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                        .strokeBorder(Theme.track, lineWidth: Theme.Size.hairline)
                }
                // Entera dentro del dibujo y a un lado del contador: se metía bajo los interruptores y pisaba las
                // palabras (ronda 4, A31). Con su aire abajo: pegada a la orilla del dibujo, su raya de abajo
                // quedaba cortada (ronda 5, A20).
                .padding(.bottom, Theme.Space.s)
                .offset(x: Theme.Size.artSummaryShift, y: summary ? 0 : Theme.Size.artPage.height)
                .opacity(summary ? Theme.Emphasis.rest : 0)
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .animation(Theme.Motion.select, value: counter)
        .animation(Theme.Motion.select, value: summary)
    }
}

/// Datos de los libros: un libro sin datos, la flecha de la fuente y el mismo
/// libro con portada y sinopsis.
struct BookDataArt: View {
    let source: String

    var body: some View {
        SettingsArt {
            HStack(spacing: Theme.Space.s) {
                // El libro tal como llega: solo su título, sin portada.
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Capsule().fill(Theme.ink.opacity(Theme.Emphasis.ghost)).frame(height: Theme.Size.ghostLine)
                    Capsule().fill(Theme.ink.opacity(Theme.Emphasis.ghost)).frame(height: Theme.Size.ghostLine)
                        .padding(.trailing, Theme.Space.l)
                }
                .padding(Theme.Space.s)
                .frame(width: Theme.Size.artBook.width, height: Theme.Size.artBook.height, alignment: .bottom)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.cover))
                VStack(spacing: Theme.Space.xs) {
                    Image(systemName: "arrow.right")
                        .font(.caption)
                        .foregroundStyle(Theme.accent)
                    CapsText(text: source, lines: 2)
                        .multilineTextAlignment(.center)
                }
                .frame(width: Theme.Size.artArrow)
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Capsule().fill(Theme.onAccent.opacity(Theme.Emphasis.folioMuted)).frame(height: Theme.Size.ghostLine)
                    Capsule().fill(Theme.onAccent.opacity(Theme.Emphasis.folioMuted)).frame(height: Theme.Size.ghostLine)
                        .padding(.trailing, Theme.Space.l)
                }
                .padding(Theme.Space.s)
                .frame(width: Theme.Size.artBook.width, height: Theme.Size.artBook.height, alignment: .top)
                .background(Theme.accent, in: RoundedRectangle(cornerRadius: Theme.Radius.cover))
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    ForEach(Array(Theme.Size.swatchLines.enumerated()), id: \.offset) { _, length in
                        GeometryReader { proxy in
                            Capsule().fill(Theme.ink.opacity(Theme.Emphasis.ghost)).frame(width: proxy.size.width * length)
                        }
                        .frame(height: Theme.Size.ghostLine)
                    }
                    Text("Portada, sinopsis y año")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(width: Theme.Size.artSynopsis)
            }
        }
    }
}

/// Conexiones: tu Gabinete al centro y un hilo a cada servicio; conectado, el hilo
/// se vuelve verde y su punto se llena.
struct ConnectionsArt: View {
    struct Service: Identifiable {
        let letter: String
        let name: String
        let connected: Bool
        var id: String { name }
    }
    let services: [Service]

    var body: some View {
        SettingsArt {
            HStack(spacing: 0) {
                ForEach(Array(services.enumerated()), id: \.element.id) { index, service in
                    if index == services.count / 2 { hub }
                    if index >= services.count / 2 { wire(service.connected) }
                    node(service)
                    if index < services.count / 2 { wire(service.connected) }
                }
                if services.count < 2 { hub }
            }
            .padding(.bottom, Theme.Space.l)
        }
        .animation(Theme.Motion.select, value: services.map(\.connected))
    }

    private var hub: some View {
        Text("G")
            .font(.hubLetter)
            .frame(width: Theme.Size.artHub, height: Theme.Size.artHub)
            .background(Theme.paper, in: Circle())
            .overlay { Circle().strokeBorder(Theme.ink, lineWidth: Theme.Size.hairline) }
    }

    private func wire(_ on: Bool) -> some View {
        Rectangle()
            .fill(on ? Theme.accent : Theme.secondaryInk.opacity(Theme.Emphasis.folioMuted))
            .frame(width: Theme.Size.artWire, height: Theme.Size.hairline)
    }

    private func node(_ service: Service) -> some View {
        Text(service.letter)
            .font(.rowTitle)
            .frame(width: Theme.Size.artNode, height: Theme.Size.artNode)
            .background(Theme.paper, in: Circle())
            .overlay { Circle().strokeBorder(Theme.track, lineWidth: Theme.Size.hairline) }
            .overlay(alignment: .topTrailing) { StatusDot(on: service.connected) }
            .overlay(alignment: .bottom) {
                Text(service.name)
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryInk)
                    .fixedSize()
                    .offset(y: Theme.Space.xl)
            }
    }
}

extension DeviceKind {
    /// El dispositivo donde corre la app ahora.
    static var current: DeviceKind {
        #if os(macOS)
        .mac
        #else
        UIDevice.current.userInterfaceIdiom == .pad ? .iPad : .iPhone
        #endif
    }
}

/// Tu Gabinete (TG-1): la carpeta por dentro, como en el Finder. Arriba dónde vive;
/// adentro, Biblioteca (forma de Calibre) y Notas (Markdown), cada una con su cifra.
/// Cambia sola cuando la mueves a iCloud Drive o a otra carpeta.
struct CabinetArt: View {
    /// Dónde vive la carpeta.
    enum Place: Equatable {
        /// En el dispositivo: el iPhone, el iPad o la Mac.
        case device(DeviceKind)
        /// En iCloud Drive; `path` son las carpetas de en medio («Libros › Lectura»), si las hay.
        case iCloud(path: String?)
        /// En otra carpeta (un disco, Dropbox…): su nombre.
        case folder(String)

        var title: String {
            switch self {
            case .device(let kind): kind.here
            case .iCloud(let path): path.map { "iCloud Drive › \($0)" } ?? "iCloud Drive"
            case .folder(let name): "En «\(name.isolated)»"
            }
        }

        var symbol: String {
            switch self {
            case .device(let kind): kind.symbol
            case .iCloud: "icloud"
            case .folder: "externaldrive"
            }
        }
    }

    let place: Place
    /// El nombre de la carpeta del Gabinete («Gabinete» si no la renombraste).
    let folder: String
    let books: Int
    let notes: Int
    var moving = false

    var body: some View {
        SettingsArt {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                node(symbol: place.symbol, title: place.title, tint: Theme.ink, busy: moving)
                VStack(alignment: .leading, spacing: Theme.Space.s) {
                    node(symbol: "folder.fill", title: folder, tint: Theme.accent)
                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        node(symbol: "folder", title: "Biblioteca", note: "forma de Calibre", figure: books.counted("libro", "libros"))
                        node(symbol: "folder", title: "Notas", note: "también para Obsidian", figure: notes.counted("nota", "notas"))
                    }
                    .branch()
                }
                .branch()
            }
            .padding(.horizontal, Theme.Space.l)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tu Gabinete \(place.title.lowercased()): \(books.counted("libro", "libros")) y \(notes.counted("nota", "notas"))")
        .animation(Theme.Motion.select, value: place)
    }

    private func node(symbol: String, title: String, tint: Color = Theme.secondaryInk, note: String? = nil,
                      figure: String? = nil, busy: Bool = false) -> some View {
        HStack(spacing: Theme.Space.s) {
            Group {
                if busy { ProgressView().controlSize(.mini) } else { Image(systemName: symbol) }
            }
            .font(.footnote)
            .foregroundStyle(tint)
            .frame(width: Theme.Size.artTreeIcon)
            // Si la nota no cabe junto al nombre, baja entera a su renglón: antes se cortaba
            // («forma de Ca…», «también para Obsi…», iPhone Duo cerrado).
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Space.s) { nodeTitle(title); nodeNote(note) }
                VStack(alignment: .leading, spacing: Theme.Space.xxs) { nodeTitle(title); nodeNote(note) }
            }
            .layoutPriority(1)
            Spacer(minLength: Theme.Space.s)
            if let figure {
                Text(figure)
                    .font(.footnoteMedium)
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                    .fixedSize()
            }
        }
    }
}

private extension CabinetArt {
    func nodeTitle(_ title: String) -> some View {
        Text(title)
            .font(.subheadlineMedium)
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
            .truncationMode(.middle)
    }

    @ViewBuilder
    func nodeNote(_ note: String?) -> some View {
        if let note {
            Text(note)
                .font(.caption)
                .foregroundStyle(Theme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private extension View {
    /// Un nivel del árbol: un paso adentro y la guía fina que lo cuelga de su carpeta.
    func branch() -> some View {
        padding(.leading, Theme.Space.l)
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(Theme.track)
                    .frame(width: Theme.Size.hairline)
                    .padding(.leading, Theme.Size.artTreeGuide)
            }
    }
}

/// El colofón al final de Ajustes (AJ-3): la firma, una línea corta y la versión.
struct Colophon: View {
    let version: String

    var body: some View {
        VStack(spacing: Theme.Space.l) {
            BrandMark()
            Hairline().frame(width: Theme.Space.xxxl)
            VStack(spacing: Theme.Space.xs) {
                CapsText(text: "Versión \(version)")
                CapsText(text: "Tus libros viven en tu carpeta")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Space.xxxl)
        .accessibilityElement(children: .combine)
    }
}

/// La cinta del marcador colgando de la esquina de la hoja, en verde (lo tuyo).
struct BookmarkRibbon: View {
    var body: some View {
        Ribbon()
            .fill(Theme.highlight)
            .frame(width: Theme.Size.ribbon.width, height: Theme.Size.ribbon.height)
    }
}

/// El ícono del marcador en su área de toque: relleno y en verde si la página está marcada.
struct BookmarkGlyph: View {
    let on: Bool

    var body: some View {
        Image(systemName: on ? "bookmark.fill" : "bookmark")
            .font(.bodyStrong)
            .foregroundStyle(on ? Theme.highlight : Theme.ink)
            .frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget)
            .contentTransition(.symbolEffect(.replace))
    }
}

/// Estrellas de una valoración: lo tuyo, en verde. Tocar la misma estrella la quita.
struct RatingPicker: View {
    @Binding var rating: Double?

    var body: some View {
        HStack(spacing: 0) {
            ForEach(1...5, id: \.self) { star in
                Button {
                    rating = rating == Double(star) ? nil : Double(star)
                } label: {
                    Image(systemName: Double(star) <= (rating ?? 0) ? "star.fill" : "star")
                        .foregroundStyle(Theme.accent)
                        .frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(star.counted("estrella", "estrellas"))
            }
        }
    }
}

/// El idioma de un libro por su nombre («Español», no «es»), igual en el iPhone y en la Mac.
/// `none` es la opción vacía: «Sin indicar», o «Sin cambiar» con varios libros elegidos.
struct LanguagePicker: View {
    @Binding var code: String
    var none = "Sin indicar"

    var body: some View {
        Picker("Idioma", selection: $code) {
            Text(none).tag("")
            ForEach(BookFields.languages, id: \.self) { Text(BookFields.languageName($0)).tag($0) }
            if !code.isEmpty, !BookFields.languages.contains(code) {
                Text(BookFields.languageName(code)).tag(code)
            }
        }
    }
}

/// El estado de un libro, con los nombres de `ReadingState`, igual en los dos formularios.
struct StatusPicker: View {
    @Binding var status: ReadingStatus?
    /// Con varios libros, la opción de no tocarlo.
    var keeps: String? = nil

    var body: some View {
        Picker("Estado", selection: $status) {
            if let keeps { Text(keeps).tag(ReadingStatus?.none) }
            ForEach(ReadingState.allCases, id: \.self) { Text($0.name).tag(Optional($0.status)) }
        }
    }
}

/// Un libro encontrado en internet: portada, título, autor, año y editorial,
/// y en palabras qué tan probable es que sea el tuyo y por qué.
struct CandidateRow: View {
    let candidate: MetadataCandidate

    private var verdictLine: Text {
        let sure = candidate.confidence >= MetadataMatcher.autoApplyThreshold
        let verdict = Text(candidate.verdict).foregroundStyle(sure ? Theme.ink : Theme.secondaryInk)
        guard !candidate.reasons.isEmpty else { return verdict }
        return Text("\(verdict)\u{00A0}· \(Text(candidate.reasons))").foregroundStyle(Theme.tertiaryInk)
    }

    private var detail: String {
        [candidate.authors.first, candidate.year, candidate.publisher]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.rowGap) {
            CandidateCover(candidate: candidate, width: Theme.Size.coverRow)
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                WholeWordsText(candidate.title)
                    .font(.rowTitle)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(Theme.Size.labelLines)
                if !detail.isEmpty {
                    WordTailText(detail, lines: Theme.Size.summaryLines).font(.footnote).foregroundStyle(Theme.secondaryInk)
                }
                verdictLine.font(.caption)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnoteStrong)
                .foregroundStyle(Theme.tertiaryInk)
        }
        .padding(.vertical, Theme.Space.coverRowY)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { Hairline() }
        .accessibilityElement(children: .combine)
    }
}

/// Una imagen de portada en su marco: entera, sin estirarse ni recortarse, sobre sí misma
/// desenfocada (UX-2e). Una cuadrada o apaisada se ve completa; una 2∶3 llena el marco igual
/// que antes. Toda portada que llega de fuera (internet, Fotos, un archivo) pasa por aquí.
struct FittedCover: View {
    let image: Image

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                image.resizable().scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipped()
                    .blur(radius: proxy.size.width * Theme.CoverArt.fitBlur, opaque: true)
                image.resizable().scaledToFit()
                    .frame(width: proxy.size.width, height: proxy.size.height)
            }
        }
        .clipped()
    }
}

/// Portada de un candidato (de internet) con la tipográfica mientras carga o si no hay.
struct CandidateCover: View {
    let candidate: MetadataCandidate
    let width: CGFloat

    var body: some View {
        AsyncImage(url: candidate.coverURL) { image in
            FittedCover(image: image)
        } placeholder: {
            CoverView(title: candidate.title, author: candidate.authors.first ?? "",
                      style: .generated(for: candidate.title))
        }
        .frame(width: width, height: width / Theme.Size.coverAspect)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.cover, style: .continuous))
    }
}

/// Dato propuesto frente al que tienes: el nuevo a la derecha y, si cambia,
/// el tuyo debajo («Antes: …»). Para la vista previa de un candidato.
struct CompareRow: View {
    let label: String
    let new: String?
    let old: String?
    /// Con acción, un botón «Deshacer» bajo el valor (revisión de lo completado).
    var undo: (() -> Void)? = nil

    private var shown: String {
        if let new, !new.isEmpty { return new }
        return old ?? "—"
    }

    private var changes: Bool {
        guard let new, !new.isEmpty else { return false }
        return new.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            != (old ?? "").folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).foregroundStyle(Theme.secondaryInk)
            Spacer(minLength: Theme.Space.l)
            VStack(alignment: .trailing, spacing: Theme.Space.xxs) {
                Text(shown)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(Theme.ink)
                if changes, let old, !old.isEmpty {
                    Text("Antes: \(old)")
                        .font(.caption)
                        .foregroundStyle(Theme.tertiaryInk)
                        .multilineTextAlignment(.trailing)
                } else if changes {
                    Text("Nuevo").font(.caption).foregroundStyle(Theme.accent)
                }
                if let undo {
                    Button("Deshacer", action: undo)
                        .font(.captionMedium)
                        .foregroundStyle(Theme.accent)
                        .buttonStyle(.plain)
                        .frame(minHeight: Theme.Size.tapTarget)
                }
            }
        }
        .font(.subheadline)
        .padding(.vertical, Theme.Space.rowY)
        .overlay(alignment: .bottom) { Hairline() }
    }
}

/// Portadas para elegir, en una fila que se desliza: la actual (si hay) y las
/// de internet. La elegida lleva un borde de tinta.
struct CoverChoiceRow: View {
    enum Option: Hashable {
        case current(URL)
        case remote(URL)
    }

    let options: [Option]
    @Binding var selection: Option?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: Theme.Space.l) {
                ForEach(options, id: \.self) { option in
                    CoverChoiceCell(option: option, selection: $selection)
                }
            }
            .padding(.vertical, Theme.Space.xs)
        }
    }
}

/// Una portada para elegir (en `CoverChoiceRow` o en una `CoverGrid`).
struct CoverChoiceCell: View {
    let option: CoverChoiceRow.Option
    @Binding var selection: CoverChoiceRow.Option?
    var width: CGFloat = Theme.Size.coverEditor

    private var selected: Bool { selection == option }

    var body: some View {
        Button { selection = option } label: {
            VStack(spacing: Theme.Space.xs) {
                image
                    .frame(width: width, height: width / Theme.Size.coverAspect)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.cover, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: Theme.Radius.cover, style: .continuous)
                            .stroke(selected ? Theme.ink : .clear, lineWidth: Theme.Size.selection)
                    }
                Text(label)
                    .font(.caption)
                    .foregroundStyle(selected ? Theme.ink : Theme.tertiaryInk)
            }
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder private var image: some View {
        switch option {
        case .current(let url):
            if let picture = CoverImaging.image(at: url) {
                FittedCover(image: Image(decorative: picture, scale: 1))
            } else {
                Theme.field
            }
        case .remote(let url):
            // La que ya bajó la cuadrícula se dibuja con sus bytes, sin bajarla otra vez (auditoría 9, B2).
            if let picture = CoverImaging.rememberedImage(url) {
                FittedCover(image: Image(decorative: picture, scale: 1))
            } else {
                AsyncImage(url: url) { image in
                    FittedCover(image: image)
                } placeholder: {
                    Theme.field.overlay { ProgressView() }
                }
            }
        }
    }

    private var label: String {
        if case .current = option { return "La actual" }
        return "Internet"
    }
}

// MARK: - Notas

/// Fila de nota en el Cuaderno y en la ficha: título en serif, las primeras
/// líneas y, abajo, la fecha y los libros que enlaza (en verde).
struct NoteRow: View {
    let note: Note
    /// Detalle en lugar de los libros enlazados («1 cita»).
    var detail: String? = nil
    /// Al buscar: el pasaje de la nota donde aparece, con lo buscado en verde.
    var match: String? = nil
    /// ¿Está ese libro en tu biblioteca? Los que no, se ven en gris (no son enlace).
    var isInLibrary: (String) -> Bool = { _ in true }
    @Environment(\.dynamicTypeSize) private var typeSize

    /// El pasaje donde aparece lo buscado, sin el título (que ya va arriba): con él, el resultado
    /// decía «Ideas sueltas El cuento…» (ronda 3 del Duo, A14).
    private var preview: String {
        guard let match else { return note.preview }
        return Found.excerpt(note.plainBody, around: match) ?? note.preview
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xxs) {
            // Con la letra más grande, el título y la fecha con sus libros en dos renglones.
            let lines = typeSize.isAccessibilitySize ? Theme.Size.labelLines : 1
            WholeWordsText(Found.marked(note.title, match))
                .font(.rowTitle)
                .foregroundStyle(Theme.ink)
                .lineLimit(lines)
            if !preview.isEmpty {
                // Cortada entre palabras: «…el nar…» a media palabra (ronda 3 del Duo, A13).
                WordTailText(Found.marked(preview, match), lines: Theme.Size.summaryLines)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryInk)
            }
            meta
                .font(.captionMedium)
                .spaced(Theme.Tracking.caps, note.bookLinks.joined())
                .monospacedDigit()
                .lineLimit(lines)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Theme.Space.l)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { Hairline() }
    }

    private var meta: Text {
        let date = Text(NoteRow.day(note.modifiedAt).uppercased()).foregroundStyle(Theme.secondaryInk)
        if let detail {
            return Text("\(date)\u{00A0}· \(Text(detail.uppercased()))").foregroundStyle(Theme.secondaryInk)
        }
        let links = note.bookLinks
        guard !links.isEmpty else { return date }
        // En verde solo los libros que están en tu biblioteca: uno que no está no es enlace (RB-7b).
        return links.enumerated().reduce(date) { text, link in
            let found = isInLibrary(link.element)
            let linked = Text(link.element.uppercased()).foregroundStyle(found ? Theme.highlight : Theme.secondaryInk)
            return Text("\(text)\u{00A0}· \(linked)").foregroundStyle(Theme.secondaryInk)
        }
    }

    /// «Hoy», «Ayer» o «3 nov».
    static func day(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Hoy" }
        if calendar.isDateInYesterday(date) { return "Ayer" }
        return date.esDayMonth
    }
}

/// Una nota leída: el título grande, párrafos en serif y citas con la raya
/// verde. Los `[[Libro]]` y «ir al pasaje» son enlaces (los abre `openURL`).
struct NoteBody: View {
    let text: String
    /// Si el título de un `[[Libro]]` está en tu biblioteca. Uno que no está se lee como texto
    /// normal, sin verde ni toque (RB-7b, 26 nov 2026: se veía como enlace y no hacía nada).
    var hasBook: (String) -> Bool = { _ in true }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            ForEach(Array(NoteMarkdown.blocks(text).enumerated()), id: \.offset) { index, block in
                switch block {
                case .heading(let title):
                    WholeWordsText(title)
                        .font(index == 0 ? Font.bookTitle : Font.rowTitleStrong)
                        .padding(.bottom, index == 0 ? Theme.Space.xs : 0)
                case .paragraph(let paragraph):
                    Text(inline(paragraph))
                        .font(.prose)
                        .lineSpacing(Theme.Space.xs)
                case .quote(let quote):
                    quoteView(quote)
                case .code(let code):
                    // Tal cual, renglón por renglón y sin enlaces: es tuyo (auditoría 6). Un renglón
                    // largo no se parte («joined(sepa-/rator:», auditoría 8): el bloque corre de lado.
                    ScrollView(.horizontal) {
                        Text(verbatim: code)
                            .font(.code)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(Theme.Space.s)
                    }
                    .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
                }
            }
        }
        .foregroundStyle(Theme.ink)
        .tint(Theme.accent)
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
    }

    /// La cita y, si la última línea empieza con «—», su fuente en pequeño.
    private func quoteView(_ quote: String) -> some View {
        var lines = quote.components(separatedBy: "\n")
        let source = lines.last?.hasPrefix("—") == true ? lines.removeLast() : nil
        return VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(inline(lines.joined(separator: "\n")))
                .font(.quote)
                .lineSpacing(Theme.Space.xs)
            if let source {
                Text(inline(String(source.dropFirst()).trimmingCharacters(in: .whitespaces)))
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryInk)
            }
        }
        .padding(.leading, Theme.Space.rowGap)
        .overlay(alignment: .leading) {
            Rectangle().fill(Theme.highlight).frame(width: Theme.Size.quoteRule)
        }
    }

    private func inline(_ markdown: String) -> AttributedString {
        Self.inline(markdown, hasBook: hasBook)
    }

    static func inline(_ markdown: String, hasBook: (String) -> Bool = { _ in true }) -> AttributedString {
        let resolved = NoteMarkdown.resolvingLinks(markdown)
        var text = (try? AttributedString(markdown: resolved, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(markdown)
        for run in text.runs {
            guard let url = run.link, case .book(let title) = NoteMarkdown.target(of: url), !hasBook(title) else { continue }
            text[run.range].link = nil
        }
        return text
    }
}

// MARK: - Piezas compartidas del iPhone y la Mac (SD-2, 26 nov 2026)

/// Algo que tarda, diciendo qué hace («Buscando portadas en internet…»): una carga siempre
/// dice qué carga (SB-1). Antes cada pantalla armaba su `ProgressView` con o sin texto.
struct LoadingLine: View {
    let text: String
    /// Sobre la página del libro, el color de su texto.
    var tone: Color = Theme.secondaryInk

    var body: some View {
        HStack(spacing: Theme.Space.s) {
            ProgressView()
            Text(text)
        }
        .font(.subheadline)
        .foregroundStyle(tone)
        .tint(tone)
        .accessibilityElement(children: .combine)
    }
}

/// La ✕ para cerrar algo (o la flecha para volver), en 44 pt y diciendo qué hace («Cerrar la
/// consulta», «Volver a «Rayuela»»): en una tarjeta, gris y sin fondo; sobre la página, en su círculo
/// de vidrio; en una barra, sin círculo, porque la barra de iOS 26 ya le pone su vidrio (con el suyo
/// quedaba vidrio sobre vidrio). Una sola pieza: el «atrás» de un pliego (`FoldBack`) es esta.
struct CloseButton: View {
    enum Style { case plain, glass, bar }
    enum Mark { case close, back }
    let label: String
    var style: Style = .plain
    var mark: Mark = .close
    let action: () -> Void

    var body: some View {
        if style == .bar {
            // En una barra, un `Label` con su nombre y su símbolo: así iOS la pone en la columna del Duo y
            // usa el nombre en su «•••» (guía de Apple para el Duo: título y símbolo en cada botón de barra).
            Button(action: action) { Label(label, systemImage: symbol) }
                .labelStyle(.iconOnly)
                .tint(Theme.ink)
        } else {
            Button(action: action) {
                switch style {
                case .glass: glyph.font(.bodyStrong).foregroundStyle(Theme.ink).glassCircle()
                default: glyph.font(.footnoteStrong).foregroundStyle(Theme.secondaryInk)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
        }
    }

    private var symbol: String { mark == .close ? "xmark" : "chevron.backward" }

    private var glyph: some View {
        Image(systemName: symbol)
            .frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget)
            .contentShape(Rectangle())
    }
}

/// Una fila como la de un libro (título serif y su detalle) para lo que no es un libro de tu
/// biblioteca: uno de Readwise, uno de Calibre, un duplicado en la Mac, una fuente del lector.
struct TitleDetailRow<Trailing: View>: View {
    let title: String
    var detail: String? = nil
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: Theme.Space.rowGap) {
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                WholeWordsText(title)
                    .font(.rowTitle)
                    .foregroundStyle(Theme.ink)
                if let detail {
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryInk)
                }
            }
            Spacer(minLength: 0)
            trailing
                .font(.footnote)
                .foregroundStyle(Theme.secondaryInk)
        }
        .padding(.vertical, Theme.Space.rowY)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { Hairline() }
    }
}

extension TitleDetailRow where Trailing == EmptyView {
    init(title: String, detail: String? = nil) {
        self.init(title: title, detail: detail) { EmptyView() }
    }
}

/// La marca de lo elegido entre varios (el que se queda de unos duplicados): verde y llena
/// la elegida, gris y hueca las demás.
struct ChoiceMark: View {
    let selected: Bool

    var body: some View {
        Image(systemName: selected ? "largecircle.fill.circle" : "circle")
            .foregroundStyle(selected ? Theme.accent : Theme.secondaryInk)
            .accessibilityHidden(true)
    }
}

/// Lo que dice un vacío que existe en las dos plataformas: las mismas palabras en el iPhone
/// (`EmptyState`) y en la Mac (`MacEmptyState`).
enum EmptyCopy {
    static let noBooks = (title: "Todavía no hay libros",
                          message: "Añade EPUB, PDF, MOBI o cómics. Leo sus datos, les busco portada y los guardo ordenados en una carpeta que Calibre también puede abrir.")
    /// El registro de tu biblioteca sigue en iCloud (p. ej. el primer arranque en un aparato nuevo):
    /// no es una biblioteca vacía (auditoría 3).
    static let stillDownloading = (title: "Trayendo tu biblioteca de iCloud",
                                   message: "Ya le pedí a iCloud tu biblioteca. Tus libros aparecen aquí en cuanto baje; deja la app abierta y con conexión.")
    /// Esperé a iCloud y tu biblioteca no llegó (auditoría 4): ya no digo que estoy bajando para
    /// siempre; te dejo añadir libros o volver a la bienvenida.
    static let cloudGaveUp = (title: "Tu biblioteca no ha bajado",
                              message: "Le pedí a iCloud tu biblioteca y todavía no llega. Si ya tenías libros en otro aparato, aparecen aquí en cuanto baje; si es tu primer Gabinete, añade libros o vuelve a la bienvenida.")
    /// Por qué no añado ni traigo libros mientras bajo la tuya (auditorías 5 y 6), por ningún lado:
    /// el «+», la bienvenida, Ajustes, Traer de Calibre, arrastrar y la biblioteca misma.
    /// «Ordenar» mientras bajo tu biblioteca de iCloud (auditoría 9, B5): lo digo, no un informe vacío.
    static let tidyWhileDownloading = "Estoy bajando tu biblioteca de iCloud. No ordené nada: vuelve a intentarlo cuando termine."
    /// Traer de Calibre cuando iCloud no bajó todo (auditoría 9, B10): se puede, pero aviso antes.
    static let calibreWhileCloudIncomplete = "Parte de tu biblioteca no ha bajado de iCloud; podría traer libros que ya tienes. Luego los juntas en Duplicados."
    static let addWhileDownloading = "Estoy bajando tu biblioteca de iCloud. Espera a que termine para añadir libros o traer los de Calibre."
    /// Por qué no muevo tu Gabinete ni cambio de carpeta mientras bajo tu biblioteca (auditoría 8):
    /// la copia saldría a medias. Lo dicen Ajustes y el aviso si algo lo pide.
    static let cabinetWhileDownloading = "Estoy bajando tu biblioteca de iCloud. Espera a que termine para mover tu Gabinete, cambiar de carpeta, ordenar la biblioteca o traer los libros de Calibre."
    /// El título del aviso cuando tocaste algo que añade libros mientras bajo la tuya.
    static let addWhileDownloadingTitle = "Todavía no puedo añadir libros"
    /// Volver a la bienvenida desde una biblioteca que no bajó.
    static let openWelcome = "Volver a la bienvenida"
    /// Un filtro de la Biblioteca sin libros: el de su estado si lo tiene (A37), si no el general.
    static func noMatch(_ filter: LibraryFilter) -> (title: String, message: String) {
        if case .state(let state) = filter { return state.emptyShelf }
        return noMatch(filter.title)
    }
    static func noMatch(_ what: String) -> (title: String, message: String) {
        ("Ningún libro aquí", "Ningún libro coincide con «\(what.isolated)».")
    }
    /// La salida de un filtro que no deja nada: volver a todos los libros, sin buscar dónde.
    static let showAll = "Ver todos los libros"
    static let noDuplicates = (title: "Sin libros repetidos",
                               message: "No encontré dos libros con el mismo título y un autor parecido, ni con el mismo ISBN.")
    static let chooseBook = (title: "Elige un libro",
                             message: "Haz clic en uno de la tabla para ver y cambiar sus datos.")
}

/// Cómo está una biblioteca sin libros respecto de iCloud (auditoría 4): bajando, ya no la
/// espero, o de verdad vacía. Todo vacío de «no hay libros» sale de aquí, en el iPhone y la Mac.
enum LibraryEmptyKind: Equatable {
    /// Tu biblioteca sigue en iCloud: no es una vacía, y añadir libros los duplicaría.
    case downloading
    /// Esperé y no bajó: puedes añadir libros o volver a la bienvenida.
    case cloudGaveUp
    case noBooks

    init(waitingForCloud: Bool, cloudGaveUp: Bool) {
        self = waitingForCloud ? .downloading : cloudGaveUp ? .cloudGaveUp : .noBooks
    }

    var copy: (title: String, message: String) {
        switch self {
        case .downloading: EmptyCopy.stillDownloading
        case .cloudGaveUp: EmptyCopy.cloudGaveUp
        case .noBooks: EmptyCopy.noBooks
        }
    }

    /// Solo se ofrece añadir libros cuando no estoy bajando la tuya.
    var offersAdd: Bool { self != .downloading }
}

/// El vacío de una biblioteca sin libros en el iPhone: sigue a iCloud (`LibraryEmptyKind`). Mientras
/// bajo tu biblioteca no ofrece «Añadir libros» (la Mesa lo ofrecía y se importaba dos veces).
struct LibraryEmptyState: View {
    let kind: LibraryEmptyKind
    let add: () -> Void
    var welcome: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if kind == .downloading {
                CloudShelfWaiting()
                    .padding(.top, Theme.Space.l)
            } else {
                EmptyShelfArt()
                    .padding(.top, Theme.Space.xxxl)
            }
            if kind == .downloading {
                EmptyView()
            } else if kind.offersAdd {
                EmptyState(title: kind.copy.title, message: kind.copy.message,
                           actionTitle: LibraryAction.addBooks.title, systemImage: LibraryAction.addBooks.symbol, action: add)
            } else {
                EmptyState(title: kind.copy.title, message: kind.copy.message)
            }
            if kind == .cloudGaveUp {
                QuietButton(title: EmptyCopy.openWelcome, action: welcome)
                    .padding(.top, Theme.Space.s)
            }
        }
    }
}

#if os(macOS)
/// Una celda de la tabla de la Mac (MX-B): un renglón que se corta con «…» en vez de partirse
/// o salirse (regla 9). El título del libro en New York, lo demás en la letra de la interfaz;
/// en tinta o en secundario sobre el papel, y en la letra de la selección cuando la fila está elegida.
/// Sus cifras miden lo mismo (regla 4).
struct MacCell: View {
    enum Role { case title, plain, secondary }
    let text: String
    var role: Role = .plain
    @Environment(\.backgroundProminence) private var prominence

    var body: some View {
        Text(text)
            .font(role == .title ? .rowTitle : .body)
            .monospacedDigit()
            .lineLimit(1)
            .truncationMode(.tail)
            .foregroundStyle(prominence == .increased ? Theme.onSelection : role == .secondary ? Theme.secondaryInk : Theme.ink)
            .help(text)
    }
}
/// Un vacío en la Mac: la vista del sistema, con las mismas palabras que el iPhone (`EmptyCopy`).
struct MacEmptyState: View {
    let title: String
    let message: String
    var systemImage = "books.vertical"
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    var secondaryTitle: String? = nil
    var secondaryAction: (() -> Void)? = nil

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            Text(message)
        } actions: {
            if let actionTitle, let action {
                Button(actionTitle, action: action)
            }
            if let secondaryTitle, let secondaryAction {
                Button(secondaryTitle, action: secondaryAction)
            }
        }
    }
}

extension MacEmptyState {
    /// El vacío de la biblioteca en la Mac, con la misma regla que el iPhone (`LibraryEmptyKind`).
    init(library kind: LibraryEmptyKind, add: @escaping () -> Void, welcome: @escaping () -> Void) {
        self.init(title: kind.copy.title, message: kind.copy.message,
                  systemImage: kind == .downloading ? "icloud.and.arrow.down" : "books.vertical",
                  actionTitle: kind.offersAdd ? LibraryAction.addBooks.title : nil, action: kind.offersAdd ? add : nil,
                  secondaryTitle: kind == .cloudGaveUp ? EmptyCopy.openWelcome : nil,
                  secondaryAction: kind == .cloudGaveUp ? welcome : nil)
    }
}

extension View {
    /// Un control de la barra de la ventana en la Mac, en tinta (regla 1): el menú de filtros salía
    /// verde sin ningún filtro puesto. En verde solo cuando hay uno puesto: es «dónde estás» (auditoría 4).
    func macToolbarInk(active: Bool = false) -> some View {
        tint(active ? Theme.accent : Theme.ink)
            .foregroundStyle(active ? Theme.accent : Theme.ink)
    }

    /// La acción principal en la Mac: el botón del sistema en el verde hondo de la acción, el
    /// mismo de `PrimaryButton` en los dos modos (regla 6), una por ventana.
    func macMainAction() -> some View {
        buttonStyle(.borderedProminent).tint(Theme.action)
    }

    /// Una tabla o una lista de la Mac sobre el papel de Gabinete (MX-B): sin el blanco ni las
    /// franjas del sistema; los controles siguen siendo los de macOS.
    func macPaper() -> some View {
        scrollContentBackground(.hidden)
            .alternatingRowBackgrounds(.disabled)
            .background(Theme.paper)
    }

    /// La barra lateral de la Mac: el papel hondo (`sunken`), un poco más oscuro que el de la
    /// tabla, como el de Ajustes; así se separa sin una caja.
    func macSidebarPaper() -> some View {
        scrollContentBackground(.hidden)
            .background(Theme.sunken)
    }

    /// La barra de una ventana de la Mac en papel: el título y la búsqueda sobre el mismo
    /// papel que el contenido, en claro y en oscuro.
    func macWindowPaper() -> some View {
        toolbarBackground(Theme.paper, for: .windowToolbar)
            .toolbarBackground(.visible, for: .windowToolbar)
    }
}

#endif

// MARK: - Avisos (B3, 26 nov 2026: la misma alerta estaba copiada 13 veces)

extension View {
    /// Algo salió mal: el título dice qué («No pude guardar la nota»), el mensaje por qué y
    /// cómo seguir, y un solo botón que dice a dónde vuelves («Volver a la ficha»).
    func errorAlert(_ title: String, message: Binding<String?>, back: String, onBack: @escaping () -> Void = {}) -> some View {
        oneButtonAlert(title, message: message, back: back, onBack: onBack)
    }

    /// Una pregunta antes de hacer algo («¿Borrar la nota?»): un aviso al centro de la página de quien
    /// pregunta (`pageAlert`: con el Duo abierto, en su página, nunca sobre el pliegue) con su botón
    /// para quedarse siempre a la vista (regla 7). Como `confirmationDialog`, en iOS 26 salía como
    /// globo colgado de lo que la abrió, escondía el botón para quedarse y en «Por revisar» apuntaba
    /// a un párrafo (auditoría 8).
    func question<A: View, M: View>(_ title: String, isPresented: Binding<Bool>,
                                    @ViewBuilder actions: @escaping () -> A, @ViewBuilder message: @escaping () -> M) -> some View {
        pageAlert(title, isPresented: isPresented, actions: actions, message: message)
    }

    /// La pregunta sobre algo en particular (el lote de «Por revisar», la carpeta que elegiste): sale con él y al
    /// cerrarse lo deja vacío (`pageAlert(_:item:)`).
    func question<T, A: View, M: View>(_ title: String, item: Binding<T?>,
                                       @ViewBuilder actions: @escaping (T) -> A, @ViewBuilder message: @escaping (T) -> M) -> some View {
        pageAlert(title, item: item, actions: actions, message: message)
    }

    /// Algo que conviene saber (salió bien, o salió a medias): título que dice qué pasó
    /// («Tu nota quedó guardada»), nunca «Aviso» ni «Nota».
    func noticeAlert(_ title: String, message: Binding<String?>, back: String, onBack: @escaping () -> Void = {}) -> some View {
        oneButtonAlert(title, message: message, back: back, onBack: onBack)
    }

    private func oneButtonAlert(_ title: String, message: Binding<String?>, back: String, onBack: @escaping () -> Void) -> some View {
        pageAlert(title, item: message) { _ in
            Button(back, role: .cancel, action: onBack)
        } message: { text in
            Text(text)
        }
    }
}

// MARK: - Estantes (CB-1): guardar, renombrar y borrar, iguales en el iPhone y la Mac

/// «Guardar como estante»: pide el nombre, con uno propuesto a partir de la búsqueda.
/// El campo empieza vacío y propone el nombre como pista (UX-7, 27 nov 2026): con el nombre
/// ya escrito, lo que tecleabas se pegaba a la búsqueda («CorCortázar»). Vacío, se guarda
/// con lo propuesto.
struct SaveShelfAlert: ViewModifier {
    @Binding var query: String?
    let save: (SavedShelf) -> Void
    @State private var name = ""

    func body(content: Content) -> some View {
        let suggested = SavedShelf.suggestedName(for: query ?? "")
        content
            .pageAlert("Guardar como estante", isPresented: Binding(
                get: { query != nil }, set: { if !$0 { query = nil } }
            )) {
                TextField(suggested, text: $name)
                Button("Guardar estante") {
                    let clean = name.trimmingCharacters(in: .whitespaces)
                    if let query, !(clean.isEmpty ? suggested : clean).isEmpty {
                        save(SavedShelf(name: clean.isEmpty ? suggested : clean, query: query))
                    }
                    query = nil
                }
                Button("Dejar sin guardar", role: .cancel) { query = nil }
            } message: {
                // Corto: en un iPhone chico, con la búsqueda entera y el nombre, no cabía.
                Text("Se llena solo con esta búsqueda. Vacío, lo llamo «\(suggested.isolated)».")
            }
            .onChange(of: query) { _, _ in name = "" }
    }
}

/// «Renombrar estante»: el nombre de ahora como pista y el campo vacío, para que lo nuevo
/// no se pegue a lo de antes (UX-7). Vacío, se queda como está.
struct RenameShelfAlert: ViewModifier {
    @Binding var shelf: SavedShelf?
    let save: (SavedShelf) -> Void
    @State private var name = ""

    func body(content: Content) -> some View {
        content
            .pageAlert("Renombrar el estante", isPresented: Binding(
                get: { shelf != nil }, set: { if !$0 { shelf = nil } }
            )) {
                TextField(shelf?.name ?? "", text: $name)
                Button("Guardar nombre") {
                    let clean = name.trimmingCharacters(in: .whitespaces)
                    if var renamed = shelf, !clean.isEmpty {
                        renamed.name = clean
                        save(renamed)
                    }
                    shelf = nil
                }
                Button(SheetWording.leave, role: .cancel) { shelf = nil }
            }
            .onChange(of: shelf) { _, _ in name = "" }
    }
}

/// Borrar un estante se confirma, y dice que los libros se quedan.
struct DeleteShelfConfirmation: ViewModifier {
    @Binding var shelf: SavedShelf?
    let delete: (SavedShelf) -> Void

    func body(content: Content) -> some View {
        content
            .question("¿Borrar el estante «\((shelf?.name ?? "").isolated)»?", isPresented: Binding(
                get: { shelf != nil }, set: { if !$0 { shelf = nil } }
            )) {
                Button("Borrar el estante", role: .destructive) {
                    if let shelf { delete(shelf) }
                    shelf = nil
                }
                Button("Conservar el estante", role: .cancel) { shelf = nil }
            } message: {
                Text("Tus libros se quedan donde están; solo se va el estante.")
            }
    }
}

extension View {
    func saveShelfAlert(query: Binding<String?>, save: @escaping (SavedShelf) -> Void) -> some View {
        modifier(SaveShelfAlert(query: query, save: save))
    }

    func renameShelfAlert(_ shelf: Binding<SavedShelf?>, save: @escaping (SavedShelf) -> Void) -> some View {
        modifier(RenameShelfAlert(shelf: shelf, save: save))
    }

    func deleteShelfConfirmation(_ shelf: Binding<SavedShelf?>, delete: @escaping (SavedShelf) -> Void) -> some View {
        modifier(DeleteShelfConfirmation(shelf: shelf, delete: delete))
    }
}

// MARK: - Fechas y números en español

extension Locale {
    /// La app está en español, aunque el dispositivo esté en otro idioma.
    static let gabinete = Locale(identifier: "es_MX")
    /// Para cifras compactas: «17,8 mil» (con es_MX saldría «17.8 k»).
    static let gabineteNumbers = Locale(identifier: "es")
}

extension Date {
    /// Fecha en español: `fecha.es(.dateTime.day().month(.wide))` → «22 de noviembre».
    func es(_ style: Date.FormatStyle) -> String {
        formatted(style.locale(.gabinete))
    }

    /// La fecha corta, igual en toda la app: «3 oct 2024».
    var esShort: String { es(.dateTime.day().month(.abbreviated).year()) }
    /// Día y mes: «12 nov».
    var esDayMonth: String { es(.dateTime.day().month(.abbreviated)) }
    /// En cifras, para una columna angosta: «26/11/26».
    var esNumeric: String { es(.dateTime.day(.twoDigits).month(.twoDigits).year(.twoDigits)) }
}

extension Double {
    /// El entero más cercano, o nada si no es finito o se sale de ±1e9: `Int(inf)` o
    /// `Int(1e20)` cierran la app (C5, 26 nov 2026: un tomo «inf» la cerraba en cada arranque).
    var safeInt: Int? {
        guard isFinite, Swift.abs(self) < 1e9 else { return nil }
        return Int(rounded())
    }

    /// 57 (de 0,57), redondeado igual en toda la app.
    var percentNumber: Int { Int((Swift.min(1, Swift.max(0, self)) * 100).rounded()) }

    /// «57 %»: con espacio (como en español) que no se parte, igual en toda la app.
    /// Antes la Mesa decía «2 %» y el lector «3%» del mismo libro.
    var percentText: String { "\(percentNumber)\u{00A0}%" }

    /// Segundos en milisegundos, para las esperas que se mandan al lector web.
    var milliseconds: Int { Int((self * 1000).rounded()) }
}

// MARK: - Sesiones de lectura

/// Cómo se escriben los números de una sesión.
enum ReadingFormat {
    /// «840», «4,4 mil», «1,1 M».
    static func words(_ count: Int) -> String {
        count.formatted(.number.notation(.compactName).precision(.fractionLength(0...1)).locale(.gabineteNumbers))
    }

    /// «19:37» (minutos y segundos), para la sesión en curso.
    static func clock(_ seconds: TimeInterval) -> String {
        let total = Swift.max(0, seconds.safeInt ?? 0)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    /// El año en números romanos (MMXXVI), para el rótulo del diario.
    static func roman(_ number: Int) -> String {
        let table: [(Int, String)] = [(1000, "M"), (900, "CM"), (500, "D"), (400, "CD"), (100, "C"), (90, "XC"),
                                      (50, "L"), (40, "XL"), (10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")]
        var rest = number
        var text = ""
        for (value, letters) in table {
            while rest >= value { text += letters; rest -= value }
        }
        return text
    }

    /// «20 min», «1 h 21 min».
    static func duration(_ seconds: TimeInterval) -> String {
        let minutes = Swift.max(0, (seconds / 60).safeInt ?? 0)
        if minutes < 60 { return "\(minutes) min" }
        return minutes % 60 == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(minutes % 60) min"
    }
}

/// Tres números grandes en serif con su leyenda («4,4 mil · palabras»).
struct StatTrio: View {
    struct Item: Identifiable {
        let value: String
        let label: String
        var id: String { label }
    }

    let items: [Item]
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.windowLayout) private var window

    var body: some View {
        // Con la letra más grande, una cifra bajo otra: en un tercio de pantalla «6,5 mil» se
        // cortaba en «6,5…» y «PALABRAS» se partía a media palabra (auditoría 2).
        let stacked = typeSize.isAccessibilitySize
        // Lado a lado, cada cifra con su aire: sin él «PALABRAS/MIN» tocaba la orilla y las cifras se
        // juntaban (ronda 3, A49).
        AdaptiveStack(rowAlignment: .top, spacing: stacked ? Theme.Space.l : Theme.Space.s) {
            ForEach(items) { item in
                VStack(alignment: stacked ? .leading : .center, spacing: Theme.Space.xs) {
                    // En una ventana baja, la cifra de la ventana baja: en la columna del Duo cerrado
                    // acostado «6,5 mil», «13 min» y «231» casi se tocaban (ronda 10, A21).
                    Text(item.value)
                        .font(window.isShort ? .bookTitleShort : .bookTitle)
                        .monospacedDigit()
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Emphasis.labelMinScale)
                    // En un tercio de pantalla, la leyenda larga baja a otro renglón: antes
                    // «LIBROS TERMI…» se cortaba (UX-4c).
                    CapsText(text: item.label, lines: Theme.Size.labelLines)
                        .multilineTextAlignment(stacked ? .leading : .center)
                }
                .frame(maxWidth: .infinity, alignment: stacked ? .leading : .center)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// La sesión como una barra partida en sus etapas.
struct StageBar: View {
    let segments: [StageSegment]
    var height = Theme.Size.stageBar

    var body: some View {
        GeometryReader { geometry in
            let total = max(segments.reduce(0) { $0 + $1.duration }, 1)
            HStack(spacing: Theme.Size.stageGap) {
                ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                    Rectangle()
                        .fill(Theme.stage(segment.stage))
                        .frame(width: max(geometry.size.width * segment.duration / total - Theme.Size.stageGap, Theme.Size.stageGap))
                }
            }
        }
        .frame(height: height)
        .clipShape(Capsule())
        .accessibilityHidden(true)
    }
}

/// Leyenda de las etapas con su tiempo («Inmersa 8 min»).
struct StageLegend: View {
    let seconds: (ReadingStage) -> TimeInterval

    var body: some View {
        FlowRow {
            ForEach(ReadingStage.allCases.reversed(), id: \.self) { stage in
                let time = seconds(stage)
                if time >= 30 {
                    HStack(spacing: Theme.Space.xs) {
                        RoundedRectangle(cornerRadius: Theme.Radius.swatch)
                            .fill(Theme.stage(stage))
                            .frame(width: Theme.Size.legendSwatch, height: Theme.Size.legendSwatch)
                            // «Interrumpida» es del color de las pistas: sin su filo no se veía (ronda 3, A53).
                            .overlay { RoundedRectangle(cornerRadius: Theme.Radius.swatch).stroke(Theme.tertiaryInk, lineWidth: Theme.Size.hairline) }
                        Text("\(stage.title) \(ReadingFormat.duration(time))")
                    }
                }
            }
        }
        .font(.caption)
        .foregroundStyle(Theme.secondaryInk)
    }
}

/// Fila que pasa a la siguiente línea cuando no cabe.
struct FlowRow<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Theme.Space.l) { content }
            VStack(alignment: .leading, spacing: Theme.Space.xs) { content }
        }
    }
}

/// Las etapas en el tiempo: una fila por etapa, de interrumpida (arriba) a inmersa.
struct StageChart: View {
    let segments: [StageSegment]
    /// Una fila por etapa y una más para las horas.
    private let chartRows = ReadingStage.allCases.count + 1

    var body: some View {
        Chart(Array(segments.enumerated()), id: \.offset) { _, segment in
            RectangleMark(
                xStart: .value("Inicio", segment.start),
                xEnd: .value("Fin", segment.end),
                y: .value("Etapa", segment.stage.title),
                height: .fixed(Theme.Size.stageMark)
            )
            .foregroundStyle(Theme.stage(segment.stage))
            .cornerRadius(Theme.Radius.cover)
        }
        .chartYScale(domain: ReadingStage.allCases.map(\.title))
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { _ in
                AxisValueLabel(format: .dateTime.hour().minute().locale(.gabinete))
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { _ in AxisValueLabel() }
        }
        .chartPlotStyle { $0.background(Theme.paper) }
        .frame(height: Theme.Size.stageChart(rows: chartRows))
        .accessibilityLabel("Etapas de la sesión en el tiempo")
    }
}

/// El contador de palabras del lector: discreto, en verde hoja, abajo a la izquierda.
struct WordCounter: View {
    let words: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Space.s) {
                Circle().fill(Theme.accent).frame(width: Theme.Size.legendSwatch, height: Theme.Size.legendSwatch)
                Text(ReadingFormat.words(words))
                    .monospacedDigit()
            }
            .font(.captionStrong)
            .foregroundStyle(Theme.accent)
            .padding(.horizontal, Theme.Space.rowY)
            .frame(minHeight: Theme.Size.tapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("\(words.counted("palabra", "palabras")) en esta sesión. Ver la sesión")
    }
}

// MARK: - Lector y audio

/// La sesión en una línea dentro del panel; tocándola, su tarjeta.
struct SessionLine: View {
    @ObservedObject var tracker: SessionTracker
    /// En la fila del capítulo: solo las palabras y la flecha.
    var compact = false
    let action: () -> Void

    var body: some View {
        // En la tarjeta del lector, nada hasta la primera palabra: «0 palabras ›» al abrir el
        // libro parecía un error.
        if compact && tracker.words == 0 { EmptyView() } else { line }
    }

    private var line: some View {
        Button(action: action) {
            HStack(spacing: Theme.Space.s) {
                // Sin punto: el verde solo en el dato, las palabras de esta sesión.
                // En la tarjeta del lector, en gris como la página; en la hoja de la sesión, el dato en verde.
                Text("\(Text(compact ? "" : "Esta sesión · "))\(Text(tracker.words.counted("palabra", "palabras", shown: ReadingFormat.words(tracker.words))).foregroundStyle(compact ? Theme.ink.opacity(Theme.Emphasis.glassText) : Theme.accent))")
                    .monospacedDigit()
                    .lineLimit(1)
                if !compact { Spacer(minLength: 0) }
                Image(systemName: "chevron.right").font(.captionMedium)
            }
            .font(compact ? .footnote : .footnoteMedium)
            .foregroundStyle(Theme.ink.opacity(Theme.Emphasis.glassText))
            .frame(minHeight: Theme.Size.tapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Ver la sesión")
    }
}

/// Muestra del pie: un recorte chico de la parte de abajo de la página, con el
/// papel y la tinta del libro, dos renglones insinuados y el pie tal como se
/// leerá. Sin tarjeta ni nombre debajo: el recorte ya dice cómo se verá (el
/// nombre lo lee VoiceOver). La elegida lleva filo de tinta y palomita: no solo
/// el color dice cuál es.
struct FooterPreview: View {
    let name: String
    let text: String
    let paper: Color
    let ink: Color
    var available = true
    var selected = false

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Theme.Radius.inset, style: .continuous) }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            // El primero deja sitio a la palomita; el segundo cierra el párrafo.
            ghost.padding(.trailing, Theme.Space.l)
            ghost.padding(.trailing, Theme.Space.xxl)
            Spacer(minLength: 0)
            Text(text)
                .font(.captionMedium)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(Theme.Emphasis.labelMinScale)
                .foregroundStyle(ink.opacity(available ? Theme.Emphasis.folio : Theme.Emphasis.folioMuted))
                .frame(maxWidth: .infinity)
                .contentTransition(.numericText())
        }
        .padding(Theme.Space.s)
        // Crece con el tamaño de texto de iOS: el pie nunca se corta.
        .frame(maxWidth: .infinity, minHeight: Theme.Size.footerPreview)
        .background(paper, in: shape)
        .overlay {
            shape.strokeBorder(selected ? ink : ink.opacity(Theme.Emphasis.ghost),
                               lineWidth: selected ? Theme.Size.selection : Theme.Size.hairline)
        }
        .overlay(alignment: .topTrailing) {
            if selected {
                Image(systemName: "checkmark.circle.fill")
                    .font(.badge)
                    .foregroundStyle(ink)
                    .background(Circle().fill(paper))
                    .padding(Theme.Space.xs)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(text)
        // Al elegir: el filo y la palomita llegan con un resorte corto. Al presionar,
        // se hunde (PressableStyle); todas miden siempre lo mismo.
        .animation(Theme.Motion.select, value: selected)
    }

    private var ghost: some View {
        Capsule().fill(ink.opacity(Theme.Emphasis.ghost)).frame(height: Theme.Size.ghostLine)
    }
}

/// Lectura guiada (LG-B): todo menos el renglón que lees queda en penumbra,
/// con el papel del libro encima. La guía viaja con un resorte corto.
/// Dónde va el renglón: su alto y, con dos páginas, el ancho de la página donde está (`nil`, todo
/// el ancho): la guía aclara un solo renglón aunque haya otro a la misma altura en la otra página.
struct GuideBand: Equatable {
    let rows: ClosedRange<CGFloat>
    var across: ClosedRange<CGFloat>? = nil
}

struct GuideShade: View {
    let band: GuideBand
    let paper: Color
    /// Con Reducir movimiento el renglón salta al siguiente sin resorte.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let rows = band.rows
            // La página del renglón llega de orilla a orilla: se aclara solo su texto, sin los márgenes
            // de la página. Con la página entera, la sombra del lomo asomaba como una franja gris a la
            // izquierda del renglón (ronda 3, A22).
            let page = band.across ?? 0...proxy.size.width
            let across = (page.lowerBound + Theme.Reader.textMargin)...max(page.lowerBound + Theme.Reader.textMargin,
                                                                             page.upperBound - Theme.Reader.textMargin)
            VStack(spacing: 0) {
                paper.frame(height: max(Theme.Size.collapsed, rows.lowerBound))
                // Solo el renglón se aclara: las orillas siguen en penumbra, para que la
                // sombra de la página en la orilla no asome como una franja gris (auditoría 8).
                HStack(spacing: 0) {
                    paper.frame(width: max(Theme.Size.collapsed, across.lowerBound))
                    Color.clear.frame(width: max(Theme.Size.collapsed, across.upperBound - across.lowerBound))
                    paper.frame(width: max(Theme.Size.collapsed, proxy.size.width - across.upperBound))
                }
                .frame(height: rows.upperBound - rows.lowerBound)
                paper.frame(height: max(Theme.Size.collapsed, proxy.size.height - rows.upperBound))
            }
            .opacity(Theme.Reader.guideShade)
        }
        .animation(Theme.Motion.unlessReduced(Theme.Motion.select, reduceMotion), value: band)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// La hendidura: el pedazo que se lee, grande, con la letra del libro. Palabra
/// por palabra (HE-A) lleva su letra de enfoque en verde, siempre en el mismo
/// lugar de la ranura para que el ojo no se mueva; por frase (HE-B), centrada.
struct SlitText: View {
    let text: String
    let focus: Int?
    let ink: Color

    var body: some View {
        if let focus, focus < text.count {
            let characters = Array(text)
            // La letra de enfoque queda al centro: lo de antes a la izquierda, lo demás a la derecha.
            HStack(spacing: 0) {
                Text(String(characters[..<focus]))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                Text(String(characters[focus])).foregroundStyle(Theme.highlight)
                Text(String(characters[(focus + 1)...]))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .font(.bookTitle)
            .foregroundStyle(ink)
            .lineLimit(1)
        } else {
            Text(text)
                .font(.bookTitle)
                .foregroundStyle(ink)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }
}

/// En continuo, bajo el pie: una rayita corta con la tinta del libro que se llena
/// con lo leído del capítulo. Quieta; en lugar de la barra de desplazamiento (SC-C).
struct ChapterLine: View {
    let done: Double
    let ink: Color

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(ink.opacity(Theme.Emphasis.ghost))
            Capsule().fill(ink)
                .frame(width: Theme.Reader.chapterLine * min(max(done, 0), 1))
        }
        .frame(width: Theme.Reader.chapterLine, height: Theme.Size.progress)
        .animation(Theme.Motion.standard, value: done)
        .accessibilityElement()
        .accessibilityLabel("Capítulo")
        .accessibilityValue(done.percentText)
    }
}

/// Barra de avance del lector: un riel fino, lo leído en tinta y una perilla
/// chica. Se arrastra o se toca en cualquier punto; el área de toque es alta.
struct ScrubberBar: View {
    let value: Double
    var enabled = true
    let onChange: (Double) -> Void
    let onEnd: () -> Void
    @State private var dragging = false
    @State private var vertical = false
    /// El dedo sigue en la barra. Si iOS cancela el arrastre (en «Seguido» el PDF se quedaba con el toque),
    /// no llega `onEnded`: el número cambiaba y la hoja no (5 dic 2026). Al soltarse, igual se va.
    @GestureState private var touching = false

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let clamped = min(max(value, 0), 1)
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.ink.opacity(Theme.Emphasis.scrubberTrack)).frame(height: Theme.Size.stageBarThin)
                Capsule().fill(Theme.ink).frame(width: max(width * clamped, Theme.Size.stageBarThin), height: Theme.Size.stageBarThin)
                Circle().fill(Theme.ink)
                    .frame(width: Theme.Size.scrubberKnob, height: Theme.Size.scrubberKnob)
                    .scaleEffect(dragging ? Theme.Emphasis.knobGrow : Theme.Emphasis.rest)
                    .offset(x: (width - Theme.Size.scrubberKnob) * clamped)
                    .animation(Theme.Motion.select, value: dragging)
            }
            .frame(maxHeight: .infinity)
            // Se toca en 44 pt de alto aunque se vea fina: el área crece fuera de su lugar.
            .contentShape(Rectangle().inset(by: -Theme.Size.scrubberReach))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($touching) { _, touching, _ in touching = true }
                    .onChanged { drag in
                        guard enabled, width > 0, !vertical else { return }
                        let dx = abs(drag.translation.width), dy = abs(drag.translation.height)
                        if !dragging {
                            // Hasta saber hacia dónde va el dedo no se mueve nada: subir
                            // el panel por encima de la barra ya no la arrastra.
                            guard max(dx, dy) > Theme.Size.dragSlop else { return }
                            guard dx >= dy else { vertical = true; return }
                            dragging = true
                        }
                        onChange(min(max(drag.location.x / width, 0), 1))
                    }
                    .onEnded { drag in
                        defer { dragging = false; vertical = false }
                        guard enabled, width > 0, !vertical else { return }
                        if !dragging { onChange(min(max(drag.location.x / width, 0), 1)) }
                        onEnd()
                    }
            )
            .onChange(of: touching) { _, now in
                // Cancelado a medio arrastre: va a donde quedó el dedo, como al soltar.
                guard !now, dragging else { return }
                dragging = false; vertical = false
                onEnd()
            }
        }
        .frame(height: Theme.Size.scrubberHeight)
        .opacity(enabled ? Theme.Emphasis.rest : Theme.Emphasis.pressed)
        .accessibilityElement()
        .accessibilityAdjustableAction { direction in
            let step = Theme.Reader.scrubStep
            onChange(min(max(value + (direction == .increment ? step : -step), 0), 1))
            onEnd()
        }
    }
}

/// Botón en cápsula del panel del lector («Guiada», «Escuchar»). El destacado va en tinta.
struct ReaderPillButton: View {
    let title: String
    let systemImage: String
    var prominent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .foregroundStyle(prominent ? Theme.onInk : Theme.ink)
                .frame(maxWidth: .infinity, minHeight: Theme.Size.tapTarget)
                .background(prominent ? Theme.ink : Theme.field, in: Capsule())
        }
        .font(.subheadlineMedium)
        .buttonStyle(.plain)
    }
}

/// Reproducir o pausar, con el avance del capítulo en un anillo verde.
struct PlayRingButton: View {
    let playing: Bool
    let progress: Double
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().stroke(Theme.track, lineWidth: Theme.Size.quoteRule)
                Circle().trim(from: 0, to: progress)
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: Theme.Size.quoteRule, lineCap: .round))
                    .rotationEffect(Theme.Size.ringStart)
                Image(systemName: playing ? "pause.fill" : "play.fill")
                    .font(.subheadlineStrong)
            }
            .frame(width: Theme.Size.playRing, height: Theme.Size.playRing)
            // El anillo mide 38; se toca en 44.
            .sizeTarget()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(playing ? "Pausa" : "Reproducir")
    }
}

/// Tres barras que se mueven: hay audio sonando.
struct EqualizerBars: View {
    var body: some View {
        HStack(alignment: .bottom, spacing: Theme.Space.xxs) {
            ForEach(Theme.Size.equalizerBars, id: \.self) { height in
                Capsule()
                    .fill(Theme.accent)
                    .frame(width: Theme.Size.equalizerBar, height: Theme.Size.equalizerHeight * height)
                    .phaseAnimator([Theme.Emphasis.rest, Theme.Emphasis.equalizerLow]) { bar, phase in
                        bar.scaleEffect(y: phase, anchor: .bottom)
                    } animation: { _ in Theme.Motion.equalizer(height) }
            }
        }
        .frame(height: Theme.Size.equalizerHeight, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Esquinas de portada para una imagen que hace de portada.
    func coverShape() -> some View {
        clipShape(RoundedRectangle(cornerRadius: Theme.Radius.cover))
    }
}

/// «Recientes ⇅»: texto primero, icono después.
struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Theme.Space.xs) {
            configuration.title
            configuration.icon.font(.badge)
        }
    }
}

// MARK: - Diario de lectura

extension ReadingDay {
    /// Intensidad del día en el calendario: nada, poco… mucho (como las etapas).
    var level: ReadingStage? {
        switch seconds {
        case ..<60: nil
        case ..<Theme.Reader.longSession: .skimming
        case ..<(40 * 60): .light
        case ..<(55 * 60): .active
        default: .immersed
        }
    }
}

/// Una barra por día (lunes a domingo), partida en etapas; hoy, en tinta.
struct WeekBars: View {
    let days: [ReadingDay]
    var today = Date()

    private var most: TimeInterval { max(days.map(\.seconds).max() ?? 0, 1) }
    private let stacked: [ReadingStage] = [.skimming, .light, .active, .immersed]

    var body: some View {
        VStack(spacing: Theme.Space.s) {
            HStack(alignment: .bottom, spacing: Theme.Space.s) {
                ForEach(days) { day in
                    VStack(spacing: 0) {
                        if day.seconds < 60 {
                            Rectangle().fill(Theme.track).frame(height: Theme.Size.progress)
                        } else {
                            ForEach(stacked, id: \.self) { stage in
                                Rectangle()
                                    .fill(Theme.stage(stage))
                                    .frame(height: Theme.Size.weekChart * day.seconds(in: stage) / most)
                            }
                        }
                    }
                    .frame(width: Theme.Size.weekBar)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.cover))
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: Theme.Size.weekChart, alignment: .bottom)
            .overlay(alignment: .bottom) { Hairline() }
            HStack(spacing: Theme.Space.s) {
                ForEach(days) { day in
                    let isToday = Calendar.current.isDate(day.date, inSameDayAs: today)
                    Text(day.date.es(.dateTime.weekday(.narrow)).uppercased())
                        .font(isToday ? .captionStrong : .caption)
                        .foregroundStyle(isToday ? Theme.ink : Theme.tertiaryInk)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(days.map { "\($0.date.es(.dateTime.weekday(.wide))): \(ReadingFormat.duration($0.seconds))" }.joined(separator: ", "))
    }
}

/// El mes como calendario: cada día, un círculo más oscuro cuanto más leíste; hoy con anillo.
struct MonthCalendar: View {
    let days: [ReadingDay]
    var today = Date()

    /// Los huecos, los días y el renglón de arriba, cada uno con su identidad (`MonthGrid`).
    private var grid: MonthGrid { MonthGrid(days: days.map(\.date)) }

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
        let grid = self.grid
        VStack(spacing: Theme.Space.s) {
            // L M M J V S D, del lunes al domingo, como el renglón de la semana. En su propia
            // rejilla: en la de los días, el domingo 1 tenía la misma identidad que el día 1 y lo borraba.
            LazyVGrid(columns: columns, spacing: Theme.Space.s) {
                ForEach(grid.weekdays, id: \.self) { day in
                    Text(day.es(.dateTime.weekday(.narrow)).uppercased())
                        .font(.caption)
                        .foregroundStyle(Theme.tertiaryInk)
                        .accessibilityHidden(true)
                }
            }
            LazyVGrid(columns: columns, spacing: Theme.Space.s) {
                ForEach(grid.cells) { cell in
                    switch cell {
                    case .blank: Color.clear.frame(height: Theme.Size.dayCell)
                    case .day(let index): dayCell(days[index])
                    }
                }
            }
            HStack(spacing: Theme.Space.s) {
                Text("Menos")
                ForEach([ReadingStage.skimming, .light, .active, .immersed], id: \.self) { stage in
                    Circle().fill(Theme.stage(stage)).frame(width: Theme.Size.legendSwatch, height: Theme.Size.legendSwatch)
                        .overlay { Circle().stroke(Theme.tertiaryInk, lineWidth: Theme.Size.hairline) }
                }
                Text("Más tiempo")
            }
            .font(.caption)
            .foregroundStyle(Theme.secondaryInk)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func dayCell(_ day: ReadingDay) -> some View {
        let future = day.date > today
        let isToday = Calendar.current.isDate(day.date, inSameDayAs: today)
        return Text(day.date.es(.dateTime.day()))
            .font(.footnote)
            .monospacedDigit()
            .foregroundStyle(future ? Theme.tertiaryInk : (day.level.map { $0 == .active || $0 == .immersed } == true ? Theme.paper : Theme.ink))
            .frame(width: Theme.Size.dayCell, height: Theme.Size.dayCell)
            .background(day.level.map(Theme.stage) ?? Color.clear, in: Circle())
            .overlay { if isToday { Circle().stroke(Theme.ink, lineWidth: Theme.Size.selection) } }
            .accessibilityLabel("\(day.date.es(.dateTime.day().month(.wide))): \(ReadingFormat.duration(day.seconds))")
    }
}

/// El año: una barra por mes; el actual, en verde hoja.
struct YearBars: View {
    let months: [TimeInterval]
    var current: Int

    private static let initials = ["E", "F", "M", "A", "M", "J", "J", "A", "S", "O", "N", "D"]

    var body: some View {
        let most = max(months.max() ?? 0, 1)
        VStack(spacing: Theme.Space.s) {
            HStack(alignment: .bottom, spacing: Theme.Space.s) {
                ForEach(Array(months.enumerated()), id: \.offset) { index, seconds in
                    Rectangle()
                        .fill(index == current ? Theme.accent : (seconds > 0 ? Theme.stage(.light) : Theme.track))
                        .frame(height: seconds > 0 ? Theme.Size.yearChart * seconds / most : Theme.Size.progress)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.cover))
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: Theme.Size.yearChart, alignment: .bottom)
            .overlay(alignment: .bottom) { Hairline() }
            HStack(spacing: Theme.Space.s) {
                ForEach(Array(Self.initials.enumerated()), id: \.offset) { index, letter in
                    Text(letter)
                        .font(index == current ? .captionStrong : .caption)
                        .foregroundStyle(index == current ? Theme.ink : Theme.tertiaryInk)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tiempo leyendo por mes")
    }
}

/// Un texto con tope de renglones que, si no cabe, termina en «…» después de una palabra entera:
/// «Don Quijote de la…», nunca «Don Quijote de la Manc…» (regla 9, ronda 1 del Duo). Prueba el
/// texto entero y luego quitándole palabras del final (`WordTailLayout`, búsqueda binaria); si ni la
/// primera palabra cabe, el corte de siempre.
struct WordTailText: View {
    let text: AttributedString
    let lines: Int

    init(_ text: String, lines: Int = 1) { self.init(AttributedString(text), lines: lines) }

    init(_ text: AttributedString, lines: Int = 1) {
        self.text = text
        self.lines = max(1, lines)
    }

    var body: some View {
        WordTailLayout {
            // El tope: el alto de `lines` renglones en esta letra.
            Text(Array(repeating: "X", count: lines).joined(separator: "\n")).lineLimit(nil)
            ForEach(Array(Self.candidates(text).enumerated()), id: \.offset) { Text($0.element).lineLimit(nil) }
            Text(text).lineLimit(lines).truncationMode(.tail)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(text))
    }

    /// El texto entero y luego cada vez con una palabra menos, terminado en «…» (sin la coma ni el
    /// punto que quedaban antes de él).
    static func candidates(_ text: AttributedString) -> [AttributedString] {
        var result = [text]
        let characters = text.characters
        var ends: [AttributedString.Index] = []
        var index = characters.startIndex
        var inWord = false
        while index < characters.endIndex {
            let space = characters[index].isWhitespace
            if space, inWord { ends.append(index) }
            inWord = !space
            index = characters.index(after: index)
        }
        for end in ends.reversed() {
            var cut = AttributedString(text[characters.startIndex..<end])
            while let last = cut.characters.last, ",;:·—–-".contains(last) {
                cut.characters.removeLast()
            }
            cut.append(AttributedString("…"))
            result.append(cut)
        }
        return result
    }
}

/// Acomoda `WordTailText`: el primer hijo da el alto tope, los de en medio son los candidatos (del
/// más largo al más corto) y el último, el corte de siempre. Solo se dibuja el que cabe.
private struct WordTailLayout: Layout {
    private func chosen(_ width: CGFloat?, _ subviews: Subviews) -> Int {
        guard subviews.count > 2 else { return subviews.count - 1 }
        let proposal = ProposedViewSize(width: width, height: nil)
        let limit = subviews[0].sizeThatFits(proposal).height + 1
        // Menos palabras siempre cabe mejor: la primera que cabe, por búsqueda binaria.
        var low = 1, high = subviews.count - 2, best = subviews.count - 1
        while low <= high {
            let middle = (low + high) / 2
            if subviews[middle].sizeThatFits(proposal).height <= limit {
                best = middle
                high = middle - 1
            } else {
                low = middle + 1
            }
        }
        return best
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let pick = chosen(proposal.width, subviews)
        return subviews[pick].sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let pick = chosen(bounds.width, subviews)
        for (index, subview) in subviews.enumerated() {
            if index == pick {
                subview.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: nil))
            } else {
                // Fuera de la ventana: no se ven ni se leen (la etiqueta es la del texto entero).
                subview.place(at: CGPoint(x: -Theme.Size.offstage, y: -Theme.Size.offstage), proposal: .zero)
            }
        }
    }

    /// El primer y el último renglón son los del texto que se ve. Sin esto la fila alineada por renglón
    /// (`SearchResultRow`, `.firstTextBaseline`) tomaba el de una copia escondida fuera de la ventana y
    /// el pasaje se dibujaba lejos: los resultados de buscar en el libro salían en blanco (ronda 4, A26).
    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize,
                           subviews: Subviews, cache: inout ()) -> CGFloat? {
        guard !subviews.isEmpty else { return nil }
        let pick = chosen(bounds.width, subviews)
        return bounds.minY + subviews[pick].dimensions(in: ProposedViewSize(width: bounds.width, height: nil))[guide]
    }
}

/// Una sesión en una lista: cuándo, palabras y avance, y su duración.
struct SessionRow: View {
    let session: ReadingSession
    /// El libro, si la lista mezcla libros.
    var bookTitle: String? = nil

    var body: some View {
        HStack(alignment: .center, spacing: Theme.Space.l) {
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                let when = session.start.es(.dateTime.weekday(.abbreviated).day().hour().minute())
                if let bookTitle {
                    // Cuándo, chico y en un renglón arriba, y el libro abajo: lado a lado, en una columna
                    // angosta la fecha se partía en dos y el «·» quedaba pegado al título (ronda 3, A8).
                    Text(when)
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryInk)
                    WordTailText(bookTitle.isolated)
                        .font(.rowTitle)
                        .foregroundStyle(Theme.ink)
                } else {
                    Text(when)
                        .font(.subheadline)
                        .foregroundStyle(Theme.ink)
                }
                DotLine(parts: [session.words.counted("palabra", "palabras", shown: ReadingFormat.words(session.words)),
                                "\(session.fromFraction.percentNumber) → \(session.toFraction.percentText)"])
                    .font(.footnote)
                    .foregroundStyle(Theme.tertiaryInk)
            }
            Spacer(minLength: 0)
            Text(ReadingFormat.duration(session.readingSeconds))
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(Theme.secondaryInk)
        }
        .padding(.vertical, Theme.Space.rowY)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { Hairline() }
    }
}

/// Tarjeta para compartir una sesión: verde fichero, la marca, el libro, una cita opcional,
/// las etapas y los números. Se manda como imagen.
struct ShareCard: View {
    let session: ReadingSession
    let title: String
    let author: String
    var quote: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("GABINETE")
                .font(.sectionLabel)
                .spaced(Theme.Tracking.sectionLabel, "GABINETE")
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                Text(title).font(.rowTitleMedium)
                Text(author).font(.footnote).opacity(Theme.Emphasis.secondary)
            }
            .padding(.top, Theme.Space.xl)
            if let quote {
                Text("«\(quote.isolated)»")
                    .font(.quote)
                    .lineLimit(Theme.Size.shareQuoteLines)
                    .padding(.top, Theme.Space.l)
            }
            Spacer(minLength: Theme.Space.l)
            StageBar(segments: session.segments)
            HStack(alignment: .firstTextBaseline) {
                cardNumber(ReadingFormat.duration(session.readingSeconds), "")
                Spacer()
                cardNumber(ReadingFormat.words(session.words), "palabras")
                Spacer()
                cardNumber(ReadingFormat.duration(session.seconds(in: .immersed)), "inmersa")
            }
            .padding(.top, Theme.Space.l)
        }
        .foregroundStyle(Theme.onAccent)
        .padding(Theme.Space.xl)
        .frame(width: Theme.Size.shareCard.width, height: Theme.Size.shareCard.height, alignment: .topLeading)
        .background(Theme.accent, in: RoundedRectangle(cornerRadius: Theme.Radius.tile))
    }

    private func cardNumber(_ value: String, _ label: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.xs) {
            Text(value).font(.rowTitleMedium).monospacedDigit()
            if !label.isEmpty { Text(label).font(.caption).opacity(Theme.Emphasis.secondary) }
        }
    }

    /// La tarjeta como imagen, para compartirla.
    @MainActor
    func image(scale: CGFloat = Theme.Size.shareScale) -> Image? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = scale
        #if os(iOS)
        return renderer.uiImage.map(Image.init(uiImage:))
        #else
        return renderer.nsImage.map(Image.init(nsImage:))
        #endif
    }
}

/// Compartir una sesión como imagen.
struct ShareSessionButton: View {
    let card: ShareCard

    var body: some View {
        if let image = card.image() {
            ShareLink(item: image, preview: SharePreview("Sesión de lectura", image: image)) {
                Image(systemName: "square.and.arrow.up")
            }
            .accessibilityLabel("Compartir la sesión")
        }
    }
}

// MARK: - Herramientas del lector

/// Una entrada del índice del libro: sangría por nivel y, si es donde vas, un punto verde.
struct ContentsRow: View {
    let label: String
    var depth = 0
    var isCurrent = false

    var body: some View {
        HStack(spacing: Theme.Space.s) {
            Text(label)
                .font(depth == 0 ? .rowTitle : .subheadline)
                .foregroundStyle(depth == 0 ? Theme.ink : Theme.secondaryInk)
                .multilineTextAlignment(.leading)
            Spacer(minLength: Theme.Space.s)
            if isCurrent {
                Circle().fill(Theme.accent).frame(width: Theme.Size.legendSwatch, height: Theme.Size.legendSwatch)
                    .accessibilityLabel("Aquí vas")
            }
        }
        .padding(.leading, Theme.Space.indent(depth))
        .padding(.vertical, Theme.Space.rowY)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { Hairline() }
    }
}

/// Un resultado de buscar en el libro: el capítulo y el texto alrededor, con lo buscado resaltado.
struct SearchResultRow: View {
    let before: String
    let match: String
    let after: String
    /// «pág. 22» a la derecha (o el porcentaje si el libro no trae páginas).
    let place: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.l) {
            // Lo encontrado en verde y en negritas, como en la Biblioteca (`Found`).
            WordTailText(Found.marked(Self.lead(before) + match + Self.tail(after), match), lines: Theme.Size.resultLines)
                .font(.prose)
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(place)
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(Theme.secondaryInk)
        }
        .padding(.vertical, Theme.Space.rowY)
        .frame(maxWidth: .infinity, minHeight: Theme.Size.tapTarget, alignment: .leading)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { Hairline() }
    }

    /// Lo que se quita de los bordes de un pasaje cortado: espacios y puntos suspensivos.
    private static let cut = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ".…"))

    /// Un pasaje es un solo renglón corrido: los saltos de línea del libro se vuelven espacios.
    private static func flat(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline).joined(separator: " ")
    }

    /// El texto de foliate ya puede traer «...» o «…»: se quitan y se pone uno solo,
    /// y ninguno si el pasaje empieza o termina ahí.
    static func lead(_ text: String) -> String {
        let core = flat(text).trimmingCharacters(in: Self.cut)
        return core.isEmpty ? "" : "…" + core + (text.last?.isWhitespace == true ? " " : "")
    }

    static func tail(_ text: String) -> String {
        let core = flat(text).trimmingCharacters(in: Self.cut)
        return core.isEmpty ? "" : (text.first?.isWhitespace == true ? " " : "") + core + "…"
    }
}

/// Campo de búsqueda sobre `field`, con lupa y botón para borrar.
struct SearchField: View {
    let prompt: String
    /// Con la letra más grande, la pista corta («Buscar»): la larga no cabía y el campo la achicaba
    /// mientras la lupa crecía.
    var shortPrompt: String? = nil
    @Binding var text: String
    var focused: FocusState<Bool>.Binding
    let onSubmit: () -> Void
    var onClear: () -> Void = {}
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Lo que mide la pista larga y lo que hay para ella: si no cabe, la corta. Antes solo con la letra
    /// más grande, y en el Duo cerrado se leía «Buscar en libros, subrayados y no…» (ronda 1).
    @State private var promptWidth: CGFloat = 0
    @State private var room: CGFloat = .infinity

    private var shownPrompt: String {
        guard let shortPrompt else { return prompt }
        return typeSize.isAccessibilitySize || promptWidth > room ? shortPrompt : prompt
    }

    var body: some View {
        HStack(spacing: Theme.Space.s) {
            Image(systemName: "magnifyingglass").foregroundStyle(Theme.tertiaryInk)
            TextField(prompt, text: $text, prompt: Text(shownPrompt).foregroundStyle(Theme.tertiaryInk))
                .labelsHidden()
                // Con AX5 lo escrito no cabía y se leía «Cortá…» (ronda 3 del Duo, A31).
                .dynamicTypeSize(...Theme.Letter.fieldLargest)
                .background(alignment: .leading) {
                    Text(prompt)
                        .fixedSize(horizontal: true, vertical: false)
                        .hidden()
                        .onGeometryChange(for: CGFloat.self) { $0.size.width.rounded(.up) } action: { promptWidth = $0 }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.width.rounded(.down) } action: { room = $0 }
                .focused(focused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .onSubmit(onSubmit)
            if !text.isEmpty {
                Button { text = ""; onClear() } label: { Image(systemName: "xmark.circle.fill").sizeTarget() }
                    .buttonStyle(.plain)
                    // Se toca en 44; el dibujo queda en su lugar, junto a la orilla del campo.
                    .padding(.trailing, -Theme.Size.tapBleed)
                    .foregroundStyle(Theme.tertiaryInk)
                    .accessibilityLabel("Borrar la búsqueda")
            }
        }
        .padding(.horizontal, Theme.Space.l)
        .frame(minHeight: Theme.Size.control)
        .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
    }
}

/// Un campo suelto (el de un aviso que pide un nombre): en el gris de los campos de la app, como el
/// buscador, con la pista en el gris que se lee. El `.roundedBorder` del sistema era otro campo (C30).
struct PaperFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, Theme.Space.l)
            .frame(minHeight: Theme.Size.control)
            .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
    }
}

// MARK: - Bienvenida

/// Una opción para elegir entre varias: ícono, título, explicación y, si es la
/// elegida, el borde y la marca verdes.
struct OptionRow: View {
    let systemImage: String
    let title: String
    let detail: String
    var selected = false
    /// Apagada se ve apagada, como `LinkRow` (auditoría 5).
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.l) {
            Image(systemName: systemImage)
                .font(.icon)
                .foregroundStyle(selected ? Theme.accent : Theme.secondaryInk)
                .frame(width: Theme.Size.tapTarget)
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                Text(title).font(.rowTitle).foregroundStyle(isEnabled ? Theme.ink : Theme.secondaryInk)
                // Entera, en los renglones que necesite: cortada en dos perdía lo que decía
                // («readwise.io/access_token», ronda 3, A1). El botón del paso ya no se va: queda fijo al pie.
                Text(detail)
                    .font(.subheadline).foregroundStyle(Theme.secondaryInk)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            if selected {
                Image(systemName: "checkmark").font(.bodyStrong).foregroundStyle(Theme.accent)
            }
        }
        .padding(Theme.Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.tile))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.tile)
                .stroke(selected ? Theme.accent : Color.clear, lineWidth: Theme.Size.selection)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Encabezado de un capítulo en los resultados de buscar: su nombre y cuántas veces
/// aparece ahí.
struct SearchChapterHeading: View {
    let title: String
    let count: Int

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.l) {
            Text(title.isEmpty ? "Sección sin título" : title)
                .font(.subheadlineStrong)
                .foregroundStyle(Theme.ink)
                .lineLimit(Theme.Size.labelLines)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("\(count)")
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(Theme.secondaryInk)
        }
        .padding(.top, Theme.Space.l)
        .padding(.bottom, Theme.Space.xs)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(count.counted("resultado", "resultados"))")
        .accessibilityAddTraits(.isHeader)
    }
}

/// Raya verde «Aquí vas · pág. 18» entre resultados: lo de arriba ya lo leíste.
struct HereMark: View {
    let text: String

    var body: some View {
        HStack(spacing: Theme.Space.s) {
            Text(text)
                .font(.captionMedium)
                .foregroundStyle(Theme.accent)
                .layoutPriority(1)
            Capsule().fill(Theme.accent).frame(height: Theme.Size.quoteRule)
        }
        .padding(.vertical, Theme.Space.s)
        .accessibilityElement(children: .combine)
    }
}

/// Una búsqueda reciente: tocarla la repite. A la derecha, cuántos resultados tuvo.
struct RecentSearchRow: View {
    let text: String
    let count: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Space.l) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryInk)
                Text(text)
                    .font(.body)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                // Dice qué cuenta: un «3» suelto no decía de qué (ronda 3 del Duo, A54).
                Text(count.counted("resultado", "resultados"))
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(Theme.secondaryInk)
                    .lineLimit(1)
            }
            .frame(minHeight: Theme.Size.tapTarget)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) { Hairline() }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Buscar otra vez «\(text)», \(count.counted("resultado", "resultados"))")
    }
}

/// Barrita de vidrio sobre la página tras ir a un resultado: anterior y siguiente sin
/// volver a abrir la lista; tocar el centro la reabre y la ✕ termina la búsqueda.
struct SearchStepper: View {
    let position: String
    let query: String
    let canGoBack: Bool
    let canGoForward: Bool
    let onBack: () -> Void
    let onForward: () -> Void
    let onList: () -> Void
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            arrow("chevron.left", "Resultado anterior", enabled: canGoBack, action: onBack)
            Button(action: onList) {
                VStack(spacing: 0) {
                    Text("\(position) · «\(query.isolated)»")
                        .font(.subheadlineMedium)
                        .monospacedDigit()
                        .lineLimit(1)
                    Text("Toca para ver la lista")
                        .font(.caption)
                        .foregroundStyle(Theme.ink.opacity(Theme.Emphasis.glassText))
                }
                .frame(maxWidth: .infinity, minHeight: Theme.Size.tapTarget)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("\(position), «\(query)». Ver la lista")
            arrow("chevron.right", "Resultado siguiente", enabled: canGoForward, action: onForward)
            arrow("xmark", "Terminar la búsqueda", enabled: true, action: onClose)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, Theme.Space.xs)
        .glassPanel(cornerRadius: Theme.Radius.panel)
    }

    private func arrow(_ symbol: String, _ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.bodyMedium)
                .frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget)
                .contentShape(Rectangle())
        }
        .disabled(!enabled)
        .opacity(enabled ? Theme.Emphasis.rest : Theme.Emphasis.folioMuted)
        .accessibilityLabel(label)
    }
}

/// Lo encontrado al buscar: marcarlo en un texto y recortar el pasaje donde aparece.
/// Sin distinguir mayúsculas ni acentos, como el buscador del libro.
enum Found {
    private static let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]

    /// Lo que se marca de una búsqueda: cada palabra por separado (o la frase entre comillas),
    /// sin los filtros como `autor:`.
    static func terms(_ match: String?) -> [String] {
        guard let match = match?.trimmingCharacters(in: .whitespaces), !match.isEmpty else { return [] }
        return LibraryQuery(match).words
    }

    /// El texto con cada vez que aparece cada palabra de `match` en verde y negritas (no solo color).
    static func marked(_ text: String, _ match: String?) -> AttributedString {
        var result = AttributedString(text)
        for term in terms(match) {
            var from = text.startIndex
            while let range = text.range(of: term, options: options, range: from..<text.endIndex) {
                if let lower = AttributedString.Index(range.lowerBound, within: result),
                   let upper = AttributedString.Index(range.upperBound, within: result) {
                    result[lower..<upper].foregroundColor = Theme.accent
                    result[lower..<upper].inlinePresentationIntent = .stronglyEmphasized
                }
                from = range.upperBound
            }
        }
        return result
    }

    /// Unas palabras antes y después de la primera vez que aparece alguna palabra de `match`, en un renglón.
    /// Cortado entre palabras (`String.excerpt`, del paquete, con su prueba).
    static func excerpt(_ text: String, around match: String) -> String? {
        text.excerpt(around: terms(match), reach: Theme.Size.excerptReach)
    }
}

/// Lo que mide algo de ancho sin importar lo que le ofrezcan, hasta `cap`: el nombre de la barra junto al
/// «atrás» (`ScreenHeading`), que iOS ofrecía casi sin ancho.
struct IdealWidthUpTo: ViewModifier {
    let cap: CGFloat

    func body(content: Content) -> some View {
        CappedIdeal(cap: cap) { content }
    }

    private struct CappedIdeal: Layout {
        let cap: CGFloat

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            guard let first = subviews.first else { return .zero }
            let ideal = first.sizeThatFits(.unspecified)
            let width = min(ideal.width, cap)
            return CGSize(width: width, height: first.sizeThatFits(ProposedViewSize(width: width, height: nil)).height)
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }
}

extension View {
    /// Lo que sube al desplazarse se desvanece en `Size.editorFade` bajo su orilla de arriba, en vez de
    /// quedar a medio renglón bajo la raya de arriba (el editor de la nota, ronda 8, A1).
    /// Lo de arriba empieza bajo el fundido (`contentMargins`): sin desplazar, el primer renglón salía lavado
    /// (ronda 9, C2).
    func fadesUnderTop() -> some View {
        contentMargins(.top, Theme.Size.editorFade, for: .scrollContent)
            .mask {
                VStack(spacing: Theme.Space.joined) {
                    LinearGradient(colors: [.clear, Theme.ink], startPoint: .top, endPoint: .bottom)
                        .frame(height: Theme.Size.editorFade)
                    Rectangle()
                }
            }
    }
}


/// IC1 · El dibujo de «tus libros en todos tus aparatos»: este aparato, la nube y el otro, y un
/// libro que viaja de uno a otro por la nube. Se mueve una vez al aparecer (no se repite: nada
/// se queda repintando); con Reducir movimiento queda quieto con el libro en la nube.
struct CloudTripArt: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let device = DeviceKind.current
    /// Dónde va el libro: en este aparato, en la nube o en el otro.
    private enum Stop { case here, cloud, there }
    @State private var stop = Stop.cloud

    var body: some View {
        HStack(spacing: Theme.Space.l) {
            end(device.symbol, holds: stop == .here)
            Image(systemName: "arrow.right").foregroundStyle(Theme.secondaryInk)
            ZStack {
                Image(systemName: "icloud").font(.artGlyph)
                Image(systemName: "book.closed.fill").font(.footnote)
                    .opacity(stop == .cloud ? Theme.Opacity.shown : Theme.Opacity.gone)
            }
            .foregroundStyle(Theme.accent)
            Image(systemName: "arrow.right").foregroundStyle(Theme.secondaryInk)
            end(device.partner.symbol, holds: stop == .there)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Space.l)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Un libro pasa de tu \(device.name) a iCloud y de ahí a tu \(device.partner.name)")
        .task {
            guard !reduceMotion else { return }
            stop = .here
            for next in [Stop.cloud, .there] {
                try? await Task.sleep(for: Theme.Motion.artStep)
                withAnimation(Theme.Motion.sheet) { stop = next }
            }
        }
    }

    private func end(_ symbol: String, holds: Bool) -> some View {
        ZStack(alignment: .bottomTrailing) {
            Image(systemName: symbol).font(.artGlyph)
                .foregroundStyle(Theme.ink)
            Image(systemName: "book.closed.fill").font(.footnote)
                .foregroundStyle(Theme.accent)
                .opacity(holds ? Theme.Opacity.shown : Theme.Opacity.gone)
        }
    }
}


/// La biblioteca vacía: un estante con dos libros y el hueco del tuyo, que entra una vez (sin moverse
/// con Reducir movimiento). Mientras baja tu biblioteca de iCloud, el libro espera en la nube.
/// CL1 · «Tus lomos en gris»: mientras tu biblioteca baja de iCloud, la estantería ya está en su
/// lugar, con portadas en gris, y una línea fina arriba dice qué pasa. Igual en la Mesa y en la
/// Biblioteca. Las portadas grises no se mueven; solo la línea recorre, y con Reducir movimiento se
/// queda quieta (3 dic 2026; reemplaza «Bajando tu biblioteca» con su ícono).
struct CloudShelfWaiting: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sweeping = false
    /// Cuántos de los tres libros ya aparecieron: entran uno por uno y vuelven a empezar (4 dic 2026).
    @State private var shown = 0
    private static let glyphs = ["book.closed", "books.vertical", "book.closed.fill"]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            HStack(alignment: .bottom, spacing: Theme.Space.xs) {
                ForEach(Array(Self.glyphs.enumerated()), id: \.offset) { index, glyph in
                    Image(systemName: glyph)
                        .foregroundStyle(index == Self.glyphs.count - 1 ? Theme.accent : Theme.secondaryInk)
                        .opacity(index < shown ? Theme.Opacity.shown : Theme.Opacity.gone)
                }
            }
            .font(.artGlyph)
            .accessibilityHidden(true)
            GeometryReader { box in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track)
                    Capsule().fill(Theme.accent)
                        .frame(width: box.size.width * Theme.Size.sweepShare)
                        .offset(x: sweeping ? box.size.width * Theme.Size.sweepTravel : 0)
                }
            }
            .frame(width: Theme.Size.shelfArt, height: Theme.Size.quoteRule)
            .accessibilityHidden(true)
            Text(EmptyCopy.stillDownloading.title)
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryInk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task {
            if reduceMotion { shown = Self.glyphs.count; return }
            withAnimation(Theme.Motion.sweep) { sweeping = true }
            while !Task.isCancelled {
                try? await Task.sleep(for: Theme.Motion.artStep)
                withAnimation(Theme.Motion.fade) { shown = shown >= Self.glyphs.count ? 0 : shown + 1 }
            }
        }
    }
}

struct EmptyShelfArt: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var placed = false

    var body: some View {
        VStack(spacing: Theme.Space.xs) {
            HStack(alignment: .bottom, spacing: Theme.Space.xs) {
                Image(systemName: "book.closed").foregroundStyle(Theme.secondaryInk)
                Image(systemName: "books.vertical").foregroundStyle(Theme.ink)
                Image(systemName: "book.closed.fill")
                    .foregroundStyle(Theme.accent)
                    .offset(y: placed ? 0 : -Theme.Space.xl)
                    .opacity(placed ? Theme.Opacity.shown : Theme.Opacity.gone)
            }
            .font(.artGlyph)
            Capsule().fill(Theme.ink).frame(width: Theme.Size.shelfArt, height: Theme.Size.quoteRule)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityHidden(true)
        .task {
            if reduceMotion { placed = true; return }
            try? await Task.sleep(for: Theme.Motion.artStep)
            withAnimation(Theme.Motion.sheet) { placed = true }
        }
    }
}

/// La primera vez que un libro baja de iCloud: la nube, una flecha que late suave hacia el aparato
/// y lo que pesa. Con Reducir movimiento la flecha se queda quieta.
struct FirstDownloadArt: View {
    let text: String
    var tone: Color = Theme.ink
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var down = false
    private let device = DeviceKind.current

    var body: some View {
        VStack(spacing: Theme.Space.l) {
            VStack(spacing: Theme.Space.s) {
                Image(systemName: "icloud").font(.artGlyph).foregroundStyle(Theme.accent)
                Image(systemName: "arrow.down")
                    .font(.icon)
                    .foregroundStyle(tone.opacity(Theme.Emphasis.glassText))
                    .offset(y: down ? Theme.Space.xs : 0)
                Image(systemName: device.symbol).font(.artGlyph).foregroundStyle(tone)
            }
            Text(text)
                .font(.footnote)
                .monospacedDigit()
                .multilineTextAlignment(.center)
                .foregroundStyle(tone)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(Theme.Motion.sheet.repeatCount(3, autoreverses: true)) { down = true }
        }
    }
}
