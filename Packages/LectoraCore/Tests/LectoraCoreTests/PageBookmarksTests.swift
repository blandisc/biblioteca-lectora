import LectoraCore
import XCTest

/// Los marcadores por página de PDF y cómic comparten un solo formato.
final class PageBookmarksTests: XCTestCase {
    func testCFIRoundTripsThePage() {
        XCTAssertEqual(PageBookmarks.cfi(forPage: 11), "pdf:11")
        for page in [0, 1, 11, 999] {
            XCTAssertEqual(PageBookmarks.page(fromCFI: PageBookmarks.cfi(forPage: page)), page)
        }
    }

    func testOtherCFIsAreNotPages() {
        for cfi in ["epubcfi(/6/4!/4/2)", "avance:0.42", "pdf:", "pdf:abc", "pdf:3;4", "pdf:-1", "comic:3", "pdf:011"] {
            XCTAssertNil(PageBookmarks.page(fromCFI: cfi), cfi)
        }
    }

    func testFractionEndsAtOneAndSurvivesEmptyDocuments() {
        XCTAssertEqual(PageBookmarks.fraction(ofPage: 9, pageCount: 10), 1)
        XCTAssertEqual(PageBookmarks.fraction(ofPage: 4, pageCount: 10), 0.5)
        XCTAssertEqual(PageBookmarks.fraction(ofPage: 0, pageCount: 0), 1)
    }

    func testFindsTheMarkOfAPageAmongTheBook() {
        let book = UUID()
        let marks = [
            Bookmark(bookID: book, cfi: "epubcfi(/6/4)", fraction: 0.1, excerpt: nil),
            PageBookmarks.bookmark(bookID: book, page: 3, pageCount: 8, excerpt: "Hola"),
        ]
        XCTAssertEqual(PageBookmarks.mark(onPage: 3, in: marks)?.excerpt, "Hola")
        XCTAssertEqual(PageBookmarks.mark(onPage: 3, in: marks)?.fraction, 0.5)
        XCTAssertNil(PageBookmarks.mark(onPage: 4, in: marks))
        XCTAssertEqual(PageBookmarks.pages(in: marks), [3])
    }
}
