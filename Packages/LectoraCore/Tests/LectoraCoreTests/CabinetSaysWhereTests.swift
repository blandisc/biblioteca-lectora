import XCTest

/// Regla: Ajustes dice dónde vive tu Gabinete en lo que cambia para ti, en una pantalla con sus
/// opciones explicadas (TG1, 3 dic 2026); y en el estante de llegada cada libro cae a su manera,
/// según quién es, no todos con el mismo gesto (PB1).
final class CabinetSaysWhereTests: XCTestCase {
    private func text(_ path: String) -> String {
        DesignRulesTests.sources("App").first { $0.path == path }?.lines.joined(separator: "\n") ?? ""
    }

    func testWhereItLivesIsOneScreenWithExplainedOptions() {
        let settings = text("App/Shared/Screens/SettingsScreen.swift")
        XCTAssertFalse(settings.contains(".fileImporter("), "Elegir carpeta vive en «Dónde se guarda», no suelto en Ajustes")
        XCTAssertTrue(settings.contains("SettingsPage.location") && settings.contains("macPage = .location"))
        let screen = text("App/Shared/Screens/CabinetLocationScreen.swift")
        XCTAssertEqual(screen.components(separatedBy: "OptionRow(").count - 1, 3, "iCloud, solo aquí y otra carpeta, cada una con su explicación")
    }

    func testEachBookFallsItsOwnWay() {
        let shelf = text("App/Shared/Design/ArrivalShelf.swift")
        XCTAssertTrue(shelf.contains("SpineDice(id + \"·caída\")"), "La caída sale del libro, no de un gesto fijo")
        XCTAssertTrue(shelf.contains("case straight, tumble, slide"))
    }
}
