import XCTest
@testable import LectoraCore

final class SlitTests: XCTestCase {
    private let text = "Así pues, ¿cuáles eran las verdaderas razones para mirar hacia Chipre? La idea más extendida, entonces, atribuía la decisión a Nasi."

    func testPlazosNoAcumulanRetrasoNiSaltanPalabrasTrasUnaPausa() {
        let inicio = ContinuousClock.now
        var vencimiento = inicio
        for _ in 0..<100 {
            vencimiento = Slit.deadline(after: vencimiento, now: vencimiento.advanced(by: .milliseconds(5)), duration: 0.06)
        }
        XCTAssertEqual(inicio.duration(to: vencimiento), .seconds(6))
        let vuelta = vencimiento.advanced(by: .seconds(1))
        XCTAssertEqual(Slit.deadline(after: vencimiento, now: vuelta, duration: 0.06), vuelta.advanced(by: .milliseconds(60)))
        XCTAssertEqual(Slit.deadline(after: nil, now: vuelta, duration: 0.06), vuelta.advanced(by: .milliseconds(60)))
    }

    func testOriginalOffsetsAndPrintedStarsSurviveReflow() {
        let text = "Sol          azul mar. Fin."
        let parts = Slit.chunks(text, unit: .phrase)
        XCTAssertEqual(Slit.startIndex(atOffset: 13, in: parts, selection: true), 0)
        XCTAssertEqual(parts[0].endOffset, 22)
        for mode in Slit.Unit.allCases {
            let pieces = Slit.chunks("✦\n🌞\n✦", unit: mode, markers: [5])
            XCTAssertFalse(pieces[0].isMarker)
            XCTAssertEqual(Slit.noteIndex(at: pieces.count - 1, in: pieces), 0)
        }
        let many = Slit.chunks(String(repeating: text + "\n", count: 80), unit: .phrase)
        let minutes = Slit.minutesByChunk(many, wordsPerMinute: 260, scale: Slit.pacing(many, wordsPerMinute: 260))
        for i in many.indices {
            XCTAssertEqual(minutes[i], Slit.minutesLeft(after: i, in: many, wordsPerMinute: 260))
        }
    }

    func testWordByWordKeepsEveryWordAndWhereItStarts() {
        let chunks = Slit.chunks(text, unit: .word)
        XCTAssertEqual(chunks.count, text.split(whereSeparator: \.isWhitespace).count)
        for chunk in chunks {
            let start = text.utf16.index(text.utf16.startIndex, offsetBy: chunk.offset)
            XCTAssertTrue(String(text[start...]).hasPrefix(chunk.text))
        }
    }

    func testPhrasesBreatheAtCommasAndSentenceEnds() {
        let chunks = Slit.chunks(text, unit: .phrase)
        XCTAssertEqual(chunks.first?.text, "Así pues,")
        XCTAssertTrue(chunks.contains { $0.text.hasSuffix("Chipre?") && $0.endsSentence })
        XCTAssertTrue(chunks.allSatisfy { $0.words <= 4 }, "Una frase cabe en un renglón (OR1)")
        // Nada se pierde: juntas, las frases son el texto.
        XCTAssertEqual(chunks.map(\.text).joined(separator: " "),
                       text.split(whereSeparator: \.isWhitespace).joined(separator: " "))
    }

    func testPhrasesCutBeforeAWordThatOpensAnotherIdea() {
        let chunks = Slit.chunks("las verdaderas razones para mirar hacia Chipre", unit: .phrase)
        XCTAssertEqual(chunks.first?.text, "las verdaderas razones")
    }

    /// A más ritmo, respiros más cortos (a 1000 una pausa fija se sentía como atorón), sin desaparecer y
    /// nunca más largos que antes.
    func testPausesShrinkWithPaceButNeverVanish() {
        let slow = Slit.pauses(wordsPerMinute: 200), mid = Slit.pauses(wordsPerMinute: 400), fast = Slit.pauses(wordsPerMinute: 1000)
        XCTAssertGreaterThan(slow.sentence, mid.sentence)
        XCTAssertGreaterThan(mid.sentence, fast.sentence)
        XCTAssertGreaterThan(mid.clause, fast.clause)
        XCTAssertLessThanOrEqual(slow.sentence, 0.45)
        XCTAssertLessThanOrEqual(slow.clause, 0.15)
        XCTAssertGreaterThanOrEqual(Slit.pauses(wordsPerMinute: 100_000).sentence, 0.12)
        XCTAssertGreaterThanOrEqual(Slit.pauses(wordsPerMinute: 100_000).clause, 0.05)
    }

