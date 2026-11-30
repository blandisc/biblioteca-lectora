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

extension RondaTresLectorTests {
    // MARK: A50 · Las cifras de un rótulo romano se leen como cifras

    func testRomanLabelsKeepTheirFiguresReadable() {
        XCTAssertEqual(FigureRuns.split("Nº 12"), [.init(text: "Nº ", isFigure: false), .init(text: "12", isFigure: true)])
        XCTAssertEqual(FigureRuns.split("CAPÍTULO 3 · PARTE 2"),
                       [.init(text: "CAPÍTULO ", isFigure: false), .init(text: "3", isFigure: true),
                        .init(text: " · PARTE ", isFigure: false), .init(text: "2", isFigure: true)])
        XCTAssertEqual(FigureRuns.split("EN LA MESA"), [.init(text: "EN LA MESA", isFigure: false)])
        XCTAssertEqual(FigureRuns.split(""), [])
        // El rótulo romano las usa: sin ellas, «Nº 1» volvería a leerse «Nº I».
        let piece = DesignRulesTests.sources("App/Shared/Design").first { $0.path.hasSuffix("Components.swift") }?.text ?? ""
        let label = piece.components(separatedBy: "struct SectionLabel").dropFirst().first?.components(separatedBy: "\n}\n").first ?? ""
        XCTAssertTrue(label.contains("FigureRuns.split") && label.contains(".sectionFigures"))
    }
}

extension RondaTresLectorTests {
    // MARK: A49 · Tres cifras lado a lado, cada una con su aire y su leyenda partible

    func testStatTrioLeavesAirAndWrapsItsLegend() {
        let piece = DesignRulesTests.sources("App/Shared/Design").first { $0.path.hasSuffix("Components.swift") }?.text ?? ""
        let trio = piece.components(separatedBy: "struct StatTrio").dropFirst().first?.components(separatedBy: "\n}\n").first ?? ""
        XCTAssertFalse(trio.contains("? Theme.Space.l : 0)"), "Lado a lado, las cifras se juntaban sin aire")
        // Una leyenda sin espacios no baja a otro renglón y tocaba la orilla («PALABRAS/MIN»).
        let glued = codeLines().filter { $0.code.contains("label: \"") && $0.code.contains("/") && $0.code.contains(".init(value:") }
        XCTAssertEqual(glued.map { "\($0.path):\($0.line)" }, [])
    }

    // MARK: A16, A20, A23 · El libro: columna angosta sin ríos, íconos que no se repiten

    /// El lector decide si justifica con `ReaderSpread.justifies` (probado en WindowLayoutTests): en
    /// una columna angosta, justificado abre ríos blancos entre palabras.
    func testReaderJustifiesOnlyWideColumns() {
        let reader = source("Reader/ReaderView.swift")
        XCTAssertTrue(reader.contains("ReaderSpread.justifies("), "El lector debe preguntar si su columna es ancha antes de justificar")
        XCTAssertTrue(reader.contains("isAccessibilitySize && justifies"), "Justificar sin mirar el ancho de la columna")
    }

    /// «Ir a» y «Renglón guía» no comparten ícono: con el mismo cuadro con flecha, el menú tenía dos
    /// renglones que se veían iguales.
    func testGuideAndGoToDoNotShareAnIcon() {
        let reader = source("Reader/ReaderView.swift")
        XCTAssertFalse(reader.contains("\"text.viewfinder\""), "El renglón guía volvió al ícono de otro renglón del menú")
    }

    /// Ningún mosaico pega su nombre a la orilla; los de «Letra» miden lo mismo en su renglón.
    func testTilesKeepTheirNamesOffTheEdge() {
        XCTAssertFalse(source("Design/Components.swift").contains("large ? Theme.Space.l : 0"))
        let look = source("Reader/ReaderAppearance.swift")
        XCTAssertFalse(look.contains("LazyVGrid"), "Los mosaicos de «Letra» en LazyVGrid no igualan su alto")
    }
}
