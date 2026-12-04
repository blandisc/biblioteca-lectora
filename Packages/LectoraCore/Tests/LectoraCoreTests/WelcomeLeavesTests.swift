import XCTest

/// La bienvenida es para un Gabinete vacío: si tus libros llegan de iCloud con ella abierta,
/// se quita sola (se quedaba encima de 153 libros, 3 dic 2026).
final class WelcomeLeavesTests: XCTestCase {
    func testWelcomeClosesWhenBooksArrive() throws {
        let root = try XCTUnwrap(DesignRulesTests.sources("App").first { $0.path == "App/Shared/RootView.swift" })
        let text = root.lines.joined(separator: "\n")
        XCTAssertTrue(text.contains(".onChange(of: model.library.books.isEmpty)"))
        XCTAssertTrue(text.contains("if !empty, LaunchOptions.screen != \"welcome\" { showsWelcome = false }"))
    }
}
