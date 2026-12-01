import XCTest
@testable import LectoraCore

/// «En la mesa» en tu orden: lo que acomodaste se queda donde lo dejaste.
final class DeskOrderTests: XCTestCase {
    private func arrange(_ items: [String], _ order: [String]) -> [String] {
        DeskOrder.arrange(items, id: { $0 }, order: order)
    }

    func testWithoutAnOrderTheDeskKeepsItsRecentOrder() {
        XCTAssertEqual(arrange(["a", "b", "c"], []), ["a", "b", "c"])
    }

    func testWhatYouArrangedKeepsItsPlace() {
        XCTAssertEqual(arrange(["a", "b", "c"], ["c", "a", "b"]), ["c", "a", "b"])
    }

    func testANewBookGoesOnTopOfThePile() {
        // «d» acaba de llegar a la Mesa; lo demás sigue como lo acomodaste.
        XCTAssertEqual(arrange(["d", "a", "b", "c"], ["c", "a", "b"]), ["d", "c", "a", "b"])
    }

    func testABookThatLeftTheDeskDoesNotComeBack() {
        XCTAssertEqual(arrange(["a", "b"], ["c", "b", "a"]), ["b", "a"])
    }

    func testMovingBeforeAnother() {
        XCTAssertEqual(DeskOrder.move(["a", "b", "c"], moving: ["c"], before: "a"), ["c", "a", "b"])
        XCTAssertEqual(DeskOrder.move(["a", "b", "c"], moving: ["a"], before: "c"), ["b", "a", "c"])
    }

    func testMovingToTheEnd() {
        XCTAssertEqual(DeskOrder.move(["a", "b", "c"], moving: ["a"], before: nil), ["b", "c", "a"])
        XCTAssertEqual(DeskOrder.move(["a", "b", "c"], moving: ["a"], before: "gone"), ["b", "c", "a"])
    }

    func testMovingSomethingNotOnTheDeskChangesNothing() {
        XCTAssertEqual(DeskOrder.move(["a", "b"], moving: ["z"], before: "a"), ["a", "b"])
    }
}
