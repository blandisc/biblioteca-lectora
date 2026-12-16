import LectoraCore
import XCTest
@testable import Gabinete

@MainActor
final class SeleccionTests: XCTestCase {
    func testHiddenBooksStayOutOfTableActions() {
        let visible = UUID(), hidden = UUID(), other = UUID()
        let selected: Set<UUID> = [hidden, visible]
        XCTAssertEqual(MacBookTable.visibleSelection(selected, in: [visible, other]), [visible])
        XCTAssertTrue(MacBookTable.visibleSelection(selected, in: [other]).isEmpty)
        XCTAssertEqual(MacBookTable.visibleSelection(selected, in: [hidden, visible]), selected)
    }

    func testSameSearchRefreshesAfterShelfHighlightOrNoteChanges() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let notes = NotesStore(folder: root)
        let note = try XCTUnwrap(notes.save(text: "# Diario\nSol", fileName: nil))
        func request(_ shelf: Int, _ highlights: Int) -> SearchTask {
            SearchTask(term: "sol", online: false, shelf: shelf, highlights: highlights, notes: notes.revision)
        }
        let initial = request(1, 1)
        XCTAssertEqual(initial, request(1, 1))
        XCTAssertNotEqual(initial, request(2, 1))
        XCTAssertNotEqual(initial, request(1, 2))
        let changed = try XCTUnwrap(notes.save(text: "# Diario\nLuna", fileName: note.fileName))
        let edited = request(1, 1)
        XCTAssertNotEqual(initial, edited)
        try notes.delete(fileName: changed.fileName)
        XCTAssertNotEqual(edited, request(1, 1))
        let corpus = SearchScreen.Corpus(books: [], keys: [:], shelf: [], highlights: [], notes: [changed])
        XCTAssertTrue(SearchScreen.search(initial.term, in: corpus).notes.isEmpty)
    }
}
