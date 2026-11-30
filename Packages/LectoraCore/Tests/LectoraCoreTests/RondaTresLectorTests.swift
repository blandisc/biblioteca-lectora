import CoreGraphics
import Foundation
@testable import LectoraCore
import XCTest

/// Ronda 3 del iPhone Duo (30 nov 2026), la parte del libro, el Diario, la bienvenida, la Mesa y la
/// ficha. Lo que se puede calcular se prueba por su conducta (en LectoraCore); lo que solo vive en
/// cómo se arma una vista, por el código. Cada prueba falla si el defecto vuelve.
final class RondaTresLectorTests: XCTestCase {
    private var ui: [DesignRulesTests.Source] { DesignRulesTests.ui }

    private func source(_ name: String) -> String {
        DesignRulesTests.sources("App/Shared").first { $0.path.hasSuffix("/" + name) }?.text ?? ""
    }

    /// Renglones de código (sin comentarios) de todo lo que arma la app en el iPhone.
    private func codeLines(skipping skip: [String] = []) -> [(path: String, line: Int, code: String)] {
        ui.filter { file in !file.path.contains("/Mac/") && !skip.contains { file.path.hasSuffix($0) } }
            .flatMap { file in
                file.lines.enumerated().compactMap { index, line in
                    let code = line.trimmingCharacters(in: .whitespaces)
                    return code.hasPrefix("//") ? nil : (file.path, index + 1, code)
                }
            }
    }

    // MARK: A7, B11 · Ningún renglón deja el «·» colgando

    /// Datos unidos con « · » dentro de un solo `Text` se parten donde caiga y dejan el punto al
    /// final del renglón («34,8 mil palabras ·»): van con `DotLine`, que baja cada dato entero.
    func testDotsNeverHang() {
        // Por revisar es de otra parte de la ronda; queda anotado para quien la lleva.
        let pending = ["Screens/ReviewScreen.swift"]
        let joined = try! NSRegularExpression(pattern: #"Text\("[^"]*\\\([^"]*\) · \\\("#)
        let hanging = codeLines(skipping: pending).filter { item in
            joined.firstMatch(in: item.code, range: NSRange(item.code.startIndex..., in: item.code)) != nil
        }
        XCTAssertEqual(hanging.map { "\($0.path):\($0.line)" }, [],
                       "Datos con « · » en un solo Text: usa DotLine para que el punto no quede colgando")
    }

    // MARK: A53 · Lo que se lee no va en el color de las pistas

    /// Un día que todavía no llega en el calendario iba en `track` (el gris de las pistas): casi no
    /// se veía. Todo texto va en tinta, secundario o terciario, que pasan el contraste.
    func testNothingReadIsPaintedLikeATrack() {
        let faint = codeLines().filter { $0.code.contains(".foregroundStyle(") && $0.code.contains("Theme.track") }
        XCTAssertEqual(faint.map { "\($0.path):\($0.line)" }, [], "Un texto en Theme.track no se lee")
    }
}

extension RondaTresLectorTests {
    // MARK: A1–A4 · La bienvenida: su botón y su salida, fijos al pie y en tinta

    func testWelcomeKeepsItsExitsAtTheFoot() {
        let welcome = source("WelcomeScreen.swift")
        XCTAssertTrue(welcome.contains("} footer: {"), "El botón del paso va fijo al pie de la respuesta (Spread(footer:))")
        XCTAssertTrue(welcome.contains("TextAction(title: Self.skipTitle)"), "«Ir a la biblioteca» en tinta, siempre en el mismo lugar")
        XCTAssertFalse(welcome.contains(".sheetActions("), "Sin cápsulas de la barra: cambiaban de lugar y no seguían el margen")
        let spread = source("Layout.swift")
        XCTAssertTrue(spread.contains("struct SpreadFooter") && spread.contains("safeAreaInset(edge: .bottom, spacing: 0) { BottomBar { footer } }"))
        let option = DesignRulesTests.sources("App/Shared/Design").first { $0.path.hasSuffix("Components.swift") }?.text ?? ""
        let row = option.components(separatedBy: "struct OptionRow").dropFirst().first?.components(separatedBy: "\n}\n").first ?? ""
        XCTAssertFalse(row.contains("WordTailText"), "Una tarjeta de la bienvenida dice todo lo suyo, sin «…»")
    }
}
