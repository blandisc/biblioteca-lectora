@testable import LectoraCore
import XCTest

/// Dónde va «Aquí vas» entre los resultados de buscar en el libro.
final class SearchHereTests: XCTestCase {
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
