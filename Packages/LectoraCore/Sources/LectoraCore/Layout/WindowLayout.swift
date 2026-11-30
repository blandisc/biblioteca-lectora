import CoreGraphics

/// La forma de la ventana, para que cada pantalla se acomode al espacio que tiene sin preguntar
/// nunca qué aparato es (iPhone Duo, 27 nov 2026). Se calcula una vez, con el tamaño de la ventana
/// completa y lo que ocupa el sistema a cada lado, y la leen las piezas comunes (`Spread`,
/// `ReadingColumn`, `CoverGrid`, `SidePanel`, el pliego del lector).
///
/// - **Pliegue** (`fold`): una pantalla cuyos dos lados miden al menos `foldMinSide` es un libro
///   abierto (el iPhone Duo abierto, 669 × 951): el pliegue la parte a la mitad del lado largo.
///   Ningún iPhone de una pantalla llega (el más ancho mide 440). iOS no dice dónde está el
///   pliegue (`UIHingeInteraction` solo dice si está abierto), así que se deduce del tamaño.
/// - **Baja** (`isShort`): menos alto que `shortHeight` (un iPhone acostado, el Duo cerrado
///   acostado): encabezados de un renglón, el pie del lector delgado, portadas por alto.
/// - **Franja al costado** (`strip`): el sistema ocupa más de un lado que del otro (en el Duo
///   cerrado iOS pone la hora y las pestañas en una franja): lo que va pegado a esa orilla le
///   deja su aire.
/// - **Columna de pestañas** (`rail`): abierto y acostado, las pestañas van en una columna de la app a
///   la izquierda (R2-D2-B, 30 nov 2026); la página izquierda empieza después de ella (`leading` la
///   incluye) y la derecha llega hasta la orilla: las dos ya no miden lo mismo.
/// - **A medio abrir** (`halfOpen`): la bisagra entre cerrada y plana (`UIHingeInteraction`). Con el
///   pliegue de lado a lado es una mesa (`tabletop`): arriba lo que miras, abajo lo que tocas (R2-D4-B).
public struct WindowLayout: Equatable, Sendable {
    public enum Side: Sendable { case leading, trailing }

    /// Dónde está el pliegue, en puntos de la ventana.
    public struct Fold: Equatable, Sendable {
        public enum Axis: Sendable {
            /// Corre de arriba abajo: página izquierda y página derecha (abierto y acostado).
            case vertical
            /// Corre de lado a lado: mitad de arriba y mitad de abajo (abierto y de pie).
            case horizontal
        }
        public var axis: Axis
        /// La línea del pliegue: x (vertical) o y (horizontal).
        public var position: CGFloat
        /// El lomo (`Space.fold`): lo que queda libre a los dos lados del pliegue, en total. Cada
        /// página deja su mitad (`spineHalf`) junto al pliegue.
        public var width: CGFloat
    }

    public var size: CGSize
    public var leading: CGFloat
    public var trailing: CGFloat
    public var fold: Fold?
    public var isShort: Bool
    public var strip: Side?
    /// Lo que mide la columna de pestañas de la app a la izquierda (ya sumado en `leading`); 0 sin ella.
    public var rail: CGFloat
    /// La bisagra a medio abrir (ni cerrada ni plana).
    public var halfOpen: Bool
    /// El alto de la mitad donde vive lo que lee esta forma, si vive en una (`FoldPair.stacked`): lo
    /// que cabe a lo alto se mide con él y no con toda la ventana (las portadas por alto, ronda 4, C2).
    public var paneHeight: CGFloat?

    /// El alto con el que se mide lo que cabe: el de su mitad, o el de la ventana.
    public var usableHeight: CGFloat { paneHeight ?? size.height }

