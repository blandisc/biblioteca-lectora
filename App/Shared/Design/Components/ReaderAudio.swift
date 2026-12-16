import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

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
                Text("\(Text(compact ? "" : "Esta sesión · "))\(Text(tracker.words.counted("palabra", "palabras", shown: ReadingFormat.words(tracker.words))).foregroundStyle(compact ? Theme.ink.opacity(Theme.Emphasis.glass) : Theme.accent))")
                    .monospacedDigit()
                    .lineLimit(1)
                if !compact { Spacer(minLength: 0) }
                Image(systemName: "chevron.right").font(.captionMedium)
            }
            .font(compact ? .footnote : .footnoteMedium)
            .foregroundStyle(Theme.ink.opacity(Theme.Emphasis.glass))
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
                .minimumScaleFactor(Theme.Scale.labelMin)
                .foregroundStyle(ink.opacity(available ? Theme.Emphasis.folio : Theme.Emphasis.muted))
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
        .animation(Theme.Motion.unlessReduced(Theme.Motion.select, reduceMotion), value: selected)
    }

    private var ghost: some View {
        Capsule().fill(ink.opacity(Theme.Emphasis.ghost)).frame(height: Theme.Size.ghostLine)
    }
}

/// Lectura guiada (LG-A, Fer, 9 dic 2026: «algo fino, verde y elegante»): una raya verde fina bajo
/// el renglón que lees y lo demás apenas aclarado con el papel del libro. La raya se desliza al
/// renglón siguiente con un resorte corto.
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
            .opacity(Theme.Reader.guideSoften)
            Capsule()
                .fill(Theme.accent)
                .frame(width: max(Theme.Size.collapsed, across.upperBound - across.lowerBound), height: Theme.Reader.guideLine)
                .offset(x: across.lowerBound, y: rows.upperBound + Theme.Reader.guideLineGap)
        }
        .animation(Theme.Motion.unlessReduced(Theme.Motion.select, reduceMotion), value: band)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// La hendidura: el pedazo que se lee, grande, con la letra del libro, siempre en un renglón. Palabra
/// por palabra (HE-A) lleva su letra de enfoque en verde, siempre en el mismo lugar de la ranura para
/// que el ojo no se mueva; por frase (HE-B), va centrada en la ranura (LR-C). La seña ✦ de una
/// nota omitida va en verde tenue; en pausa dice qué es.
/// En pausa, la ranura enseña la frase alrededor de la palabra elegida, con esa palabra en el color
/// de resalte y al centro (RP2, 8 dic 2026): la palabra no se repite sola en la ranura y en la columna.
struct SlitPausedPhrase: View {
    /// Palabras de antes (la más cercana al final) y de después; se quitan de las orillas hasta que
    /// quepan enteras: nunca una palabra partida a la mitad.
    let before: [String]
    let word: String
    let after: [String]
    let ink: Color
    /// Grande como al leer (TT1) o mediana (TT2, la de siempre): más contexto a cada lado.
    var large = false
    @State private var wordWidth: CGFloat = 0

