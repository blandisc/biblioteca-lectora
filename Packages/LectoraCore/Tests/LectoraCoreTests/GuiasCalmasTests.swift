import XCTest

/// Regla: el renglón y la hendidura respetan Reducir movimiento y se manejan con VoiceOver
/// (6 dic 2026: pulido de las lecturas guiadas).
final class GuiasCalmasTests: XCTestCase {
    private func source(_ path: String) -> String {
        DesignRulesTests.sources("App").first { $0.path == path }?.lines.joined(separator: "\n") ?? ""
    }

    func testGuidesRespectReduceMotion() {
        let slit = source("App/Shared/Reader/SlitScreen.swift")
        XCTAssertFalse(slit.isEmpty)
        XCTAssertFalse(slit.contains(".animation(Theme.Motion.press, value: index)"), "El pedazo cambia sin fundido con Reducir movimiento")
        XCTAssertFalse(slit.contains(".animation(Theme.Motion.select, value: pace)"))
        let components = source("App/Shared/Design/Components.swift")
        XCTAssertFalse(components.contains(".animation(Theme.Motion.select, value: band)"), "El renglón salta sin resorte con Reducir movimiento")
    }

    func testSlitWorksWithVoiceOver() {
        let slit = source("App/Shared/Reader/SlitScreen.swift")
        XCTAssertTrue(slit.contains(".accessibilityAction(.magicTap)"), "Empezar y pausar sin tocar la pantalla")
        XCTAssertTrue(slit.contains(".accessibilityAdjustableAction"), "Moverse pedazo por pedazo con VoiceOver")
    }

