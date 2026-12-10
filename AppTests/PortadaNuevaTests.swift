import XCTest
@testable import Gabinete

/// Fer, 10 dic 2026: al cambiar la portada, la ficha seguía con la de antes hasta salir y volver.
/// La portada nueva va en el mismo archivo; su dirección debe cambiar para que se vuelva a leer.
final class PortadaNuevaTests: XCTestCase {
    func testNewCoverGetsANewAddressButTheSameFile() {
        let file = URL(fileURLWithPath: "/tmp/Autor/Libro (1)/cover.jpg")
        XCTAssertEqual(ShelfBook.versioned(file, 0), file, "Sin cambios, la dirección de siempre")
        let first = ShelfBook.versioned(file, 1), second = ShelfBook.versioned(file, 2)
        XCTAssertNotEqual(first, file)
        XCTAssertNotEqual(first, second, "Cada portada nueva, otra dirección")
        XCTAssertEqual(second.path, file.path, "Se lee el mismo archivo")
        XCTAssertTrue(second.isFileURL)
    }
}
