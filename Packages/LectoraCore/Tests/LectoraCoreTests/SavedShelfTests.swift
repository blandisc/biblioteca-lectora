import Foundation
import XCTest
@testable import LectoraCore

final class SavedShelfTests: XCTestCase {
    func testShelfFillsItselfWithMatchingBooks() {
        let shelf = SavedShelf(name: "Historia en inglés", query: "etiqueta:historia idioma:en")
        XCTAssertTrue(shelf.contains(Book(title: "The Mediterranean", tags: ["Historia"], language: "en")))
        XCTAssertFalse(shelf.contains(Book(title: "El Mediterráneo", tags: ["Historia"], language: "es")))
        XCTAssertFalse(SavedShelf(name: "Vacío", query: "  ").contains(Book(title: "X")), "Sin búsqueda no hay libros")
    }

    func testSuggestedName() {
        XCTAssertEqual(SavedShelf.suggestedName(for: "etiqueta:historia idioma:en"), "Historia · Inglés")
        XCTAssertEqual(SavedShelf.suggestedName(for: "autor:\"julio cortázar\" estado:leyendo"), "Julio cortázar · Leyendo")
    }

    /// Auditoría de medios (27 nov 2026): el estante enseñaba su búsqueda cruda
    /// («AUTOR:ASIMOV SERIE:FUNDACIÓN»); ahora la dice en palabras.
    func testDescribeSaysTheQueryInWords() {
        XCTAssertEqual(SavedShelf.describe("autor:asimov serie:fundación"), "de Asimov · serie Fundación")
        XCTAssertEqual(SavedShelf.describe("autor:julio cortázar idioma:es"), "de Julio cortázar · en español")
        XCTAssertEqual(SavedShelf.describe("ciudad etiqueta:viaje"), "con «ciudad» · etiqueta Viaje")
        XCTAssertEqual(SavedShelf.describe("estado:leyendo"), "Leyendo")
        XCTAssertFalse(SavedShelf.describe("autor:asimov serie:fundación").contains(":"))
    }

    func testRoundTrip() throws {
        let shelf = SavedShelf(name: " Para el viaje ", query: "etiqueta:viaje")
        XCTAssertEqual(shelf.name, "Para el viaje")
        let back = try JSONDecoder().decode([SavedShelf].self, from: JSONEncoder().encode([shelf]))
        XCTAssertEqual(back, [shelf])
    }

    /// CO1 y CG1: un libro entra a mano a un estante con una etiqueta que Calibre también ve,
    /// sin importar mayúsculas ni acentos, y el estante sin búsqueda solo tiene los que pusiste.
    func testBooksGoInByHand() {
        let trip = SavedShelf(name: "Para el viaje", query: "")
        XCTAssertEqual(trip.handTag, "Estante: Para el viaje")
        XCTAssertTrue(trip.contains(Book(title: "Rayuela", tags: ["Novela", "estante: para el VIAJE"])))
        XCTAssertFalse(trip.contains(Book(title: "Ficciones", tags: ["Novela"])))
        let mixed = SavedShelf(name: "Cortázar", query: "Cortázar")
        XCTAssertTrue(mixed.contains(Book(title: "Ficciones", tags: ["Estante: Cortázar"])), "Búsqueda y a mano juntos")
    }
}

/// Llenar un estante no es de uno en uno: desde el estante se eligen de una lista, y en la Mac van varios a la vez.
final class ShelfFillsInBulkTests: XCTestCase {
    func testShelfFillsFromAListAndManyAtOnce() throws {
        let read = { (path: String) in try String(contentsOf: DesignRulesTests.root.appendingPathComponent(path), encoding: .utf8) }
        let shelf = try read("App/Shared/Screens/SavedShelfScreen.swift")
        XCTAssertTrue(shelf.contains("Agregar libros…") && shelf.contains("ShelfPickerScreen("), "El estante deja elegir sus libros de una lista")
        XCTAssertTrue(try read("App/Shared/Screens/ShelfPickerScreen.swift").contains("SearchField("), "La lista para elegir tiene buscador")
        let mac = try read("App/Shared/Mac/MacBookTable.swift")
        XCTAssertTrue(mac.contains("Menu(\"Poner en estante\")") && mac.contains("library.put(Array(ids)"), "En la Mac, clic derecho pone todos los elegidos")
    }

    /// TA1 (8 dic 2026): las preguntas de un estante suben como tarjeta de Gabinete desde abajo, no como
    /// aviso del sistema, y sus botones caben en un renglón (antes «Dejar como / está» se partía).
    func testShelfQuestionsAreBottomCardsWithShortButtons() throws {
        let code = try String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Shared/Design/Components/ShelfAlerts.swift"), encoding: .utf8)
        XCTAssertEqual(code.components(separatedBy: "BottomCard(").count - 1, 4, "Las cuatro preguntas del estante van en BottomCard")
        XCTAssertFalse(code.contains("pageAlert(") || code.contains("question("), "Nada de aviso del sistema")
        let card = try String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Shared/Design/Components/BottomCard.swift"), encoding: .utf8)
        XCTAssertTrue(card.contains("ink: Theme.danger"), "Lo que borra se ve en rojo")
        let label = try NSRegularExpression(pattern: #"(?:leave|confirm): "([^"]*)""#)
        for match in label.matches(in: code, range: NSRange(code.startIndex..., in: code)) {
            let text = String(code[Range(match.range(at: 1), in: code)!])
            XCTAssertLessThanOrEqual(text.count, 10, "«\(text)» se parte en dos renglones en media tarjeta")
        }
    }
}
