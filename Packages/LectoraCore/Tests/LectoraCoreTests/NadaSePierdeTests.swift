import Compression
import Foundation
@testable import LectoraCore
import SQLite3
import XCTest

/// P1 «nada se pierde, nada se cuelga» y B2 «Borrados recientemente» (7 dic 2026). Cada prueba
/// falla si vuelve el defecto: un borrado sin regreso, un archivo dañado que deja los cambios
/// esperando para siempre, una espera con tope que no se rinde, un cómic que pide gigas.
final class NadaSePierdeTests: XCTestCase {
    private func tempDir() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("nada-se-pierde-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    private func source(_ folder: String, _ name: String) -> String {
        (try? String(contentsOf: DesignRulesTests.root.appendingPathComponent(folder).appendingPathComponent(name), encoding: .utf8)) ?? ""
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    // MARK: B2 · Borrados recientemente

    func testDeletedBookWaitsThirtyDaysAndComesBackEverywhere() {
        let iphone = HybridLogicalClock(node: "iphone")
        let mac = HybridLogicalClock(node: "mac")
        let book = Book(title: "Rayuela", authors: ["Julio Cortázar"])
        var state = LibraryState()
        state.apply(book.changes(clock: iphone))
        let trashed = date(2026, 12, 7)

        // Lo borras en el iPhone: sale de la biblioteca, pero no es una lápida.
        let trash = RecentlyDeleted.trashing(book.id, at: trashed, clock: iphone)
        state.apply(trash)
        XCTAssertTrue(state.books().isEmpty, "Un libro borrado sale de la biblioteca")
        XCTAssertFalse(state.isDeleted(.book, id: book.id), "Todavía no es final")
        XCTAssertEqual(RecentlyDeleted.books(in: state).map(\.book.title), ["Rayuela"])

        // Lo recuperas en la Mac: vuelve, y vuelve en el iPhone en cuanto le llega el cambio,
        // lleguen en el orden que lleguen.
        mac.receive(trash.hlc)
        let restore = RecentlyDeleted.restoring(book.id, clock: mac)
        state.apply(restore)
        XCTAssertEqual(state.books().map(\.title), ["Rayuela"])
        var other = LibraryState()
        other.apply([restore, trash] + book.changes(clock: HybridLogicalClock(node: "viejo", now: { 0 })))
        XCTAssertEqual(other.trashedAt(.book, id: book.id), nil, "Recuperar gana aunque llegue antes que el borrado")
        XCTAssertTrue(RecentlyDeleted.books(in: state).isEmpty)

        // Lo vuelves a borrar (el iPhone ya supo que lo recuperaste) y pasan los 30 días: se vacía y ya es final en todos lados.
        iphone.receive(restore.hlc)
        state.apply(RecentlyDeleted.trashing(book.id, at: trashed, clock: iphone))
        XCTAssertFalse(RecentlyDeleted.isExpired(trashedAt: trashed, now: date(2027, 1, 5)))
        XCTAssertEqual(RecentlyDeleted.daysLeft(trashedAt: trashed, now: date(2027, 1, 5)), 1)
        XCTAssertEqual(RecentlyDeleted.daysLeft(trashedAt: trashed, now: trashed), RecentlyDeleted.keepDays)
        XCTAssertEqual(RecentlyDeleted.expired(in: state, now: date(2027, 1, 5)), [])
        XCTAssertEqual(RecentlyDeleted.expired(in: state, now: date(2027, 1, 6)), [book.id])
        let purge = Book.deletion(id: book.id, clock: iphone)
        state.apply(purge)
        mac.receive(purge.hlc)
        XCTAssertTrue(RecentlyDeleted.books(in: state).isEmpty, "Vaciado, ya no se ve en «Borrados recientemente»")
        state.apply(RecentlyDeleted.restoring(book.id, clock: mac))
        XCTAssertTrue(state.books().isEmpty, "Después de vaciarlo, ninguna recuperación lo revive")
    }

    func testDeletedFolderLivesInsideTheCabinet() {
        let library = URL(fileURLWithPath: "/Gabinete/Biblioteca")
        let id = UUID()
        XCTAssertEqual(RecentlyDeleted.folder(for: id, in: library).path,
                       "/Gabinete/Biblioteca/.lectora/borrados/\(id.uuidString)",
                       "Dentro del Gabinete viaja por iCloud: recuperar en un aparato lo devuelve en todos")
    }

    /// La app borra moviendo primero la carpeta y luego anotando; recupera al revés; y solo el
    /// vaciado escribe la lápida (B2). Si alguien vuelve a borrar de golpe, esto falla.
    func testAppDeletesThroughRecentlyDeleted() {
        let duplicates = source("App/Shared/Library", "LibraryStore+Duplicates.swift")
        guard let start = duplicates.range(of: "func delete(_ bookID: UUID"),
              let end = duplicates.range(of: "func restore(", range: start.upperBound..<duplicates.endIndex) else {
            return XCTFail("No encontré delete(_:) en la app")
        }
        let delete = String(duplicates[start.lowerBound..<end.lowerBound])
        XCTAssertTrue(delete.contains("RecentlyDeleted.trashing("), "Borrar manda a «Borrados recientemente»")
        XCTAssertFalse(delete.contains("Book.deletion("), "Borrar no escribe la lápida: esa llega al vaciar")
        let move = delete.range(of: "moveItem(")?.lowerBound
        let record = delete.range(of: "recordNow(")?.lowerBound
        XCTAssertNotNil(move)
        XCTAssertLessThan(move!, record!, "Primero se aparta la carpeta; si falla, el catálogo no se toca")
        XCTAssertTrue(source("App/Shared/Library", "DeleteBooksQuestion.swift").contains("library.deleteOfferingUndo(ids)"),
                      "Borrar varios sigue aunque uno falle")
        XCTAssertTrue(source("App/Shared", "RootView.swift").contains(".undoDeletedBooks("), "«Deshacer» tras borrar")
        XCTAssertTrue(source("App/Shared/Screens", "SettingsScreen.swift").contains("RecentlyDeletedScreen()"))
    }

    func testBatchSaysWhatFailed() {
        XCTAssertNil(BatchOutcome(done: 5).failureText(verb: "Borré"))
        XCTAssertEqual(BatchOutcome(done: 4, failed: ["Rayuela"]).failureText(verb: "Borré"),
                       "Borré 4 de 5; no pude con «\("Rayuela".isolated)».")
        XCTAssertEqual(BatchOutcome(done: 1, failed: ["A", "B", "C"]).failureText(verb: "Borré"),
                       "Borré 1 de 4; no pude con «\("A".isolated)», «\("B".isolated)» ni «\("C".isolated)».")
    }

    // MARK: P1 · Lo que espera tiene tope de verdad

    func testDeadlineGivesUpEvenIfTheWorkNeverAnswers() async throws {
        let expired = expectation(description: "Se soltó lo atorado")
        let start = ContinuousClock.now
        do {
            _ = try await Deadline.race(.milliseconds(100), onExpire: { expired.fulfill() }) { () async throws -> Int in
                // Algo que nunca contesta y no hace caso a la cancelación (un WebView atorado).
                await withCheckedContinuation { (_: CheckedContinuation<Void, Never>) in }
                return 1
            }
            XCTFail("Debió rendirse")
        } catch is Deadline.Expired {
            XCTAssertLessThan(ContinuousClock.now - start, .seconds(5))
        }
        await fulfillment(of: [expired], timeout: 2)
        let value = try await Deadline.race(.seconds(5)) { 7 }
        XCTAssertEqual(value, 7)
    }

    @MainActor
    func testWebAnswerArrivesOnceOrFallsBack() async {
        var answers: [Bool] = []
        let fell = expectation(description: "Sin respuesta, se sigue con lo de reserva")
        let answer = Deadline.once(after: .milliseconds(50), fallback: false) { (value: Bool) in
            answers.append(value)
            fell.fulfill()
        }
        await fulfillment(of: [fell], timeout: 2)
        answer(true)
        XCTAssertEqual(answers, [false], "La respuesta tarde ya no cuenta dos veces")

        var quick: [Bool] = []
        let done = Deadline.once(after: .milliseconds(50), fallback: false) { quick.append($0) }
        done(true)
        try? await Task.sleep(for: .milliseconds(150))
        XCTAssertEqual(quick, [true], "Con respuesta a tiempo, la reserva no llega")
    }

    /// El lector no se queda colgado: vigila la apertura, se recupera si WebKit cae y lo que espera a
    /// la página tiene reserva (P1).
    func testReaderNeverHangsOnTheWebPage() {
        let controller = source("App/Shared/Reader", "ReaderController.swift")
        XCTAssertTrue(controller.contains("func webViewWebContentProcessDidTerminate"), "Si WebKit cae, el lector se recupera")
        XCTAssertTrue(controller.contains("watchOpening()"), "La apertura tiene vigilante")
        XCTAssertTrue(controller.contains("Deadline.once(after: Theme.Reader.webAnswerWait"), "Pasar la hoja no espera para siempre")
        XCTAssertTrue(controller.contains("Deadline.race(Theme.Reader.slitWait"), "La hendidura no espera para siempre")
        XCTAssertFalse(source("App/Shared/Library", "MetadataExtractor.swift").contains("withThrowingTaskGroup"),
                       "El tope con grupo de tareas espera a lo atorado")
        let view = source("App/Shared/Reader", "ReaderView.swift")
        XCTAssertTrue(view.contains("download.cancel()")
                      && source("App/Shared/Reader", "ReaderView+Download.swift").contains("answerHeavy(false)"),
                      "Cerrar el lector contesta la pregunta de datos móviles")
        XCTAssertTrue(view.contains("OpeningWords.downloadNow"), "Esperando el Wi-Fi se puede bajar ya")
    }

    /// P3 (7 dic 2026): lo que guarda datos en la app (importar, borrar y recuperar, subrayados, lo que
    /// llega de otro aparato, abrir un libro que no llega) se prueba de verdad en `GabineteAppTests`,
    /// sobre carpetas temporales, y GitHub las corre. Antes solo se leía el código como texto.
    func testAppBehaviorIsTestedForReal() {
        let project = source("", "project.yml"), ci = source(".github/workflows", "ci.yml")
        XCTAssertTrue(project.contains("GabineteAppTests:") && project.contains("- path: AppTests"), "Falta el target de pruebas de la app")
        XCTAssertTrue(ci.contains("scripts/app-tests.sh"), "GitHub no corre las pruebas de la app")
        let tests = source("AppTests", "GabineteAppTests.swift")
        for name in ["importFiles", "cancelImport", "deleteOfferingUndo", "restoreOrSay", "deleteForGood",
                     "AnnotationStore(directory:", "store.restore(", "mac.reload()", "ReaderOpening.stuck"] {
            XCTAssertTrue(tests.contains(name), "GabineteAppTests ya no prueba \(name)")
        }
        XCTAssertTrue(source("App/Shared", "LectoraApp.swift").contains("XCTestConfigurationFilePath"),
                      "Con las pruebas la app arranca vacía: nunca toca tu Gabinete")
    }

    // MARK: P1 · Archivos que no se pierden

    func testOnlyCoversSettleConflictsByDate() {
        XCTAssertTrue(CloudFile.isCover(URL(fileURLWithPath: "/a/cover.jpg")))
        XCTAssertTrue(CloudFile.isCover(URL(fileURLWithPath: "/a/Cover.PNG")))
        XCTAssertFalse(CloudFile.isCover(URL(fileURLWithPath: "/a/.lectora/registro/iphone.jsonl")))
        XCTAssertFalse(CloudFile.isCover(URL(fileURLWithPath: "/a/metadata.opf")))
        XCTAssertFalse(CloudFile.isCover(URL(fileURLWithPath: "/Notas/cover.md")))
        XCTAssertTrue(source("App/Shared/Library", "CabinetLocation.swift").contains("guard CloudFile.isCover(url)"))
    }

    /// Mover nunca falla callado (P1): ningún `try?` delante de `moveItem` en la app ni en el paquete.
    func testMovesNeverFailSilently() {
        let pattern = try! NSRegularExpression(pattern: #"try\?\s*[\w.]*\bmoveItem\("#)
        var silent: [String] = []
        for file in DesignRulesTests.sources("App/Shared") + DesignRulesTests.sources("Packages/LectoraCore/Sources") {
            for (index, line) in file.lines.enumerated()
            where pattern.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) != nil {
                silent.append("\(file.path):\(index + 1)")
            }
        }
        XCTAssertEqual(silent, [], "Un movimiento que falla se dice o queda en la bitácora")
    }

    /// Lo que espera un turno se puede ir, lo que migra no deja una biblioteca vacía encima de la
    /// tuya y lo de las capturas no llega a la App Store (P1).
    func testLooseEndsStayTied() {
        let store = source("App/Shared/Library", "LibraryStore.swift")
        guard let wait = store.range(of: "func waitForLock(") else { return XCTFail("No encontré waitForLock") }
        let body = store[wait.upperBound...].prefix(700)
        XCTAssertTrue(body.contains("Task.isCancelled") && body.contains("withTaskCancellationHandler"),
                      "Esperar el candado se acaba si quien espera se va")
        let location = source("App/Shared/Library", "CabinetLocation.swift")
        XCTAssertFalse(location.contains("try? manager.moveItem(at: legacy"), "La migración vieja no calla si no movió")
        let model = source("App/Shared", "AppModel.swift")
        guard let seed = model.range(of: "func seedForScreenshotsIfNeeded()"),
              let end = model.range(of: "\n    }\n", range: seed.upperBound..<model.endIndex) else { return XCTFail() }
        let seeding = model[seed.upperBound..<end.lowerBound]
        XCTAssertTrue(seeding.contains("#if DEBUG") && seeding.contains("guard LaunchOptions.seed"))
        XCTAssertLessThan(seeding.range(of: "#if DEBUG")!.lowerBound, seeding.range(of: "guard LaunchOptions.seed")!.lowerBound,
                          "La semilla solo en Debug")
        XCTAssertTrue(source("App/Shared/Reader", "ReaderController.swift").contains("#if DEBUG\n                if LaunchOptions.frozen"))
    }

    func testComicPagesHaveACeiling() throws {
        XCTAssertThrowsError(try ComicArchive.inflate(Data(), size: 10)) { XCTAssertEqual($0 as? ComicArchive.Failure, .damaged) }
        XCTAssertThrowsError(try ComicArchive.inflate(Data([1, 2, 3]), size: ComicArchive.maxPageSize + 1))
        XCTAssertThrowsError(try ComicArchive.inflate(Data([1, 2, 3]), size: 3 * ComicArchive.maxRatio + 1),
                             "Una página que dice pesar mil veces lo comprimido está dañada")
        // Una página de verdad sigue saliendo.
        let original = Data(repeating: 7, count: 4096)
        let compressed = try XCTUnwrap(Self.deflate(original))
        XCTAssertEqual(try ComicArchive.inflate(compressed, size: original.count), original)
    }

    private static func deflate(_ data: Data) -> Data? {
        var output = Data(count: data.count + 64)
        let size = output.withUnsafeMutableBytes { out in
            data.withUnsafeBytes { inp in
                compression_encode_buffer(out.bindMemory(to: UInt8.self).baseAddress!, data.count + 64,
                                          inp.bindMemory(to: UInt8.self).baseAddress!, data.count, nil, COMPRESSION_ZLIB)
            }
        }
        return size > 0 ? output.prefix(size) : nil
    }
}
