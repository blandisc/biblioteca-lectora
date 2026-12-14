import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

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
                .minimumScaleFactor(large ? Theme.Emphasis.full : Theme.Scale.labelMin)
        }
        .foregroundStyle(prominent ? Theme.onInk : Theme.ink)
        // Los mosaicos de una fila miden lo mismo, con el ícono arriba a la misma altura, aunque un
        // nombre vaya en dos renglones («Sin animación», A-1). Quien los pone en fila fija su alto.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: large ? .leading : .top)
        // Su nombre nunca toca la orilla del mosaico («Sin animación», ronda 3, A23).
        .padding(.horizontal, large ? Theme.Space.l : Theme.Space.s)
        .padding(.vertical, Theme.Space.l)
        .tileSurface(selected: selected, fill: prominent ? Theme.ink : Theme.field)
    }
}

extension View {
    /// La superficie de un mosaico (`IconTile`) para lo que se elige en una hoja: el campo con esquina
    /// `tile` y, si está elegido, su raya de tinta. Las tarjetas de «Aa» y los mosaicos de «Letra» la usan
    /// en vez de dibujar la forma a mano.
    func tileSurface(selected: Bool = false, fill: Color = Theme.field) -> some View {
        background(fill, in: RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous))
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
                page(next: !odd, lines: style == .fade ? TurnMotion.fadeIn(p) : Theme.Emphasis.full)
                    .overlay { if style == .slide { Theme.ink.opacity(Theme.Reader.slideDim * (Theme.Emphasis.full - p)) } }
                turned(page(next: odd), p, width: size.width)
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.cover, style: .continuous))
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
            content.opacity(Theme.Emphasis.full - TurnMotion.fadeOut(p))
        case .none:
            content.opacity(Theme.Emphasis.full - p)
        }
    }

    /// Una página con renglones; la siguiente empieza con sangría y termina corta.
    /// `lines`: qué tanto se ven los renglones (en el fundido llegan después del papel).
    private func page(next: Bool, lines: Double = 1) -> some View {
        RoundedRectangle(cornerRadius: Theme.Radius.cover, style: .continuous)
            .fill(Theme.paper)
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.cover, style: .continuous)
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
                                RoundedRectangle(cornerRadius: Theme.Radius.inset, style: .continuous)
                                    .fill(Theme.chosen)
                                    .matchedGeometryEffect(id: "marca", in: mark)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(option == selection ? .isSelected : [])
            }
        }
        // Margen de un paso y radio concéntrico: la opción elegida nunca roza las esquinas del riel.
        .padding(Theme.Space.xs)
        .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous))
        .animation(Theme.Motion.unlessReduced(Theme.Motion.standard, reduceMotion), value: selection)
    }
}

/// Respuesta al toque: se hunde un poco, sin cambiar de color.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? Theme.Scale.pressed : Theme.Emphasis.full)
            .opacity(configuration.isPressed ? Theme.Emphasis.pressed : Theme.Emphasis.full)
            .animation(Theme.Motion.press, value: configuration.isPressed)
    }
}

/// Acción principal de una pantalla. Una sola por pantalla. Cápsula, como la barra y los botones de vidrio (BT2, 6 dic 2026).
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
            .background(isEnabled ? Theme.action : Theme.field, in: Capsule())
            .overlay {
                Capsule()
                    .strokeBorder(Theme.ink.opacity(Theme.Emphasis.edge), lineWidth: Theme.Size.hairline)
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
    /// Sobre la página del libro, el color de su texto (como `LoadingLine`).
    var tone: Color? = nil
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Group {
                if let systemImage { Label(title, systemImage: systemImage) } else { Text(title) }
            }
                .font(.subheadlineMedium)
                .foregroundStyle(isEnabled ? tone ?? Theme.ink : Theme.tertiaryInk)
                .frame(minHeight: Theme.Size.tapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Lo que acabo de hacer en lote, con «Deshacer» a la derecha (UX-5): una línea en tinta
/// secundaria, su acción en tinta y una línea finísima debajo. Con la letra más grande,
/// «Deshacer» baja bajo el texto. `floating` (solo por `.undoNotice`): el aviso de la app
/// (borrar un libro, quitar un subrayado): tinta llena con letra de papel, que se lee igual sobre
/// cualquier página, en claro y en oscuro; sobre vidrio el texto gris no se leía (14 dic 2026).
struct UndoNotice: View {
    let text: String
    var floating = false
    /// El dibujo de lo que pasó (un bote, un marcador tachado): se reconoce de reojo sin leer.
    var symbol: String? = nil
    let undo: () -> Void

    var body: some View {
        if floating {
            AdaptiveStack(spacing: Theme.Space.l) {
                HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
                    if let symbol {
                        Image(systemName: symbol)
                            .foregroundStyle(Theme.onInk)
                            .accessibilityHidden(true)
                    }
                    Text(text)
                        .foregroundStyle(Theme.onInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, Theme.Space.s)
                TextAction(title: "Deshacer", tone: Theme.onInk, action: undo)
            }
            .padding(.horizontal, Theme.Space.l)
            .background(Theme.ink, in: RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous))
            .shadow(color: Theme.shade(Theme.CoverArt.crispShadow, dark: Theme.CoverArt.crispShadowDark),
                    radius: Theme.CoverArt.crispShadowRadius, y: Theme.Space.xs)
            .frame(maxWidth: Theme.Size.undoWidth)
            // A la orilla de la pantalla (`gutter`), como el dock y el contenido; arriba de lo de abajo, `s`.
            .padding(.horizontal, Theme.Space.gutter)
            .padding(.bottom, Theme.Space.s)
        } else {
            line.overlay(alignment: .bottom) { Hairline() }
        }
    }

    private var line: some View {
        AdaptiveStack(spacing: Theme.Space.l) {
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryInk)
                .frame(maxWidth: .infinity, alignment: .leading)
            TextAction(title: "Deshacer", action: undo)
        }
    }
}