    public init(size: CGSize = .zero, leading: CGFloat = 0, trailing: CGFloat = 0, fold: Fold? = nil,
                isShort: Bool = false, strip: Side? = nil, rail: CGFloat = 0, halfOpen: Bool = false) {
        self.size = size
        self.leading = leading
        self.trailing = trailing
        self.fold = fold
        self.isShort = isShort
        self.strip = strip
        self.rail = rail
        self.halfOpen = halfOpen
        self.paneHeight = nil
    }

    /// La misma forma vista desde una de las dos mitades de un pliego de pie: baja si su mitad lo es
    /// (encabezado de un renglón, la ficha con la portada junto a sus datos) y con el alto de su mitad.
    public func pane(height: CGFloat, shortHeight: CGFloat) -> WindowLayout {
        var pane = self
        pane.paneHeight = height
        pane.isShort = isShort || height < shortHeight
        return pane
    }

    /// La forma de una hoja: otra ventana, sin pliegue ni columna de pestañas, del tamaño `size` (lo
    /// que mide la hoja); heredaba el pliegue y se partía en dos mitades (ronda 4, C1 y C3).
    public func ownWindow(size: CGSize, shortHeight: CGFloat) -> WindowLayout {
        WindowLayout(size: size, isShort: size.height > 0 && size.height < shortHeight)
    }

    /// Cómo van las dos pilas de lista | detalle (`FoldSplit`) en una vista que empieza en `frame` (en
    /// puntos de la ventana): la lista a la izquierda del pliegue y lo que abres a la derecha; lo que
    /// abres arriba del pliegue y la lista abajo (R2-D3-C), dejando cada mitad su mitad del lomo; o la
    /// lista sola. Cada página o mitad mide al menos `minPage`, si no, sola. Es la única cuenta: la
    /// usan la pieza y sus pruebas (ronda 4, C7: había dos que no coincidían).
    public func pair(in frame: CGRect, minPage: CGFloat, sideBySide: Bool = true, halves: Bool = true) -> FoldPair {
        if sideBySide, let fold = verticalFold {
            let list = fold.position - frame.minX
            if list - spineHalf >= minPage, frame.maxX - fold.position - spineHalf >= minPage {
                return .sideBySide(listWidth: list)
            }
        }
        if halves, let fold, fold.axis == .horizontal {
            let top = fold.position - frame.minY - spineHalf
            let bottom = frame.maxY - fold.position - spineHalf
            if top >= minPage, bottom >= minPage {
                return .stacked(detailHeight: top, gap: fold.width, listHeight: bottom)
            }
        }
        return .alone
    }

    /// A medio abrir con el pliegue de lado a lado, sobre la mesa como una laptop: arriba se ve, abajo
    /// se toca (R2-D4-B). El libro va solo en la mitad de arriba y sus controles abajo.
    public var tabletop: Bool { halfOpen && fold?.axis == .horizontal }

    /// Las pestañas son la barra de la app pegada al pie: en una ventana baja sin pliegue ni columna de
    /// pestañas (el Duo cerrado acostado, un iPhone acostado). La de iOS flotaba a media pantalla (ronda 4, A4).
    public var tabsAtFoot: Bool { isShort && fold == nil && rail == 0 }

    /// La hora va en el mismo renglón que la barra de arriba, a la derecha: de pie, sin pliegue y más ancha
    /// que cualquier iPhone de una pantalla (`phoneWidth`): el Duo cerrado de pie. Ahí la acción de la
    /// pantalla va junto al «atrás»; a la derecha quedaba pegada a la hora (ronda 5, A7).
    public func clockInBar(phoneWidth: CGFloat) -> Bool {
        fold == nil && !isShort && size.width > phoneWidth
    }

