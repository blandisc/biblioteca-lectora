import XCTest
@testable import LectoraCore

/// Cómics cuadro por cuadro (CU-1): encontrar los cuadros, su orden, guardarlos y leer un CBZ.
final class ComicPanelsTests: XCTestCase {
    /// Una página blanca con cuadros negros dibujados en estas cajas (en puntos).
    private func page(_ width: Int, _ height: Int, boxes: [(Int, Int, Int, Int)], balloon: (Int, Int, Int, Int)? = nil) -> GrayPage {
        var pixels = [UInt8](repeating: 255, count: width * height)
        for (x0, y0, x1, y1) in boxes { for y in y0..<y1 { for x in x0..<x1 { pixels[y * width + x] = 40 } } }
        if let (x0, y0, x1, y1) = balloon { for y in y0..<y1 { for x in x0..<x1 { pixels[y * width + x] = 0 } } }
        return GrayPage(width: width, height: height, pixels: pixels)
    }

    /// La página típica: dos cuadros arriba, uno ancho en medio, dos abajo. Se leen en ese orden.
    func testFindsPanelsInReadingOrder() {
        let p = page(200, 300, boxes: [(10, 10, 95, 100), (105, 10, 190, 100), (10, 110, 190, 190),
                                       (10, 200, 95, 290), (105, 200, 190, 290)])
        let panels = ComicPanelFinder.panels(in: p)
        XCTAssertEqual(panels.count, 5)
        XCTAssertLessThan(panels[0].x, panels[1].x)
        XCTAssertEqual(panels[2].width, 0.9, accuracy: 0.01)
        XCTAssertGreaterThan(panels[3].y, panels[2].y)
        XCTAssertEqual(panels[0].x, 0.05, accuracy: 0.01)
    }

    /// Un globo que se sale un poco a la calle no junta dos cuadros, y un cuadro alto junto a dos
    /// chicos se lee: el alto, luego los dos de su derecha de arriba abajo.
    func testBalloonAndNestedColumns() {
        let p = page(200, 200, boxes: [(10, 10, 95, 190), (105, 10, 190, 95), (105, 105, 190, 190)],
                     balloon: (60, 30, 62, 32))
        let panels = ComicPanelFinder.panels(in: p)
        XCTAssertEqual(panels.count, 3)
        XCTAssertLessThan(panels[0].x, panels[1].x)
        XCTAssertLessThan(panels[1].y, panels[2].y)
    }

    /// Una ilustración a página completa, o una página en blanco, es un solo cuadro: la página.
    func testSplashPageIsOnePanel() {
        XCTAssertEqual(ComicPanelFinder.panels(in: page(100, 150, boxes: [(5, 5, 95, 145)])), [.wholePage])
        XCTAssertEqual(ComicPanelFinder.panels(in: page(100, 150, boxes: [])), [.wholePage])
    }

    /// El manga se lee cada renglón de cuadros de derecha a izquierda, y los renglones de arriba abajo.
    func testMangaReadsRightToLeft() {
        let p = page(200, 200, boxes: [(10, 10, 95, 95), (105, 10, 190, 95), (10, 105, 95, 190), (105, 105, 190, 190)])
        let found = ComicPanelFinder.panels(in: p)
        let manga = ComicPlan.ordered(found, direction: .rightToLeft)
        XCTAssertEqual(manga.map(\.x), [found[1].x, found[0].x, found[3].x, found[2].x])
        XCTAssertEqual(ComicPlan.ordered(found, direction: .leftToRight), found)
    }

    /// Al final de una página sigue el primer cuadro de la otra; al regresar, el último de la anterior.
    func testStepsCrossPages() {
        let counts = [0: 3, 1: 2]
        let step = { (page: Int, panel: Int, forward: Bool) in
            ComicPlan.step(from: page, panel: panel, forward: forward, pageCount: 2) { counts[$0] ?? 1 }
        }
        XCTAssertEqual(step(0, 1, true), .panel(page: 0, panel: 2))
        XCTAssertEqual(step(0, 2, true), .panel(page: 1, panel: 0))
        XCTAssertEqual(step(1, 0, false), .panel(page: 0, panel: 2))
        XCTAssertEqual(step(1, 1, true), .end)
        XCTAssertEqual(step(0, 0, false), .start)
    }

    /// Los cuadros se guardan y no se buscan otra vez; si cambia el buscador, se olvidan los cuadros
    /// pero no hacia dónde se lee ni dónde ibas.
    func testPlanIsSavedAndRefreshedOnNewFinder() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ComicPlanStore(folder: folder)
        var plan = store.load("libro/1")
        XCTAssertNil(plan.panels(on: 0))
        plan.pages[0] = [.wholePage]
        plan.direction = .rightToLeft
        plan.page = 4
        try store.save(plan, for: "libro/1")
        XCTAssertEqual(store.load("libro/1"), plan)

        plan.hasPanels = false
        plan.version = ComicPlan.finderVersion - 1
        try store.save(plan, for: "libro/1")
        let again = store.load("libro/1")
        XCTAssertTrue(again.pages.isEmpty)
        XCTAssertNil(again.hasPanels)
        XCTAssertEqual(again.direction, .rightToLeft)
        XCTAssertEqual(again.page, 4)
    }

    /// Un CBZ hecho con `zip`: las páginas salen en orden natural, guardadas o comprimidas, sin lo que no es imagen.
    func testReadsACBZ() throws {
        let work = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: work) }
        try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
        let pages = ["10.jpg": Data(repeating: 7, count: 5000), "2.jpg": Data("dos".utf8), "notas.txt": Data("x".utf8)]
        for (name, data) in pages { try data.write(to: work.appendingPathComponent(name)) }
        let zip = Process()
        zip.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        zip.currentDirectoryURL = work
        zip.arguments = ["-q", "comic.cbz", "10.jpg", "2.jpg", "notas.txt"]
        try zip.run(); zip.waitUntilExit()

        let archive = try ComicArchive(url: work.appendingPathComponent("comic.cbz"))
        XCTAssertEqual(archive.pages.map(\.name), ["2.jpg", "10.jpg"])
        XCTAssertEqual(try archive.image(at: 0), pages["2.jpg"])
        XCTAssertEqual(try archive.image(at: 1), pages["10.jpg"])
        XCTAssertThrowsError(try ComicArchive(data: Data("no soy zip".utf8)))
    }
}
