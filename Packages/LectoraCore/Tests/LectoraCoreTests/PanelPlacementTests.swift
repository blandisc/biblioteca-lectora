import XCTest
@testable import LectoraCore

/// Regla 9: nada se abre sobre el pliegue (ronda 7, B4, B8; ronda 8, C1, C3, C8, C10).
final class PanelPlacementTests: XCTestCase {
    private func place(_ fold: WindowLayout.Fold.Axis?, sideBySide: Bool = false, lowerHalf: Bool = false,
                       beside: Bool = false, typing: Bool = false, tall: Bool = false) -> PanelPlacement {
        PanelPlacement.choose(fold: fold, sideBySide: sideBySide, lowerHalf: lowerHalf, beside: beside,
                              typing: typing, toolsTallSheet: tall, toolsAsSheets: false)
    }

    func testUprightEverythingOpensAsANewScreen() {
        // Abierto de pie: Ajustes, «Editar datos», las herramientas, «Aa», Buscar… una pantalla nueva,
        // nunca la mitad de abajo (3 dic 2026).
        for typing in [false, true] { for lowerHalf in [false, true] { for beside in [false, true] {
            XCTAssertEqual(place(.horizontal, lowerHalf: lowerHalf, beside: beside, typing: typing), .sheet)
        } } }
    }

    func testOnlyAaStaysBelowTheBook() {
        // BT2: «Aa» abajo con el libro a la vista; nada más.
        XCTAssertEqual(PanelPlacement.choose(fold: .horizontal, sideBySide: false, lowerHalf: true, beside: false, typing: false,
                                             toolsTallSheet: false, toolsAsSheets: false, livePreview: true), .lowerHalf)
    }

    func testOtherShapes() {
        XCTAssertEqual(place(.vertical, typing: true), .page)
        XCTAssertEqual(place(nil), .sheet)
        XCTAssertEqual(place(nil, sideBySide: true, beside: true), .page, "Junto al libro en una ventana baja")
        XCTAssertEqual(place(nil, sideBySide: true), .sheet)
    }
}