    var body: some View {
        // La palabra elegida al centro de la ranura, en línea con la banda de la columna (LR-C): lo de
        // antes se recarga en ella desde la izquierda y lo de después sigue a la derecha, cada uno con
        // las palabras enteras que le quepan en su mitad.
        GeometryReader { geo in
            let half = Theme.Reader.slitPausedSide(in: geo.size.width, word: wordWidth)
            HStack(spacing: Theme.Space.xs) {
                side(before.count) { before.suffix($0) }
                    .frame(width: half, alignment: .trailing)
                Text(word).foregroundStyle(Theme.highlight)
                    .fixedSize(horizontal: true, vertical: false)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { wordWidth = $0 }
                side(after.count) { after.prefix($0) }
                    .frame(width: half, alignment: .leading)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .font(large ? .bookTitle : .bookTitleShort)
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    private func side(_ count: Int, _ words: @escaping (Int) -> ArraySlice<String>) -> some View {
        ViewThatFits(in: .horizontal) {
            ForEach((0...count).reversed(), id: \.self) { reach in
                Text(words(reach).joined(separator: " "))
                    .foregroundStyle(ink.opacity(Theme.Emphasis.aside))
                    .fixedSize(horizontal: true, vertical: false) // si no cabe, entra la versión con menos palabras
            }
        }
    }
}

struct SlitText: View {
    let text: String
    let focus: Int?
    let ink: Color
    var paused = false
    @State private var letterWidth: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if text == Slit.marker {
            Text(paused ? Slit.marker + " nota · toca para abrirla" : Slit.marker)
                .font(paused ? .prose : .bookTitle)
                .foregroundStyle(Theme.accent.opacity(paused ? Theme.Emphasis.full : Theme.Emphasis.aside))
                .frame(maxWidth: .infinity)
        } else if let focus, focus < text.count {
            let characters = Array(text)
            // La letra de enfoque queda fija un poco antes del centro (`Reader.slitFocusAnchor`): la letra
            // cae en el primer tercio de la palabra, así la palabra entera se ve al centro (LR-C).
            GeometryReader { geo in
                HStack(spacing: 0) {
                    Text(String(characters[..<focus]))
                        .frame(width: Theme.Reader.slitFocusLead(in: geo.size.width, letter: letterWidth), alignment: .trailing)
                    Text(String(characters[focus])).foregroundStyle(Theme.highlight)
                        .fixedSize(horizontal: true, vertical: false)
                        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { letterWidth = $0 }
                    Text(String(characters[(focus + 1)...]))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .font(.bookTitle)
            .foregroundStyle(ink)
            .lineLimit(1)
            .minimumScaleFactor(Theme.Reader.slitLongShrink)
        } else {
            // Por frase, centrada en la ranura (LR-C, Fernando 14 dic 2026): entera si cabe; si no, se achica.
            ViewThatFits(in: .horizontal) {
                phrase(shrinks: false)
                phrase(shrinks: true)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

extension SlitText {
    /// La frase al centro; solo la versión que no cabe se achica.
    fileprivate func phrase(shrinks: Bool) -> some View {
        Text(text)
            .font(.bookTitle)
            .foregroundStyle(ink)
            .lineLimit(1)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: !shrinks, vertical: false)
            .minimumScaleFactor(shrinks ? (typeSize.isAccessibilitySize ? Theme.Reader.slitLongShrink : Theme.Reader.slitPhraseShrink) : 1)
            .frame(maxWidth: shrinks ? .infinity : nil)
    }
}

extension View {
    /// La ranura de la hendidura como tarjeta (HP2): un velo de la tinta del libro, sin rayas.
    /// En modo tinta (solo blanco y negro) un velo se pierde: lleva un filo fino de tinta.
    func slitCard(_ color: Color, ink: Bool = false) -> some View {
        background(color.opacity(ink ? 0 : Theme.Emphasis.veil), in: RoundedRectangle(cornerRadius: Theme.Radius.inset))
            .overlay {
                if ink { RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(color, lineWidth: Theme.Size.hairline) }
            }
    }
}

/// Una muesca verde en el filo de la hendidura, encima o debajo de la letra de enfoque.
struct SlitNotch: View {
    var body: some View {
        Capsule()
            .fill(Theme.highlight)
            .frame(width: Theme.Reader.slitNotch.width, height: Theme.Reader.slitNotch.height)
            .accessibilityHidden(true)
    }
}

/// La banda del centro de la columna de palabras en pausa (TX1): marca la palabra elegida con el
/// verde: fondo apenas teñido y filo pleno, del mismo verde que la barra (VC1).
struct SlitColumnMark: View {
    let height: CGFloat
    /// La tinta del libro: la caja es un velo de ella, sin verde (CM2: el único verde en pausa vive en la ranura).
    let tint: Color
    /// En modo tinta, solo el filo de la tinta y sin fondo.
    var inkMode = false

    var body: some View {
        RoundedRectangle(cornerRadius: Theme.Radius.inset)
            .fill(tint.opacity(inkMode ? 0 : Theme.Emphasis.veil))
            .strokeBorder(tint.opacity(inkMode ? Theme.Emphasis.full : 0), lineWidth: Theme.Reader.slitMarkEdge)
            .frame(height: height)
            .accessibilityHidden(true)
    }
}

/// En continuo, bajo el pie: una rayita corta con la tinta del libro que se llena
/// con lo leído del capítulo. Quieta; en lugar de la barra de desplazamiento (SC-C).
struct ChapterLine: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let done: Double
    let ink: Color

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(ink.opacity(Theme.Emphasis.ghost))
            Capsule().fill(ink)
                .frame(width: Theme.Reader.chapterLine * min(max(done, 0), 1))
        }
        .frame(width: Theme.Reader.chapterLine, height: Theme.Size.progress)
        .animation(Theme.Motion.unlessReduced(Theme.Motion.standard, reduceMotion), value: done)
        .accessibilityElement()
        .accessibilityLabel("Capítulo")
        .accessibilityValue(done.percentText)
    }
}

/// Barra de avance del lector: un riel fino, lo leído en tinta y una perilla
/// chica. Se arrastra o se toca en cualquier punto; el área de toque es alta.
struct ScrubberBar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let value: Double
    var enabled = true
    /// Dónde hay marcadores (0 a 1): una rayita verde por cada uno (BA1, 8 dic 2026).
    var marks: [Double] = []
    let onChange: (Double) -> Void
    let onEnd: () -> Void
    @State private var dragging = false
    @State private var vertical = false
    /// El dedo sigue en la barra. Si iOS cancela el arrastre (en «Seguido» el PDF se quedaba con el toque),
    /// no llega `onEnded`: el número cambiaba y la hoja no (5 dic 2026). Al soltarse, igual se va.
    @GestureState private var touching = false

    // El dedo, las marcas y el centro de la perilla comparten el mismo recorrido útil.
    static func center(_ value: Double, width: CGFloat) -> CGFloat {
        let travel = max(0, width - Theme.Size.scrubberKnob)
        return (width - travel) / 2 + travel * min(max(value, 0), 1)
    }

    static func fraction(at x: CGFloat, width: CGFloat) -> Double {
        let travel = width - Theme.Size.scrubberKnob
        guard travel > 0 else { return x > width / 2 ? 1 : 0 }
        return min(max((x - center(0, width: width)) / travel, 0), 1)
    }

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let x = Self.center(value, width: width)
            let start = Self.center(0, width: width)
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.ink.opacity(Theme.Emphasis.faint))
                    .frame(height: Theme.Size.stageBarThin)
                    .padding(.horizontal, start)
                Capsule().fill(Theme.accent)
                    .frame(width: max(Theme.Size.collapsed, x - start), height: Theme.Size.stageBarThin)
                    .offset(x: start)
                ForEach(marks.indices, id: \.self) { index in
                    Capsule().fill(Theme.highlight)
                        .overlay(Capsule().stroke(Theme.paper, lineWidth: Theme.Size.hairline))
                        .frame(width: Theme.Size.scrubberTick.width, height: Theme.Size.scrubberTick.height)
                        .offset(x: Self.center(marks[index], width: width) - Theme.Size.scrubberTick.width / 2)
                }
                Circle().fill(Theme.accent)
                    .overlay(Circle().stroke(Theme.paper, lineWidth: Theme.Size.hairline))
                    .frame(width: Theme.Size.scrubberKnob, height: Theme.Size.scrubberKnob)
                    .scaleEffect(dragging ? Theme.Scale.knobGrow : Theme.Emphasis.full)
                    .offset(x: x - start)
                    .animation(Theme.Motion.unlessReduced(Theme.Motion.select, reduceMotion), value: dragging)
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
                        onChange(Self.fraction(at: drag.location.x, width: width))
                    }
                    .onEnded { drag in
                        defer { dragging = false; vertical = false }
                        guard enabled, width > 0, !vertical else { return }
                        if !dragging { onChange(Self.fraction(at: drag.location.x, width: width)) }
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
        .opacity(enabled ? Theme.Emphasis.full : Theme.Emphasis.pressed)
        .accessibilityElement()
        .accessibilityAdjustableAction { direction in
            guard enabled else { return }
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
                    .phaseAnimator([Theme.Emphasis.full, Theme.Scale.equalizerLow]) { bar, phase in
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
