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

/// La hendidura (HE-A y HE-B): el texto pasa por una ranura, un pedazo a la vez, siempre en el mismo
/// lugar: a 40 % del alto, corriendo y en pausa (PU1, AL1). Corriendo, un pedazo de cada lado en
/// tenue (CX1). Tocar pausa; sostener sin moverse no (VB1). Deslizar hacia arriba adelanta un pedazo y
/// hacia abajo regresa (Fernando, 7 dic 2026); sostener y deslizar brinca una oración (SA1). En pausa,
/// bajo la palabra, la columna de las palabras del capítulo, como el selector de la hora de iOS: se
/// desliza con inercia, se detiene justo en una palabra y la grande cambia con ella (TX1). Trae el
/// capítulo entero y empieza en la palabra elegida o en la primera oración completa de la página
/// (LR1); al acabar, «Terminaste el capítulo» (FN1). Al cerrar, el libro queda donde ibas.
struct SlitScreen: View {
    let controller: ReaderController
    let paper: Color
    let ink: Color
    /// La forma de la ventana: en un pliego, la ranura en la página izquierda y los controles en la
    /// derecha. Antes la palabra que se lee caía justo en el pliegue (ronda 0).
    @Environment(\.windowLayout) private var window
    /// Con Reducir movimiento el pedazo cambia sin fundido, la cifra sin rodar y la columna sin inercia.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    #if os(iOS)
    /// El iPhone acostado: la ranura a la izquierda y los controles a la derecha, como en el Duo.
    @Environment(\.verticalSizeClass) private var verticalSize
    #endif
    /// Modo tinta (ET1): la palabra cambia sin fundido y la línea de avance va sólida.
    @AppStorage(InkMode.storageKey) private var inkMode = false
    /// Dónde va su ✕, a la misma altura que la del libro (`ReaderView.chromeTop`).
    var chromeTop: CGFloat = 0
    /// Lo que ya trajo el libro al abrirla (con la oración marcada en la página); sin eso la pide.
    var opening: SlitOpening?
    let close: () -> Void

    @AppStorage(ReaderKeys.slitUnit) private var unit: Slit.Unit = .phrase
    @AppStorage(ReaderKeys.slitPausedLarge) private var pausedLarge = false
    /// Lo ancho de lo que se lee en la ranura, para poner las muescas sobre la letra de enfoque.
    @State private var textWidth: CGFloat = 0
    @AppStorage(ReaderKeys.slitPace) private var pace = Slit.defaultWordsPerMinute
    /// La primera vez el aviso explica los dos sentidos del dedo; después solo «Toca para seguir».
    @AppStorage(ReaderKeys.slitHintSeen) private var hintSeen = false
    @State private var text = ""
    /// Lo que dice cada seña ✦ del capítulo (NP1), y la que está abierta.
    @State private var notes: [String] = []
    @State private var openNote: SlitNote?
    /// La guía que usa la frase de ahora (larga o corta): lo de antes y después la sigue.
    /// Alto de la ranura: crece con la letra grande para no cortar la palabra.
    @ScaledMetric(relativeTo: .title) private var slitHeight = Theme.Reader.slitHeight
    /// Lo que mide la ranura de verdad (crece con la letra grande); la columna empieza bajo ella.
    @State private var bandHeight = Theme.Reader.slitBand
    /// Lo ancho del texto de la hendidura: de ahí sale la guía de la frase para lo de antes y después.
    @State private var chunks: [Slit.Chunk] = []
    /// Las palabras del capítulo, una por renglón de la columna en pausa (TX1).
    @State private var words: [Slit.Chunk] = []
    @State private var index = 0
    @State private var columnWord: Int?
    @State private var playing = false
    @State private var lastDeadline: ContinuousClock.Instant?
    @State private var finished = false
    @State private var loading = true
    /// Lo que se encogen los tiempos para que el capítulo dure lo que dice el ritmo (de verdad).
    @State private var scale = 1.0
    @State private var markers: Set<Int>?
    @State private var minutesByChunk: [Int] = []

