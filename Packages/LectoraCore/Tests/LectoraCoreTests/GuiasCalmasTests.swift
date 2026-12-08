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
    /// regresa; de lado ya no (Fernando, 7 dic 2026). Las flechas ↑ ↓ también.
    func testSlitStepsUpAndDown() {
        let slit = source("App/Shared/Reader/SlitScreen.swift")
        XCTAssertTrue(slit.contains("guard abs(value.translation.height) > abs(value.translation.width) else { return }"), "Solo cuenta lo vertical")
        XCTAssertTrue(slit.contains("step(value.translation.height < 0 ? 1 : -1)"), "Arriba adelanta, abajo regresa")
        XCTAssertFalse(slit.contains("value.translation.width > 0 ?"), "De lado ya no mueve")
        XCTAssertTrue(slit.contains(".onKeyPress(keys: [.upArrow, .rightArrow])") && slit.contains(".onKeyPress(keys: [.downArrow, .leftArrow])"))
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
        XCTAssertTrue(js.contains("const release = () => { if (grab) holdSelection(doc, false); grab = null }"),
                      "Al soltar, seleccionar vuelve a funcionar")
        XCTAssertTrue(js.contains("post('bookmarkMoved', { from, to: line.cfi, excerpt: line.excerpt })"), "Al soltar dice el renglón nuevo")
        let view = source("App/Shared/Reader/ReaderView.swift")
        XCTAssertTrue(view.contains("mark.cfi = to") && view.contains("library.addBookmark(mark)"), "Se guarda en el renglón nuevo")
        XCTAssertTrue(view.contains(".sensoryFeedback(.impact(weight: .light), trigger: bookmarkMoves)"))
        XCTAssertTrue(view.contains("\"Subir el marcador\"") && view.contains("\"Bajar el marcador\""))
    }
}
