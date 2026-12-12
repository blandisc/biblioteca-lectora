import LectoraCore
import XCTest
@testable import Gabinete

@MainActor
final class FiltroGeneroTests: XCTestCase {
    /// Filtrar por género (11 dic 2026): salen los géneros del libro sin los estantes a mano, del que más
    /// libros tiene al que menos, y se suman al filtro de estado.
    func testGenreFilter() {
        func book(_ title: String, _ genres: [String], _ state: ReadingState = .toRead) -> ShelfBook {
            var book = ShelfBook(title: title, author: "A", progress: 0, addedDaysAgo: 0, inCloudOnly: false, cover: .generated(for: title))
            book.genres = genres
            book.state = state
            return book
        }
        XCTAssertEqual(GenreChoice.genres(of: ["Fantasía", "Estante: Viaje", " fantasia ", ""]), ["Fantasía"])
        let shelf = [book("A", ["Fantasía"], .reading), book("B", ["Fantasía", "Terror"]), book("C", ["Cómic"])]
        XCTAssertEqual(GenreChoice.options(for: shelf), [.any, .named("Fantasía"), .named("Cómic"), .named("Terror")])
        let fantasy = GenreChoice.named("Fantasía")
        XCTAssertEqual(shelf.filter(fantasy.includes).map(\.title), ["A", "B"])
        XCTAssertEqual(shelf.filter { fantasy.includes($0) && LibraryFilter.state(.reading).includes($0) }.map(\.title), ["A"])
        XCTAssertTrue(LibraryQuery("género:terror").matches(Book(title: "B", authors: [], tags: ["Terror"])))
    }
}
