import XCTest

/// Dibujar una portada no pregunta nada al disco ni a iCloud: con cientos de libros bajando, la
/// Biblioteca se trababa al cambiar de pantalla (3 dic 2026). Dónde está cada libro se mira al armar
/// la lista (`ShelfBook.inCloud`), y lo que baja se lee del centro de descargas, libro por libro.
final class CoversDontTouchDiskTests: XCTestCase {
    func testCoverAndItsMenuReadOnlyTheShelf() {
        let disk = ["CloudFiles.isInCloud(", "CloudFiles.isDownloaded(", "CloudFiles.size(of:", ".state(of:"]
        for path in ["App/Shared/Library/DeviceCopyMenu.swift"] {
            let source = DesignRulesTests.sources("App").first { $0.path == path }
            XCTAssertFalse(source?.lines.contains { line in disk.contains { line.contains($0) } } ?? true, path)
        }
        let components = DesignRulesTests.sources("App").first { $0.path == "App/Shared/Design/Components.swift" }
        let text = components?.lines.joined(separator: "\n") ?? ""
        let cover = text.range(of: "struct ShelfCover: View {").map { String(text[$0.upperBound...].prefix(2500)) } ?? ""
        XCTAssertFalse(cover.isEmpty)
        XCTAssertFalse(disk.contains { cover.contains($0) }, "ShelfCover")
    }
}
