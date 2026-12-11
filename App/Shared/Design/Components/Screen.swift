import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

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
        // Sin título propio, la ventana de la Mac decía «Gabinete» en una nota abierta (revisión 10 dic):
        // sale el nombre de lo que abriste.
        if title.isEmpty, let name, !name.isEmpty { screen.navigationTitle(name) } else { screen }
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
    /// `card: true`: una tarjeta que abre a su alto (`fitsSheet`) cierra abajo con el mismo margen que a los lados
    /// (`gutter`): el aire de pie de una pantalla larga dejaba un hueco vacío bajo su último renglón (8 dic 2026).
    func screenContent(wide: Bool = false, prose: Bool = false, card: Bool = false) -> some View {
        modifier(ScreenContent(wide: wide, prose: prose, card: card))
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
    /// Lo que iOS le suma a la altura pedida: a su alto, la hoja de iOS 26 flota y abría ~50 pt más alta de lo que se
    /// le pedía, vacíos bajo el último renglón (Z-Library, 8 dic 2026). Se mide una vez y se descuenta.
    @State private var surplus: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var typeSize

    func body(content view: Content) -> some View {
        #if os(iOS)
        view
            // Sin la raya de inicio: iOS 26 deja la hoja a media altura flotando sobre ella, y sumarla dejaba
            // 100 pt vacíos bajo los botones del resumen (ronda 12, A2).
            .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { chrome = $0 }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sheet in
                let asked = content + chrome - surplus
                guard content > 0, surplus == 0, sheet > asked, sheet - asked <= Theme.Size.sheetSurplusMax else { return }
                surplus = sheet - asked
            }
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
        return [.height(content + chrome - surplus), .large]
    }
    #endif
}

private struct ScreenContent: ViewModifier {
    let wide: Bool
    /// Prosa: el renglón cómodo también en una ventana baja (`ReadingColumn`).
    var prose = false
    var card = false
    @Environment(\.windowLayout) private var window

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(Theme.ink)
            .gutter()
            .modifier(ReadingColumn(active: !wide, prose: prose))
            .padding(.top, window.isShort ? Theme.Space.l : Theme.Space.screenTop)
            .padding(.bottom, card ? Theme.Space.gutter : Theme.Space.screenBottom)
            #if os(macOS)
            .frame(maxWidth: wide ? .infinity : Theme.Mac.pageColumn)
            .frame(maxWidth: .infinity)
            #endif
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

/// Título de pantalla («Biblioteca», «Cuaderno»), al tamaño ya escalado. Solo existe aquí: una pantalla
/// no puede pedir un título de tamaño suelto, lo pide con `.screenTitleFont()` (P3, 7 dic 2026).
fileprivate extension Font {
    static func screenTitle(_ size: CGFloat) -> Font {
        .system(size: size, weight: .medium, design: .serif) // ds-exception: título de pantalla
    }
}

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
