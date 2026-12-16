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

    func testManualSplitAndExpandPersistInReadingOrder() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ComicPlanStore(folder: folder)
        for direction in [ComicReadingDirection.leftToRight, .rightToLeft] {
            var original = plan(direction)
            original.pages[3] = [.wholePage]
            let split = try XCTUnwrap(original.adjusting(page: 3, panel: 0, adjustment: .columns))
            let both = try XCTUnwrap(split.plan.panels(on: 3))
            XCTAssertEqual(both.count, 2)
            XCTAssertEqual(both.first, split.focus)
            XCTAssertEqual(both[0].x > both[1].x, direction == .rightToLeft)
            XCTAssertGreaterThan(both[0].width + both[1].width, 1)
            let expanded = try XCTUnwrap(split.plan.adjusting(page: 3, panel: 0, adjustment: .expand))
            XCTAssertTrue(expanded.focus.contains(split.focus))
            XCTAssertTrue(ComicPanel.wholePage.contains(expanded.focus))
            XCTAssertEqual(expanded.plan.panels(on: 3)?.last, both.last)
            try store.save(expanded.plan, for: "ajuste")
            XCTAssertEqual(store.load("ajuste"), expanded.plan)
            XCTAssertEqual(expanded.plan.undoingCorrection(3), original)
        }
        let rows = try XCTUnwrap(ComicPanel.wholePage.adjusted(.rows))
        XCTAssertLessThan(rows[0].y, rows[1].y)
        XCTAssertGreaterThan(rows[0].height, rows[1].y)
        XCTAssertNil(ComicPanel.wholePage.adjusted(.expand))
        XCTAssertNil(ComicPanel(x: 0, y: 0, width: 0.05, height: 1).adjusted(.columns))
    }

    func testWholePageAndUndo() {
        let whole = plan().wholePage(2)
        XCTAssertEqual(whole.panels(on: 2), [.wholePage])
        let back = whole.undoingCorrection(2)
        XCTAssertEqual(back.panels(on: 2)?.count, 4)
        XCTAssertNil(back.corrected)
    }

    func testMigrationKeepsDrawingWhenEarlierPanelsSplit() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ComicPlanStore(folder: folder)
        for direction in ComicReadingDirection.allCases {
            var old = plan(direction)
            old.version = ComicPlan.finderVersion - 1
            old.page = 2
            old.panel = 1
            let target = try XCTUnwrap(old.panels(on: 2)?[1])
            try store.save(old, for: "lectura")
            // El sondeo del PDF vuelve a guardar antes de que llegue la imagen.
            var sampled = store.load("lectura")
            XCTAssertTrue(sampled.pages.isEmpty)
            sampled.hasPanels = true
            try store.save(sampled, for: "lectura")
            var migrated = store.load("lectura")
            let parts = try XCTUnwrap(top.adjusted(.rows))
            let updated = ComicPlan.ordered(parts + [left, right, bottom], direction: direction)
            let index = migrated.resumeIndex(on: 2, requested: 1, in: updated)
            XCTAssertEqual(index, 2)
            XCTAssertEqual(updated[index], target)
            // Una vez recuperada la posición, el lector puede volver al paso anterior.
            XCTAssertEqual(migrated.resumeIndex(on: 2, requested: 1, in: updated), 1)
        }
    }

    func testMigrationUsesSyncedPositionBeforeClearingCache() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ComicPlanStore(folder: folder)
        var old = plan()
        old.version = ComicPlan.finderVersion - 1
        try store.save(old, for: "lectura")
        var synced = store.load("lectura", resuming: (2, 2))
        let shifted = ComicPanel(x: right.x, y: right.y + 0.01, width: right.width, height: right.height)
        XCTAssertEqual(synced.resumeIndex(on: 2, requested: 2, in: [top, shifted, bottom]), 1)
        var other = store.load("lectura", resuming: (2, 2))
        XCTAssertEqual(other.resumeIndex(on: 3, requested: 2, in: [top, shifted, bottom]), 2)
        var missing = store.load("sin-plan", resuming: (7, 4))
        XCTAssertEqual(missing.page, 7)
        XCTAssertEqual(missing.resumeIndex(on: 7, requested: 4, in: [top, bottom]), 1)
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

    /// Una columna alta junto a dos cuadros cortos cambia de banda si se ordena dos veces.
    func testReturnAndReopenKeepThirdDrawing() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ComicPlanStore(folder: folder)
        let tall = ComicPanel(x: 0, y: 0, width: 0.45, height: 1)
        let upper = ComicPanel(x: 0.55, y: 0, width: 0.45, height: 0.35)
        let lower = ComicPanel(x: 0.55, y: 0.4, width: 0.45, height: 0.6)
        let detected = [tall, upper, lower]
        for direction in [ComicReadingDirection.rightToLeft, .leftToRight] {
            var saved = ComicPlan()
            saved.direction = direction
            saved.directionChosen = true
            saved.pages = [0: detected, 1: [.wholePage]]
            saved.panel = 2
            let first = ComicPlan.ordered(detected, direction: direction)
            XCTAssertEqual(first, direction == .rightToLeft ? [upper, tall, lower] : detected)
            try store.save(saved, for: "columnas")
            let loaded = store.load("columnas")
            let known = try XCTUnwrap(loaded.unorderedPanels(on: loaded.page))
            let reopened = ComicPlan.ordered(known, direction: loaded.direction)
            XCTAssertEqual(reopened[loaded.panel], lower)
            XCTAssertEqual(reopened, first)
            let count = { (page: Int) in loaded.count(on: page) ?? 1 }
            let next = ComicPlan.step(from: loaded.page, panel: loaded.panel, forward: true, pageCount: 2, panelsOnPage: count)
            guard case .panel(let page, let panel) = next else { return XCTFail("Falta la segunda página") }
            XCTAssertEqual(next, .panel(page: 1, panel: 0))
            let back = ComicPlan.step(from: page, panel: panel, forward: false, pageCount: 2, panelsOnPage: count)
            XCTAssertEqual(back, .panel(page: 0, panel: 2))
            guard case .panel(let previous, let index) = back else { return XCTFail("Falta la página anterior") }
            let returned = try XCTUnwrap(loaded.unorderedPanels(on: previous))
            XCTAssertEqual(ComicPlan.ordered(returned, direction: loaded.direction)[index], lower)
        }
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
