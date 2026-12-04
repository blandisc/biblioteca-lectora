import XCTest

/// Regla: mientras tu biblioteca baja de iCloud, Mesa y Biblioteca enseñan la estantería en su lugar
/// (portadas grises y una línea fina con lo que pasa), nunca un ícono suelto; y esa línea se queda
/// quieta con Reducir movimiento (CL1, 3 dic 2026).
final class CloudShelfWaitsTests: XCTestCase {
    private func text(_ path: String) -> String {
        DesignRulesTests.sources("App").first { $0.path == path }?.lines.joined(separator: "\n") ?? ""
    }

    func testWaitingShowsTheShelfInPlace() {
        let parts = text("App/Shared/Design/Components.swift")
        let empty = parts.components(separatedBy: "struct LibraryEmptyState").last ?? ""
        XCTAssertTrue(empty.prefix(900).contains("CloudShelfWaiting()"), "Bajando: la estantería gris, no el ícono de la nube")
        let waiting = (parts.components(separatedBy: "struct CloudShelfWaiting").last ?? "").prefix(2500)
        XCTAssertTrue(waiting.contains("guard !reduceMotion"), "Con Reducir movimiento la línea no recorre")
        for screen in ["App/Shared/Screens/MesaScreen.swift", "App/Shared/Screens/LibraryScreen.swift"] {
            XCTAssertTrue(text(screen).contains("LibraryEmptyState("), "\(screen) espera igual que las demás")
        }
    }
}
