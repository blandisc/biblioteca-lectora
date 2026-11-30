import XCTest
@testable import LectoraCore

/// Regla 9: nada se abre sobre el pliegue (ronda 7, B4, B8; ronda 8, C1, C3, C8, C10).
final class PanelPlacementTests: XCTestCase {
    private func place(_ fold: WindowLayout.Fold.Axis?, sideBySide: Bool = false, lowerHalf: Bool = false,
                       beside: Bool = false, typing: Bool = false, tall: Bool = false) -> PanelPlacement {
        PanelPlacement.choose(fold: fold, sideBySide: sideBySide, lowerHalf: lowerHalf, beside: beside,
                              typing: typing, toolsTallSheet: tall, toolsAsSheets: false)
    }

    func testUprightNothingOpensOverTheFold() {
        // «Sesión terminada» (beside), «Editar datos» (typing), las herramientas y «Aa» (lowerHalf).
        XCTAssertEqual(place(.horizontal, beside: true), .lowerHalf, "C1")
        XCTAssertEqual(place(.horizontal), .lowerHalf, "B8")
        XCTAssertEqual(place(.horizontal, typing: true), .upperHalf, "C3: el teclado va abajo")
        XCTAssertEqual(place(.horizontal, lowerHalf: true, beside: true, typing: true), .upperHalf, "Buscar en el libro")
        XCTAssertEqual(place(.horizontal, lowerHalf: true), .lowerHalf, "«Aa»")
    }

    func testOtherShapes() {
        XCTAssertEqual(place(.vertical, typing: true), .page)
        XCTAssertEqual(place(nil), .sheet)
        XCTAssertEqual(place(nil, sideBySide: true, beside: true), .page, "Junto al libro en una ventana baja")
        XCTAssertEqual(place(nil, sideBySide: true), .sheet)
    }

    func testTallSheetOptionStillWorks() {
        XCTAssertEqual(place(.horizontal, lowerHalf: true, tall: true), .sheet, "C8: «Aa» con -duo.half sheet")
        XCTAssertEqual(place(.horizontal, lowerHalf: true, typing: true, tall: true), .upperHalf)
        XCTAssertEqual(PanelPlacement.choose(fold: .horizontal, sideBySide: false, lowerHalf: false, beside: false,
                                             typing: false, toolsTallSheet: false, toolsAsSheets: true), .sheet)
    }

    func testHereMarkNeverSplitsAPage() {
        // Dos resultados antes de ti, dos en tu página (uno antes y uno después de ti), uno más adelante.
        let pages: [Int?] = [1, 2, 5, 5, 9]
        let fractions = [0.1, 0.2, 0.49, 0.51, 0.9]
        XCTAssertEqual(SearchHere.markBefore(pages: pages, fractions: fractions, here: 0.5, page: 5), 2,
                       "Antes de los de tu página, no entre ellos (A19, C10)")
        XCTAssertEqual(SearchHere.markBefore(pages: [5, 5], fractions: [0.49, 0.51], here: 0.5, page: 5), nil,
                       "Todos en tu página: sin marca")
        XCTAssertEqual(SearchHere.markBefore(pages: [nil, nil], fractions: [0.1, 0.7], here: 0.5, page: nil), 1)
        XCTAssertEqual(SearchHere.markBefore(pages: [7], fractions: [0.7], here: 0.5, page: 5), nil)
    }
}
