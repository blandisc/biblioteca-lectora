import XCTest
@testable import LectoraCore

final class ChapterHeadingTests: XCTestCase {
    /// En la portadilla el nombre del libro salía dos veces en la tarjeta del lector.
    func testTheTitlePageDoesNotRepeatTheBook() {
        let title = "El Wendigo y otros relatos extraños y macabros"
        XCTAssertTrue(ChapterHeading.repeatsTitle(chapter: "EL WENDIGO Y OTROS RELATOS EXTRAÑOS Y MACABROS", title: title))
        XCTAssertTrue(ChapterHeading.repeatsTitle(chapter: "El Wendigo", title: title))
        XCTAssertFalse(ChapterHeading.repeatsTitle(chapter: "La casa vacía", title: title))
    }
}
