import LectoraCore
import SwiftUI

extension Slit.Unit: @retroactive Identifiable {
    public var id: Self { self }

    var name: String {
        switch self {
        case .phrase: "Frase"
        case .word: "Palabra"
        }
    }
}

/// La hendidura (HE-A y HE-B): el texto pasa por una ranura a media pantalla,
/// un pedazo a la vez, con lo de antes y lo de después en tenue. Tocar pausa;
/// deslizar hacia arriba adelanta un pedazo y hacia abajo regresa, como al desplazar un texto
/// (Fernando, 7 dic 2026; antes era a los lados); sostener y deslizar brinca una oración (SA1).
/// Trae el capítulo entero y empieza en la palabra elegida o en la primera oración completa de la
/// página (LR1); en pausa se abre el párrafo y tocar una palabra te lleva ahí (LR3). Al cerrar,
/// el libro queda donde ibas.
struct SlitScreen: View {
    let controller: ReaderController
    let paper: Color
    let ink: Color
    /// La forma de la ventana: en un pliego, la ranura en la página izquierda y los controles en la
    /// derecha. Antes la palabra que se lee caía justo en el pliegue (ronda 0). La lee de la ventana,
    /// como todo lo demás: la misma cuenta de página que el libro (`page(_:even:)`, `halves(of:)`).
    @Environment(\.windowLayout) private var window
    /// Con Reducir movimiento el pedazo cambia sin fundido y la cifra de la velocidad sin rodar.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Modo tinta (ET1): la palabra cambia sin fundido y la línea de avance va sólida.
    @AppStorage(InkMode.storageKey) private var inkMode = false
    /// Dónde va su ✕, a la misma altura que la del libro (`ReaderView.chromeTop`): sin isla ni hora
    /// arriba (el Duo cerrado) tocaba la orilla (ronda 3, A21).
    var chromeTop: CGFloat = 0
    /// Lo que ya trajo el libro al abrirla (con la oración marcada en la página); sin eso la pide.
    var opening: SlitOpening?
    let close: () -> Void

    @AppStorage(ReaderKeys.slitUnit) private var unit: Slit.Unit = .phrase
    @AppStorage(ReaderKeys.slitPace) private var pace = Slit.defaultWordsPerMinute
    @State private var text = ""
    @State private var chunks: [Slit.Chunk] = []
    @State private var index = 0
    @State private var playing = false
    @State private var finished = false
    @State private var loading = true
    /// Solo tus toques vibran: que el capítulo se acabe no (la lectura nunca vibra sola).
    @State private var taps = 0
    /// Dónde empezó: ahí el aviso explica los dos sentidos del dedo (F4).
    @State private var start = 0
    /// Cuándo bajó el dedo y si se sostuvo antes de deslizar (brinca una oración, SA1).
    @State private var pressedAt: Date?
    @State private var held = false

    private var current: Slit.Chunk? { chunks.indices.contains(index) ? chunks[index] : nil }
    /// PR-1: mientras corre solo queda la ranura (y, tenues, el avance y el ritmo); al pausar vuelven la ✕
    /// y los controles.
    private var showsControls: Bool { !playing || finished }
    /// En pausa, la ranura se abre al párrafo entero (LR3).
    private var showsParagraph: Bool { !playing && !finished && current != nil }

