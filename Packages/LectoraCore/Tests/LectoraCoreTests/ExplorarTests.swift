import XCTest
@testable import LectoraCore

/// EX-B (10 dic 2026): «Para hoy» y las repisas que se arman solas.
final class ExplorarTests: XCTestCase {
    typealias Item = Discovery.Item

    private func book(_ id: String, _ author: String = "A", year: Int? = nil, lang: String? = nil,
                      series: String? = nil, index: Double? = nil, unopened: Bool = true, finished: Bool = false) -> Item {
        Item(id: id, title: "Libro \(id)", authors: [author], language: lang, year: year, series: series,
             seriesIndex: index, unopened: unopened, finished: finished)
    }

    private func many(_ n: Int, prefix: String = "b") -> [Item] { (0..<n).map { book("\(prefix)\($0)", "Autor \($0)") } }

    // MARK: Para hoy

    func testEmptyLibraryHasNoPickAndNoShelves() {
        XCTAssertNil(Discovery.pick([], day: 100))
        XCTAssertTrue(Discovery.shelves([], day: 100, currentYear: 2026).isEmpty)
    }

    func testNothingUnopenedMeansNoPick() {
        let items = [book("a", unopened: false), book("b", unopened: false, finished: true), book("c", finished: true)]
        XCTAssertNil(Discovery.pick(items, day: 5), "Leídos y empezados nunca son «Para hoy»")
    }

    func testSingleUnopenedIsAlwaysThePickAndOtroStaysOnIt() {
        let items = [book("solo"), book("x", unopened: false)]
        for skips in 0..<5 { XCTAssertEqual(Discovery.pick(items, day: 9, skips: skips)?.id, "solo") }
    }

    func testSameDaySamePickWhateverTheOrderOfTheLibrary() {
        let items = many(40)
        let first = Discovery.pick(items, day: 20_000)?.id
        XCTAssertEqual(Discovery.pick(items.reversed(), day: 20_000)?.id, first)
        XCTAssertEqual(Discovery.pick(items.shuffled(), day: 20_000)?.id, first)
    }

    func testPickChangesFromDayToDay() {
        let items = many(40)
        let picks = Set((20_000..<20_014).compactMap { Discovery.pick(items, day: $0)?.id })
        XCTAssertGreaterThan(picks.count, 8, "En dos semanas debe variar, no repetir el mismo")
    }

    func testOtroWalksEveryCandidateOnceThenWraps() {
        let items = many(7)
        let walk = (0..<7).compactMap { Discovery.pick(items, day: 3, skips: $0)?.id }
        XCTAssertEqual(Set(walk).count, 7, "«Otro» no repite hasta acabar")
        XCTAssertEqual(Discovery.pick(items, day: 3, skips: 7)?.id, walk[0])
        XCTAssertEqual(Discovery.pick(items, day: 3, skips: -1)?.id, walk[6], "Un número raro no truena")
    }

    func testSeriesOffersOnlyTheFirstVolume() {
        let items = [book("d3", series: "Dune", index: 3), book("d1", series: "Dune", index: 1),
                     book("d2", series: " dune ", index: 2), book("x")]
        let ids = Discovery.candidates(items, day: 1).map(\.id)
        XCTAssertEqual(Set(ids), ["d1", "x"])
    }

    func testSeriesYouAlreadyStartedIsNotSuggested() {
        let items = [book("d1", series: "Dune", index: 1, unopened: false), book("d2", series: "Dune", index: 2), book("x")]
        XCTAssertEqual(Discovery.candidates(items, day: 1).map(\.id), ["x"])
    }

    func testSeriesWithoutNumbersStillOffersOne() {
        let items = [book("s1", series: "Saga"), book("s2", series: "Saga")]
        XCTAssertEqual(Discovery.candidates(items, day: 1).count, 1)
    }

    func testDayFollowsTheLocalCalendarNotUTC() {
        var mx = Calendar(identifier: .gregorian)
        mx.timeZone = TimeZone(identifier: "America/Mexico_City")!
        // 9 dic 23:30 en CDMX = 10 dic 05:30 UTC: sigue siendo el 9.
        let late = ISO8601DateFormatter().date(from: "2026-12-10T05:30:00Z")!
        let morning = ISO8601DateFormatter().date(from: "2026-12-09T14:00:00Z")!
        XCTAssertEqual(Discovery.day(late, calendar: mx), Discovery.day(morning, calendar: mx))
        let next = ISO8601DateFormatter().date(from: "2026-12-10T07:00:00Z")!
        XCTAssertEqual(Discovery.day(next, calendar: mx), Discovery.day(morning, calendar: mx) + 1)
    }