    private func updateTiming() {
        lastDeadline = nil
        scale = Slit.pacing(chunks, wordsPerMinute: pace)
        minutesByChunk = Slit.minutesByChunk(chunks, wordsPerMinute: pace, scale: scale)
    }
    /// Solo tus toques vibran: que el capítulo se acabe no (la lectura nunca vibra sola). Un pedazo,
    /// la vibración de selección; una oración, un golpe ligero (VB1).
    @State private var taps = 0
    @State private var jumps = 0
    /// Cuándo bajó el dedo y si se sostuvo antes de deslizar (brinca una oración, SA1).
    @State private var pressedAt: Date?
    @State private var lastDown: Date?
    @State private var held = false
    /// Lo que llevas leyendo este capítulo, para el final (FN1).
    @State private var elapsed: TimeInterval = 0
    @State private var playedSince: Date?
    @State private var controlsHeight: CGFloat = 0

    private var current: Slit.Chunk? { chunks.indices.contains(index) ? chunks[index] : nil }
    /// PR-1: mientras corre solo queda la ranura (y, tenues, el avance y el ritmo); al pausar vuelven la ✕
    /// y los controles.
    private var showsControls: Bool { !playing }
    /// En pausa se ve la columna; con Reducir movimiento no se desliza sola y el dedo da pasos.
    private var swipeSteps: Bool { playing || reduceMotion }
    private var landscape: Bool {
        #if os(iOS)
        verticalSize == .compact
        #else
        false
        #endif
    }

