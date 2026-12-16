import XCTest
@testable import LectoraCore

final class SessionTests: XCTestCase {
    let book = UUID()
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    /// Páginas seguidas de `words` palabras leídas a `wpm`.
    func pages(from start: Date, count: Int, words: Int = 250, wpm: Double = 230, fraction: Double = 0) -> [PageView] {
        var result: [PageView] = []
        var cursor = start
        let dwell = Double(words) / wpm * 60
        for i in 0..<count {
            let end = cursor.addingTimeInterval(dwell)
            result.append(PageView(start: cursor, end: end, words: words, fraction: fraction + Double(i) * 0.001))
            cursor = end
        }
        return result
    }

    func testJumpDoesNotShortenForecast() throws {
        var views = pages(from: t0, count: 10)
        views[8].jumped = true
        views[9].fraction = 0.5
        let jump = try XCTUnwrap(SessionClassifier().session(bookID: book, device: "A", pages: views))
        XCTAssertNil(ReadingPeriod([jump]).remainingSeconds(progress: 0.5))
        var linear = jump
        linear.hasJump = nil
        linear.fromFraction = 0.45
        XCTAssertEqual(ReadingPeriod([linear, jump]).remainingSeconds(progress: 0.5),
                       ReadingPeriod([linear]).remainingSeconds(progress: 0.5))
    }

    func testMomentsAndWeeklyBest() throws {
        let calendar = Calendar.current
        let base = try XCTUnwrap(calendar.dateInterval(of: .weekOfYear, for: t0)?.start)
        var items: [ReadingSession] = []
        for day in 1...3 {
            for hour in [6, 12, 19] {
                let date = try XCTUnwrap(calendar.date(byAdding: .day, value: day, to: base))
                let start = try XCTUnwrap(calendar.date(bySettingHour: hour, minute: 0, second: 0, of: date))
                let views = pages(from: start, count: hour == 19 ? day + 5 : 3)
                items.append(try XCTUnwrap(SessionClassifier().session(bookID: book, device: "A", pages: views)))
            }
        }
        let period = ReadingPeriod(items)
        XCTAssertEqual(period.moments().map { $0.sessions.count }, [3, 3, 3])
        XCTAssertEqual(period.longestMoment(), 2)
        XCTAssertNil(ReadingPeriod(Array(items.prefix(3))).longestMoment())
        XCTAssertTrue(period.isWeeklyBest(items[8]))
        XCTAssertFalse(ReadingPeriod([items[8]]).isWeeklyBest(items[8]))
    }

    func testSustainedReadingBecomesImmersed() throws {
        // 20 minutos seguidos: 5 ligera, 10 activa, 5 inmersa.
        let views = pages(from: t0, count: 19) // ~65 s por página
        let session = try XCTUnwrap(SessionClassifier().session(bookID: book, device: "iphone", pages: views))
        XCTAssertEqual(session.seconds(in: .light), 300, accuracy: 1)
        XCTAssertEqual(session.seconds(in: .active), 600, accuracy: 1)
        XCTAssertGreaterThan(session.seconds(in: .immersed), 300)
        XCTAssertEqual(session.words, 19 * 250)
        XCTAssertEqual(session.wordsPerMinute, 230)
        XCTAssertEqual(session.times(in: .interrupted), 0)
        XCTAssertEqual(session.readingRuns.count, 1)
        XCTAssertEqual(session.readingRuns.first?.seconds ?? 0, session.longestStreak, accuracy: 0.01)
    }

    func testReadingRunsExcludeBreaksAndKeepTheirClockTimes() throws {
        let second = t0.addingTimeInterval(900)
        let views = pages(from: t0, count: 7, wpm: 250) + pages(from: second, count: 3, wpm: 250)
        let session = try XCTUnwrap(SessionClassifier().session(bookID: book, device: "A", pages: views))
        XCTAssertEqual(session.readingRuns.map { $0.start }, [t0, second])
        XCTAssertEqual(session.readingRuns.map { $0.seconds }, [420, 180])
    }

    func testLeavingTheAppInterruptsAndRestartsTheStreak() throws {
        var views = pages(from: t0, count: 6)           // ~6.5 min
        let back = views.last!.end.addingTimeInterval(180) // 3 min fuera
        views += pages(from: back, count: 3)
        let session = try XCTUnwrap(SessionClassifier().session(bookID: book, device: "iphone", pages: views))
        XCTAssertEqual(session.times(in: .interrupted), 1)
        XCTAssertEqual(session.seconds(in: .interrupted), 180, accuracy: 1)
        // Al volver empieza otra vez ligera.
        XCTAssertEqual(session.segments.last?.stage, .light)
        XCTAssertEqual(session.longestStreak, 6.0 * 250 / 230 * 60, accuracy: 2)
    }

