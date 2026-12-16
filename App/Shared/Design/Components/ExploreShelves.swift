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
    let skip: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            SectionHeader("Para hoy")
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

    func prepare(_ shelf: [ShelfBook], version: Int, current: URL?) {
        if current != currentCover {
            currentCover = current
            currentWork?.cancel()
            currentWork = CoverImaging.prepare(current)
        }
        guard self.version != version else { return }
        self.version = version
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
        guard !books.isEmpty else {
            state = ExploreState()
            canSkip = false
            return
        }
        let books = books, day = day, postponed = postponed
        let year = Calendar.current.component(.year, from: Date())
        work = Task { [weak self] in
            guard !Task.isCancelled else { return }
            let result = await OffMain.run(priority: .userInitiated) {
                let items = books.map(\.discoveryItem)
                let records = zip(books, items).map { book, item in
                    Bookseller.Record(item, genres: book.genres, saved: book.savedForLater,
                                      reading: book.state == .reading && book.progress > 0, recent: book.lastReadAt)
                }
                let plan = Bookseller.plan(records, day: day, postponed: postponed)
                let shelves = Task.isCancelled || books.count < Theme.Size.shelfStripMinimumBooks ? [] :
                    Discovery.shelves(items, day: day, currentYear: year, excluding: plan.choices.first?.id)
                return (plan, shelves)
            }
            guard let self, !Task.isCancelled else { return }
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
