import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

// MARK: - Diario de lectura

extension ReadingDay {
    /// Una sola escala para el color del día y la leyenda, en minutos.
    static let thresholds: [(stage: ReadingStage, minutes: Int)] = [
        (.skimming, 1), (.light, Theme.Reader.longSessionMinutes), (.active, 40), (.immersed, 55)
    ]

    var level: ReadingStage? {
        Self.thresholds.last { seconds >= Double($0.minutes * 60) }?.stage
    }
}

/// Una barra por día (lunes a domingo), partida en etapas; hoy, en tinta.
struct WeekBars: View {
    let days: [ReadingDay]
    var today = Date()

    private var most: TimeInterval { days.chartMost }

    var body: some View {
        bars
            #if os(macOS)
            .frame(maxWidth: Theme.Mac.weekChartWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            #endif
    }

    private var bars: some View {
        VStack(spacing: Theme.Space.s) {
            HStack(alignment: .bottom, spacing: Theme.Space.s) {
                ForEach(days) { day in
                    VStack(spacing: 0) {
                        if day.seconds < 60 {
                            Rectangle().fill(Theme.track).frame(height: Theme.Size.progress)
                        } else {
                            ForEach(day.stageShares(most: most), id: \.stage) { part in
                                Rectangle()
                                    .fill(Theme.stage(part.stage))
                                    .frame(height: Theme.Size.weekChart * part.share)
                            }
                        }
                    }
                    .frame(width: Theme.Size.weekBar, height: Theme.Size.weekChart, alignment: .bottom)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.cover))
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: Theme.Size.weekChart, alignment: .bottom)
            .clipped()
            .overlay(alignment: .bottom) { Hairline() }
            HStack(spacing: Theme.Space.s) {
                ForEach(days) { day in
                    let isToday = Calendar.current.isDate(day.date, inSameDayAs: today)
                    Text(day.date.es(.dateTime.weekday(.narrow)).uppercased())
                        .font(isToday ? .captionStrong : .caption)
                        .foregroundStyle(isToday ? Theme.ink : Theme.tertiaryInk)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(days.map { "\($0.date.es(.dateTime.weekday(.wide))): \(ReadingFormat.duration($0.seconds))" }.joined(separator: ", "))
    }
}

/// El mes como calendario: cada día, un círculo más oscuro cuanto más leíste; hoy con anillo.
struct MonthCalendar: View {
    let days: [ReadingDay]
    var today = Date()

    @State private var selected: Date?
    private var selection: ReadingDay? { days.first { $0.date == selected } }

    /// Los huecos, los días y el renglón de arriba, cada uno con su identidad (`MonthGrid`).
    private var grid: MonthGrid { MonthGrid(days: days.map(\.date)) }

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
        let grid = self.grid
        VStack(spacing: Theme.Space.s) {
            // L M M J V S D, del lunes al domingo, como el renglón de la semana. En su propia
            // rejilla: en la de los días, el domingo 1 tenía la misma identidad que el día 1 y lo borraba.
            LazyVGrid(columns: columns, spacing: Theme.Space.s) {
                ForEach(grid.weekdays, id: \.self) { day in
                    Text(Calendar.current.component(.weekday, from: day) == 4 ? "X" : day.es(.dateTime.weekday(.narrow)).uppercased())
                        .font(.captionStrong)
                        .foregroundStyle(Theme.secondaryInk)
                        .accessibilityHidden(true)
                }
            }
            Hairline()
            LazyVGrid(columns: columns, spacing: 0) {
                ForEach(grid.cells) { cell in
                    switch cell {
                    case .blank: Color.clear.frame(height: Theme.Size.tapTarget)
                    case .day(let index): dayCell(days[index])
                    }
                }
            }
            if days.contains(where: { $0.level != nil }) { Hairline() }
            if let day = selection {
                AdaptiveStack(spacing: Theme.Space.s) {
                    Text(day.date.es(.dateTime.day().month(.wide)))
                        .font(.subheadlineMedium)
                    Spacer()
                    DotLine(parts: [ReadingFormat.duration(day.seconds),
                                    day.period.sessions.count.counted("sesión", "sesiones")])
                        .font(.subheadlineMedium)
                        .foregroundStyle(Theme.ink)
                }
                .padding(.horizontal, Theme.Space.s)
                .accessibilityElement(children: .combine)
            } else if days.contains(where: { $0.level != nil }) {
                AdaptiveStack(spacing: Theme.Space.s) {
                    Text("Minutos")
                    HStack(spacing: Theme.Space.l) {
                        ForEach(ReadingDay.thresholds, id: \.stage) { step in
                            HStack(spacing: Theme.Space.xs) {
                                Circle().fill(Theme.stage(step.stage))
                                    .frame(width: Theme.Size.legendSwatch, height: Theme.Size.legendSwatch)
                                Text("\(step.minutes)+")
                            }
                        }
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Scale.labelMin)
                }
                .font(.footnoteMedium)
                .foregroundStyle(Theme.secondaryInk)
                .padding(.horizontal, Theme.Space.s)
                .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, Theme.Space.s)
        .padding(.vertical, Theme.Space.l)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.tile))
        .onChange(of: days.first?.date) { _, _ in selected = nil }
    }

    private func dayCell(_ day: ReadingDay) -> some View {
        let future = day.date > today
        let isToday = Calendar.current.isDate(day.date, inSameDayAs: today)
        let chosen = selected == day.date
        let hasReading = day.level != nil
        let label = Text(day.date.es(.dateTime.day()))
                .font(hasReading || isToday ? .subheadlineStrong : .subheadline)
                .lineLimit(1)
                .minimumScaleFactor(Theme.Scale.labelMin)
                .monospacedDigit()
                .foregroundStyle(future ? Theme.tertiaryInk : (day.level == .active || day.level == .immersed ? Theme.onInk : Theme.ink))
                .frame(maxWidth: Theme.Size.dayCell, minHeight: Theme.Size.dayCell)
                .background {
                    Circle().fill(day.level.map(Theme.stage) ?? Color.clear)
                        .padding(chosen ? Theme.Space.xs : 0)
                }
                .overlay {
                    if chosen || isToday {
                        Circle().strokeBorder(chosen ? Theme.ink : Theme.secondaryInk, lineWidth: Theme.Size.selection)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: Theme.Size.tapTarget)
                .contentShape(Rectangle())
        return Group {
            if hasReading {
                Button { selected = chosen ? nil : day.date } label: { label }
                    .buttonStyle(.plain)
            } else {
                label
            }
        }
        .accessibilityLabel("\(isToday ? "Hoy, " : "")\(day.date.es(.dateTime.day().month(.wide))): \(ReadingFormat.duration(day.seconds))")
        .accessibilityAddTraits(chosen ? .isSelected : [])
        .accessibilityIdentifier("diario-dia-\(Calendar.current.component(.day, from: day.date))")
    }
}

/// El año: una barra por mes; el actual, en verde hoja.
struct YearBars: View {
    let months: [TimeInterval]
    var current: Int

    private static let initials = ["E", "F", "M", "A", "M", "J", "J", "A", "S", "O", "N", "D"]

    var body: some View {
        let most = max(months.max() ?? 0, 1)
        VStack(spacing: Theme.Space.s) {
            HStack(alignment: .bottom, spacing: Theme.Space.s) {
                ForEach(Array(months.enumerated()), id: \.offset) { index, seconds in
                    Rectangle()
                        .fill(index == current ? Theme.accent : (seconds > 0 ? Theme.stage(.light) : Theme.track))
                        .frame(height: seconds > 0 ? Theme.Size.yearChart * seconds / most : Theme.Size.progress)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.cover))
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: Theme.Size.yearChart, alignment: .bottom)
            .overlay(alignment: .bottom) { Hairline() }
            HStack(spacing: Theme.Space.s) {
                ForEach(Array(Self.initials.enumerated()), id: \.offset) { index, letter in
                    Text(letter)
                        .font(index == current ? .captionStrong : .caption)
                        .foregroundStyle(index == current ? Theme.ink : Theme.tertiaryInk)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tiempo leyendo por mes")
    }
}

/// Un texto con tope de renglones que, si no cabe, termina en «…» después de una palabra entera:
/// «Don Quijote de la…», nunca «Don Quijote de la Manc…» (regla 9, ronda 1 del Duo). Prueba el
/// texto entero y luego quitándole palabras del final (`WordTailLayout`, búsqueda binaria); si ni la
/// primera palabra cabe, el corte de siempre.
struct WordTailText: View {
    let text: AttributedString
    let lines: Int

    init(_ text: String, lines: Int = 1) { self.init(AttributedString(text), lines: lines) }

    init(_ text: AttributedString, lines: Int = 1) {
        self.text = text
        self.lines = max(1, lines)
    }

    var body: some View {
        WordTailLayout {
            // El tope: el alto de `lines` renglones en esta letra.
            Text(Array(repeating: "X", count: lines).joined(separator: "\n")).lineLimit(nil)
            ForEach(Array(Self.candidates(text).enumerated()), id: \.offset) { Text($0.element).lineLimit(nil) }
            Text(text).lineLimit(lines).truncationMode(.tail)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(text))
    }

    /// El texto entero y luego cada vez con una palabra menos, terminado en «…» (sin la coma ni el
    /// punto que quedaban antes de él).
    static func candidates(_ text: AttributedString) -> [AttributedString] {
        var result = [text]
        let characters = text.characters
        var ends: [AttributedString.Index] = []
        var index = characters.startIndex
        var inWord = false
        while index < characters.endIndex {
            let space = characters[index].isWhitespace
            if space, inWord { ends.append(index) }
            inWord = !space
            index = characters.index(after: index)
        }
        for end in ends.reversed() {
            var cut = AttributedString(text[characters.startIndex..<end])
            while let last = cut.characters.last, ",;:·—–-".contains(last) {
                cut.characters.removeLast()
            }
            cut.append(AttributedString("…"))
            result.append(cut)
        }
        return result
    }
}

/// Acomoda `WordTailText`: el primer hijo da el alto tope, los de en medio son los candidatos (del
/// más largo al más corto) y el último, el corte de siempre. Solo se dibuja el que cabe.
private struct WordTailLayout: Layout {
    private func chosen(_ width: CGFloat?, _ subviews: Subviews) -> Int {
        guard subviews.count > 2 else { return subviews.count - 1 }
        let proposal = ProposedViewSize(width: width, height: nil)
        let limit = subviews[0].sizeThatFits(proposal).height + 1
        // Menos palabras siempre cabe mejor: la primera que cabe, por búsqueda binaria.
        var low = 1, high = subviews.count - 2, best = subviews.count - 1
        while low <= high {
            let middle = (low + high) / 2
            if subviews[middle].sizeThatFits(proposal).height <= limit {
                best = middle
                high = middle - 1
            } else {
                low = middle + 1
            }
        }
        return best
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let pick = chosen(proposal.width, subviews)
        return subviews[pick].sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let pick = chosen(bounds.width, subviews)
        for (index, subview) in subviews.enumerated() {
            if index == pick {
                subview.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: nil))
            } else {
                // Fuera de la ventana: no se ven ni se leen (la etiqueta es la del texto entero).
                subview.place(at: CGPoint(x: -Theme.Size.offstage, y: -Theme.Size.offstage), proposal: .zero)
            }
        }
    }

    /// El primer y el último renglón son los del texto que se ve. Sin esto la fila alineada por renglón
    /// (`SearchResultRow`, `.firstTextBaseline`) tomaba el de una copia escondida fuera de la ventana y
    /// el pasaje se dibujaba lejos: los resultados de buscar en el libro salían en blanco (ronda 4, A26).
    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize,
                           subviews: Subviews, cache: inout ()) -> CGFloat? {
        guard !subviews.isEmpty else { return nil }
        let pick = chosen(bounds.width, subviews)
        return bounds.minY + subviews[pick].dimensions(in: ProposedViewSize(width: bounds.width, height: nil))[guide]
    }
}

/// Una sesión en una lista: cuándo, palabras y avance, y su duración.
struct SessionRow: View {
    let session: ReadingSession
    /// El libro, si la lista mezcla libros.
    var bookTitle: String? = nil

