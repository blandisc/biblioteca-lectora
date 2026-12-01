import LectoraCore
import SwiftUI

/// Ir al diario (desde «Esta semana» en la Mesa).
struct DiaryRef: Hashable {}

/// Ir a una sesión pasada.
struct SessionRef: Hashable {
    let id: UUID
}

/// Diario de lectura: tu semana, tu mes y tu año. Sin metas ni rachas: lo que
/// leíste y cuánto sostuviste la atención, contado en palabras.
struct DiaryScreen: View {
    enum Part: String, CaseIterable, Identifiable {
        case week = "Semana"
        case month = "Mes"
        case year = "Año"
        var id: Self { self }
    }

    @EnvironmentObject private var model: AppModel
    @ObservedObject private var store = SessionStore.shared
    @State private var part: Part = Part(rawValue: LaunchOptions.part ?? "") ?? .week
    /// Cuántas semanas, meses o años hacia atrás.
    @State private var offset = 0
    @Environment(\.windowLayout) private var window

    private let calendar: Calendar = {
        var calendar = Calendar.current
        calendar.firstWeekday = 2
        return calendar
    }()

    private var all: ReadingPeriod { store.all }

    private var continueAction: (() -> Void)? {
        model.currentBook == nil ? nil : { model.continueReading() }
    }

    /// En dos partes (`Spread`): el periodo con su gráfica, y sus libros y sesiones. De pie, una bajo
    /// otra como siempre; acostado, lado a lado; con el Duo abierto, cada una en su página.
    var body: some View {
        Spread {
            ScreenHeading(title: "Diario")
            FilterBar(items: Part.allCases, selection: $part) { $0.rawValue }
                .padding(.top, Theme.Space.l)
            if store.sessions.isEmpty {
                EmptyState(title: "Tu diario empieza al leer",
                           message: "Cada vez que abres un libro, Gabinete anota la sesión: cuánto leíste, a qué ritmo y cuánto tiempo sostuviste la atención. No hay metas que cumplir ni rachas que perder. Todo se queda en tu Gabinete.",
                           actionTitle: model.currentBook.map { "Seguir leyendo \($0.title)" },
                           action: continueAction)
            } else {
                Group {
                    switch part {
                    case .week: week
                    case .month: month
                    case .year: year
                    }
                }
                .padding(.top, Theme.Space.l)
            }
        } trailing: {
            if !store.sessions.isEmpty {
                switch part {
                case .week: weekDetails
                case .month: monthDetails
                case .year: yearDetails
                }
            }
        }
        .pushedScreen()
        .onChange(of: part) { _, _ in offset = 0 }
    }

    // MARK: Semana

    private var weekInterval: DateInterval {
        let base = calendar.date(byAdding: .weekOfYear, value: -offset, to: Date()) ?? Date()
        return calendar.dateInterval(of: .weekOfYear, for: base) ?? DateInterval(start: base, duration: 0)
    }