extension View {
    /// El aviso de la app: «Deshacer» flotando abajo mientras `item` exista; se va solo pasado
    /// `Theme.Motion.undoWindow`. Va en la página, no sobre las pestañas: así queda justo arriba del
    /// dock (o del borde seguro, o del teclado), nunca encima. Se quita llevándolo a un lado o hacia abajo.
    /// `symbol`: su dibujo; `lift`: lo que hay abajo que no debe tapar (la barra del lector cuando se ve).
    /// Dura lo que pide `lasts`, o más si su texto es largo (`Theme.Motion.noticeTime`). Con otro aviso en el
    /// mismo lugar, el nuevo reemplaza al de antes (`.oneNoticeAtATime`): nunca se enciman.
    func undoNotice<Item: Equatable>(_ item: Binding<Item?>, lasts: Duration = Theme.Motion.undoWindow,
                                     symbol: String? = nil, lift: CGFloat = 0,
                                     text: @escaping (Item) -> String,
                                     undo: @escaping (Item) -> Void) -> some View {
        modifier(FloatingUndo(item: item, lasts: lasts, symbol: symbol, lift: lift, text: text, undo: undo))
    }

    /// Dos avisos en el mismo lugar: el que llega quita al de antes (se reemplazan, nunca se enciman).
    func oneNoticeAtATime<A: Equatable, B: Equatable>(_ first: Binding<A?>, _ second: Binding<B?>) -> some View {
        onChange(of: first.wrappedValue) { _, now in if now != nil { second.wrappedValue = nil } }
            .onChange(of: second.wrappedValue) { _, now in if now != nil { first.wrappedValue = nil } }
    }
}

private struct FloatingUndo<Item: Equatable>: ViewModifier {
    @Binding var item: Item?
    let lasts: Duration
    let symbol: String?
    let lift: CGFloat
    let text: (Item) -> String
    let undo: (Item) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Lo que el dedo lo lleva: a un lado lo quita (izquierda o derecha, 14 dic 2026); hacia abajo
    /// también, como una notificación (8 dic 2026). Con «Reducir movimiento» no se mueve: se funde.
    @State private var drag: CGSize = .zero

    private var offset: CGSize {
        reduceMotion ? .zero : CGSize(width: drag.width, height: max(0, drag.height))
    }

    private var fade: Double {
        let gone = max(abs(drag.width) / Theme.Size.undoSwipeFling, max(0, drag.height) / Theme.Size.undoFling)
        return max(0, 1 - min(1, gone))
    }

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let value = item {
                    UndoNotice(text: text(value), floating: true, symbol: symbol) {
                        item = nil
                        undo(value)
                    }
                    .offset(offset)
                    .opacity(fade)
                    .gesture(
                        DragGesture(minimumDistance: Theme.Space.s)
                            .onChanged { drag = $0.translation }
                            .onEnded { end in finish(end) }
                    )
                    .accessibilityElement(children: .contain)
                    .accessibilityAction(named: "Quitar el aviso") { item = nil }
                    .padding(.bottom, lift)
                    .transition(Theme.Motion.slide(.move(edge: .bottom).combined(with: .opacity)))
                    .task(id: value) {
                        drag = .zero
                        AccessibilityNotification.Announcement(text(value)).post()
                        try? await Task.sleep(for: Theme.Motion.noticeTime(text(value), atLeast: lasts))
                        if !Task.isCancelled, item == value { item = nil }
                    }
                }
            }
            .animation(Theme.Motion.unlessReducedFades(Theme.Motion.standard, reduceMotion), value: item)
            .animation(Theme.Motion.unlessReducedFades(Theme.Motion.standard, reduceMotion), value: lift)
    }

    private func finish(_ end: DragGesture.Value) {
        let sideways = abs(end.translation.width) > Theme.Size.undoSwipe
            || abs(end.predictedEndTranslation.width) > Theme.Size.undoSwipeFling
        let down = end.translation.height > Theme.Size.undoDismiss || end.predictedEndTranslation.height > Theme.Size.undoFling
        if sideways, abs(end.translation.width) >= end.translation.height {
            let side: CGFloat = end.predictedEndTranslation.width < 0 ? -1 : 1
            withAnimation(Theme.Motion.unlessReducedFades(Theme.Motion.standard, reduceMotion)) {
                drag = CGSize(width: side * Theme.Size.undoFlyAway, height: 0)
                item = nil
            }
        } else if down {
            item = nil
        } else {
            withAnimation(Theme.Motion.unlessReduced(Theme.Motion.standard, reduceMotion)) { drag = .zero }
        }
    }
}
