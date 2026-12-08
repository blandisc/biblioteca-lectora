import LectoraCore
import XCTest

/// Varios marcadores por libro (MC1, 8 dic 2026): se suman, se quitan uno por uno, «Deshacer» los
/// devuelve tal cual, y viajan entre aparatos sin pisarse.
final class ManyBookmarksTests: XCTestCase {
    private let book = UUID()

    private func mark(_ cfi: String, _ fraction: Double) -> Bookmark {
        Bookmark(bookID: book, cfi: cfi, fraction: fraction, excerpt: "Texto \(cfi)")
    }

    func testABookKeepsManyBookmarksInReadingOrder() {
        let clock = HybridLogicalClock(node: "a")
        var state = LibraryState()
        for item in [mark("c", 0.7), mark("a", 0.1), mark("b", 0.4)] { state.apply(item.changes(clock: clock)) }
        XCTAssertEqual(state.bookmarks(for: book).map(\.cfi), ["a", "b", "c"])
    }

    func testRemovingOneLeavesTheOthersAndUndoRestoresItExactly() {
        let clock = HybridLogicalClock(node: "a")
        var state = LibraryState()
        let first = mark("a", 0.1), second = mark("b", 0.4)
        state.apply(first.changes(clock: clock) + second.changes(clock: clock))
        state.apply(Bookmark.deletion(id: second.id, clock: clock))
        XCTAssertEqual(state.bookmarks(for: book).map(\.id), [first.id])
        state.apply(second.restoration(clock: clock))
        let back = state.bookmarks(for: book)
        XCTAssertEqual(back.map(\.id), [first.id, second.id])
        XCTAssertEqual(back.last?.cfi, second.cfi)
        XCTAssertEqual(back.last?.excerpt, second.excerpt)
    }

    func testTwoDevicesAddingBookmarksKeepBothWhateverTheOrder() {
        let mac = HybridLogicalClock(node: "mac"), phone = HybridLogicalClock(node: "iphone")
        let fromMac = mark("a", 0.2).changes(clock: mac), fromPhone = mark("b", 0.6).changes(clock: phone)
        var one = LibraryState(), other = LibraryState()
        one.apply(fromMac + fromPhone)
        other.apply(fromPhone + fromMac)
        XCTAssertEqual(one.bookmarks(for: book).map(\.cfi), ["a", "b"])
        XCTAssertEqual(one.bookmarks(for: book).map(\.id), other.bookmarks(for: book).map(\.id))
    }

    /// El único marcador de antes (un registro con los mismos campos) sigue ahí junto a los nuevos.
    func testTheOldSingleBookmarkSurvivesNextToNewOnes() {
        let clock = HybridLogicalClock(node: "a")
        let old = Bookmark(bookID: book, cfi: "epubcfi(/6/4!/4/2)", fraction: 0.3, excerpt: "De antes",
                           createdAt: Date(timeIntervalSince1970: 1_700_000_000))
        var state = LibraryState()
        state.apply(old.changes(clock: clock))
        state.apply(mark("epubcfi(/6/8!/4/2)", 0.5).changes(clock: clock))
        XCTAssertEqual(state.bookmarks(for: book).first, old)
        XCTAssertEqual(state.bookmarks(for: book).count, 2)
    }
}