    func testDaylightSavingDoesNotSkipOrRepeatADay() {
        var ny = Calendar(identifier: .gregorian)
        ny.timeZone = TimeZone(identifier: "America/New_York")!
        let f = ISO8601DateFormatter()
        let days = ["2026-03-07T17:00:00Z", "2026-03-08T17:00:00Z", "2026-03-09T17:00:00Z"].map { Discovery.day(f.date(from: $0)!, calendar: ny) }
        XCTAssertEqual(days[1] - days[0], 1); XCTAssertEqual(days[2] - days[1], 1)
    }

    // MARK: Repisas

    /// Relleno sin autor repetido, año ni idioma: hace «grande» la biblioteca sin armar repisas.
    private var filler: [Item] { (0..<Discovery.smallLibrary).map { book("f\($0)", "Relleno \($0)") } }

    func testAuthorShelfNeedsThreeBooksAndGroupsLooseSpellings() {
        let two = [book("1", "Julio Cortázar"), book("2", "julio  cortazar")] + filler
        XCTAssertTrue(Discovery.shelves(two, day: 1, currentYear: 2026).isEmpty)
        let three = two + [book("3", "Julio Cortázar")]
        let shelf = Discovery.shelves(three, day: 1, currentYear: 2026).first
        XCTAssertEqual(shelf?.kind, .author)
        XCTAssertEqual(Set(shelf?.ids ?? []), ["1", "2", "3"])
        XCTAssertTrue(shelf?.title.hasPrefix("De ") ?? false)
        XCTAssertTrue(shelf?.showsTitles ?? false)
    }

    func testUnknownAuthorNeverMakesAShelf() {
        let items = (0..<6).map { book("\($0)", "Autor desconocido") }
        XCTAssertTrue(Discovery.shelves(items, day: 1, currentYear: 2026).isEmpty)
    }

    func testCoAuthoredBookCountsForEachAuthorOnce() {
        var items = [Item(id: "x", title: "X", authors: ["Borges", "Bioy Casares", "Borges"], unopened: true)]
        items += [book("b1", "Borges"), book("b2", "Borges")]
        let shelf = Discovery.shelves(items, day: 1, currentYear: 2026).first { $0.kind == .author }
        XCTAssertEqual(shelf?.ids.count, 3)
    }

    func testCenturyShelfIsRelativeToThisYear() {
        let items = [book("q", year: 1605), book("d", year: 1897), book("f", year: 1926), book("n", year: 2001)]
        let shelf = Discovery.shelves(items, day: 1, currentYear: 2026).first { $0.kind == .century }
        XCTAssertEqual(Set(shelf?.ids ?? []), ["q", "d", "f"], "1926 cumple cien en 2026")
        XCTAssertNil(Discovery.shelves(items + filler, day: 1, currentYear: 2025).first { $0.kind == .century })
    }

    func testDecadeShelfAndItsName() {
        let items = [book("a", year: 1963), book("b", year: 1967), book("c", year: 1969), book("z", year: 3021)]
        let shelf = Discovery.shelves(items, day: 1, currentYear: 2026).first { $0.kind == .decade }
        XCTAssertEqual(shelf?.title, "De los años sesenta")
        XCTAssertEqual(Set(shelf?.ids ?? []), ["a", "b", "c"], "Un año del futuro no entra")
        XCTAssertEqual(Discovery.decadeTitle(2010), "De los años 2010")
    }

    func testLanguageShelfSkipsYourMainLanguageAndNormalizesCodes() {
        var items = (0..<6).map { book("es\($0)", "E\($0)", lang: $0 % 2 == 0 ? "spa" : "es") }
        items += [book("en1", "I1", lang: "en"), book("en2", "I2", lang: "eng"), book("en3", "I3", lang: "English")]
        let shelves = Discovery.shelves(items, day: 1, currentYear: 2026).filter { $0.kind == .language }
        XCTAssertEqual(shelves.count, 1)
        XCTAssertEqual(Set(shelves[0].ids), ["en1", "en2", "en3"])
        XCTAssertEqual(shelves[0].title, "En inglés")
    }

