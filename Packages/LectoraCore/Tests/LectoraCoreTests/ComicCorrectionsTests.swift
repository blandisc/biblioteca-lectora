import XCTest
@testable import LectoraCore

/// CC-5 · Corregir una página a mano: unir cuadros, leerla entera y volver a lo detectado.
final class ComicCorrectionsTests: XCTestCase {
    private let top = ComicPanel(x: 0, y: 0, width: 1, height: 0.3)
    private let left = ComicPanel(x: 0, y: 0.35, width: 0.45, height: 0.3)
    private let right = ComicPanel(x: 0.55, y: 0.35, width: 0.45, height: 0.3)
    private let bottom = ComicPanel(x: 0, y: 0.7, width: 1, height: 0.3)

    private func plan(_ direction: ComicReadingDirection = .leftToRight) -> ComicPlan {
        var plan = ComicPlan()
        plan.direction = direction
        plan.pages[2] = [top, left, right, bottom]
        return plan
    }

    /// Unir deja un solo cuadro que cubre a los dos enteros (regla: un cuadro nunca se parte).
    func testJoiningCoversBothPanelsWhole() throws {
        let joined = try XCTUnwrap(plan().joining(page: 2, panel: 1))
        let panels = try XCTUnwrap(joined.panels(on: 2))
        XCTAssertEqual(panels.count, 3)
        XCTAssertEqual(panels[1].width, 1, accuracy: 1e-9)
        XCTAssertEqual(panels[1].height, 0.3, accuracy: 1e-9)
        XCTAssertTrue(panels[1].contains(left) && panels[1].contains(right))
        XCTAssertEqual(joined.count(on: 2), 3)
        XCTAssertTrue(joined.isCorrected(2))
        // Lo que encontró el buscador queda guardado para poder volver.
        XCTAssertEqual(joined.pages[2]?.count, 4)
    }

    /// En manga se une con el que sigue en ese orden (de derecha a izquierda).
    func testJoiningFollowsReadingOrder() throws {
        let manga = plan(.rightToLeft)
        XCTAssertEqual(manga.panels(on: 2)?[1], right)
        let joined = try XCTUnwrap(manga.joining(page: 2, panel: 0))
        // top + right cubre todo el ancho de arriba: left queda dentro y sobra.
        XCTAssertEqual(joined.panels(on: 2)?.first?.height ?? 0, 0.65, accuracy: 1e-9)
        XCTAssertEqual(joined.panels(on: 2)?.last, bottom)
        XCTAssertEqual(joined.count(on: 2), 2)
    }

    /// Un cuadro que queda dentro del unido sobra; el último no tiene con quién unirse.
    func testJoiningSwallowsCoveredPanelsAndStopsAtTheEnd() throws {
        let joined = try XCTUnwrap(plan().joining(page: 2, panel: 0))
        // top + left cubre de 0 a 0.65 de alto y todo el ancho: right queda dentro.
        XCTAssertEqual(joined.count(on: 2), 2)
        XCTAssertEqual(joined.panels(on: 2)?.first?.height ?? 0, 0.65, accuracy: 1e-9)
        XCTAssertEqual(joined.panels(on: 2)?.last, bottom)
        XCTAssertNil(plan().joining(page: 2, panel: 3))
        XCTAssertNil(plan().joining(page: 5, panel: 0))
    }

    func testWholePageAndUndo() {
        let whole = plan().wholePage(2)
        XCTAssertEqual(whole.panels(on: 2), [.wholePage])
        let back = whole.undoingCorrection(2)
        XCTAssertEqual(back.panels(on: 2)?.count, 4)
        XCTAssertNil(back.corrected)
    }

    /// Lo corregido se guarda y sobrevive a un buscador nuevo; un plan viejo sin correcciones se sigue leyendo.
    func testCorrectionsPersistAcrossFinderVersions() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ComicPlanStore(folder: folder)
        var saved = try XCTUnwrap(plan().joining(page: 2, panel: 1))
        saved.version = ComicPlan.finderVersion - 1
        try store.save(saved, for: "liga")
        let loaded = store.load("liga")
        XCTAssertNil(loaded.pages[2])
        XCTAssertEqual(loaded.count(on: 2), 3)

        let old = #"{"version":\#(ComicPlan.finderVersion),"direction":"leftToRight","pages":{},"page":1,"panel":0}"#
        try Data(old.utf8).write(to: folder.appendingPathComponent("viejo.json"))
        XCTAssertEqual(store.load("viejo").page, 1)
    }

    func testNewPDFGeometryKeepsManualPagesAndMangaPosition() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ComicPlanStore(folder: folder)
        var saved = plan(.rightToLeft).wholePage(1)
        saved.version = 9
        saved.hasPanels = false
        saved.directionChosen = true
        saved.page = 2
        saved.panel = 2
        try store.save(saved, for: "Giros")
        var loaded = store.load("Giros")
        XCTAssertNil(loaded.panels(on: 2))
        XCTAssertNil(loaded.hasPanels)
        XCTAssertEqual(loaded.panels(on: 1), [.wholePage])
        XCTAssertEqual(loaded.page, 2)
        XCTAssertEqual(loaded.panel, 2)
        XCTAssertEqual(loaded.direction, .rightToLeft)
        XCTAssertEqual(loaded.directionChosen, true)
        loaded.pages[2] = [top, left, right, bottom]
        try store.save(loaded, for: "Giros")
        let again = store.load("Giros")
        XCTAssertEqual(again.panels(on: 2), [top, right, left, bottom])
        XCTAssertEqual(again, loaded)
    }

    /// Al volver a lo detectado te quedas en el cuadro que estabas viendo, no en el primero.
    func testUndoKeepsYouWhereYouWere() throws {
        let joined = try XCTUnwrap(plan().joining(page: 2, panel: 1))
        let seen = try XCTUnwrap(joined.panels(on: 2))[1]          // left + right unidos
        let back = try XCTUnwrap(joined.undoingCorrection(2).panels(on: 2))
        XCTAssertEqual(ComicPlan.nearest(to: seen, in: back), 1)    // el que tiene el centro de lo que veías
        XCTAssertEqual(ComicPlan.nearest(to: bottom, in: back), 3)
        XCTAssertEqual(ComicPlan.nearest(to: left, in: try XCTUnwrap(joined.panels(on: 2))), 1)
    }
}