    func testStalledPageCountsOnlyAReasonableTime() throws {
        // Una página de 250 palabras abierta 10 minutos: se leen ~2.7 min, el resto es pausa.
        let view = PageView(start: t0, end: t0.addingTimeInterval(600), words: 250)
        let session = try XCTUnwrap(SessionClassifier().session(bookID: book, device: "iphone", pages: [view]))
        XCTAssertEqual(session.readingSeconds, 250.0 / 230 * 60 * 2.5, accuracy: 1)
        XCTAssertEqual(session.seconds(in: .interrupted), 600 - session.readingSeconds, accuracy: 1)
    }

    func testFlippingPagesIsSkimmingAndDoesNotCountWords() throws {
        let views = pages(from: t0, count: 10, words: 300, wpm: 1500)
        let session = try XCTUnwrap(SessionClassifier().session(bookID: book, device: "iphone", pages: views))
        XCTAssertEqual(session.segments.map(\.stage), [.skimming])
        XCTAssertEqual(session.words, 0)
        XCTAssertEqual(session.readingSeconds, 0)
    }

    // SE (Fer, 9 dic 2026): cómo se cuenta «Sesión terminada».

    func testFastReadingCountsItsWords() throws {
        let views = pages(from: t0, count: 10, words: 300, wpm: 700)
        let session = try XCTUnwrap(SessionClassifier().session(bookID: book, device: "iphone", pages: views))
        XCTAssertEqual(session.words, 3000)
        XCTAssertFalse(session.segments.contains { $0.stage == .skimming })
    }

    func testAShortPauseDoesNotBreakTheStreak() throws {
        var views = pages(from: t0, count: 6)
        views += pages(from: views.last!.end.addingTimeInterval(40), count: 6)
        let session = try XCTUnwrap(SessionClassifier().session(bookID: book, device: "iphone", pages: views))
        XCTAssertEqual(session.times(in: .interrupted), 0)
    }

    func testAShortChapterTitlePageDoesNotBreakTheStreak() throws {
        var views = pages(from: t0, count: 6)
        let title = PageView(start: views.last!.end, end: views.last!.end.addingTimeInterval(1), words: 8)
        views.append(title)
        views += pages(from: title.end, count: 6)
        let session = try XCTUnwrap(SessionClassifier().session(bookID: book, device: "iphone", pages: views))
        XCTAssertFalse(session.segments.contains { $0.stage == .skimming })
        XCTAssertGreaterThan(session.longestStreak, 12 * 60)
    }

    func testTheLastPageCountsInProportion() throws {
        var views = pages(from: t0, count: 3)
        // La última, a la mitad de su tiempo y sin pasar a la siguiente.
        let half = Double(250) / 230 * 60 / 2
        views[2].end = views[2].start.addingTimeInterval(half)
        views[2].forward = false
        let session = try XCTUnwrap(SessionClassifier().session(bookID: book, device: "iphone", pages: views))
        XCTAssertEqual(session.words, 500 + 125)
    }

    func testGoingBackDoesNotAddWords() throws {
        var views = pages(from: t0, count: 3)
        views[1].forward = false
        let session = try XCTUnwrap(SessionClassifier().session(bookID: book, device: "iphone", pages: views))
        XCTAssertEqual(session.words, 500)
    }

    func testLogAndWeek() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let iphone = SessionLog(directory: folder, device: "iphone")
        let mac = SessionLog(directory: folder, device: "mac")
        let classifier = SessionClassifier()
        let a = try XCTUnwrap(classifier.session(bookID: book, device: "iphone", pages: pages(from: t0, count: 5)))
        let b = try XCTUnwrap(classifier.session(bookID: book, device: "mac", pages: pages(from: t0.addingTimeInterval(86_400), count: 5)))
        try iphone.append(a)
        try mac.append(b)
        try mac.append(b) // repetida: cuenta una vez
        let all = iphone.readAll()
        XCTAssertEqual(all.map(\.id), [a.id, b.id])
        let period = ReadingPeriod(all)
        XCTAssertEqual(period.words, a.words + b.words)
        XCTAssertEqual(period.days(), 2)
        XCTAssertEqual(period.books().first?.sessions, 2)
        XCTAssertEqual(period.days(from: t0, to: t0.addingTimeInterval(3 * 86_400)).filter { $0.seconds > 0 }.count, 2)
    }

    func testRemainingTimeUsesYourPaceInThatBook() throws {
        // 10 % del libro en 20 páginas de 250 palabras a 250 por minuto: el libro tiene ~50 mil palabras.
        let views = pages(from: t0, count: 20, words: 250, wpm: 250, fraction: 0.10).enumerated().map { index, page -> PageView in
            var page = page
            page.fraction = 0.10 + Double(index) * 0.10 / 19
            return page
        }
        let session = try XCTUnwrap(SessionClassifier().session(bookID: book, device: "iphone", pages: views))
        let remaining = try XCTUnwrap(ReadingPeriod([session]).remainingSeconds(progress: 0.20))
        // 80 % de 50 mil palabras a 250 por minuto: 160 min.
        XCTAssertEqual(remaining / 60, 160, accuracy: 2)
        XCTAssertNil(ReadingPeriod([]).remainingSeconds(progress: 0.5))
    }
}