    /// Lo más ancha que es una pantalla de texto: el renglón cómodo (`measure`) o, en una ventana baja sin
    /// pliegue, hasta `shortMeasure` (el Duo cerrado acostado de orilla a orilla, ronda 4, A18; la prosa de
    /// un iPhone grande acostado sin correr 800 pt, ronda 5, C2). Con el pliegue de lado a lado (el Duo
    /// abierto de pie o a medio abrir) también: cada mitad es una pantalla ancha y baja, y con el renglón
    /// cómodo unas pantallas llegaban a la orilla y otras dejaban 140 pt vacíos (ronda 5, B14).
    /// Una ventana sin pliegue que no pasa de `shortMeasure` de ancho (una hoja con el Duo abierto de pie,
    /// 669) también va de orilla a orilla: con el renglón cómodo dejaba 16 pt a la izquierda y 100 a la
    /// derecha (ronda 6, B8).
    public func columnCap(measure: CGFloat, shortMeasure: CGFloat) -> CGFloat {
        let fills = fold == nil ? isShort || size.width <= shortMeasure : fold?.axis == .horizontal
        return fills ? max(measure, shortMeasure) : measure
    }

    /// El alto de una hoja que deja ver lo de atrás («Aa» sobre el libro): el de su contenido, a lo más
    /// `share` de la ventana que la abrió; `tall` si no cabe (entonces se desplaza). Sin ventana conocida
    /// (`opener` cero), el de su contenido (ronda 4, A15).
    public static func peekSheet(content: CGFloat, opener: CGFloat, share: CGFloat) -> (height: CGFloat, tall: Bool) {
        let cap = opener > 0 ? opener * share : content
        return (min(content, cap), content > cap)
    }

    /// La forma de una ventana de `size` (completa, con lo del sistema) que ocupa `leading` y
    /// `trailing` a los lados. `foldMinSide`, `shortHeight`, `foldWidth` y `stripMin` vienen del tema.
    /// El pliegue cae en un punto entero (951 / 2 daba 475,5): cada página mide puntos enteros, como
    /// lo que se acomoda junto a él (`windowFrame`), y nada se corre medio punto al medirse.
    /// `screen`: dónde está la ventana en la pantalla (su rectángulo en puntos de la pantalla) y lo que
    /// mide la pantalla. El pliegue es de la pantalla, no de la ventana: en multitarea, con la ventana
    /// en media pantalla, «la mitad de la ventana» caía lejos de la bisagra (ronda 3 del Duo, C32). Sin
    /// él, la ventana ocupa la pantalla entera.
    public static func make(size: CGSize, leading: CGFloat, trailing: CGFloat,
                            foldMinSide: CGFloat, shortHeight: CGFloat, foldWidth: CGFloat,
                            stripMin: CGFloat, screen: (window: CGRect, size: CGSize)? = nil,
                            rail: CGFloat = 0, halfOpen: Bool = false) -> WindowLayout {
        let screenSize = screen?.size ?? size
        let origin = screen?.window.origin ?? .zero
        var fold: Fold?
        if min(screenSize.width, screenSize.height) >= foldMinSide {
            // El pliegue a la mitad del lado largo de la pantalla, en puntos de esta ventana; si no la
            // cruza (la ventana en una sola mitad), no hay pliegue para ella.
            if screenSize.width >= screenSize.height {
                let position = (screenSize.width / 2).rounded() - origin.x
                if position > 0, position < size.width { fold = Fold(axis: .vertical, position: position, width: foldWidth) }
            } else {
                let position = (screenSize.height / 2).rounded() - origin.y
                if position > 0, position < size.height { fold = Fold(axis: .horizontal, position: position, width: foldWidth) }
            }
        }
        var strip: Side?
        if trailing - leading >= stripMin { strip = .trailing } else if leading - trailing >= stripMin { strip = .leading }
        // La columna de pestañas solo con el pliegue de arriba abajo (abierto y acostado): de pie y
        // cerrado, las pestañas van abajo (R2-D1-B, R2-D3-C).
        let railWidth = fold?.axis == .vertical ? rail : 0
        return WindowLayout(size: size, leading: leading + railWidth, trailing: trailing, fold: fold,
                            isShort: size.height > 0 && size.height < shortHeight, strip: strip,
                            rail: railWidth, halfOpen: halfOpen && fold != nil)
    }

