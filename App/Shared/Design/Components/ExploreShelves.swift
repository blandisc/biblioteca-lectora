import LectoraCore
import SwiftUI

/// El librero publica el resultado completo de una sola vez.
struct ExploreState: Equatable {
    var pick: ShelfBook?
    var reason = ""
    var tables: [ShelfStrip] = []
    var shelves: [ShelfStrip] = []

    var isEmpty: Bool { pick == nil && shelves.isEmpty && tables.isEmpty }
}

/// Se aplazan identificadores, nunca posiciones en una lista que puede cambiar.
enum ExploreSkips {
    static func ids(day: Int) -> Set<String> {
        let defaults = UserDefaults.standard
        guard !LaunchOptions.frozen, defaults.integer(forKey: "librero.day") == day else { return [] }
        return Set(defaults.stringArray(forKey: "librero.ids") ?? [])
    }

    static func save(_ ids: Set<String>, day: Int) {
        guard !LaunchOptions.frozen else { return }
        UserDefaults.standard.set(Array(ids), forKey: "librero.ids")
        UserDefaults.standard.set(day, forKey: "librero.day")
    }
}

struct TodayPick: View {
    let book: ShelfBook
    let recommendation: String
    let save: () -> Void
    /// Hay más de uno que sugerir: si no, «Hoy no» no haría nada y no sale.
    let canSkip: Bool
    let prefer: () -> Void
    let skip: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            SectionHeader(title: "Para hoy") {
                TextAction(title: "Más como este", systemImage: "heart", action: prefer)
            }
            HStack(alignment: .center, spacing: Theme.Space.l) {
                FoldLink(value: book) {
                    ShelfCover(book: book)
                        .frame(width: Theme.Size.todayCover)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(PressableStyle())
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    FoldLink(value: book) {
                        VStack(alignment: .leading, spacing: Theme.Space.xs) {
                            WholeWordsText(book.title)
                                .font(.bookTitleShort)
                                .foregroundStyle(Theme.ink)
                                .lineLimit(Theme.Size.todayTitleLines)
                                .multilineTextAlignment(.leading)
                            Text(book.author)
                                .font(.subheadline)
                                .foregroundStyle(Theme.secondaryInk)
                                .lineLimit(Theme.Size.labelLines)
                            DotLine(parts: facts)
                                .font(.footnote)
                                .foregroundStyle(Theme.tertiaryInk)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .frame(minHeight: Theme.Size.todayCoverHeight, alignment: .center)
            }
            Text(recommendation)
                .lineLimit(nil)
                .font(.quote)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            AdaptiveStack(spacing: Theme.Space.s) {
                if book.bookID != nil {
                    PrimaryButton(title: "Para después", fillsWidth: true, action: save)
                        .accessibilityHint("Añade el libro al estante Para después")
                }
                if canSkip {
                    SecondaryButton(title: "Hoy no", action: skip)
                        .accessibilityHint("Muestra otro libro sin cambiar tus preferencias")
                }
            }
            .padding(.top, Theme.Space.s)
        }
        .id(book.id)
        .transition(reduceMotion ? .opacity : .asymmetric(insertion: .opacity.combined(with: .offset(x: Theme.Space.l)),
                                                                  removal: .opacity))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("explore.today")
    }

    /// «1963 · Inglés · Saga de la Fundación». Lo que no se sabe no sale.
    private var facts: [String] {
        let language = book.language.flatMap(BookLanguage.code(for:)).map(BookLanguage.label(for:))
        return [book.year.map(String.init), language, book.series].compactMap { $0 }
    }
}

/// La sugerencia pertenece al estante. Cambiar de pestaña no la borra ni inicia otro cálculo.
@MainActor @Observable
final class DailyExplore {
    private(set) var state = ExploreState()
    private(set) var canSkip = false
    @ObservationIgnored private var books: [ShelfBook] = []
    @ObservationIgnored private var postponed = ExploreSkips.ids(day: Discovery.day(Date()))
    @ObservationIgnored private var version: Int?
    @ObservationIgnored private var day = Discovery.day(Date())
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var coverWork: Task<Void, Never>?
    @ObservationIgnored private var currentCover: URL?
    @ObservationIgnored private var currentWork: Task<Void, Never>?

    private struct Memory: Codable {
        var seen: [String: Int] = [:]
        var tables: [String: Int] = [:]
        var preferred: [String] = []
    }
    private var memory = Memory()
    private(set) var preparing = false
    @ObservationIgnored private var key = ""
    @ObservationIgnored private var cached: Bookseller.Index?

    var favorites: [ShelfBook] {
        memory.preferred.compactMap { id in books.first { $0.id == id } }
    }