final class JobBoardTests: XCTestCase {
    let board = JobBoard(lease: 600, settle: 45)
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    func testSameJobOnBothDevicesIsOneJob() {
        var state = LibraryState()
        let iphone = HybridLogicalClock(node: "iphone")
        let mac = HybridLogicalClock(node: "mac")
        state.apply(board.enqueue(kind: "readwise.subrayado", target: "A", in: state, clock: iphone, now: t0))
        // El Mac aún no lo veía y lo anota también: mismo id.
        let fromMac = board.enqueue(kind: "readwise.subrayado", target: "A", in: LibraryState(), clock: mac, now: t0)
        state.apply(fromMac)
        XCTAssertEqual(JobBoard.jobs(in: state).count, 1)
        XCTAssertEqual(fromMac.first?.entityID, JobBoard.jobID(kind: "readwise.subrayado", target: "A"))
    }

    func testEarliestClaimWinsAndWaitsToSettle() throws {
        var state = LibraryState()
        let iphone = HybridLogicalClock(node: "iphone")
        let mac = HybridLogicalClock(node: "mac")
        state.apply(board.enqueue(kind: "hardcover.avance", target: "libro", in: state, clock: iphone, now: t0))
        let id = JobBoard.jobID(kind: "hardcover.avance", target: "libro")
        state.apply(board.claim(id, device: "mac", clock: mac, now: t0.addingTimeInterval(1)))
        state.apply(board.claim(id, device: "iphone", clock: iphone, now: t0.addingTimeInterval(2)))
        let job = try XCTUnwrap(JobBoard.job(id: id, in: state))
        XCTAssertEqual(board.owner(of: job, now: t0.addingTimeInterval(3)), "mac")
        // Todavía no: la toma tiene que asentarse.
        XCTAssertTrue(board.runnable(in: state, device: "mac", now: t0.addingTimeInterval(10)).isEmpty)
        XCTAssertEqual(board.runnable(in: state, device: "mac", now: t0.addingTimeInterval(60)).map(\.id), [id])
        XCTAssertTrue(board.runnable(in: state, device: "iphone", now: t0.addingTimeInterval(60)).isEmpty)
        // El Mac se apaga sin terminar: la toma vence y el iPhone lo retoma.
        XCTAssertEqual(board.owner(of: job, now: t0.addingTimeInterval(601.5)), "iphone")
        // Terminado: nadie más lo hace.
        state.apply(board.complete(id, device: "mac", clock: mac))
        XCTAssertTrue(board.runnable(in: state, device: "iphone", now: t0.addingTimeInterval(601.5)).isEmpty)
        XCTAssertTrue(board.claimable(in: state, device: "iphone", now: t0.addingTimeInterval(601.5)).isEmpty)
    }

    func testFailureBacksOff() throws {
        var state = LibraryState()
        let clock = HybridLogicalClock(node: "iphone")
        state.apply(board.enqueue(kind: "readwise.subrayado", target: "B", in: state, clock: clock, now: t0))
        let id = JobBoard.jobID(kind: "readwise.subrayado", target: "B")
        state.apply(board.claim(id, device: "iphone", clock: clock, now: t0))
        let job = try XCTUnwrap(JobBoard.job(id: id, in: state))
        state.apply(board.fail(job, device: "iphone", error: "Sin conexión", clock: clock, now: t0))
        XCTAssertTrue(board.claimable(in: state, device: "iphone", now: t0.addingTimeInterval(30)).isEmpty)
        XCTAssertEqual(board.claimable(in: state, device: "iphone", now: t0.addingTimeInterval(61)).count, 1)
        XCTAssertEqual(JobBoard.job(id: id, in: state)?.lastError, "Sin conexión")
    }
}