    func testEverySentenceEndsWithARest() {
        let plain = Slit.Chunk(text: "la idea", offset: 0, endOffset: 7, words: 2, endsSentence: false, endsClause: false)
        var end = plain
        end.endsSentence = true
        XCTAssertGreaterThan(Slit.duration(of: end, wordsPerMinute: 260), Slit.duration(of: plain, wordsPerMinute: 260))
    }

    func testPaceIsHeldWithinWhatResearchSupports() {
        XCTAssertEqual(Slit.wordsPerMinuteRange, 200...1000, "De 200 a 1000 (Fernando, 7 dic 2026)")
        XCTAssertEqual(Slit.step(from: 380, up: true), 400)
        XCTAssertEqual(Slit.step(from: 400, up: true), 420, "De 20 en 20 en todo el rango")
        XCTAssertEqual(Slit.step(from: 980, up: true), 1000)
        XCTAssertEqual(Slit.step(from: 720, up: false), 700)
        XCTAssertEqual(Slit.step(from: 1000, up: true), 1000)
        XCTAssertEqual(Slit.step(from: 200, up: false), 200)
        XCTAssertTrue(Slit.wordsPerMinuteRange.contains(Slit.defaultWordsPerMinute))
        // A 260 ppm, diez palabras sin pausas tardan lo que dicen: ~2,3 s.
        let ten = Slit.Chunk(text: "", offset: 0, endOffset: 0, words: 10, endsSentence: false, endsClause: false)
        XCTAssertEqual(Slit.duration(of: ten, wordsPerMinute: 260), 600.0 / 260, accuracy: 0.01)
    }

    func testFocusLetterSitsJustBeforeTheMiddle() {
        XCTAssertEqual(Slit.focusIndex(of: "a"), 0)
        XCTAssertEqual(Slit.focusIndex(of: "idea"), 1)
        XCTAssertEqual(Slit.focusIndex(of: "«extendida,"), 3)
    }

    func testFindsTheChunkForAPosition() {
        let chunks = Slit.chunks(text, unit: .phrase)
        XCTAssertEqual(Slit.index(atOffset: 0, in: chunks), 0)
        XCTAssertEqual(Slit.index(atOffset: chunks[2].offset + 1, in: chunks), 2)
    }

    /// UX-8b: el título del capítulo iba pegado a la primera frase («Capítulo IEn un lugar…»).
    /// Un salto de renglón separa dos bloques: ningún pedazo los junta y el título respira.
    func testChapterTitleNeverRunsIntoTheFirstSentence() {
        let text = "Capítulo primero\nEn un lugar de la Mancha, de cuyo nombre\nno quiero acordarme."
        let phrases = Slit.chunks(text, unit: .phrase)
        XCTAssertEqual(phrases.first?.text, "Capítulo primero")
        XCTAssertEqual(phrases.first?.endsSentence, true, "el título termina con un respiro")
        XCTAssertTrue(phrases[1].text.hasPrefix("En un lugar"))
        XCTAssertFalse(phrases.contains { $0.text.contains("primero En") || $0.text.contains("nombre no") })
        let words = Slit.chunks(text, unit: .word)
        XCTAssertEqual(words[1].text, "primero")
        XCTAssertTrue(words[1].endsSentence)
        XCTAssertEqual(words[2].offset, ("Capítulo primero\n" as NSString).length)
    }

    // MARK: - Dónde empieza y cómo se mueve (LR1, SA1, AV1, LR3, NP1)

    private let chapter = "Primera oración del capítulo. Segunda oración que sigue, con su coma.\nOtro párrafo empieza aquí. Y termina."

