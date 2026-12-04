import XCTest

/// Ajustes se abre de un solo lugar, la pantalla entera: colgado del engrane se abría en el iPhone
/// del tamaño del botón, una ventanita que no dejaba hacer nada (3 dic 2026).
final class SettingsOpensOnceTests: XCTestCase {
    func testSettingsSheetHangsOnlyFromTheRoot() {
        let uses = DesignRulesTests.sources("App").filter { source in
            source.lines.contains { $0.contains(".settingsSheet(") }
        }.map(\.path)
        XCTAssertEqual(uses, ["App/Shared/RootView.swift"])
    }
}