    var body: some View {
        Group {
            if finished {
                end
            } else if let left = window.page(.leading, even: true) {
                HStack(spacing: 0) {
                    stage(bottomInset: 0)
                        .padding(.horizontal, Theme.Reader.textMargin)
                        .frame(width: left)
                        .padding(.leading, window.evenInset(.leading))
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        controlBar
                    }
                    .frame(maxWidth: .infinity)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            } else if let halves = window.halves(of: CGRect(origin: .zero, size: window.size), minHalf: Theme.Window.minPage) {
                // Abierto y de pie: la ranura en la mitad de arriba y los controles en la de abajo, al pulgar.
                GeometryReader { geo in
                    VStack(spacing: 0) {
                        stage(bottomInset: 0, share: Theme.Reader.slitShareAboveFold)
                            .frame(height: max(Theme.Size.collapsed, halves.top.height - geo.windowFrame.minY))
                        VStack(spacing: 0) {
                            Spacer(minLength: 0)
                            controlBar
                        }
                        .frame(maxHeight: .infinity)
                    }
                }
            } else if landscape {
                HStack(spacing: 0) {
                    stage(bottomInset: 0)
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        controlBar
                    }
                }
            } else {
                // La palabra se mide contra todo el alto, no contra lo que dejan los controles: así no
                // brinca cuando ellos cambian al pausar (PU1).
                stage(bottomInset: controlsHeight)
                    .overlay(alignment: .bottom) {
                        controlBar.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { controlsHeight = $0 }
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
        .onTapGesture {
            // Sostener sin moverse no pausa (VB1): solo un toque corto.
            if let lastDown, Date().timeIntervalSince(lastDown) >= Theme.Reader.slitHold { return }
            // Tocar fuera de la ranura siempre pausa o sigue; la nota ✦ se abre tocando la ranura (NP1),
            // así un toque en otro lado nunca deja atorado en la nota.
            togglePlaying()
        }
        .accessibilityAction(named: "Abrir la nota") { _ = showNote() }
        .accessibilityAction(named: playing ? "Pausar" : "Reanudar") { togglePlaying() }
        .accessibilityAction(named: "Oración siguiente") { move(1, sentence: true) }
        .accessibilityAction(named: "Oración anterior") { move(-1, sentence: true) }
        .accessibilityAction(named: "Más rápido") { pace = Slit.step(from: pace, up: true) }
        .accessibilityAction(named: "Más despacio") { pace = Slit.step(from: pace, up: false) }
        .sidePanel(item: $openNote, beside: true) { SlitNoteSheet(note: $0) }
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    // El primer toque de cada gesto (sin moverse) vuelve a empezar la cuenta: un gesto que el
                    // sistema canceló no deja una hora vieja que haría ignorar los toques siguientes.
                    if pressedAt == nil || value.translation == .zero { pressedAt = value.time; lastDown = Date(); held = false }
                    if !held, let pressedAt, hypot(value.translation.width, value.translation.height) < Theme.Reader.slitSwipe,
                       value.time.timeIntervalSince(pressedAt) >= Theme.Reader.slitHold {
                        held = true
                    }
                }
                .onEnded { value in
                    defer { pressedAt = nil; held = false }
                    // En pausa el dedo mueve la columna, no la pantalla (TX1).
                    guard swipeSteps else { return }
                    guard abs(value.translation.height) >= Theme.Reader.slitSwipe else { return }
                    guard abs(value.translation.height) > abs(value.translation.width) else { return }
                    move(value.translation.height < 0 ? 1 : -1, sentence: held)
                }
        )
        #if os(iOS)
        .accessibilityAction(.magicTap) { togglePlaying() }
        #endif
        .sensoryFeedback(.selection, trigger: taps)
        .sensoryFeedback(.impact(weight: .light), trigger: jumps)
        .onChange(of: playing) { _, now in
            lastDeadline = nil
            if now {
                playedSince = Date()
                hintSeen = true
            } else if let since = playedSince {
                elapsed += Date().timeIntervalSince(since)
                playedSince = nil
                columnWord = Slit.wordIndex(forChunk: index, in: chunks, words: words)
            }
            #if os(iOS)
            // Mientras corre sola nadie toca la pantalla: que no se apague a media frase.
            UIApplication.shared.isIdleTimerDisabled = now
            #endif
        }
        #if os(iOS)
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        #endif
        .onChange(of: columnWord) { _, word in
            // La columna manda en pausa: la palabra grande sigue a la que queda en la banda.
            guard !playing, let word else { return }
            let chunk = Slit.chunkIndex(forWord: word, words: words, in: chunks)
            guard chunk != index else { return }
            index = chunk
            finished = false
            taps += 1
        }
        .onChange(of: index) { _, now in
            // Con flechas o con VoiceOver, la columna sigue a la palabra.
            guard !playing, let word = columnWord, Slit.chunkIndex(forWord: word, words: words, in: chunks) != now else { return }
            withAnimation(Theme.Motion.unlessReduced(Theme.Motion.standard, reduceMotion)) {
                columnWord = Slit.wordIndex(forChunk: now, in: chunks, words: words)
            }
        }
        .onChange(of: pace) { _, _ in updateTiming() }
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
        .opacity(showsControls ? Theme.Emphasis.full : 0)
        .allowsHitTesting(showsControls)
        .accessibilityHidden(!showsControls)
    }

    private var controlBar: some View {
        controls
            .padding(.horizontal, Theme.Reader.textMargin)
            .padding(.bottom, Theme.Space.l)
    }

