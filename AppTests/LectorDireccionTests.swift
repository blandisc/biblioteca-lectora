import XCTest
@testable import Gabinete

/// Cada libro que abres tiene su propia dirección dentro del lector: con una sola para todos los EPUB,
/// al volver a la app podía salir otro libro (11 dic 2026).
final class LectorDireccionTests: XCTestCase {
    func testEachOpeningHasItsOwnBookAddress() {
        let file = URL(fileURLWithPath: "/tmp/a.epub")
        let first = ReaderSchemeHandler.bookURL(for: file), second = ReaderSchemeHandler.bookURL(for: file)
        XCTAssertNotEqual(first, second)
        XCTAssertTrue(first.path.hasPrefix("/book-"))
        XCTAssertEqual(first.pathExtension, "epub")
    }
}