    private func offset(of word: String, in text: String) -> Int {
        text.range(of: word)!.lowerBound.utf16Offset(in: text)
    }

    /// Sin nada elegido, empieza en la primera oración completa de la página (IN1), nunca a media frase;
    /// con una palabra elegida, en esa palabra. Lo de antes queda para regresar (RE1).
    func testSlitStartsAtAWholeSentenceOrTheChosenWord() {
        let chunks = Slit.chunks(chapter, unit: .word)
        let midSentence = offset(of: "que sigue", in: chapter)
        let start = Slit.startIndex(atOffset: midSentence, in: chunks, selection: false)
        XCTAssertEqual(chunks[start].text, "Otro")
        XCTAssertTrue(start > 0, "Lo de antes sigue cargado para regresar")
        let atSentence = Slit.startIndex(atOffset: offset(of: "Segunda", in: chapter), in: chunks, selection: false)
        XCTAssertEqual(chunks[atSentence].text, "Segunda")
        let chosen = Slit.startIndex(atOffset: midSentence, in: chunks, selection: true)
        XCTAssertEqual(chunks[chosen].text, "que")
        // En el salto de párrafo cuenta lo que sigue, no lo de antes.
        let atBreak = offset(of: "\nOtro", in: chapter)
        XCTAssertEqual(chunks[Slit.startIndex(atOffset: atBreak, in: chunks, selection: true)].text, "Otro")
        XCTAssertEqual(Slit.index(atOffset: offset(of: "coma", in: chapter), in: chunks),
                       chunks.firstIndex { $0.text == "coma." })
    }

    /// Una oración atrás vuelve a su principio y, si ya estás ahí, a la anterior; adelante, a la siguiente.
    func testSlitJumpsBySentence() {
        let chunks = Slit.chunks(chapter, unit: .phrase)
        let second = chunks.firstIndex { $0.text.hasPrefix("Segunda") }!
        let third = chunks.firstIndex { $0.text.hasPrefix("Otro") }!
        XCTAssertEqual(Slit.sentenceIndex(from: second + 1, forward: false, in: chunks), second)
        XCTAssertEqual(Slit.sentenceIndex(from: second, forward: false, in: chunks), 0)
        XCTAssertEqual(Slit.sentenceIndex(from: second, forward: true, in: chunks), third)
        XCTAssertEqual(Slit.sentenceIndex(from: chunks.count - 1, forward: true, in: chunks), chunks.count - 1)
        XCTAssertEqual(chunks[Slit.sentence(at: second, in: chunks)].last?.text.hasSuffix("coma."), true)
    }

    /// Con la pausa se abre el párrafo de lo que lees, y no el de al lado.
    func testSlitPausedShowsTheWholeParagraph() {
        let chunks = Slit.chunks(chapter, unit: .phrase)
        let second = chunks.firstIndex { $0.text.hasPrefix("Segunda") }!
        let paragraph = Slit.paragraph(at: second, in: chunks)
        XCTAssertEqual(paragraph.lowerBound, 0)
        XCTAssertEqual(chunks[paragraph].last?.text.hasSuffix("coma."), true)
        XCTAssertEqual(chunks[Slit.paragraph(at: chunks.count - 1, in: chunks)].first?.text.hasPrefix("Otro"), true)
    }

    /// «Faltan X min»: las palabras que quedan entre el ritmo, hacia arriba; cambia con el ritmo.
    func testSlitSaysMinutesLeft() {
        let words = Array(repeating: "palabra", count: 520).joined(separator: " ")
        let chunks = Slit.chunks(words, unit: .word)
        XCTAssertEqual(Slit.minutesLeft(after: 0, in: chunks, wordsPerMinute: 260), 2)
        XCTAssertEqual(Slit.minutesLeft(after: 0, in: chunks, wordsPerMinute: 1000), 1)
        XCTAssertEqual(Slit.minutesLeft(after: chunks.count - 1, in: chunks, wordsPerMinute: 260), 0)
        XCTAssertEqual(Slit.progress(at: chunks.count - 1, in: chunks), 1)
    }

