import XCTest

/// Regla: el renglón y la hendidura respetan Reducir movimiento y se manejan con VoiceOver
/// (6 dic 2026: pulido de las lecturas guiadas).
final class GuiasCalmasTests: XCTestCase {
    private func source(_ path: String) -> String {
        DesignRulesTests.sources("App").first { $0.path == path }?.lines.joined(separator: "\n") ?? ""
    }

    func testGuidesRespectReduceMotion() {
        let slit = source("App/Shared/Reader/SlitScreen.swift")
        XCTAssertFalse(slit.isEmpty)
        XCTAssertFalse(slit.contains(".animation(Theme.Motion.press, value: index)"), "El pedazo cambia sin fundido con Reducir movimiento")
        XCTAssertFalse(slit.contains(".animation(Theme.Motion.select, value: pace)"))
        let components = source("App/Shared/Design/Components.swift")
        XCTAssertFalse(components.contains(".animation(Theme.Motion.select, value: band)"), "El renglón salta sin resorte con Reducir movimiento")
    }

    func testSlitWorksWithVoiceOver() {
        let slit = source("App/Shared/Reader/SlitScreen.swift")
        XCTAssertTrue(slit.contains(".accessibilityAction(.magicTap)"), "Empezar y pausar sin tocar la pantalla")
        XCTAssertTrue(slit.contains(".accessibilityAdjustableAction"), "Moverse pedazo por pedazo con VoiceOver")
    }
}