    func testAtMostTwoShelvesOneOfEachKindAndTheyRotate() {
        var items: [Item] = []
        for a in ["Borges", "Cortázar", "Rulfo"] { items += (0..<4).map { book("\(a)\($0)", a, year: 1960 + $0, lang: a == "Rulfo" ? "en" : "es") } }
        items += (0..<4).map { book("old\($0)", "Viejo \($0)", year: 1800) }
        var seen = Set<String>()
        for day in 0..<30 {
            let shelves = Discovery.shelves(items, day: day, currentYear: 2026)
            XCTAssertLessThanOrEqual(shelves.count, Discovery.shelvesShown)
            XCTAssertEqual(Set(shelves.map(\.kind)).count, shelves.count, "Dos repisas del mismo tipo")
            shelves.forEach { seen.insert($0.title) }
            XCTAssertEqual(shelves, Discovery.shelves(items.shuffled(), day: day, currentYear: 2026), "Mismo día, mismas repisas")
        }
        XCTAssertGreaterThan(seen.count, 4, "En un mes se ven repisas distintas")
    }

    func testShelfPutsUnopenedFirstFinishedLastAndCaps() {
        var items = (0..<20).map { book("u\($0)", "Pérez") }
        items[0].unopened = false; items[0].finished = true
        items[1].unopened = false
        let shelf = Discovery.shelves(items, day: 4, currentYear: 2026).first!
        XCTAssertEqual(shelf.ids.count, Discovery.shelfMaximum)
        XCTAssertFalse(shelf.ids.contains("u0"), "Con muchos sin abrir, los leídos no alcanzan lugar")
        XCTAssertEqual(Set(shelf.ids).count, shelf.ids.count)
    }

    func testTodaysPickIsNotRepeatedInAShelf() {
        let items = (0..<3).map { book("p\($0)", "Poe") } + filler
        let pick = Discovery.pick(items, day: 2)!.id
        let shelf = Discovery.shelves(items, day: 2, currentYear: 2026, excluding: pick).first { $0.kind == .author }
        XCTAssertFalse(shelf?.ids.contains(pick) ?? false)
    }

    func testYearParsing() {
        XCTAssertEqual(Discovery.year(from: "2004"), 2004)
        XCTAssertEqual(Discovery.year(from: "1605-01-01T00:00:00+00:00"), 1605)
        XCTAssertNil(Discovery.year(from: "s.f."))
        XCTAssertNil(Discovery.year(from: "0000-01-01"))
        XCTAssertNil(Discovery.year(from: nil))
        XCTAssertNil(Discovery.year(from: "0101-01-01T00:00:00+00:00"), "Sin fecha en Calibre no es «más de cien años»")
    }

    func testBigLibraryIsFast() {
        let items = (0..<5_000).map { book("\($0)", "Autor \($0 % 300)", year: 1800 + $0 % 220, lang: ["es", "en", "fr"][$0 % 3]) }
        measure { _ = Discovery.shelves(items, day: 7, currentYear: 2026); _ = Discovery.pick(items, day: 7, skips: 3) }
    }

    func testTwoCopiesOfTheSameBookShowOnceKeepingTheStartedOne() {
        var items = [Item(id: "r1", title: "Rayuela", authors: ["Julio Cortázar"], unopened: true),
                     Item(id: "r2", title: "rayuela", authors: ["Julio  Cortazar"], unopened: false)]
        items += [book("c1", "Julio Cortázar"), book("c2", "Julio Cortázar")]
        let shelf = Discovery.shelves(items, day: 1, currentYear: 2026).first { $0.kind == .author }
        XCTAssertEqual(Set(shelf?.ids ?? []), ["r2", "c1", "c2"])
    }

    func testSmallLibraryMakesShelvesWithTwoBooks() {
        let items = [book("1", "Julio Cortázar"), book("2", "Julio Cortázar"), book("x", "Otro")]
        let shelf = Discovery.shelves(items, day: 1, currentYear: 2026).first { $0.kind == .author }
        XCTAssertEqual(Set(shelf?.ids ?? []), ["1", "2"], "Con pocos libros, dos de un autor ya son repisa")
        XCTAssertEqual(Discovery.minimum(forLibraryOf: Discovery.smallLibrary), Discovery.shelfMinimum)
    }
}
