import Foundation
@testable import LectoraCore
import XCTest

/// AU-3 (9 dic 2026): los datos aguantan años. Cada prueba falla si vuelve.
final class DatosDuraderosTests: XCTestCase {
    private func tempDir() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("au3-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    private func merged(_ logs: [ChangeLog]) throws -> LibraryState {
        var state = LibraryState()
        state.apply(try logs[0].readAll().changes)
        return state
    }

    private func lines(_ file: URL) throws -> [Data.SubSequence] {
        try Data(contentsOf: file).split(separator: 0x0A, omittingEmptySubsequences: true)
    }

    // MARK: 1 · Compactar no cambia la mezcla entre aparatos

    func testCompactionKeepsTheMergeOfAllDevices() throws {
        let dir = try tempDir()
        let iphone = ChangeLog(directory: dir, deviceID: "iphone")
        let mac = ChangeLog(directory: dir, deviceID: "mac")
        let phoneClock = HybridLogicalClock(node: "iphone"), macClock = HybridLogicalClock(node: "mac")
        let books = (0..<3).map { _ in UUID() }
        // Años de leer: la posición y el título cambian una y otra vez en los dos aparatos.
        for round in 0..<40 {
            for book in books {
                try iphone.append([Change(hlc: phoneClock.tick(), entity: .book, entityID: book, field: "position", value: .number(Double(round)))])
                if round % 3 == 0 {
                    macClock.receive(phoneClock.tick())
                    try mac.append([Change(hlc: macClock.tick(), entity: .book, entityID: book, field: "title", value: .string("Mac \(round)"))])
                }
                if round % 7 == 0 {
                    try iphone.append([Change(hlc: phoneClock.tick(), entity: .book, entityID: book, field: "title", value: .string("iPhone \(round)"))])
                }
            }
        }
        // Una línea de una versión más nueva que esta no entiende: se queda tal cual.
        try LineFile.append(Data(#"{"futuro":true}"#.utf8 + [0x0A]), to: iphone.ownFile)
        let before = try merged([iphone]).entities
        let linesBefore = try lines(iphone.ownFile).count

        let removed = try iphone.compactOwnLog(threshold: 10)
        XCTAssertGreaterThan(removed, linesBefore / 2, "Se quita lo que ya no puede ganar")
        XCTAssertEqual(try lines(iphone.ownFile).count, linesBefore - removed)
        XCTAssertEqual(try merged([iphone]).entities, before, "La mezcla de los dos aparatos es la misma")
        XCTAssertTrue(try lines(iphone.ownFile).contains { String(decoding: $0, as: UTF8.self).contains("futuro") })
        // El formato es el de siempre: cada línea sigue siendo un `Change` (la versión vieja lo lee).
        let decoder = JSONDecoder()
        XCTAssertEqual(try lines(iphone.ownFile).filter { (try? decoder.decode(Change.self, from: Data($0))) == nil }.count, 1)

        // Y después de compactar se sigue escribiendo y mezclando bien.
        try mac.append([Change(hlc: macClock.tick(), entity: .book, entityID: books[0], field: "position", value: .number(-1))])
        XCTAssertEqual(try merged([iphone]).fields(of: .book, id: books[0])?["position"], .number(-1))
    }

    func testCompactionWaitsForTheThreshold() throws {
        let dir = try tempDir()
        let log = ChangeLog(directory: dir, deviceID: "iphone")
        let clock = HybridLogicalClock(node: "iphone")
        let book = UUID()
        for page in 0..<5 {
            try log.append([Change(hlc: clock.tick(), entity: .book, entityID: book, field: "position", value: .number(Double(page)))])
        }
        XCTAssertEqual(try log.compactOwnLog(threshold: 100), 0, "Un registro corto no se reescribe")
        XCTAssertEqual(try lines(log.ownFile).count, 5)
    }

    // MARK: 2 · Agregar pasa por el coordinador de la nube

    func testAppendsGoThroughTheCoordinator() throws {
        let dir = try tempDir()
        final class Seen: @unchecked Sendable { var calls: [(String, Bool)] = [] }
        let seen = Seen()
        LineFile.coordinator = { file, replacing, write in
            seen.calls.append((file.lastPathComponent, replacing))
            try write(file)
        }
        defer { LineFile.coordinator = nil }
        let log = ChangeLog(directory: dir, deviceID: "iphone")
        let clock = HybridLogicalClock(node: "iphone")
        let book = UUID()
        for page in 0..<4 {
            try log.append([Change(hlc: clock.tick(), entity: .book, entityID: book, field: "position", value: .number(Double(page)))])
        }
        try log.compactOwnLog(threshold: 2)
        XCTAssertEqual(seen.calls.filter { !$0.1 }.count, 4, "Cada agregado, coordinado")
        XCTAssertTrue(seen.calls.contains { $0.0 == "iphone.jsonl" && $0.1 }, "Compactar reemplaza, coordinado")
    }

    // MARK: 3 · Una línea cortada se repara al escribir

    func testTornTailIsRepairedOnTheNextWrite() throws {
        let dir = try tempDir()
        let log = ChangeLog(directory: dir, deviceID: "mac")
        let clock = HybridLogicalClock(node: "mac")
        let book = UUID()
        try log.append([Change(hlc: clock.tick(), entity: .book, entityID: book, field: "title", value: .string("Rayuela"))])
        let good = try Data(contentsOf: log.ownFile)
        // La app se cerró a media escritura.
        let handle = try FileHandle(forWritingTo: log.ownFile)
        _ = try handle.seekToEnd()
        try handle.write(contentsOf: Data(#"{"entity":"book","fie"#.utf8))
        try handle.close()
        XCTAssertEqual(try log.readAll().skippedLines, 1, "Leer la detecta")

        try log.append([Change(hlc: clock.tick(), entity: .book, entityID: book, field: "rating", value: .number(4))])
        let repaired = try Data(contentsOf: log.ownFile)
        XCTAssertTrue(repaired.starts(with: good), "Lo bueno de antes queda igual")
        XCTAssertFalse(String(decoding: repaired, as: UTF8.self).contains(#""fie{"#), "La rota no se pega a la nueva")
        let read = try log.readAll()
        XCTAssertEqual(read.skippedLines, 0, "El archivo vuelve a ser solo líneas enteras")
        XCTAssertEqual(read.changes.map(\.field), ["title", "rating"])
    }

    func testTornFileWithoutAnyWholeLineIsRepaired() throws {
        let dir = try tempDir()
        let file = dir.appendingPathComponent("sesiones.jsonl")
        try Data(#"{"a":1"#.utf8).write(to: file)
        try LineFile.append(Data("{\"b\":2}\n".utf8), to: file)
        XCTAssertEqual(String(decoding: try Data(contentsOf: file), as: UTF8.self), "{\"b\":2}\n")
    }

    // MARK: 4 · Sin espacio, un aviso claro antes de copiar

    func testStorageCheckSaysHowMuchIsMissing() {
        let needed: Int64 = 400 * 1_000_000
        XCTAssertNil(StorageCheck.shortfall(needed: needed, available: 2_000_000_000))
        XCTAssertNil(StorageCheck.shortfall(needed: needed, available: nil), "Sin saber, no se frena")
        let missing = StorageCheck.shortfall(needed: needed, available: 150 * 1_000_000)
        XCTAssertEqual(missing, 300 * 1_000_000)
        XCTAssertEqual(StorageCheck.addBookMessage(missing: missing ?? 0),
                       "Te faltan 300 MB para agregar este libro. Libera espacio en este aparato y vuelve a intentarlo.")
        XCTAssertEqual(StorageCheck.amount(1), "1 MB", "Nunca dice que falta 0")
        XCTAssertEqual(StorageCheck.amount(1_250_000_000), "1.3 GB")
        XCTAssertEqual(StorageCheck.amount(2_000_000_000), "2 GB")
    }

    func testStorageNumbersComeFromTheDisk() throws {
        let dir = try tempDir()
        try Data(count: 1234).write(to: dir.appendingPathComponent("a.epub"))
        XCTAssertEqual(StorageCheck.size(of: dir), 1234)
        XCTAssertNotNil(StorageCheck.available(at: dir.appendingPathComponent("aún/no/existe")))
    }

    // MARK: 6 · Lo que recordaba de un libro borrado se va

    func testBookPreferencesOfForgottenBooksAreSwept() {
        let gone = UUID(), alive = UUID()
        let keys = BookPreferences.keys(for: gone) + BookPreferences.keys(for: alive) + ["comicView.mi-archivo", "otra.cosa"]
        let stale = BookPreferences.stale(in: keys, forgotten: { $0 == gone })
        XCTAssertEqual(Set(stale), Set(BookPreferences.keys(for: gone)))
        XCTAssertTrue(stale.contains("reader.searches.\(gone.uuidString)"))
        XCTAssertTrue(stale.contains("pdfPaper.\(gone.uuidString)"))
    }
}