    /// El pliegue de arriba abajo, si lo hay (el único que parte un renglón).
    public var verticalFold: Fold? { fold?.axis == .vertical ? fold : nil }

    /// Lo que cada página deja libre junto al pliegue: la mitad del lomo (`Space.fold / 2`). Sin
    /// pliegue, nada.
    public var spineHalf: CGFloat { (fold?.width ?? 0) / 2 }

    /// Lo que algo que ya trae su propio margen (`inset`, como la tarjeta del lector) tiene que dejar
    /// de más junto al pliegue para no pisar el lomo: la mitad del lomo menos ese margen.
    public func spineClearance(inset: CGFloat) -> CGFloat { max(0, spineHalf - inset) }

    /// La página de la ventana donde va lo que se abre desde `frame` (un aviso, un globo), sin lo que
    /// ocupa el sistema en su orilla: la suya si cabe en una; si ocupa las dos, la de `side`. Con el
    /// pliegue de lado a lado (abierto y de pie), la mitad de arriba o la de abajo: el aviso quedaba
    /// partido por el pliegue (ronda 3 del Duo, B7); si ocupa las dos, la de abajo (`trailing`), al
    /// pulgar. `nil` sin pliegue: entonces va al centro de la ventana, como siempre.
    public func page(holding frame: CGRect, minPage: CGFloat, side: Side = .trailing) -> CGRect? {
        if let fold, fold.axis == .horizontal {
            let top = CGRect(x: 0, y: 0, width: size.width, height: fold.position)
            let bottom = CGRect(x: 0, y: fold.position, width: size.width, height: size.height - fold.position)
            if halves(of: frame, minHalf: minPage) != nil { return side == .leading ? top : bottom }
            return frame.midY < fold.position ? top : bottom
        }
        guard let fold = verticalFold else { return nil }
        let left = CGRect(x: leading, y: 0, width: fold.position - leading, height: size.height)
        let right = CGRect(x: fold.position, y: 0, width: size.width - trailing - fold.position, height: size.height)
        if pages(of: frame, minPage: minPage) != nil { return side == .leading ? left : right }
        return frame.midX < fold.position ? left : right
    }

    /// Lo que mide una página del pliegue de arriba abajo, de la orilla que deja libre el sistema
    /// hasta el pliegue: la izquierda desde lo que ocupa el sistema a ese lado y la derecha hasta la
    /// franja. Con `even`, las dos miden lo mismo: la franja se reserva también del otro lado, como
    /// en el libro (D8-A, ronda 1: la página derecha medía 84 pt menos que la izquierda). `nil` sin
    /// pliegue de arriba abajo. Es la única cuenta del ancho de una página: antes estaba copiada en
    /// seis lugares (el lector, la hendidura, lista | detalle).
    public func page(_ side: Side, even: Bool = false) -> CGFloat? {
        guard let fold = verticalFold else { return nil }
        let reserve = max(leading, trailing)
        switch side {
        case .leading: return fold.position - (even ? reserve : leading)
        case .trailing: return size.width - (even ? reserve : trailing) - fold.position
        }
    }

    /// Lo que hay que dejar de más junto a la orilla de `side` para que las dos páginas midan lo
    /// mismo (`page(_:even:)`): la franja del otro lado, menos lo que el sistema ya ocupa en este.
    public func evenInset(_ side: Side) -> CGFloat {
        guard verticalFold != nil else { return 0 }
        let reserve = max(leading, trailing)
        return side == .leading ? reserve - leading : reserve - trailing
    }