    var body: some View {
        HStack(alignment: .center, spacing: Theme.Space.l) {
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                let when = session.start.es(.dateTime.weekday(.abbreviated).day().hour().minute())
                if let bookTitle {
                    // Cuándo, chico y en un renglón arriba, y el libro abajo: lado a lado, en una columna
                    // angosta la fecha se partía en dos y el «·» quedaba pegado al título (ronda 3, A8).
                    Text(when)
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryInk)
                    WordTailText(bookTitle.isolated)
                        .font(.rowTitle)
                        .foregroundStyle(Theme.ink)
                } else {
                    Text(when)
                        .font(.subheadline)
                        .foregroundStyle(Theme.ink)
                }
                DotLine(parts: [session.words.counted("palabra", "palabras", shown: ReadingFormat.words(session.words)),
                                "\(session.fromFraction.percentNumber) → \(session.toFraction.percentText)"])
                    .font(.footnote)
                    .foregroundStyle(Theme.tertiaryInk)
            }
            Spacer(minLength: 0)
            Text(ReadingFormat.duration(session.readingSeconds))
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(Theme.secondaryInk)
        }
        .padding(.vertical, Theme.Space.rowY)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { Hairline() }
    }
}

/// Tarjeta para compartir una sesión: verde fichero, la marca, el libro, una cita opcional,
/// las etapas y los números. Se manda como imagen.
struct ShareCard: View {
    let session: ReadingSession
    let title: String
    let author: String
    var quote: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("GABINETE")
                .font(.sectionLabel)
                .spaced(Theme.Tracking.sectionLabel, "GABINETE")
                .dynamicTypeSize(...Theme.Letter.brandLargest)
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                Text(title).font(.rowTitleMedium)
                Text(author).font(.footnote).opacity(Theme.Emphasis.secondary)
            }
            .padding(.top, Theme.Space.xl)
            if let quote {
                Text("«\(quote.isolated)»")
                    .font(.quote)
                    .lineLimit(Theme.Size.shareQuoteLines)
                    .padding(.top, Theme.Space.l)
            }
            Spacer(minLength: Theme.Space.l)
            StageBar(segments: session.segments)
            HStack(alignment: .firstTextBaseline) {
                cardNumber(ReadingFormat.duration(session.readingSeconds), "")
                Spacer()
                cardNumber(ReadingFormat.words(session.words), "palabras")
                Spacer()
                cardNumber(ReadingFormat.duration(session.longestStreak), "seguidos")
            }
            .padding(.top, Theme.Space.l)
        }
        .foregroundStyle(Theme.onAccent)
        .padding(Theme.Space.xl)
        .frame(width: Theme.Size.shareCard.width, height: Theme.Size.shareCard.height, alignment: .topLeading)
        .background(Theme.accent, in: RoundedRectangle(cornerRadius: Theme.Radius.tile))
    }

    private func cardNumber(_ value: String, _ label: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.xs) {
            Text(value).font(.rowTitleMedium).monospacedDigit()
            if !label.isEmpty { Text(label).font(.caption).opacity(Theme.Emphasis.secondary) }
        }
    }

    /// La tarjeta como imagen, para compartirla.
    @MainActor
    func image(scale: CGFloat = Theme.Size.shareScale) -> Image? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = scale
        #if os(iOS)
        return renderer.uiImage.map(Image.init(uiImage:))
        #else
        return renderer.nsImage.map(Image.init(nsImage:))
        #endif
    }
}

/// Compartir una sesión como imagen.
struct ShareSessionButton: View {
    let card: ShareCard

    var body: some View {
        if let image = card.image() {
            ShareLink(item: image, preview: SharePreview("Sesión de lectura", image: image)) {
                Image(systemName: "square.and.arrow.up")
            }
            .accessibilityLabel("Compartir la sesión")
        }
    }
}