final class BookmarkTests: XCTestCase {
    func testBookmarksTravelInTheLogAndCanBeRemoved() {
        var state = LibraryState()
        let clock = HybridLogicalClock(node: "iphone")
        let book = UUID()
        let mark = Bookmark(bookID: book, cfi: "epubcfi(/6/8!/4/2)", fraction: 0.42, excerpt: "En un lugar",
                            createdAt: Date(timeIntervalSince1970: 1_763_500_000))
        state.apply(mark.changes(clock: clock))
        XCTAssertEqual(state.bookmarks(for: book), [mark])
        state.apply(Bookmark.deletion(id: mark.id, clock: clock))
        XCTAssertTrue(state.bookmarks(for: book).isEmpty)
    }
}

final class ReadingFractionTests: XCTestCase {
    func testOnlyRealNumbersBetweenZeroAndOne() {
        XCTAssertNil(Double.nan.readingFraction)
        XCTAssertNil(Double.infinity.readingFraction)
        XCTAssertNil((0.0 / 0.0).readingFraction)
        XCTAssertEqual((-0.2).readingFraction, 0)
        XCTAssertEqual(1.4.readingFraction, 1)
        XCTAssertEqual(0.37.readingFraction, 0.37)
    }

    /// 26 nov 2026: con el renglón L M M J V S D, el día 1 desaparecía del Diario cuando el mes
    /// empezaba en domingo (el domingo del renglón y el día 1 tenían la misma identidad).
    func testMonthGridKeepsDayOneWhenTheMonthStartsOnSunday() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Mexico_City")!
        calendar.firstWeekday = 1 // aunque el dispositivo empiece en domingo
        // Marzo de 2026 empieza en domingo.
        let first = calendar.date(from: DateComponents(year: 2026, month: 3, day: 1))!
        let days = (0..<31).map { calendar.date(byAdding: .day, value: $0, to: first)! }
        let grid = MonthGrid(days: days, calendar: calendar)

        XCTAssertEqual(grid.cells.filter { if case .blank = $0 { true } else { false } }.count, 6, "seis huecos, de lunes a sábado")
        XCTAssertEqual(grid.cells[6], .day(0), "el día 1 cae en domingo, la última columna")
        XCTAssertEqual(grid.cells.count, 37)
        XCTAssertEqual(Set(grid.cells.map(\.id)).count, grid.cells.count, "cada celda con su identidad")
        XCTAssertEqual(grid.weekdays.map { calendar.component(.weekday, from: $0) }, [2, 3, 4, 5, 6, 7, 1], "de lunes a domingo")
        XCTAssertTrue(calendar.isDate(grid.weekdays[6], inSameDayAs: first))

        // Un mes que empieza en lunes no lleva huecos.
        let june = calendar.date(from: DateComponents(year: 2026, month: 6, day: 1))!
        XCTAssertEqual(MonthGrid(days: [june], calendar: calendar).cells, [.day(0)])
        XCTAssertTrue(MonthGrid(days: [], calendar: calendar).cells.isEmpty)
    }
}

extension SessionTests {
    /// Ronda 3 del Duo (B25): una semana que cruza de mes dice el mes de cada día.
    func testWeekAcrossMonthsNamesBothMonths() {
        let calendar = Calendar.current
        func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
            calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
        }
        XCTAssertEqual(WeekSpan(start: day(2026, 11, 23), end: day(2026, 11, 29), calendar: calendar), .sameMonth)
        XCTAssertEqual(WeekSpan(start: day(2026, 11, 30), end: day(2026, 12, 6), calendar: calendar), .crossMonth)
        XCTAssertEqual(WeekSpan(start: day(2026, 12, 28), end: day(2027, 1, 3), calendar: calendar), .crossYear)
    }

    /// LS1 (8 dic 2026): «Esta semana» sale al abrir la app aunque iCloud aún no abra la carpeta:
    /// se enseña la copia de lo último leído en este aparato, y cada lectura buena la renueva.
    func testWeekShowsAtLaunchWithoutWaitingForICloud() throws {
        let code = try String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Shared/Library/SessionStore.swift"), encoding: .utf8)
        XCTAssertTrue(code.contains("saved = Self.readCopy(of: log.directory)"), "Sin carpeta, se enseña la copia local")
        XCTAssertTrue(code.contains("Self.keepCopy(saved, of: log.directory)"), "Lo leído se guarda para la próxima vez")
    }
}

