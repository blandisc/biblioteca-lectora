import XCTest
@testable import LectoraCore

/// Regla: lo tuyo viaja y nunca desaparece. Los subrayados viven en el Gabinete (también en iCloud)
/// y la biblioteca se enseña con la última copia de este aparato mientras iCloud baja lo nuevo
/// (3 dic 2026: los subrayados del iPhone no llegaban a la Mac y la biblioteca salía vacía).
final class LibraryTravelsTests: XCTestCase {
    func testUnreadableLogFallsBackToThisDevicesCopy() throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let folder = base.appendingPathComponent("registro"), cache = base.appendingPathComponent("copia")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: base) }
        let mac = ChangeLog(directory: folder, deviceID: "MAC")
        try mac.append([Change(hlc: HLC(wallMillis: 1, counter: 0, node: "MAC"), entity: .book, entityID: UUID(), field: "title", value: .string("Sum"))])
        let phone = ChangeLog(directory: folder, deviceID: "PHONE", cacheDirectory: cache)
        XCTAssertEqual(try phone.readAll().changes.count, 1)
        // iCloud se lleva el archivo para bajar la versión nueva: la copia lo cubre.
        try FileManager.default.removeItem(at: mac.ownFile)
        try FileManager.default.createDirectory(at: mac.ownFile, withIntermediateDirectories: true) // ilegible como archivo
        XCTAssertEqual(try phone.readAll().changes.count, 1, "La biblioteca no sale vacía mientras baja")
        // Al arrancar, iCloud a veces todavía no abre la carpeta: tus libros salen de la copia, al instante.
        try FileManager.default.removeItem(at: folder)
        let offline = try phone.readAll()
        XCTAssertEqual(offline.changes.count, 1, "Sin la carpeta de iCloud tus libros salen igual")
        XCTAssertFalse(offline.isComplete, "Y se vuelve a leer cuando iCloud la abra")
    }

    /// Fer, 10 dic 2026: bajó un libro, la app se cerró y al abrirla el libro no estaba (la copia de
    /// este aparato era de antes): lo bajó otra vez y quedó repetido.
    func testWhatYouAddIsInThisDevicesCopyRightAway() throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let folder = base.appendingPathComponent("registro"), cache = base.appendingPathComponent("copia")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: base) }
        let phone = ChangeLog(directory: folder, deviceID: "PHONE", cacheDirectory: cache)
        let change = { (n: Int) in Change(hlc: HLC(wallMillis: Int64(n), counter: 0, node: "PHONE"), entity: .book, entityID: UUID(), field: "title", value: .string("L\(n)")) }
        try phone.append([change(1)])
        _ = try phone.readAll() // deja la copia
        try phone.append([change(2)])
        XCTAssertEqual(phone.readCachedCopies().changes.count, 2, "El libro nuevo sale al abrir, sin esperar a iCloud")
    }

    func testHighlightsLiveInTheCabinet() {
        let store = DesignRulesTests.sources("App").first { $0.path == "App/Shared/Reader/AnnotationStore.swift" }?.lines.joined(separator: "\n") ?? ""
        XCTAssertTrue(store.contains(".lectora/subrayados"))
        let model = DesignRulesTests.sources("App").first { $0.path == "App/Shared/AppModel.swift" }?.lines.joined(separator: "\n") ?? ""
        XCTAssertTrue(model.contains("annotations.use(library: self.library.root)") && model.contains("annotations.use(library: root)"))
    }
}
