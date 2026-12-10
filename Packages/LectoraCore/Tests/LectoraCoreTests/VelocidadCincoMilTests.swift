import XCTest
@testable import LectoraCore

/// AU-2 (9 dic 2026): la app rápida con bibliotecas de cinco mil libros. Cancelar detiene de verdad
/// el trabajo de fondo; los JSON de `.lectora/` se escriben aparte y juntando ráfagas; editar un libro
/// no rehace el estante entero; el avance (del lote y de buscar en el libro) no redibuja todo.
final class VelocidadCincoMilTests: XCTestCase {
    private func source(_ path: String) -> String {
        DesignRulesTests.sources("App").first { $0.path == path }?.lines.joined(separator: "\n") ?? ""
    }

    // MARK: Cancelar detiene el trabajo de fondo

    func testCancellingStopsTheWorkInside() async {
        let saw = expectation(description: "el trabajo de adentro ve la cancelación")
        let started = expectation(description: "empezó")
        let outer = Task {
            await OffMain.run(priority: .utility) { () -> Int in
                started.fulfill()
                var turns = 0
                while !Task.isCancelled, turns < 10_000 {
                    try? await Task.sleep(for: .milliseconds(5))
                    turns += 1
                }
                if Task.isCancelled { saw.fulfill() }
                return turns
            }
        }
        await fulfillment(of: [started], timeout: 5)
        outer.cancel()
        await fulfillment(of: [saw], timeout: 5)
        let turns = await outer.value
        XCTAssertLessThan(turns, 10_000, "Con Task.detached seguía hasta el final")
    }

    func testThrowingRunEndsWithCancellation() async {
        let outer = Task {
            try await OffMain.run { () -> Int in
                while true {
                    try Task.checkCancellation()
                    try await Task.sleep(for: .milliseconds(5))
                }
            }
        }
        try? await Task.sleep(for: .milliseconds(30))
        outer.cancel()
        do {
            _ = try await outer.value
            XCTFail("Debía detenerse")
        } catch {
            XCTAssertTrue(error is CancellationError)
        }
    }

    // MARK: Escribir aparte y juntando ráfagas

    func testBurstIsWrittenOnceWithTheLastJob() {
        let writer = CoalescingWriter(label: "prueba", delay: 0.2)
        let written = Collected<Int>()
        for n in 1...50 {
            writer.schedule("por-revisar.json") { written.add(n) }
        }
        XCTAssertTrue(writer.hasPending)
        writer.flush()
        XCTAssertEqual(written.items, [50], "Cincuenta cambios seguidos son una escritura, la última")
        XCTAssertFalse(writer.hasPending)
    }

    func testFilesAreWrittenInTheOrderAsked() {
        let writer = CoalescingWriter(label: "prueba", delay: 10)
        let order = Collected<String>()
        for name in ["reglas.json", "estantes.json", "por-buscar.json"] {
            writer.schedule(name) { order.add(name) }
        }
        writer.schedule("reglas.json") { order.add("reglas.json (nuevo)") }
        writer.flush()
        XCTAssertEqual(order.items, ["reglas.json (nuevo)", "estantes.json", "por-buscar.json"])
    }

    func testWritesHappenByThemselvesAfterThePause() {
        let writer = CoalescingWriter(label: "prueba", delay: 0.05)
        let done = expectation(description: "se escribe solo")
        writer.schedule("rechazados.json") { done.fulfill() }
        wait(for: [done], timeout: 5)
    }