    /// Las dos páginas de un rectángulo (en puntos de la ventana) que el pliegue de arriba abajo
    /// cruza, partidas en el pliegue (cada página deja su mitad del lomo, `spineHalf`, junto a él);
    /// `nil` si no lo cruza o si alguna, sin su mitad del lomo, quedaría más angosta que `minPage`.
    public func pages(of frame: CGRect, minPage: CGFloat) -> (left: CGRect, right: CGRect)? {
        guard let fold = verticalFold else { return nil }
        let left = CGRect(x: frame.minX, y: frame.minY, width: fold.position - frame.minX, height: frame.height)
        let right = CGRect(x: fold.position, y: frame.minY, width: frame.maxX - fold.position, height: frame.height)
        guard left.width - spineHalf >= minPage, right.width - spineHalf >= minPage else { return nil }
        return (left, right)
    }

    /// En una ventana baja sin pliegue (el Duo cerrado o un iPhone acostado), la mitad izquierda de un
    /// rectángulo y la derecha, para un panel junto a lo que lo abrió: ahí iOS abre las hojas casi a todo
    /// lo alto y «Aa» tapaba el libro entero menos el título (ronda 5, A6). `nil` si la ventana no es baja,
    /// tiene pliegue o alguna mitad quedaría más angosta que `minPage`.
    public func sideBySide(of frame: CGRect, minPage: CGFloat) -> (left: CGRect, right: CGRect)? {
        guard isShort, fold == nil else { return nil }
        let half = (frame.width / 2).rounded()
        guard half >= minPage, frame.width - half >= minPage else { return nil }
        let left = CGRect(x: frame.minX, y: frame.minY, width: half, height: frame.height)
        return (left, CGRect(x: left.maxX, y: frame.minY, width: frame.width - half, height: frame.height))
    }

    /// Las dos mitades de un rectángulo (en puntos de la ventana) que el pliegue de lado a lado cruza
    /// (el Duo abierto y de pie): la de arriba hasta el pliegue y la de abajo desde él; `nil` si no lo
    /// cruza o si alguna quedaría más baja que `minHalf`.
    public func halves(of frame: CGRect, minHalf: CGFloat) -> (top: CGRect, bottom: CGRect)? {
        guard let fold, fold.axis == .horizontal else { return nil }
        let top = CGRect(x: frame.minX, y: frame.minY, width: frame.width, height: fold.position - frame.minY)
        let bottom = CGRect(x: frame.minX, y: fold.position, width: frame.width, height: frame.maxY - fold.position)
        guard top.height >= minHalf, bottom.height >= minHalf else { return nil }
        return (top, bottom)
    }

    /// Si algo que va de `minX` a `maxX` (en puntos de la ventana) cruzaría el pliegue, lo más
    /// ancho que puede ser para quedarse en la página izquierda (hasta el pliegue; su margen deja
    /// el lomo). `nil` si no lo cruza o si la página quedaría más angosta que `minPage`.
    public func widthBeforeFold(from minX: CGFloat, to maxX: CGFloat, minPage: CGFloat) -> CGFloat? {
        guard let fold = verticalFold, minX < fold.position, maxX > fold.position else { return nil }
        let width = fold.position - minX
        return width >= minPage ? width : nil
    }
}

/// Cómo van las dos pilas de lista | detalle (`WindowLayout.pair`).
public enum FoldPair: Equatable, Sendable {
    case alone
    /// La lista a la izquierda, de `listWidth` (hasta el pliegue); lo que abres a la derecha.
    case sideBySide(listWidth: CGFloat)
    /// Lo que abres arriba, de `detailHeight`; el lomo (`gap`); la lista abajo, de `listHeight`.
    case stacked(detailHeight: CGFloat, gap: CGFloat, listHeight: CGFloat)

    public var isPaired: Bool { self != .alone }
    /// Lado a lado: la lista a la izquierda del pliegue.
    public var isSideBySide: Bool { if case .sideBySide = self { true } else { false } }
    /// Una arriba de otra: lo que abres arriba del pliegue y la lista abajo.
    public var isStacked: Bool { if case .stacked = self { true } else { false } }

