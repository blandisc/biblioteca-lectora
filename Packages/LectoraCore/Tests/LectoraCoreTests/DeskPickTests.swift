import LectoraCore
import XCTest

/// Regla (6 dic 2026): la Mesa son tus últimos libros abiertos; lo que fijas se queda primero
/// aunque abras otros, y nada sale dos veces.
final class DeskPickTests: XCTestCase {
    func testPinnedFirstThenLastOpened() {
        let picked = DeskOrder.pick(opened: ["e", "d", "c", "b", "a"], pinned: ["z", "c"], id: { $0 }, limit: 4)
        XCTAssertEqual(picked, ["z", "c", "e", "d"])
    }
}