    func testRealSideFileStaysAtomicThroughTheWriter() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("por-buscar.json")
        let pending = PendingWrites(directory: folder.appendingPathComponent("pendientes"))
        let writer = CoalescingWriter(label: "prueba", delay: 10)
        for n in 1...20 {
            let mine = Dictionary(uniqueKeysWithValues: (1...n).map { ("libro \($0)", true) })
            writer.schedule(url.lastPathComponent) {
                _ = SideFile.persist(mine, keys: mine.keys, at: url, pending: pending,
                                     decode: { try? JSONDecoder().decode([String: Bool].self, from: $0) },
                                     encode: { try? JSONEncoder().encode($0) })
            }
        }
        writer.flush()
        let saved = try JSONDecoder().decode([String: Bool].self, from: Data(contentsOf: url))
        XCTAssertEqual(saved.count, 20)
    }

    // MARK: Editar un libro pone al día ese libro

    private struct Item: Identifiable, Equatable { let id: Int; var title: String }

    func testOneEditedBookIsTheOnlyChange() {
        let before = (0..<5_000).map { Item(id: $0, title: "Libro \($0)") }
        var after = before
        after[1_234].title = "Otro título"
        XCTAssertEqual(BookChanges.changed(from: before, to: after, limit: 64), [1_234])
        XCTAssertEqual(BookChanges.changed(from: before, to: before, limit: 64), [])
    }

    func testShapeChangesRebuildEverything() {
        let before = (0..<10).map { Item(id: $0, title: "\($0)") }
        XCTAssertNil(BookChanges.changed(from: before, to: Array(before.dropLast()), limit: 64), "Salió uno")
        XCTAssertNil(BookChanges.changed(from: before, to: before.reversed(), limit: 64), "Se movieron")
        let all = before.map { Item(id: $0.id, title: $0.title + "!") }
        XCTAssertNil(BookChanges.changed(from: before, to: all, limit: 3), "Muchos: cuesta lo mismo rehacer todo")
    }

    func testPendingChangesAddUp() {
        XCTAssertEqual(BookChanges<Int>.some([1]).adding(.some([2])), .some([1, 2]))
        XCTAssertEqual(BookChanges<Int>.some([1]).adding(.all), .all)
        XCTAssertEqual(BookChanges<Int>.all.adding(.some([2])), .all)
    }

    // MARK: Las reglas en el código de la app

    func testAppUsesTheRealCancellation() {
        let model = source("App/Shared/AppModel.swift")
        XCTAssertFalse(model.contains("await Task.detached"), "Lo que se cancela usa OffMain.run")
        XCTAssertTrue(model.contains("library.takeBookChanges()") && model.contains("updateShelf(ids)"),
                      "Editar un libro pone al día solo ese")
        XCTAssertTrue(model.contains("previousSorted[key]") && model.contains("sortAside("),
                      "Ordenar cinco mil libros va aparte y se queda el orden de antes")
    }

    func testSideFilesLeaveTheMainThread() {
        let store = source("App/Shared/Library/LibraryStore.swift")
        XCTAssertTrue(store.contains("sideWriter.schedule(name)"), "Se escribe en el escritor de fondo")
        XCTAssertTrue(store.contains("willTerminate") && source("App/Shared/RootView.swift").contains("model.library.flushWrites()"),
                      "Al irse al fondo o cerrarse, se escribe lo que esperaba")
    }

    func testProgressLivesApart() {
        XCTAssertTrue(source("App/Shared/Library/LibraryStore.swift").contains("final class LibraryProgress"))
        XCTAssertFalse(source("App/Shared/Library/LibraryStore.swift").contains("@Published var batch"))
        XCTAssertTrue(source("App/Shared/Reader/ReaderController.swift").contains("final class ReaderSearch"))
        XCTAssertFalse(source("App/Shared/Reader/ReaderController.swift").contains("@Published private(set) var searchResults"))
    }

    func testReaderNeverWaitsOnTheMainThread() {
        let handler = source("App/Shared/Reader/ReaderSchemeHandler.swift")
        XCTAssertFalse(handler.contains("DispatchQueue.main.sync"))
        XCTAssertTrue(handler.contains("slots.wait()"), "Con un tope de partes en camino")
    }
}

/// Lo que van anotando los trabajos del escritor (desde su fila), con candado.
private final class Collected<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: [T] = []
    var items: [T] { lock.withLock { stored } }
    func add(_ item: T) { lock.withLock { stored.append(item) } }
}