    var body: some View {
        Group {
            if let left = window.page(.leading, even: true) {
                HStack(spacing: 0) {
                    VStack(spacing: 0) {
                        closeRow
                        Spacer(minLength: 0)
                        slit.padding(.horizontal, Theme.Reader.textMargin)
                        Spacer(minLength: 0)
                    }
                    .frame(width: left)
                    .padding(.leading, window.evenInset(.leading))
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        controlBar
                    }
                    .frame(maxWidth: .infinity)
                }
                // De orilla a orilla y desde la izquierda: sin esto el par iba centrado, el papel no
                // tapaba el libro a los lados y la ranura cruzaba el pliegue (ronda 6, B2).
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            } else if let halves = window.halves(of: CGRect(origin: .zero, size: window.size), minHalf: Theme.Window.minPage) {
                // Abierto y de pie: la ranura al centro de la mitad de arriba y los controles en la de
                // abajo, al pulgar. A media pantalla, la palabra que lees caía junto al pliegue (ronda 1).
                // La mitad de arriba llega justo al pliegue, contando desde donde empieza esta vista.
                GeometryReader { geo in
                    VStack(spacing: 0) {
                        VStack(spacing: 0) {
                            closeRow
                            Spacer(minLength: 0)
                            slit
                            Spacer(minLength: 0)
                        }
                        .frame(height: max(Theme.Size.collapsed, halves.top.height - geo.windowFrame.minY))
                        VStack(spacing: 0) {
                            Spacer(minLength: 0)
                            controlBar
                        }
                        .frame(maxHeight: .infinity)
                    }
                }
            } else {
                VStack(spacing: 0) {
                    closeRow
                    Spacer(minLength: 0)
                    slit
                    Spacer(minLength: 0)
                    controlBar
                }
            }
        }
        .animation(Theme.Motion.standard, value: showsControls)
        .foregroundStyle(ink)
        .background(paper.ignoresSafeArea())
        // Con teclado: ↑ y → adelantan, ↓ y ← regresan; con ⌥, una oración; espacio pausa; + y − el ritmo.
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(keys: [.upArrow, .rightArrow]) { press in move(1, sentence: press.modifiers.contains(.option)); return .handled }
        .onKeyPress(keys: [.downArrow, .leftArrow]) { press in move(-1, sentence: press.modifiers.contains(.option)); return .handled }
        .onKeyPress(.space) { togglePlaying(); return .handled }
        .onKeyPress(characters: CharacterSet(charactersIn: "+=-")) { press in
            pace = Slit.step(from: pace, up: press.characters != "-")
            return .handled
        }
        .contentShape(Rectangle())
        .onTapGesture { togglePlaying() }
        .accessibilityAction(named: playing ? "Pausar" : "Reanudar") { togglePlaying() }
        .accessibilityAction(named: "Oración siguiente") { move(1, sentence: true) }
        .accessibilityAction(named: "Oración anterior") { move(-1, sentence: true) }
        .accessibilityAction(named: "Más rápido") { pace = Slit.step(from: pace, up: true) }
        .accessibilityAction(named: "Más despacio") { pace = Slit.step(from: pace, up: false) }
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    // Sostener el dedo quieto un momento antes de deslizar brinca una oración (SA1).
                    if pressedAt == nil { pressedAt = value.time; held = false }
                    if !held, let pressedAt, hypot(value.translation.width, value.translation.height) < Theme.Reader.slitSwipe,
                       value.time.timeIntervalSince(pressedAt) >= Theme.Reader.slitHold {
                        held = true
                    }
                }
                .onEnded { value in
                    defer { pressedAt = nil; held = false }
                    // Arriba adelanta, abajo regresa; de lado no hace nada.
                    guard abs(value.translation.height) >= Theme.Reader.slitSwipe else { return }
                    guard abs(value.translation.height) > abs(value.translation.width) else { return }
                    move(value.translation.height < 0 ? 1 : -1, sentence: held)
                }
        )
        #if os(iOS)
        // El toque mágico de VoiceOver solo existe en el iPhone.
        .accessibilityAction(.magicTap) { togglePlaying() }
        #endif
        .sensoryFeedback(.selection, trigger: taps)
        #if os(iOS)
        // Mientras corre sola nadie toca la pantalla: que no se apague a media frase.
        .onChange(of: playing) { _, now in UIApplication.shared.isIdleTimerDisabled = now }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        #endif
        .task { await load(nextChapter: false) }
        // Un pedazo a la vez: moverlo a mano vuelve a contar su tiempo desde cero (F3).
        .task(id: playing ? index : nil) { await run() }
        .onChange(of: unit) { _, _ in rechunk() }
    }

    private var closeRow: some View {
        HStack {
            CloseButton(label: "Terminar la hendidura", style: .glass) { leave() }
            Spacer()
        }
        .padding(.horizontal, Theme.Reader.chromeInset)
        .padding(.top, chromeTop)
        .opacity(showsControls ? Theme.Emphasis.rest : 0)
        .allowsHitTesting(showsControls)
        .accessibilityHidden(!showsControls)
    }

    private var controlBar: some View {
        controls
            .padding(.horizontal, Theme.Reader.textMargin)
            .padding(.bottom, Theme.Space.l)
    }

    /// La ranura: lo de antes en tenue, el pedazo entre dos filos y lo que sigue en tenue.
    private var slit: some View {
        Group {
            if showsParagraph { paragraph } else { running }
        }
        .animation(Theme.Motion.unlessReduced(Theme.Motion.standard, reduceMotion), value: showsParagraph)
    }

    /// En pausa: el párrafo de lo que lees, con tu pedazo en tinta y entre dos filos de lado; tocar
    /// otra parte del párrafo te lleva ahí (LR3).
    private var paragraph: some View {
        let range = Slit.paragraph(at: index, in: chunks)
        let reach = Theme.Reader.slitParagraphReach
        let shown = max(range.lowerBound, index - reach)..<min(range.upperBound, index + reach + 1)
        var line = AttributedString(shown.lowerBound > range.lowerBound ? "… " : "")
        for position in shown {
            var piece = AttributedString(chunks[position].text)
            if position == index {
                piece.foregroundColor = ink
                piece.underlineStyle = .single
            } else {
                piece.foregroundColor = ink.opacity(Theme.Emphasis.aside)
                piece.link = URL(string: "lectora-slit:\(position)")
            }
            line += piece
            line += AttributedString(position + 1 < shown.upperBound ? " " : "")
        }
        if shown.upperBound < range.upperBound { line += AttributedString(" …") }
        return Text(line)
            .font(.prose)
            .tint(ink.opacity(Theme.Emphasis.aside))
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.Reader.textMargin)
            .environment(\.openURL, OpenURLAction { url in
                if let position = Int(url.absoluteString.dropFirst("lectora-slit:".count)), chunks.indices.contains(position) {
                    index = position
                    taps += 1
                }
                return .handled
            })
            .accessibilityLabel(current?.text ?? "")
            .accessibilityHint("En pausa. Toca dos veces con dos dedos para seguir; las palabras del párrafo te llevan ahí")
            .accessibilityAdjustableAction(adjust)
    }

    /// Corriendo: lo de antes en tenue, el pedazo entre dos filos y lo que sigue en tenue.
    private var running: some View {
        VStack(spacing: Theme.Space.s) {
            Text(context(before: true))
                .font(.prose)
                .foregroundStyle(ink.opacity(Theme.Emphasis.aside))
                .multilineTextAlignment(.center)
                .lineLimit(Theme.Reader.slitContextLines, reservesSpace: true)
            VStack(spacing: 0) {
                Hairline()
                Group {
                    if finished {
                        Text("Fin del capítulo").font(.bookTitle).foregroundStyle(ink)
                    } else if let current {
                        SlitText(text: current.text, focus: unit == .word ? Slit.focusIndex(of: current.text) : nil, ink: ink)
                    } else {
                        Text(loading ? OpeningWords.opening : "").font(.bookTitle)
                    }
                }
                // El mismo alto por frase o por palabra: los filos no brincan al cambiar.
                .frame(maxWidth: .infinity, minHeight: Theme.Reader.slitHeight)
                .padding(.vertical, Theme.Reader.slitPadding)
                .contentTransition(inkMode ? .identity : .opacity)
                .animation(Theme.Motion.unlessReduced(Theme.Motion.press, reduceMotion || inkMode), value: index)
                Hairline()
            }
            Text(context(before: false))
                .font(.prose)
                .foregroundStyle(ink.opacity(Theme.Emphasis.aside))
                .multilineTextAlignment(.center)
                .lineLimit(Theme.Reader.slitContextLines, reservesSpace: true)
        }
        .padding(.horizontal, Theme.Reader.textMargin)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(finished ? "Fin del capítulo" : (current?.text ?? (loading ? OpeningWords.opening : "")))
        .accessibilityHint("Desliza hacia arriba con un dedo para adelantar y hacia abajo para regresar; toca dos veces con dos dedos para empezar o pausar")
        // Con VoiceOver el toque y el deslizón de la pantalla no llegan: lo mismo, por sus gestos
        // (y por oración, en sus acciones).
        .accessibilityAdjustableAction(adjust)
    }

    private func adjust(_ direction: AccessibilityAdjustmentDirection) {
        switch direction {
        case .increment: move(1, sentence: false)
        case .decrement: move(-1, sentence: false)
        @unknown default: break
        }
    }

    private var controls: some View {
        VStack(spacing: Theme.Space.l) {
            if !finished, !chunks.isEmpty { progress }
            if finished {
                PrimaryButton(title: "Seguir con el siguiente capítulo") {
                    Task { await load(nextChapter: true) }
                }
            } else if playing {
                // Corriendo, el ritmo sigue a la mano, tenue: cambia sin pausar (RI1).
                pacer.opacity(Theme.Emphasis.folioMuted)
            } else {
                // Una sola fila: por frase (HE-B) o palabra (HE-A) a la izquierda, como en toda
                // la app, y la velocidad a la derecha.
                // Con la letra más grande, la velocidad baja bajo frase o palabra.
                AdaptiveStack(spacing: Theme.Space.l) {
                    FilterBar(items: Array(Slit.Unit.allCases.reversed()), selection: $unit) { $0.name }
                    pacer.layoutPriority(1)
                }
                HStack(spacing: Theme.Space.l) {
                    Button { move(-1, sentence: true) } label: {
                        Label("Oración", systemImage: "arrow.counterclockwise")
                    }
                    .accessibilityLabel("Regresar una oración")
                    Text(hint)
                        .foregroundStyle(ink.opacity(Theme.Emphasis.folioMuted))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .font(.footnote)
            }
        }
        .buttonStyle(.plain)
    }

    /// La línea fina de lo que llevas del capítulo y lo que falta a este ritmo (AV1).
    private var progress: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            ThinProgress(value: Slit.progress(at: index, in: chunks))
            Text(minutesLeft)
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(ink.opacity(Theme.Emphasis.folioMuted))
        }
        .opacity(playing && !inkMode ? Theme.Emphasis.folioMuted : Theme.Emphasis.rest)
        .accessibilityElement(children: .combine)
    }

    private var minutesLeft: String {
        let minutes = Slit.minutesLeft(after: index, in: chunks, wordsPerMinute: pace)
        return minutes == 0 ? "Termina el capítulo" : "Faltan \(minutes) min del capítulo"
    }

    /// − 260 palabras/min +: la cifra arriba y su unidad chica abajo, entre los dos botones.
    private var pacer: some View {
        HStack(spacing: Theme.Space.s) {
            Button { pace = Slit.step(from: pace, up: false) } label: {
                Image(systemName: "minus").roundInGlass()
            }
            .accessibilityLabel("Más despacio")
            VStack(spacing: 0) {
                Text("\(pace)")
                    .font(.subheadlineMedium)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text("palabras/min")
                    .font(.caption)
                    .foregroundStyle(ink.opacity(Theme.Emphasis.folioMuted))
            }
            .lineLimit(1)
            .layoutPriority(1)
            .accessibilityElement(children: .combine)
            .animation(Theme.Motion.unlessReduced(Theme.Motion.select, reduceMotion), value: pace)
            Button { pace = Slit.step(from: pace, up: true) } label: {
                Image(systemName: "plus").roundInGlass()
            }
            .accessibilityLabel("Más rápido")
        }
    }

    private var hint: String {
        index == start ? "Toca para empezar · ↑ adelanta, ↓ regresa" : "Toca para seguir · ↓ regresa"
    }

    private func context(before: Bool) -> String {
        guard !chunks.isEmpty else { return "" }
        let next = index + 1
        let range = before
            ? max(0, index - Theme.Reader.slitContext)..<index
            : min(chunks.count, next)..<min(chunks.count, next + Theme.Reader.slitContext)
        return chunks[range].map(\.text).joined(separator: " ")
    }

    private func load(nextChapter: Bool) async {
        loading = true
        defer { loading = false }
        let given = nextChapter ? nil : opening
        var fetched = given
        if fetched == nil { fetched = await controller.slitText(nextChapter: nextChapter) }
        guard let fresh = fetched else {
            if nextChapter { leave() }
            return
        }
        text = fresh.text
        chunks = Slit.chunks(fresh.text, unit: unit)
        // El capítulo entero, para regresar hasta su principio; empieza donde ibas (LR1, RE1).
        index = Slit.startIndex(atOffset: fresh.start, in: chunks, selection: fresh.chosen)
        start = index
        finished = chunks.isEmpty
        playing = nextChapter
    }

    private func togglePlaying() {
        guard !finished, !chunks.isEmpty else { return }
        playing.toggle()
        taps += 1
    }

    /// Un pedazo o una oración, adelante (1) o atrás (-1).
    private func move(_ delta: Int, sentence: Bool) {
        guard sentence, !chunks.isEmpty else { return step(delta) }
        finished = false
        index = Slit.sentenceIndex(from: index, forward: delta > 0, in: chunks)
    }

    /// Cambiar de frase a palabra (o al revés) sigue en el mismo lugar del texto.
    private func rechunk() {
        let offset = current?.offset ?? 0, began = chunks.indices.contains(start) ? chunks[start].offset : 0
        chunks = Slit.chunks(text, unit: unit)
        index = Slit.index(atOffset: offset, in: chunks)
        start = Slit.index(atOffset: began, in: chunks)
    }

    private func step(_ delta: Int) {
        guard !chunks.isEmpty else { return }
        finished = false
        index = min(max(0, index + delta), chunks.count - 1)
    }

    /// Espera lo de este pedazo y pasa al siguiente; la tarea vuelve a empezar con cada pedazo.
    private func run() async {
        guard playing, let current else { return }
        try? await Task.sleep(for: .seconds(Slit.duration(of: current, wordsPerMinute: pace)))
        guard playing, !Task.isCancelled else { return }
        if index + 1 < chunks.count {
            index += 1
        } else {
            playing = false
            finished = true
        }
    }

    private func leave() {
        playing = false
        controller.slitGoTo(offset: current?.offset ?? 0)
        close()
    }
}