    /// La hendidura se mueve hacia arriba y hacia abajo, como un texto que se desplaza: arriba adelanta, abajo
    /// regresa; de lado ya no (Fernando, 7 dic 2026). Sostener y deslizar, ⌥ con las flechas y «Oración»
    /// brincan una oración (SA1); moverla a mano vuelve a contar el tiempo del pedazo (F3); el primer aviso
    /// dice los dos sentidos (F4); el ritmo cambia sin pausar (RI1); en pausa, la columna de palabras (TX1); la palabra no se mueve (PU1); sostener no pausa (VB1).
    func testSlitStepsUpAndDown() {
        let slit = source("App/Shared/Reader/SlitScreen.swift")
        XCTAssertTrue(slit.contains("guard abs(value.translation.height) > abs(value.translation.width) else { return }"), "Solo cuenta lo vertical")
        XCTAssertTrue(slit.contains("move(value.translation.height < 0 ? 1 : -1, sentence: held)"), "Arriba adelanta, abajo regresa; sostenido, una oración")
        XCTAssertFalse(slit.contains("value.translation.width > 0 ?"), "De lado ya no mueve")
        XCTAssertTrue(slit.contains(".onKeyPress(keys: [.upArrow, .rightArrow])") && slit.contains(".onKeyPress(keys: [.downArrow, .leftArrow])"))
        XCTAssertTrue(slit.contains("press.modifiers.contains(.option)") && slit.contains(".onKeyPress(.space)"), "⌥ brinca oraciones y espacio pausa")
        XCTAssertTrue(slit.contains("\"Regresar una oración\""), "En pausa, «Oración» regresa una oración")
        XCTAssertTrue(slit.contains(".task(id: playing ? index : nil)"), "Mover a mano reinicia el tiempo del pedazo")
        XCTAssertTrue(slit.contains("desliza arriba o abajo para moverte"), "El primer aviso dice cómo moverse")
        XCTAssertTrue(slit.contains("if playing {\n                // Corriendo, el ritmo sigue a la mano"), "Corriendo, el ritmo sigue a la mano")
        // PU1: la palabra se mide contra todo el alto, siempre a 40 %, corriendo y en pausa.
        XCTAssertTrue(slit.contains("Theme.Reader.slitTop(in: geo.size.height, share: share)"), "La palabra no se mueve")
        // TX1: en pausa, la columna de palabras con su selector; el párrafo ya no.
        XCTAssertTrue(slit.contains(".scrollTargetBehavior(.viewAligned)") && slit.contains("} else if !words.isEmpty {") && slit.contains("column(reach: bottomInset).padding(.top"), "En pausa, la columna")
        // VB1: sostener sin moverse no pausa.
        XCTAssertTrue(slit.contains("Date().timeIntervalSince(lastDown) >= Theme.Reader.slitHold { return }"), "Sostener no pausa")
        XCTAssertTrue(slit.contains("Slit.startIndex(atOffset: fresh.start"), "Empieza donde ibas, con el capítulo entero")
        let js = (try? String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Resources/Reader/reader.js"), encoding: .utf8)) ?? ""
        XCTAssertTrue(js.contains("whole.setStart(doc.body, 0)"), "La hendidura trae el capítulo desde su principio (RE1)")
        XCTAssertTrue(js.contains("lastSelection.range"), "La palabra elegida manda dónde empezar")
        XCTAssertTrue(source("App/Shared/Reader/ReaderView.swift").contains("controller.slitMark("), "La oración se marca en la página antes de taparla")
    }

    /// En continuo la cinta del marcador se arrastra arriba o abajo y al soltar se guarda en ese renglón, con
    /// un toque ligero; un toque sin arrastrar hace lo de siempre; con VoiceOver, «Subir/Bajar el marcador»
    /// (Fernando, 7 dic 2026).
    func testContinuousBookmarkDrags() {
        let js = (try? String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Resources/Reader/reader.js"), encoding: .utf8)) ?? ""
        XCTAssertTrue(js.contains("watchBookmarkDrag(doc)"), "Cada capítulo escucha el dedo sobre la cinta")
        XCTAssertTrue(js.contains("if (!grab.moving && Math.abs(dy) < 6) return"), "Sin arrastrar no mueve nada")
        XCTAssertTrue(js.contains("if (draggedBookmark) { draggedBookmark = false; return }"), "Soltar tras arrastrar no cuenta como toque")
        XCTAssertTrue(js.contains("holdSelection(doc, true)") && js.contains("if (grab) event.preventDefault()"),
                      "Arrastrar la cinta no selecciona el texto")
        XCTAssertTrue(js.contains("'-webkit-touch-callout'") && js.contains("removeAllRanges()"))
        XCTAssertTrue(js.contains("const release = () => { if (grab) { clearTimeout(grab.timer); holdSelection(doc, false) } grab = null }"),
                      "Al soltar, seleccionar vuelve a funcionar")
        XCTAssertTrue(js.contains("post('bookmarkMoved', { from, to: line.cfi, excerpt: line.excerpt })"), "Al soltar dice el renglón nuevo")
        let view = source("App/Shared/Reader/ReaderView.swift")
        XCTAssertTrue(view.contains("mark.cfi = to") && view.contains("library.addBookmark(mark)"), "Se guarda en el renglón nuevo")
        XCTAssertTrue(view.contains(".sensoryFeedback(.impact(weight: .light), trigger: bookmarkMoves)"))
        XCTAssertTrue(view.contains("\"Subir el marcador\"") && view.contains("\"Bajar el marcador\""))
    }

    /// Muchos marcadores (MC1, QT1, BA1, PA1; 8 dic 2026): el botón suma uno en el renglón que lees,
    /// «Marcar aquí» lo pone donde seleccionaste, mantener el dedo sobre una cinta la levanta (y al soltarla pregunta «Mover / Quitar»;
    /// quitar trae «Deshacer») (sin confundirse con arrastrar) y cada marcador deja su rayita en la barra.
    func testManyBookmarksComeBackWithUndo() {
        let js = (try? String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Resources/Reader/reader.js"), encoding: .utf8)) ?? ""
        // 9 dic 2026: soltarla ya no la quita sin preguntar; abre «Mover / Quitar» como un toque (MK-A).
        XCTAssertTrue(js.contains("post('bookmarkLift', {})") && js.contains("post('bookmarkTap', { cfi: value")
                      && !js.contains("if (grab.pressed) { event.preventDefault(); return }"),
                      "Sostener la cinta la levanta: arrastrarla la mueve y soltarla ahí pregunta")
        XCTAssertTrue(js.contains("clearTimeout(grab.timer)") && js.contains("if (!moving) {"),
                      "Moverse antes de tiempo es arrastrar; quitar no la mueve")
        XCTAssertTrue(js.contains("reducedMotion?.matches || style.ink"), "Sin movimiento, la cinta se va al instante")
        XCTAssertTrue(js.contains("selectionLine()"), "«Marcar aquí» busca el renglón de lo seleccionado")
        let view = source("App/Shared/Reader/ReaderView.swift")
        XCTAssertTrue(view.contains(".undoNotice($removedBookmark") && view.contains("library.restoreBookmark($0)"),
                      "Quitar un marcador deja «Deshacer»")
        XCTAssertTrue(view.contains("\"Marcar aquí\"") && view.contains("case .bookmark: bookmarkSelection()"))
        XCTAssertTrue(view.contains(".onLongPressGesture { if let mark = currentBookmark { removeBookmark(mark) } }"),
                      "En páginas, mantener el dedo sobre la cinta de la esquina la quita")
        XCTAssertTrue(view.contains("accessibilityAction(named: \"Quitar marcador\")"))
        XCTAssertTrue(view.contains("marks: bookmarkFractions") && ((try? String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Shared/Design/Components/ReaderAudio.swift"), encoding: .utf8)) ?? "").contains("var marks: [Double]"),
                      "Cada marcador tiene su rayita en la barra")
        XCTAssertFalse(view.contains("library.removeBookmark(id: mark.id)\n        } else"), "El botón quita con «Deshacer»")
    }
}