    /// Una nota al pie o una imagen pasa como su seña ✦, sola y sin contar como palabra (NP1).
    func testSlitSkipsNotesWithAMarker() {
        let text = "Antes de la nota.\n\(Slit.marker)\nDespués sigue el texto."
        for unit in Slit.Unit.allCases {
            let chunks = Slit.chunks(text, unit: unit)
            let marker = chunks.first { $0.isMarker }
            XCTAssertNotNil(marker)
            XCTAssertEqual(marker?.words, 0)
            XCTAssertFalse(chunks.contains { !$0.isMarker && $0.text.contains(Slit.marker) })
        }
        let reader = (try? String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Resources/Reader/reader.js"), encoding: .utf8)) ?? ""
        XCTAssertTrue(reader.contains("slitSkipped(node)"), "reader.js brinca notas e imágenes y deja la seña")
    }

    /// El ritmo elegido es el de verdad (8 dic 2026): en un capítulo, palabras entre lo que tardan sus
    /// pedazos, respiros y palabras largas incluidos, da el ritmo elegido con menos de 2 % de error.
    func testSlitReadsAtTheChosenPace() {
        let sentence = "En aquella extraordinariamente fría madrugada, los cazadores, cansados y hambrientos, regresaron al campamento. ¿Quién había encendido el fuego? Nadie respondió; el viento soplaba entre los árboles."
        let chapter = "Capítulo uno\n" + Array(repeating: sentence, count: 40).joined(separator: " ") + "\n\(Slit.marker)\nFin."
        for unit in Slit.Unit.allCases {
            let chunks = Slit.chunks(chapter, unit: unit)
            let words = Double(chunks.reduce(0) { $0 + $1.words })
            for wpm in [200, 400, 700, 1000] {
                let scale = Slit.pacing(chunks, wordsPerMinute: wpm)
                let seconds = chunks.reduce(0) { $0 + Slit.duration(of: $1, wordsPerMinute: wpm, scale: scale) }
                let real = words / seconds * 60
                XCTAssertEqual(real, Double(wpm), accuracy: Double(wpm) * 0.02, "\(unit) a \(wpm): se leía a \(Int(real))")
                XCTAssertEqual(Slit.minutesLeft(after: -1, in: chunks, wordsPerMinute: wpm), max(1, Int((seconds / 60).rounded())))
            }
        }
    }

    /// Por palabra nunca hay fundido; por frase, solo abajo de 400 (FU1).
    func testSlitFadesOnlySlowPhrases() {
        XCTAssertFalse(Slit.fades(unit: .word, wordsPerMinute: 200))
        XCTAssertTrue(Slit.fades(unit: .phrase, wordsPerMinute: 380))
        XCTAssertFalse(Slit.fades(unit: .phrase, wordsPerMinute: 400))
    }

    /// En pausa, la columna es de palabras aunque se lea por frase: elegir una palabra lleva a su frase
    /// y la columna se centra en la primera palabra del pedazo de ahora (TX1).
    func testSlitColumnPicksWords() {
        let words = Slit.chunks(text, unit: .word), phrases = Slit.chunks(text, unit: .phrase)
        let chipre = words.firstIndex { $0.text == "Chipre?" }!
        let phrase = Slit.chunkIndex(forWord: chipre, words: words, in: phrases)
        XCTAssertTrue(phrases[phrase].text.hasSuffix("Chipre?"))
        let first = Slit.wordIndex(forChunk: phrase, in: phrases, words: words)
        XCTAssertTrue(phrases[phrase].text.hasPrefix(words[first].text))
    }
}

/// Tocar la seña ✦ en pausa abre su nota: cada seña sabe cuál nota es (NP1).
final class SlitNoteTests: XCTestCase {
    func testEachMarkerKnowsItsNote() {
        let chunks = Slit.chunks("Uno dos.\n✦\nTres cuatro.\n✦\nCinco.", unit: .word)
        let markers = chunks.indices.filter { chunks[$0].isMarker }
        XCTAssertEqual(markers.count, 2)
        XCTAssertEqual(markers.map { Slit.noteIndex(at: $0, in: chunks) }, [0, 1])
        XCTAssertNil(Slit.noteIndex(at: 0, in: chunks))
    }
}

/// Con VoiceOver se llega a cualquier marcador, adelante o atrás, y se da la vuelta.
final class BookmarkReachTests: XCTestCase {
    func testEveryBookmarkIsReachable() {
        let book = UUID()
        let marks = [0.7, 0.2, 0.5].map { Bookmark(bookID: book, cfi: "\($0)", fraction: $0, excerpt: nil) }
        XCTAssertEqual(Bookmark.next(after: 0.3, in: marks, forward: true)?.fraction, 0.5)
        XCTAssertEqual(Bookmark.next(after: 0.3, in: marks, forward: false)?.fraction, 0.2)
        XCTAssertEqual(Bookmark.next(after: 0.9, in: marks, forward: true)?.fraction, 0.2)
        XCTAssertEqual(Bookmark.next(after: 0.1, in: marks, forward: false)?.fraction, 0.7)
    }
}

/// El libro abre donde lo dejaste: si la letra se reacomoda, vuelve a lo que leías, no a lo que quedó
/// a la vista después. Y «Deshacer» mientras lees dura poco.
final class ResumeWhereYouLeftTests: XCTestCase {
    func testReflowReturnsToWhatYouWereReading() throws {
        let root = DesignRulesTests.root
        let reader = try String(contentsOf: root.appendingPathComponent("App/Resources/Reader/reader.js"), encoding: .utf8)
        XCTAssertTrue(reader.contains("const back = [reading, range]"), "Al reacomodar la letra, el libro vuelve a lo que leías")
        let view = try String(contentsOf: root.appendingPathComponent("App/Shared/Reader/ReaderView.swift"), encoding: .utf8)
        XCTAssertEqual(view.components(separatedBy: "lasts: Theme.Motion.readingUndoWindow").count - 1, 2,
                       "«Deshacer» del marcador y del subrayado duran lo corto")
    }
}

/// El aviso de «Deshacer» se quita deslizándolo hacia abajo, como una notificación, y con VoiceOver.
final class UndoNoticeSwipeTests: XCTestCase {
    func testUndoNoticeSwipesAway() throws {
        let buttons = try String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Shared/Design/Components/Buttons.swift"), encoding: .utf8)
        XCTAssertTrue(buttons.contains("Theme.Size.undoDismiss") && buttons.contains("\"Quitar el aviso\""))
    }
}

/// Hendidura pulida (VC1, CO1, HP2, 8 dic 2026): un toque fuera de la ranura nunca atora en la nota ✦,
/// tocar la palabra elegida sigue leyendo, y en modo tinta la ranura y la banda llevan filo, no velo.
final class SlitPolishTests: XCTestCase {
    func testTapsNeverGetStuckAndInkKeepsEdges() {
        let screen = DesignRulesTests.sources("App").first { $0.path.hasSuffix("SlitScreen.swift") }?.text ?? ""
        let pieces = (try? String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Shared/Design/Components/ReaderAudio.swift"), encoding: .utf8)) ?? ""
        XCTAssertFalse(screen.contains("if !playing, showNote() { return }"), "Un toque fuera de la ranura no abre la nota")
        XCTAssertTrue(screen.contains("position == columnWord ? togglePlaying()"), "Tocar la elegida sigue leyendo")
        XCTAssertTrue(screen.contains(".slitCard(ink, ink: inkMode)"), "La ranura sabe del modo tinta")
        XCTAssertTrue(pieces.contains("strokeBorder(color, lineWidth: Theme.Size.hairline)"), "En tinta la ranura lleva filo")
    }
}

/// Revisión con el sistema base (8 dic 2026): en pausa, cómo seguir se dice sobre la ranura, donde ya
/// miras, y regresar una oración va junto al avance; los grupos de controles se separan el doble (B2).
final class SlitControlsHierarchyTests: XCTestCase {
    func testHintLivesWhereYouLookAndGroupsBreathe() {
        let screen = (try? String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Shared/Reader/SlitScreen.swift"), encoding: .utf8)) ?? ""
        XCTAssertTrue(screen.contains("if playing { context(before: true) } else { pausedHint }"), "En pausa, la pista va sobre la ranura")
        XCTAssertTrue(screen.contains("VStack(spacing: Theme.Space.xl) {\n            if !chunks.isEmpty { progress }"), "Los grupos de controles se separan el doble")
        XCTAssertFalse(screen.contains("Label(\"Oración\", "), "«Oración» sola no dice qué hace")
    }
}

/// RP2: en pausa la palabra elegida no sale sola dos veces; la ranura enseña su frase alrededor.
final class SlitPausedPhraseTests: XCTestCase {
    func testPausedSlitShowsThePhraseAroundTheChosenWord() throws {
        let screen = try String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Shared/Reader/SlitScreen.swift"), encoding: .utf8)
        XCTAssertTrue(screen.contains("if !playing, let w = columnWord"), "En pausa la ranura debe mostrar la frase de la palabra elegida")
        XCTAssertTrue(screen.contains("SlitPausedPhrase("))
        let piece = try String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Shared/Design/Components/ReaderAudio.swift"), encoding: .utf8)
        XCTAssertTrue(piece.contains("Text(word).foregroundStyle(Theme.highlight)"), "La palabra elegida va en el color de resalte")
        XCTAssertFalse(piece.contains("truncationMode(.head)"), "Nunca una palabra partida: se quitan palabras enteras de las orillas")
        let paused = piece[piece.range(of: "struct SlitPausedPhrase")!.lowerBound...]
        XCTAssertTrue(paused.prefix(3000).contains(".font(large ? .bookTitle : .bookTitleShort)"), "En pausa la letra es mediana o grande, nunca chica (TT2/TT1)"); XCTAssertTrue(screen.contains("pausedLarge.toggle()"), "Hay selector entre letra mediana y grande")
        XCTAssertTrue(screen.contains("Text(\"\\(pace)\")\n                    .font(.bodyStrong)"), "La cifra de velocidad manda sobre su unidad")
        XCTAssertTrue(screen.contains("column(reach: bottomInset).padding(.top, Theme.Space.l)"), "La columna no va pegada a la ranura")
        XCTAssertTrue(screen.contains("progressRow(compact: true)"), "Con letra grande el renglón de abajo se compacta, nunca se parte en dos")
        XCTAssertTrue(screen.contains("position == columnWord ? Theme.Emphasis.full : Theme.Emphasis.soft"), "La columna va más tenue que la ranura")
        XCTAssertTrue(screen.contains("if playing, unit == .word"), "Las muescas solo apuntan cuando la palabra va al centro, leyendo")
        let mark = piece[piece.range(of: "struct SlitColumnMark")!.lowerBound...].prefix(700); XCTAssertFalse(mark.contains("highlight"), "CM2: la caja de la columna no lleva verde; el único verde en pausa es el de la ranura")
    }
}

/// Un interruptor de Ajustes dice qué hace: nadie prende algo a ciegas.
final class SettingsTogglesExplainTests: XCTestCase {
    func testReadingTogglesSayWhatTheyDo() throws {
        let screen = try String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Shared/Screens/SettingsScreen.swift"), encoding: .utf8)
        for line in screen.components(separatedBy: "\n") where line.contains("ToggleRow(") {
            XCTAssertTrue(line.contains("detail:"), "Interruptor sin explicación: \(line.trimmingCharacters(in: .whitespaces))")
        }
    }
}

/// En pausa se elige lo mismo que se lee, y la ranura va más cerca del centro.
final class SlitChoosesWhatItReadsTests: XCTestCase {
    func testPhraseModeChoosesPhrases() throws {
        let screen = try String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Shared/Reader/SlitScreen.swift"), encoding: .utf8)
        XCTAssertEqual(screen.components(separatedBy: "words = chunks").count - 1, 2,
                       "Por frase la columna en pausa elige frases, al abrir y al cambiar de modo")
        let theme = try String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Shared/Design/Theme.swift"), encoding: .utf8)
        XCTAssertTrue(theme.contains("static let slitShare: CGFloat = 0.38") && theme.contains("static let slitShareAboveFold: CGFloat = 0.62"), "La ranura va cerca del centro, no pegada arriba; en el Duo de pie, baja hacia el doblez")
    }
}