    /// La ranura fija a 40 % del alto (PU1): arriba la ✕ y lo de antes; abajo lo que sigue o, en pausa,
    /// la columna. `bottomInset` es lo que tapan los controles encima.
    private func stage(bottomInset: CGFloat, share: CGFloat = Theme.Reader.slitShare) -> some View {
        GeometryReader { geo in
            let top = Theme.Reader.slitTop(in: geo.size.height, share: share)
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    closeRow
                    Spacer(minLength: 0)
                    playMark
                    Spacer(minLength: 0)
                    if playing { context(before: true) } else { pausedHint }
                }
                .frame(height: top)
                band
                Group {
                    if playing {
                        VStack(spacing: 0) {
                            context(before: false)
                            Spacer(minLength: 0)
                        }
                    } else if !words.isEmpty {
                        // Aire entre la ranura y la columna: dos cosas distintas, no una pegada a la otra.
                        // La columna baja hasta la orilla, bajo los controles: deslizar ahí también la mueve.
                        column(reach: bottomInset).padding(.top, Theme.Space.l)
                    } else {
                        Color.clear
                    }
                }
                .frame(height: max(Theme.Size.collapsed, geo.size.height - top - bandHeight - (playing ? bottomInset : 0)))
                Spacer(minLength: 0)
            }
        }
    }

    /// El pedazo entre dos filos, siempre del mismo alto y en un renglón.
    private var band: some View {
        let fades = Slit.fades(unit: unit, wordsPerMinute: pace) && !reduceMotion && !inkMode
        return VStack(spacing: 0) {
            Color.clear.frame(height: Theme.Size.hairline)
            Group {
                if !playing, let w = columnWord, words.indices.contains(w), current?.text != Slit.marker {
                    let reach = Theme.Reader.slitPausedReach
                    SlitPausedPhrase(
                        before: words[max(0, w - reach)..<w].map(\.text),
                        word: words[w].text,
                        after: words[(w + 1)..<min(words.count, w + 1 + reach)].map(\.text),
                        ink: ink,
                        large: pausedLarge)
                } else if let current {
                    SlitText(text: current.text, focus: unit == .word ? Slit.focusIndex(of: current.text) : nil, ink: ink, paused: !playing)
                } else {
                    Text(loading ? OpeningWords.opening : "").font(.bookTitle)
                }
            }
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { textWidth = $0 }
            // Aire de tarjeta: la frase larga no llega a la orilla (el margen interior nunca menor que su hueco, B2).
            .padding(.horizontal, Theme.Space.l)
            .frame(height: slitHeight)
            .padding(.vertical, Theme.Reader.slitPadding)
            .contentTransition(fades ? .opacity : .identity)
            .animation(Theme.Motion.unlessReduced(Theme.Motion.press, !fades), value: index)
            Color.clear.frame(height: Theme.Size.hairline)
        }
        // La ranura es una tarjeta del papel con un velo de su tinta, sin rayas (HP2, 8 dic 2026).
        .slitCard(ink, ink: inkMode)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { bandHeight = $0 }
        .contentShape(Rectangle())
        // En pausa, tocar la ranura sobre una ✦ abre la nota que se brincó (NP1).
        .onTapGesture { if playing || !showNote() { togglePlaying() } }
        .accessibilityAction(named: "Abrir la nota") { _ = showNote() }
        .overlay {
            // Por palabra, la letra de enfoque cae siempre entre dos muescas: el ojo no busca.
            if playing, unit == .word, current.map({ $0.text != Slit.marker }) ?? false {
                VStack(spacing: 0) {
                    SlitNotch()
                    Spacer(minLength: 0)
                    SlitNotch()
                }
                // Dentro de la tarjeta, no montadas en su orilla; sobre la letra de enfoque, no al centro.
                .padding(.vertical, Theme.Space.s)
                .offset(x: Theme.Reader.slitFocusShift(in: textWidth))
            }
        }
        .padding(.horizontal, Theme.Reader.textMargin)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current?.text ?? (loading ? OpeningWords.opening : ""))
        .accessibilityHint("Toca dos veces con dos dedos para empezar o pausar")
        .accessibilityAdjustableAction(adjust)
    }

    /// Corriendo: un pedazo antes y uno después, apenas (CX1).
    private func context(before: Bool) -> some View {
        Text(contextText(before: before))
            .font(.prose)
            .foregroundStyle(ink.opacity(Theme.Emphasis.faint))
            .lineLimit(1)
            // Al centro, como la frase y la palabra de la ranura (LR-C).
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Theme.Reader.textMargin)
            .padding(.vertical, Theme.Space.s)
            .accessibilityHidden(true)
    }

    /// En pausa: las palabras del capítulo en una columna, una por renglón, como el selector de la hora
    /// (TX1). La banda del centro, marcada (MK1), elige; las de las orillas se apagan y se achican;
    /// entre oraciones queda un poco de aire. Tocar una palabra la centra.
    /// Corriendo, abajo: una pausa apenas dibujada dice dónde tocar para parar (todo el hueco la para).
    /// Empezar y pausar, en el mismo lugar: un círculo de filo fino con ▶ o ‖. En pausa se ve tranquilo;
    /// leyendo casi desaparece, para no distraer de la ranura (todo el hueco la sigue parando).
    private var playMark: some View {
        Button { togglePlaying() } label: {
            // El aro viene con el símbolo (sin forma a mano): ▶ o ‖ dentro de un círculo de filo fino.
            Image(systemName: playing ? "pause.circle" : "play.circle")
                .font(.slitMark)
                .contentTransition(.symbolEffect(.replace))
            .foregroundStyle(ink)
            .frame(width: Theme.Reader.slitMark, height: Theme.Reader.slitMark)
            .opacity(playing ? (inkMode ? Theme.Emphasis.faint : Theme.Emphasis.whisper) : Theme.Emphasis.half)
            .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .animation(Theme.Motion.unlessReduced(Theme.Motion.standard, reduceMotion), value: playing)
        .accessibilityLabel(playing ? "Pausar" : "Empezar")
    }

    /// `reach`: lo que la columna sigue debajo de los controles, solo para el dedo (ahí no se ve).
    private func column(reach: CGFloat) -> some View {
        GeometryReader { geo in
            let row = Theme.Reader.slitColumnRow
            let visible = max(row, geo.size.height - reach)
            let edgeScale = Theme.Reader.slitColumnEdgeScale
            let edgeFade = Theme.Emphasis.soft
            ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(spacing: 0) {
                    ForEach(words.indices, id: \.self) { position in
                        Text(words[position].text)
                            .font(.rowTitle)
                            // La frase ya se lee en la ranura: la columna solo sirve para elegir, va más tenue (RP2).
                            .opacity(position == columnWord ? Theme.Emphasis.full : Theme.Emphasis.soft)
                            .lineLimit(1)
                            .minimumScaleFactor(Theme.Reader.slitPhraseShrink)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, unit == .phrase ? Theme.Reader.textMargin : 0)
                            .frame(maxWidth: .infinity, minHeight: row)
                            .padding(.bottom, words[position].endsSentence ? Theme.Reader.slitSentenceGap : 0)
                            // El aire entre oraciones también es de la fila: tocarlo no arranca la lectura.
                            .contentShape(Rectangle())
                            // La elegida sigue leyendo; otra, se centra.
                            .onTapGesture { position == columnWord ? togglePlaying() : center(position) }
                            // La columna entera es un solo elemento que se ajusta con VoiceOver.
                            .accessibilityHidden(true)
                            .visualEffect { content, proxy in
                                let height = (proxy.bounds(of: .scrollView)?.height ?? 0) - reach
                                let distance = abs(proxy.frame(in: .scrollView).minY + row / 2 - height / 2)
                                let edge = min(1, distance / max(1, height / 2))
                                return content
                                    .opacity(Theme.Emphasis.full - edge * (Theme.Emphasis.full - edgeFade))
                                    .scaleEffect(Theme.Emphasis.full - edge * (Theme.Emphasis.full - edgeScale))
                            }
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.top, max(Theme.Size.collapsed, (visible - row) / 2), for: .scrollContent)
            .contentMargins(.bottom, max(Theme.Size.collapsed, (visible - row) / 2) + reach, for: .scrollContent)
            // Todo el hueco bajo la ranura, hasta los controles, se desliza (CO1).
            .contentShape(Rectangle())
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $columnWord, anchor: .top)
            // Al pausar, los controles crecen y la columna se encoge después de haberse colocado: sin
            // volver a colocarla, la banda marcaba la palabra siguiente a la elegida (14 dic 2026).
            .onChange(of: visible) { _, _ in recenter(proxy) }
            .onAppear { recenter(proxy) }
            .scrollDisabled(reduceMotion)
            .background {
                SlitColumnMark(height: row, tint: ink, inkMode: inkMode)
                    .padding(.horizontal, Theme.Reader.textMargin)
                    .padding(.bottom, reach)
            }
            // Las palabras se desvanecen al llegar a la ranura y a los controles: nunca se cortan en seco.
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(stops: Theme.Reader.slitColumnMask.map { .init(color: ink.opacity($0.opacity), location: $0.at) },
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: visible)
                    Color.clear
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(current?.text ?? "")
            .accessibilityHint(unit == .phrase ? "Desliza hacia arriba o abajo con un dedo para elegir otra frase" : "Desliza hacia arriba o abajo con un dedo para elegir otra palabra")
            .accessibilityAdjustableAction(adjust)
            }
        }
    }

    /// Vuelve a poner la palabra elegida en la banda, sin animar, cuando cambia el alto de la columna.
    private func recenter(_ proxy: ScrollViewProxy) {
        guard let word = columnWord else { return }
        Task { @MainActor in proxy.scrollTo(word, anchor: .top) }
    }

    private func center(_ position: Int) {
        withAnimation(Theme.Motion.unlessReduced(Theme.Motion.standard, reduceMotion)) { columnWord = position }
    }

    private func adjust(_ direction: AccessibilityAdjustmentDirection) {
        switch direction {
        case .increment: move(1, sentence: false)
        case .decrement: move(-1, sentence: false)
        @unknown default: break
        }
    }

    private var controls: some View {
        // Tres grupos (avance, modo y ritmo) separados el doble de lo que hay dentro de cada uno (B2).
        VStack(spacing: Theme.Space.xl) {
            if !chunks.isEmpty { progress }
            if playing {
                // Corriendo, el ritmo sigue a la mano: cambia sin pausar (RI1).
                pacer
            } else {
                // Una sola fila: por frase (HE-B) o palabra (HE-A) a la izquierda y la velocidad a la derecha.
                AdaptiveStack(spacing: Theme.Space.l) {
                    FilterBar(items: Array(Slit.Unit.allCases.reversed()), selection: $unit) { $0.name }
                    pacer.layoutPriority(1)
                }
            }
        }
        .buttonStyle(.plain)
        // Corriendo, todo el bloque tenue con una sola opacidad: se lee sin competir (en tinta, pleno).
        .opacity(playing && !inkMode ? Theme.Emphasis.half : Theme.Emphasis.full)
    }

    /// La línea fina de lo que llevas del capítulo y lo que falta a este ritmo (AV1).
    private var progress: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            ThinProgress(value: Slit.progress(at: index, in: chunks))
                .accessibilityHidden(true)
            // Si no cabe en un renglón (letra grande), se compacta: «21 min» y la flecha sola; nunca dos renglones.
            ViewThatFits(in: .horizontal) {
                progressRow(compact: false)
                progressRow(compact: true)
            }
            .font(.footnote)
        }
    }

    private func progressRow(compact: Bool) -> some View {
        HStack(spacing: Theme.Space.l) {
            Text(compact ? shortMinutesLeft : minutesLeft)
                .monospacedDigit()
                .fixedSize(horizontal: true, vertical: false) // dentro de ViewThatFits: si no cabe, entra la versión corta
                .frame(maxWidth: .infinity, alignment: .leading)
            // En pausa, regresar una oración vive junto a dónde vas, no suelto en una fila de abajo.
            if !playing {
                // Letra mediana (más contexto) o grande (como al leer): TT2 / TT1.
                Button { pausedLarge.toggle() } label: {
                    // Dos «A», chica y grande: la que está puesta va encendida.
                    HStack(alignment: .firstTextBaseline, spacing: Theme.Space.xs) {
                        Text("A").font(.footnote).foregroundStyle(pausedLarge ? ink.opacity(Theme.Emphasis.half) : Theme.highlight)
                        Text("A").font(.icon).foregroundStyle(pausedLarge ? Theme.highlight : ink.opacity(Theme.Emphasis.half))
                    }
                    .fixedSize(horizontal: true, vertical: false) // dentro de ViewThatFits: si no cabe, entra la versión corta
                    .frame(minWidth: Theme.Size.tapTarget, minHeight: Theme.Size.tapTarget)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(pausedLarge ? "Letra mediana" : "Letra grande")
                Button { move(-1, sentence: true) } label: {
                    Group {
                        if compact {
                            Image(systemName: "arrow.counterclockwise")
                        } else {
                            Label("Oración anterior", systemImage: "arrow.counterclockwise").fixedSize(horizontal: true, vertical: false) // dentro de ViewThatFits: si no cabe, entra la versión corta
                        }
                    }
                    .frame(minWidth: Theme.Size.tapTarget, minHeight: Theme.Size.tapTarget)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Regresar una oración")
            }
        }
    }

    private var shortMinutesLeft: String {
        let minutes = minutesByChunk.indices.contains(index) ? minutesByChunk[index] : 0
        return minutes <= 1 ? "< 1 min" : "\(minutes) min"
    }

    private var minutesLeft: String {
        let minutes = minutesByChunk.indices.contains(index) ? minutesByChunk[index] : 0
        return minutes <= 1 ? "Menos de 1 min" : "Faltan \(minutes) min del capítulo"
    }

    /// − 260 palabras/min +: la cifra arriba y su unidad chica abajo, entre los dos botones. Cada botón
    /// mide 44 y lleva 8 de margen: un toque cerca no pausa.
    private var pacer: some View {
        HStack(spacing: 0) {
            Button { pace = Slit.step(from: pace, up: false) } label: {
                Image(systemName: "minus").roundInGlass()
                    .padding(Theme.Reader.slitTapMargin)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Más despacio")
            VStack(spacing: 0) {
                // La cifra manda y la unidad va chica y tenue (B4: un salto de tamaño que se note).
                Text("\(pace)")
                    .font(.bodyStrong)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text("palabras/min")
                    .font(.caption)
                    .foregroundStyle(ink.opacity(Theme.Emphasis.aside))
            }
            .lineLimit(1)
            .layoutPriority(1)
            .accessibilityElement(children: .combine)
            .animation(Theme.Motion.unlessReduced(Theme.Motion.select, reduceMotion), value: pace)
            Button { pace = Slit.step(from: pace, up: true) } label: {
                Image(systemName: "plus").roundInGlass()
                    .padding(Theme.Reader.slitTapMargin)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Más rápido")
        }
    }

    /// En pausa, sobre la ranura y donde ya miras: cómo seguir (antes iba suelto en la esquina de abajo).
    private var pausedHint: some View {
        Text(hint)
            .font(.footnote)
            .foregroundStyle(ink.opacity(Theme.Emphasis.aside))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Theme.Reader.textMargin)
            .padding(.bottom, Theme.Space.l)
            .accessibilityHidden(true)
    }

    private var hint: String {
        #if os(macOS)
        "Espacio para empezar · ↑ ↓ para moverte"
        #else
        hintSeen ? "Toca para seguir" : "Toca para empezar · desliza arriba o abajo para moverte"
        #endif
    }

    /// Al acabar el capítulo (FN1): cuánto leíste y a qué ritmo, y adónde sigues.
    private var end: some View {
        VStack(spacing: 0) {
            closeRow
            Spacer(minLength: 0)
            VStack(spacing: Theme.Space.s) {
                Text("Terminaste el capítulo").font(.bookTitle)
                Text("\(max(1, Int((elapsed / 60).rounded()))) min · \(pace) palabras/min")
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(ink.opacity(Theme.Emphasis.aside))
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            VStack(spacing: Theme.Space.l) {
                ThinProgress(value: 1)
                PrimaryButton(title: "Siguiente capítulo") { Task { await load(nextChapter: true) } }
                SecondaryButton(title: "Volver al libro") { leave() }
            }
            .padding(.horizontal, Theme.Reader.textMargin)
            .padding(.bottom, Theme.Space.l)
        }
        .frame(maxWidth: Theme.Size.readingPanel)
        .frame(maxWidth: .infinity)
    }

    private func contextText(before: Bool) -> String {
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
        notes = fresh.notes
        markers = fresh.markers
        chunks = Slit.chunks(fresh.text, unit: unit, markers: markers)
        // En pausa se elige lo mismo que se lee: por frase, frases; por palabra, palabras.
        words = chunks
        updateTiming()
        // El capítulo entero, para regresar hasta su principio; empieza donde ibas (LR1, RE1).
        index = Slit.startIndex(atOffset: fresh.start, in: chunks, selection: fresh.chosen)
        columnWord = Slit.wordIndex(forChunk: index, in: chunks, words: words)
        elapsed = 0
        finished = chunks.isEmpty
        playing = nextChapter
    }

    /// Si el pedazo de ahora es una seña ✦, abre su nota y dice que sí.
    private func showNote() -> Bool {
        guard let note = Slit.noteIndex(at: index, in: chunks) else { return false }
        openNote = SlitNote(id: note, text: notes.indices.contains(note) ? notes[note] : "")
        return true
    }

    private func togglePlaying() {
        guard !finished, !chunks.isEmpty else { return }
        playing.toggle()
        taps += 1
    }

    /// Un pedazo o una oración, adelante (1) o atrás (-1).
    private func move(_ delta: Int, sentence: Bool) {
        guard !chunks.isEmpty else { return }
        finished = false
        lastDeadline = nil
        if sentence {
            index = Slit.sentenceIndex(from: index, forward: delta > 0, in: chunks)
            jumps += 1
        } else {
            index = min(max(0, index + delta), chunks.count - 1)
            taps += 1
        }
    }

    /// Cambiar de frase a palabra (o al revés) sigue en el mismo lugar del texto.
    private func rechunk() {
        // En pausa manda la palabra elegida en la columna, no el inicio de su frase.
        let offset = (!playing ? columnWord.flatMap { words.indices.contains($0) ? words[$0].offset : nil } : nil)
            ?? current?.offset ?? 0
        chunks = Slit.chunks(text, unit: unit, markers: markers)
        words = chunks
        updateTiming()
        index = Slit.index(atOffset: offset, in: chunks)
        columnWord = Slit.wordIndex(forChunk: index, in: chunks, words: words)
    }

    /// Espera lo de este pedazo y pasa al siguiente; la tarea vuelve a empezar con cada pedazo.
    private func run() async {
        guard playing, let current else { return }
        let clock = ContinuousClock()
        let seconds = Slit.duration(of: current, wordsPerMinute: pace, scale: scale)
        let deadline = Slit.deadline(after: lastDeadline, now: clock.now, duration: seconds)
        do { try await clock.sleep(until: deadline, tolerance: .zero) }
        catch { return }
        guard playing, !Task.isCancelled else { return }
        if index + 1 < chunks.count {
            lastDeadline = deadline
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

/// Una nota que la hendidura brincó, abierta al tocar su seña ✦ (NP1).
struct SlitNote: Identifiable {
    let id: Int
    let text: String
}

/// La nota que se brincó, en una hoja a su medida; al cerrarla sigues en pausa donde ibas.
struct SlitNoteSheet: View {
    let note: SlitNote
    private let dismiss = SheetDismiss()
    @State private var contentHeight: CGFloat = Theme.Size.collapsed

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(note.text.isEmpty ? "Esta nota no trae texto: es una imagen o un recuadro." : note.text)
                    .font(.prose)
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .screenContent(card: true)
                    .measuresSheet($contentHeight)
            }
            .fitsSheet(content: contentHeight)
            .pushedScreen("Nota")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton(label: "Volver a la lectura", style: .bar) { dismiss() } }
            }
        }
    }
}