    var markdown: String {
        func line(_ book: ShelfBook) -> String { "- " + book.title + " — " + book.author }
        var lines = ["# Gabinete", "## Más como estos"] + favorites.map(line)
        lines += ["## Para después"] + books.filter(\.savedForLater).map(line)
        func date(_ day: Int) -> String {
            Date(timeIntervalSince1970: Double(day) * 86400).ISO8601Format(.iso8601.year().month().day())
        }
        lines.append("## Sugerencias recientes")
        for book in books {
            if let day = memory.seen[book.id] { lines.append(line(book) + " · " + date(day)) }
        }
        lines.append("## Mesas recientes")
        for name in memory.tables.keys.sorted() {
            if let day = memory.tables[name] { lines.append("- " + name + " · " + date(day)) }
        }
        return lines.joined(separator: "\n")
    }

    private func persist() {
        guard !LaunchOptions.frozen, !key.isEmpty else { return }
        UserDefaults.standard.set(try? JSONEncoder().encode(memory), forKey: key)
    }

    func seen(_ id: String) {
        guard memory.seen[id] != day else { return }
        memory.seen[id] = day
        persist()
    }

    func seenTable(_ title: String) {
        guard memory.tables[title] != day else { return }
        memory.tables[title] = day
        persist()
    }

    func prefer(_ id: String) {
        memory.preferred.removeAll { $0 == id }
        memory.preferred.insert(id, at: 0)
        memory.preferred = Array(memory.preferred.prefix(Bookseller.preferenceLimit))
        persist()
        if canSkip { skip() } else { rebuild() }
    }

    func removePreference(_ id: String) {
        memory.preferred.removeAll { $0 == id }
        persist()
        rebuild()
    }

    func forgetHistory() {
        memory.seen = [:]
        memory.tables = [:]
        persist()
        rebuild()
    }

    func prepare(_ shelf: [ShelfBook], version: Int, current: URL?, scope: String = "") {
        if key != "librero.memory." + scope {
            key = "librero.memory." + scope
            self.version = nil
            memory = Memory()
            if !LaunchOptions.frozen, let data = UserDefaults.standard.data(forKey: key),
               let saved = try? JSONDecoder().decode(Memory.self, from: data) { memory = saved }
            state = ExploreState()
        }
        if current != currentCover {
            currentCover = current
            currentWork?.cancel()
            currentWork = CoverImaging.prepare(current)
        }
        guard self.version != version else { return }
        self.version = version
        if books.count != shelf.count || zip(books, shelf).contains(where: {
            $0.id != $1.id || $0.title != $1.title || $0.discoverySummary != $1.discoverySummary
        }) { cached = nil }
        books = shelf
        syncDate()
        rebuild()
    }

    func refreshDay() {
        let today = Discovery.day(Date())
        guard today != day else { return }
        syncDate()
        rebuild()
    }

    private func syncDate() {
        let today = Discovery.day(Date())
        if day != today {
            day = today
            postponed = ExploreSkips.ids(day: day)
        }
    }

    func skip() {
        syncDate()
        guard let id = state.pick?.id else { return }
        postponed.insert(id)
        ExploreSkips.save(postponed, day: day)
        rebuild()
    }

    private func rebuild() {
        work?.cancel()
        coverWork?.cancel()
        preparing = !books.isEmpty
        guard !books.isEmpty else {
            state = ExploreState()
            canSkip = false
            return
        }
        memory.seen = memory.seen.filter { day - $0.value <= 30 }
        memory.tables = memory.tables.filter { day - $0.value <= 60 }
        let memory = memory, cached = cached
        let books = books, day = day, postponed = postponed
        let year = Calendar.current.component(.year, from: Date())
        work = Task { [weak self] in
            guard !Task.isCancelled else { return }
            let result = await OffMain.run(priority: .userInitiated) {
                let items = books.map(\.discoveryItem)
                let records = zip(books, items).map { book, item in
                    Bookseller.Record(item, genres: book.genres, saved: book.savedForLater,
                                      reading: book.state == .reading && book.progress > 0, recent: book.lastReadAt,
                                      summary: book.discoverySummary)
                }
                let index = cached ?? Bookseller.Index(records)
                let plan = Bookseller.plan(records, day: day, postponed: postponed, seen: memory.seen,
                                           shownTables: memory.tables, preferred: Set(memory.preferred), index: index)
                let shelves = Task.isCancelled || books.count < Theme.Size.shelfStripMinimumBooks ? [] :
                    Discovery.shelves(items, day: day, currentYear: year, excluding: plan.choices.first?.id)
                return (plan, shelves, index)
            }
            guard let self, !Task.isCancelled else { return }
            self.cached = result.2
            preparing = false
            let byID = Dictionary(books.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            let choice = result.0.choices.first
            let pick = choice.flatMap { byID[$0.id] }
            let tables = result.0.tables.map {
                ShelfStrip(title: $0.title, items: $0.ids.compactMap { byID[$0] }, showsTitles: true, question: $0.question)
            }
            let next = ExploreState(pick: pick, reason: choice?.reason ?? "", tables: tables, shelves: result.1.map {
                ShelfStrip(title: $0.title, items: $0.ids.compactMap { byID[$0] }, showsTitles: $0.showsTitles)
            })
            canSkip = result.0.choices.count > 1
            if state != next { state = next }
            coverWork = CoverImaging.prepare(pick?.coverImage)
        }
    }
}
