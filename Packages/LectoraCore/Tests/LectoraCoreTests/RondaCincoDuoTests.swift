import CoreGraphics
import Foundation
@testable import LectoraCore
import XCTest

/// El rediseño del iPhone Duo que Fernando eligió (R2-D1-B … R2-D6-B, 30 nov 2026), construido en la
/// ronda 5. Lo que se calcula se prueba por su conducta; lo que solo vive en cómo se arma una vista,
/// por el código. Cada prueba falla si el rediseño se deshace.
final class RondaCincoDuoTests: XCTestCase {
    private func source(_ name: String) -> String {
        DesignRulesTests.sources("App/Shared").first { $0.path.hasSuffix("/" + name) }?.text ?? ""
    }

    private func window(_ width: CGFloat, _ height: CGFloat, leading: CGFloat = 0, trailing: CGFloat = 0,
                        rail: CGFloat = 84, halfOpen: Bool = false) -> WindowLayout {
        WindowLayout.make(size: CGSize(width: width, height: height), leading: leading, trailing: trailing,
                          foldMinSide: 600, shortHeight: 500, foldWidth: 48, stripMin: 24,
                          rail: rail, halfOpen: halfOpen)
    }

    // MARK: R2-D2-B · Abierto y acostado, la columna de pestañas a la izquierda

    func testRailOnlyWhenOpenLyingDown() {
        let open = window(951, 669)
        XCTAssertEqual(open.rail, 84, "Abierto y acostado, las pestañas van en la columna de la app")
        XCTAssertEqual(open.leading, 84, "La página izquierda empieza después de la columna")
        XCTAssertEqual(open.page(.leading), 476 - 84)
        XCTAssertEqual(open.page(.trailing), 951 - 476, "La derecha llega a la orilla: crece lo que antes era franja vacía")
        XCTAssertEqual(open.evenInset(.leading), 0, "Ya no se reserva una franja vacía para emparejar las páginas")
        XCTAssertEqual(window(669, 951).rail, 0, "Abierto de pie, las pestañas van abajo (R2-D3-C)")
        XCTAssertEqual(window(466, 678).rail, 0, "Cerrado, las pestañas van abajo (R2-D1-B)")
        XCTAssertEqual(window(678, 466).rail, 0)
    }

    // MARK: R2-D4-B · A medio abrir sobre la mesa

    func testTabletopIsHalfOpenWithTheFoldAcross() {
        XCTAssertTrue(window(669, 951, halfOpen: true).tabletop, "A medio abrir y de pie: arriba se ve, abajo se toca")
        XCTAssertFalse(window(951, 669, halfOpen: true).tabletop, "A medio abrir como libro: dos páginas, no mesa")
        XCTAssertFalse(window(669, 951).tabletop, "Plano no es mesa")
        XCTAssertFalse(window(466, 678, halfOpen: true).halfOpen, "Sin pliegue no hay bisagra a medias que importe")
    }

    // MARK: R2-D1-B · Cerrado, la barra abajo

    func testBarsAlwaysBelow() {
        let bars = source("Components.swift").components(separatedBy: "func duoBars()").dropFirst().first ?? ""
        let body = bars.components(separatedBy: "\n    }\n").first ?? ""
        XCTAssertTrue(body.contains("toolbarVerticalBehavior(.disabled)"), "La columna de iOS al costado se apaga")
        XCTAssertFalse(body.contains("Duo."), "Ya no depende de una bandera: Fernando eligió la barra abajo")
    }
}
