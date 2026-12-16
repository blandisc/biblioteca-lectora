import XCTest
@testable import LectoraCore

final class BooksellerTests: XCTestCase {
    private func record(_ name: String, author: String = "", saved: Bool = false, reading: Bool = false,
                        genre: String? = nil) -> Bookseller.Record {
        let item = Discovery.Item(id: name, title: name, authors: [author], unopened: !reading)
        return Bookseller.Record(item, genres: genre.map { [$0] } ?? [], saved: saved, reading: reading)
    }

    func testSmallCatalogAndTemporaryDismissal() {
        let books = [record("A"), record("B")]
        XCTAssertTrue(Bookseller.plan([], day: 2).choices.isEmpty)
        XCTAssertEqual(Bookseller.plan(books, day: 2, postponed: ["A"]).choices.map(\.id), ["B"])
        XCTAssertEqual(Bookseller.plan(books, day: 3).choices.count, 2)
    }

    func testEditorialFitAndNoFalseLibraryMatch() {
        let books = [record("Una breve estancia en el infierno", reading: true),
                     record("La biblioteca de Babel", author: "Borges"), record("Piranesi", author: "Clarke"),
                     record("La biblioteca de la medianoche"), record("Peopleware (Fahad Batla's Library)"),
                     record("Diálogo en el infierno entre Maquiavelo y Montesquieu")]
        let plan = Bookseller.plan(books, day: 7)
        XCTAssertTrue(plan.choices.first?.reason.contains("Abriste") == true)
        XCTAssertEqual(plan.tables.count, 1)
        XCTAssertEqual(plan.tables.first?.ids.count, 2)
        XCTAssertFalse(plan.tables[0].ids.contains(plan.choices[0].id))
        XCTAssertTrue(plan.tables[0].ids.allSatisfy { !$0.contains("Peopleware") && !$0.contains("Diálogo") })
    }

    func testSaveChangesOrderAndNoDuplicate() {
        let books = [record("Uno", author: "María", saved: true), record("UNO", author: "Maria"),
                     record("Dos", author: "María"), record("Tres")]
        let plan = Bookseller.plan(books, day: 8)
        XCTAssertEqual(plan.choices.map(\.id), ["Dos", "Tres"])
        XCTAssertTrue(plan.choices.first?.reason.contains("Guardaste") == true)
    }

    func testPostponingAlternatesAuthorsAndDoesNotResetWithMoreBooks() throws {
        let books = [record("A", author: "Uno", reading: true), record("B", author: "Dos", reading: true),
                     record("C", author: "Uno"), record("D", author: "Uno"), record("E", author: "Dos")]
        let first = try XCTUnwrap(Bookseller.plan(books, day: 3).choices.first)
        let next = Bookseller.plan(books + [record("F")], day: 3, postponed: [first.id])
        XCTAssertEqual(next.choices.first?.id, "E")
        XCTAssertFalse(next.choices.contains { $0.id == first.id })
    }

    func testThousandBooksRepeatableAndDifferentTomorrow() {
        let records = (0..<1000).map { record("Libro \($0)", genre: "Historia") }
        let first = Bookseller.plan(records, day: 42)
        XCTAssertEqual(first.choices.count, 1000)
        XCTAssertEqual(first.choices.first?.id, Bookseller.plan(records.reversed(), day: 42).choices.first?.id)
        XCTAssertNotEqual(first.choices.first?.id, Bookseller.plan(records, day: 43).choices.first?.id)
    }
}
