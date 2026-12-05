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

    /// 5 dic 2026: hacia adelante no hay que jalar dos veces: al llegar leyendo al final del capítulo pasa
    /// solo al siguiente, y una raya «Siguiente capítulo» marca dónde cambió.
    func testReadingDownCrossesByItself() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let reader = try String(contentsOf: root.appendingPathComponent("App/Resources/Reader/reader.js"), encoding: .utf8)
        XCTAssertTrue(reader.contains("if (readDown && atEdge(renderer) === 1) { readDown = false; cross(1); return }"))
        XCTAssertTrue(reader.contains("content: 'Siguiente capítulo'"))
    }

    func testBookPageShowsDownloadOnce() {
        let detail = DesignRulesTests.sources("App").first { $0.path == "App/Shared/Screens/BookDetailScreen.swift" }?.lines.joined() ?? ""
        XCTAssertFalse(detail.isEmpty)
        XCTAssertFalse(detail.contains("ShelfCover(book: live)"), "La portada de la ficha va sin anillo de descarga")
    }
}