    /// A medio abrir sobre la mesa (R2-D7-B): lo que abres arriba baja sus botones a una franja de `bar`
    /// justo bajo el pliegue, al pulgar. Lo de arriba llega hasta esa franja (su contenido se queda
    /// arriba del lomo) y la lista empieza debajo de ella. Lo demás no cambia.
    public func bridged(_ bar: CGFloat) -> FoldPair {
        guard case .stacked(let top, let gap, let list) = self, list > bar else { return self }
        return .stacked(detailHeight: top + gap + bar, gap: 0, listHeight: list - bar)
    }
}

/// Las columnas de una cuadrícula de portadas (`CoverGrid`, Elegir portada): al menos `fewest` y,
/// si sobra ancho, las que hagan falta para que ninguna portada pase de `widest` de ancho ni de
/// `heightShare` del alto de la ventana (con una pantalla baja, las portadas no se comen la
/// pantalla: en el Duo cerrado acostado caben cinco en vez de tres enormes). Se redondea hacia
/// arriba: antes salían tres portadas de 196 aunque el tope era 150 (ronda 0).
public enum CoverColumns {
    public static func count(width: CGFloat, height: CGFloat, fewest: Int, widest: CGFloat,
                             gap: CGFloat, heightShare: CGFloat, aspect: CGFloat) -> Int {
        guard width > 0 else { return fewest }
        var cell = widest
        if height > 0 { cell = min(cell, height * heightShare * aspect) }
        let needed = Int(((width + gap) / (cell + gap)).rounded(.up))
        return max(fewest, needed)
    }
}

/// Cómo va el libro en la pantalla (el pliego del lector): cuántas páginas, sus márgenes a los
/// lados y el lomo. Una sola regla para el iPhone, el iPhone acostado y el Duo, sin preguntar el
/// aparato.
public struct ReaderSpread: Equatable, Sendable {
    /// Aire extra a cada lado del libro, por lo que ocupa el sistema (la isla, la franja de la hora).
    public var leading: CGFloat
    public var trailing: CGFloat
    /// Una página o dos (a cada lado del pliegue).
    public var pages: Int
    /// El espacio entre las dos páginas (o el margen entre columnas), en puntos.
    public var spine: CGFloat

    /// - `window`: la forma de la ventana; `safeLeading`/`safeTrailing`: lo que ocupa el sistema
    ///   ahora a cada lado (el de ahora, no el más grande que se vio: se quedaba con una franja que ya
    ///   no estaba, ronda 4, A10).
    /// - `textMargin`: el margen del texto a cada orilla de una página.
    /// - `minColumn`: lo más angosta que puede quedar una columna de texto (unas 35 letras): si
    ///   con márgenes iguales no cabe, el margen del lado del sistema se queda solo de ese lado.
    /// - `twoPages`: si la decisión del lector pide dos páginas en un pliegue.
    public static func make(window: WindowLayout, safeLeading: CGFloat, safeTrailing: CGFloat,
                            textMargin: CGFloat, minColumn: CGFloat, twoPages: Bool) -> ReaderSpread {
        let width = window.size.width
        let reserve = max(safeLeading, safeTrailing)
        // Márgenes iguales a los dos lados (el libro centrado en la ventana, y su lomo en el pliegue)
        // si la columna sigue siendo cómoda. Si no (el Duo cerrado de pie con su franja), el lado del
        // sistema deja su franja y el otro crece hacia ella hasta donde la columna siga en `minColumn`:
        // con el lado libre en su margen solo, el texto quedaba a 24 pt de una orilla y a 108 de la otra
        // (ronda 3, A15); así quedan casi iguales y la columna, cómoda.
        let even = width - 2 * (reserve + textMargin) >= minColumn
        let room = max(min(safeLeading, safeTrailing), min(reserve, width - 2 * textMargin - reserve - minColumn))
        let leading = even ? reserve : (safeLeading >= safeTrailing ? reserve : room)
        let trailing = even ? reserve : (safeLeading >= safeTrailing ? room : reserve)
        // El lomo del libro es el del pliegue (`Space.fold`), el mismo que deja toda pantalla; sin
        // pliegue, el espacio entre dos columnas es un margen de cada lado.
        let spine = window.verticalFold?.width ?? 2 * textMargin
        var pages = 1
        if twoPages, window.verticalFold != nil, even {
            // Cada página: su margen afuera y medio lomo junto al pliegue.
            let page = (width - leading - trailing) / 2 - textMargin - spine / 2
            if page >= minColumn { pages = 2 }
        }
        return ReaderSpread(leading: leading, trailing: trailing, pages: pages, spine: spine)
    }

