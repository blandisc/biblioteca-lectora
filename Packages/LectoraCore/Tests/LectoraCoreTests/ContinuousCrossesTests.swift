import XCTest

/// Regla: en continuo se pasa de un capítulo al otro con un solo estirón en la orilla, venga de un
/// deslizón o de un dedo lento, hacia abajo y hacia arriba; y la ficha dice la descarga una sola vez
/// (3 dic 2026: «se traba de chapter en chapter», indicador en la portada y junto a «Empezar a leer»).
final class ContinuousCrossesTests: XCTestCase {
    func testPullAtTheEdgeCountsFromWhereYouReachedIt() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let reader = try String(contentsOf: root.appendingPathComponent("App/Resources/Reader/reader.js"), encoding: .utf8)
        XCTAssertTrue(reader.contains("renderer.overscroll"), "El rebote de iOS también pasa de capítulo")
        XCTAssertTrue(reader.contains("doc.addEventListener('touchmove'"), "La orilla se mira mientras mueves el dedo, no solo al ponerlo")
        let paginator = try String(contentsOf: root.appendingPathComponent("App/Resources/Reader/foliate/paginator.js"), encoding: .utf8)
        XCTAssertTrue(paginator.contains("get overscroll()"))
    }

    /// 5 dic 2026: cambiar de capítulo en continuo es «jalar para actualizar»: el aviso se llena, la app da
    /// un toque en la mano (la web de iOS no vibra) y pasa; si foliate no contesta, el lector no se queda trabado.
    func testPullToChangeChapter() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let reader = try String(contentsOf: root.appendingPathComponent("App/Resources/Reader/reader.js"), encoding: .utf8)
        XCTAssertFalse(reader.contains("navigator.vibrate"), "En iOS la web no vibra: vibra la app")
        XCTAssertTrue(reader.contains("post('pull', { dir, progress: 1, ready: true })"))
        XCTAssertTrue(reader.contains("const release = setTimeout(() => { crossing = false }"), "Nunca trabado")
        XCTAssertFalse(reader.contains("readDown"), "No pasa solo a media inercia")
        XCTAssertTrue(reader.contains("renderer?.prevSectionEnd?.()"), "Jalando arriba va al final del capítulo anterior")
        XCTAssertTrue(reader.contains("const top = over < 0 || renderer.start <= 2"), "El rebote de arriba cuenta como orilla")
        // Regla (6 dic 2026): el capítulo cambia hacia donde va el dedo, también en uno corto:
        // la pantalla vacía bajo el texto escucha el jalón y no cuenta como jalar sola.
        XCTAssertTrue(reader.contains("watchPull(document)"), "Bajo un capítulo corto también se jala")
        let paginator = try String(contentsOf: root.appendingPathComponent("App/Resources/Reader/foliate/paginator.js"), encoding: .utf8)
        XCTAssertTrue(paginator.contains("raw - Math.max(0, this.viewSize - this.size)"), "Lo que sobra de pantalla no es jalar")
        let controller = try String(contentsOf: root.appendingPathComponent("App/Shared/Reader/ReaderController.swift"), encoding: .utf8)
        XCTAssertTrue(controller.contains("pullFeedback.impactOccurred()"))
        let view = try String(contentsOf: root.appendingPathComponent("App/Shared/Reader/ReaderView.swift"), encoding: .utf8)
        XCTAssertTrue(view.contains("ChapterPullHint(pull: controller.pull, paper: palette.background)"))
    }

    func testBookPageShowsDownloadOnce() {
        let detail = DesignRulesTests.sources("App").first { $0.path == "App/Shared/Screens/BookDetailScreen.swift" }?.lines.joined() ?? ""
        XCTAssertFalse(detail.isEmpty)
        XCTAssertFalse(detail.contains("ShelfCover(book: live)"), "La portada de la ficha va sin anillo de descarga")
    }
}