    @ViewBuilder
    private var week: some View {
        let interval = weekInterval
        let period = all.between(interval.start, interval.end)
        let previous = all.between(interval.start.addingTimeInterval(-7 * 86_400), interval.start)
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            PeriodStepper(title: weekTitle(interval), canGoForward: offset > 0,
                          back: { offset += 1 }, forward: { offset -= 1 })
            PeriodTotal(period: period, days: calendar.dateComponents([.day], from: interval.start, to: interval.end).day ?? 7, calendar: calendar,
                        emptyTitle: offset == 0 ? "No leíste esta semana" : "No leíste esa semana")
            // Sin lectura, el título lo dice y no quedan siete rayitas vacías (ronda 5, A10).
            if !period.sessions.isEmpty {
                WeekBars(days: period.days(from: interval.start, to: interval.end, calendar: calendar))
                StageLegend { period.seconds(in: $0) }
            }
            if let line = comparison(period, previous) {
                Text(line).font(.subheadline).foregroundStyle(Theme.secondaryInk)
            }
        }
    }

    /// Los libros y las sesiones de la semana.
    @ViewBuilder
    private var weekDetails: some View {
        let interval = weekInterval
        let period = all.between(interval.start, interval.end)
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            booksSection(period)
            sessionsSection(period)
            recentSection(period)
        }
    }

    /// Un periodo sin lectura no deja la otra página en blanco: trae tus últimas sesiones (ronda 3, B8).
    @ViewBuilder
    private func recentSection(_ period: ReadingPeriod) -> some View {
        if period.sessions.isEmpty, !store.sessions.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader("Tus últimas sesiones")
                ForEach(store.sessions.suffix(Theme.Lists.detailSessions).reversed()) { session in
                    NavigationLink(value: SessionRef(id: session.id)) {
                        SessionRow(session: session, bookTitle: title(of: session.bookID))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// «23 – 29 de noviembre»; si cruza de mes, cada día con el suyo: «30 de noviembre – 6 de
    /// diciembre» (antes «30 – 6 de diciembre», ronda 3, B25); si cruza de año, también el año.
    private func weekTitle(_ interval: DateInterval) -> String {
        let end = interval.end.addingTimeInterval(-1)
        // Cada fecha va pegada («6 de diciembre» nunca se parte): el renglón solo se corta en la raya;
        // se partía «6 / de diciembre» con el «6» lejos de su mes (ronda 4, A27).
        func glued(_ text: String) -> String { text.replacingOccurrences(of: " ", with: "\u{00A0}") }
        let last = glued(end.es(.dateTime.day().month(.wide)))
        switch WeekSpan(start: interval.start, end: end, calendar: calendar) {
        case .sameMonth: return "\(interval.start.es(.dateTime.day()))\u{00A0}– \(last)"
        case .crossMonth: return "\(glued(interval.start.es(.dateTime.day().month(.wide)))) – \(last)"
        case .crossYear:
            return "\(glued(interval.start.es(.dateTime.day().month(.wide).year()))) – \(glued(end.es(.dateTime.day().month(.wide).year())))"
        }
    }

    /// «Leíste 23 min más que la semana pasada, y casi la mitad del tiempo fue inmersa».
    private func comparison(_ period: ReadingPeriod, _ previous: ReadingPeriod) -> String? {
        let difference = period.readingSeconds - previous.readingSeconds
        guard period.readingSeconds > 0, previous.readingSeconds > 0, abs(difference) >= 60 else { return nil }
        let direction = difference > 0 ? "más" : "menos"
        let share = period.immersedShare.percentText
        return "Leíste \(ReadingFormat.duration(abs(difference))) \(direction) que la semana pasada; el \(share) del tiempo fue inmersa."
    }

    // MARK: Mes

    private var monthInterval: DateInterval {
        let base = calendar.date(byAdding: .month, value: -offset, to: Date()) ?? Date()
        return calendar.dateInterval(of: .month, for: base) ?? DateInterval(start: base, duration: 0)
    }

    @ViewBuilder
    private var month: some View {
        let interval = monthInterval
        let period = all.between(interval.start, interval.end)
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            // «noviembre de 2026», en minúscula como se escribe en español (antes «Noviembre De 2026»).
            PeriodStepper(title: interval.start.es(.dateTime.month(.wide).year()),
                          canGoForward: offset > 0, back: { offset += 1 }, forward: { offset -= 1 })
            PeriodTotal(period: period, days: calendar.range(of: .day, in: .month, for: interval.start)?.count ?? 30, calendar: calendar,
                        emptyTitle: offset == 0 ? "No leíste este mes" : "No leíste ese mes")
            // En una ventana baja el calendario va en la otra columna, entero: abajo del total quedaba
            // cortado a la mitad (ronda 3, A52). Abierto de pie, en la mitad de abajo: arriba solo se veía
            // su primera fila, en la orilla del pliegue (ronda 8, B5).
            if !calendarApart { calendarView(period, interval) }
        }
    }

    /// El calendario del mes en la otra parte del pliego, entero: en una ventana baja (la otra columna) y
    /// con el pliegue de lado a lado (la mitad de abajo).
    private var calendarApart: Bool { window.isShort || window.fold?.axis == .horizontal }

    private func calendarView(_ period: ReadingPeriod, _ interval: DateInterval) -> some View {
        MonthCalendar(days: period.days(from: interval.start, to: interval.end, calendar: calendar))
    }

    /// Lo más largo y lo terminado del mes.
    @ViewBuilder
    private var monthDetails: some View {
        let interval = monthInterval
        let period = all.between(interval.start, interval.end)
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            if calendarApart { calendarView(period, interval) }
            let longest = period.sessions.sorted { $0.readingSeconds > $1.readingSeconds }.prefix(Theme.Lists.longestSessions)
            if !longest.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    SectionHeader("Lo más largo")
                    ForEach(Array(longest)) { session in
                        NavigationLink(value: SessionRef(id: session.id)) {
                            SessionRow(session: session, bookTitle: title(of: session.bookID))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            finishedSection(period)
            recentSection(period)
        }
    }

    // MARK: Año

    private var yearBase: Date { calendar.date(byAdding: .year, value: -offset, to: Date()) ?? Date() }

    private var yearInterval: DateInterval {
        calendar.dateInterval(of: .year, for: yearBase) ?? DateInterval(start: yearBase, duration: 0)
    }

    @ViewBuilder
    private var year: some View {
        let base = yearBase
        let interval = yearInterval
        let period = all.between(interval.start, interval.end)
        let months = all.months(ofYearContaining: base, calendar: calendar)
        let current = offset == 0 ? calendar.component(.month, from: Date()) - 1 : -1
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            PeriodStepper(title: ReadingFormat.roman(calendar.component(.year, from: base)), roman: true,
                          canGoForward: offset > 0, back: { offset += 1 }, forward: { offset -= 1 })
            StatTrio(items: [
                .init(value: ReadingFormat.duration(period.readingSeconds), label: "leyendo"),
                .init(value: "\(finished(period).count)", label: "libros terminados"),
                .init(value: ReadingFormat.words(period.words), label: "palabras"),
            ])
            YearBars(months: months, current: current)
        }
    }

    /// Tu atención y lo terminado del año.
    @ViewBuilder
    private var yearDetails: some View {
        let interval = yearInterval
        let period = all.between(interval.start, interval.end)
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            attention(period, interval: interval)
            finishedSection(period)
        }
    }

    /// «Tu atención»: tiempo inmersa este año frente al primer mes con lecturas.
    private func attention(_ period: ReadingPeriod, interval: DateInterval) -> some View {
        let first = period.sessions.first.map { calendar.dateInterval(of: .month, for: $0.start) } ?? nil
        let firstShare = first.map { all.between($0.start, $0.end).immersedShare }
        let typical = period.sessions.map(\.readingSeconds).sorted()
        return VStack(alignment: .leading, spacing: Theme.Space.s) {
            SectionHeader("Tu atención")
            FactRow(label: "Tiempo inmersa", value: shareLine(period.immersedShare, since: firstShare, month: first?.start))
            if !typical.isEmpty {
                FactRow(label: "Sesión típica", value: ReadingFormat.duration(typical[typical.count / 2]))
            }
            if let wpm = period.wordsPerMinute {
                FactRow(label: "Ritmo", value: "\(wpm) palabras/min")
            }
        }
    }

    private func shareLine(_ share: Double, since first: Double?, month: Date?) -> String {
        let now = share.percentText
        guard let first, let month, abs(first - share) >= 0.02 else { return now }
        return "\(now) · en \(month.es(.dateTime.month(.wide))) \(first.percentText)"
    }

    // MARK: Secciones

    @ViewBuilder
    private func booksSection(_ period: ReadingPeriod) -> some View {
        let books = period.books()
        if !books.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader("Libros")
                ForEach(books, id: \.bookID) { entry in
                    if let book = model.shelfBook(id: entry.bookID.uuidString) {
                        NavigationLink(value: book) {
                            BookRow(book: book, detail: "\(entry.sessions.counted("sesión", "sesiones")) · de \(entry.from.percentText) a \(entry.to.percentText)") {
                                Text(ReadingFormat.duration(entry.seconds)).monospacedDigit()
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func sessionsSection(_ period: ReadingPeriod) -> some View {
        if !period.sessions.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader("Sesiones")
                ForEach(period.sessions.reversed()) { session in
                    NavigationLink(value: SessionRef(id: session.id)) {
                        SessionRow(session: session, bookTitle: title(of: session.bookID))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// Libros que terminaste en el periodo (una sesión llegó al final).
    private func finished(_ period: ReadingPeriod) -> [ShelfBook] {
        let ids = Set(period.sessions.filter { $0.toFraction >= 0.99 }.map(\.bookID))
        return ids.compactMap { model.shelfBook(id: $0.uuidString) }
    }

    @ViewBuilder
    private func finishedSection(_ period: ReadingPeriod) -> some View {
        let books = finished(period)
        if !books.isEmpty {
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                SectionHeader("Terminados")
                CoverGrid {
                    ForEach(books) { book in
                        NavigationLink(value: book) { CoverCell(book: book) }.buttonStyle(PressableStyle())
                    }
                }
            }
        }
    }

    private func title(of id: UUID) -> String? {
        model.shelfBook(id: id.uuidString)?.title
    }
}

/// «‹ 10 – 16 de noviembre ›»: el periodo y sus flechas.
private struct PeriodStepper: View {
    let title: String
    var roman = false
    let canGoForward: Bool
    let back: () -> Void
    let forward: () -> Void

    var body: some View {
        HStack {
            // Las flechas en el margen, como el texto: centradas en su área de toque quedaban metidas 10 pt
            // (ronda 7, A37). Se tocan igual en 44.
            Button(action: back) {
                Image(systemName: "chevron.left").frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget, alignment: .leading)
            }
                .accessibilityLabel("Periodo anterior")
            Spacer()
            if roman { CapsText(text: title) } else { Text(title).font(.subheadline).foregroundStyle(Theme.secondaryInk) }
            Spacer()
            Button(action: forward) {
                Image(systemName: "chevron.right").frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget, alignment: .trailing)
            }
                .disabled(!canGoForward)
                .accessibilityLabel("Periodo siguiente")
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.secondaryInk)
    }
}

/// «2 h 33 min» y «38 mil palabras · 6 sesiones · 5 días de 7» («1 día de 7», nunca «1 de 7 días»).
private struct PeriodTotal: View {
    let period: ReadingPeriod
    let days: Int
    let calendar: Calendar

    /// Qué dice si en el periodo no leíste: «No leíste esta semana», «No leíste ese mes».
    let emptyTitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xxs) {
            if period.sessions.isEmpty {
                // Un periodo sin lectura lo dice en palabras: «0 min» y «0 palabras · 0 sesiones» solos
                // parecían un error (ronda 3, B8).
                Text(emptyTitle)
                    .screenTitleFont()
                Text("Lo que leas aparece aquí, con su tiempo y sus palabras.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryInk)
            } else {
                Text(ReadingFormat.duration(period.readingSeconds))
                    .screenTitleFont()
                // Con `DotLine`: en una columna angosta el «·» quedaba colgando al final (ronda 3, A7).
                DotLine(parts: [period.words.counted("palabra", "palabras", shown: ReadingFormat.words(period.words)),
                                period.sessions.count.counted("sesión", "sesiones"),
                                "\(period.days(calendar: calendar).counted("día", "días")) de \(days)"])
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryInk)
            }
        }
    }
}

/// Una sesión pasada: sus números, sus etapas y lo que subrayaste en ella.
struct SessionScreen: View {
    let ref: SessionRef
    @Environment(\.foldDepth) private var depth
    @EnvironmentObject private var model: AppModel
    @ObservedObject private var store = SessionStore.shared
    @State private var notice: String?
    @State private var writing: NoteRef?

    private var session: ReadingSession? { store.sessions.first { $0.id == ref.id } }

    var body: some View {
        ScrollView {
            if let session {
                let book = model.shelfBook(id: session.bookID.uuidString)
                let highlights = model.annotations.annotations(forBook: session.bookID)
                    .filter { $0.createdAt >= session.start && $0.createdAt <= session.end }
                VStack(alignment: .leading, spacing: Theme.Space.xl) {
                    if let book {
                        NavigationLink(value: book) {
                            BookRow(book: book, detail: session.start.es(.dateTime.weekday(.wide).day().month(.wide).hour().minute()))
                        }
                        .buttonStyle(.plain)
                    }
                    SessionDetail(session: session, bookTitle: book?.title ?? "", fraction: session.toFraction) {
                        do { writing = try SessionNote.open(session, bookTitle: book?.title ?? MetadataCleaner.untitled) } catch {
                            notice = error.localizedDescription
                        }
                    }
                    if !highlights.isEmpty {
                        VStack(alignment: .leading, spacing: Theme.Space.l) {
                            SectionHeader("Subrayaste")
                            ForEach(highlights) { QuoteBlock(text: $0.quote, note: $0.note) }
                        }
                    }
                }
                .screenContent()
                .toolbar {
                    ScreenAction {
                        ShareSessionButton(card: ShareCard(session: session, title: book?.title ?? "", author: book?.author ?? "",
                                                           quote: highlights.first?.quote))
                    }
                }
            } else {
                EmptyState(title: "No encontré la sesión", message: "Puede que aún no llegue de tu otro dispositivo.")
                    .screenContent()
            }
        }
        .pushedScreen()
        .navigationDestination(item: $writing) { NoteScreen(ref: $0).environment(\.foldDepth, depth + 1) }
        // Al volver de la nota se olvida lo que llevabas en ella (ronda 4, C11).
        .onChange(of: writing?.token) { old, _ in
            if let old { NotesStore.shared.closeNote(old) }
        }
        .sessionNoteError($notice)
    }
}