    /// Lo que mide a lo ancho el texto de una página del libro en una ventana de `width`: la caja del
    /// libro sin el aire de los lados, partida en sus páginas, sin el margen de afuera y, con dos, sin
    /// la mitad del lomo de adentro.
    public static func textColumn(width: CGFloat, leading: CGFloat, trailing: CGFloat, pages: Int,
                                  spine: CGFloat, textMargin: CGFloat) -> CGFloat {
        let box = width - leading - trailing
        return pages >= 2 ? box / 2 - textMargin - spine / 2 : box - 2 * textMargin
    }

    /// Si un renglón de `column` puntos con letra de `em` se justifica: solo si caben unas 42 letras
    /// (`minEms` veces el alto de la letra; un iPhone de pie sigue justificado). Más angosto, justificado abre ríos blancos entre palabras
    /// (ronda 3, A16): va a la izquierda, con sus guiones.
    public static func justifies(column: CGFloat, em: CGFloat, minEms: Double) -> Bool {
        em > 0 && Double(column / em) >= minEms
    }

    /// Con pliegue de arriba abajo y una sola página (el modo continuo, la letra más grande): el
    /// texto va en una página y la otra es su margen. `textOnRight` la pone a la derecha.
    /// Devuelve el aire de cada lado de la caja del libro (en puntos de la ventana).
    public func onePage(in window: WindowLayout, textOnRight: Bool) -> (leading: CGFloat, trailing: CGFloat)? {
        guard pages == 1, let fold = window.verticalFold else { return nil }
        let other = window.size.width - fold.position
        return textOnRight ? (fold.position, trailing) : (leading, other)
    }
}

/// Lo que la página derecha de un pliego abrió sola al llegar («de cortesía»: la ficha del libro que
/// lees, tu nota más reciente). Guarda la pila tal como la dejó: cualquier cambio después (tocaste otro
/// libro en la lista, aunque la pila mida lo mismo) o empezar a editar ahí la vuelve tuya, y al salir
/// del pliego ya no se quita. Antes se decidía por cuántas pantallas había, y un toque en la lista o
/// abrir «Editar datos» no se distinguía: al doblar se quitaba lo que tú elegiste (ronda 3 del Duo, C2).
public struct FoldCourtesy<Stack: Equatable> {
    /// La pila exactamente como la dejó la cortesía; `nil` si ya es tuya (o no abrió nada).
    public private(set) var stack: Stack?

    public init() {}

    /// La página derecha acaba de abrir esto sola.
    public mutating func opened(_ stack: Stack) { self.stack = stack }

    /// La pila cambió: si no es la que dejó la cortesía, ya es tuya.
    public mutating func changed(to stack: Stack) {
        if stack != self.stack { self.stack = nil }
    }

    /// Empezaste a hacer algo en esa página (editar sus datos, abrir una hoja): ya es tuya.
    public mutating func adopt() { stack = nil }

    /// Al salir del pliego: `true` si hay que quitar lo abierto (sigue tal cual lo dejó la cortesía).
    public mutating func leave(_ current: Stack) -> Bool {
        defer { stack = nil }
        return stack != nil && current == stack
    }
}
