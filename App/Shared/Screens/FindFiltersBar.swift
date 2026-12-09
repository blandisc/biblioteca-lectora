import LectoraCore
import SwiftUI

/// Los filtros de «Internet», en la misma pantalla y en un renglón: idioma, formato, años y orden, cada uno con lo
/// que tiene puesto a la vista (sin abrir otra pantalla para saberlo). Lo que está puesto va en tinta; lo de fábrica,
/// en gris. «Frase exacta» y «Quitar los filtros» van en el último menú. Valen para todas las fuentes: la que puede
/// filtrar por sí misma lo hace; en las demás, Gabinete quita lo que no cumple de lo que llega.
struct FindFiltersBar: View {
    @Binding var filters: SearchFilters
    @State private var choosingYears = false
    @State private var from = ""
    @State private var to = ""

    var body: some View {
        // En renglones que se acomodan: ninguno se corta en la orilla.
        FlowRow {
            language
            format
            years
            order
            more
        }
        .dynamicTypeSize(...Theme.Letter.headerLargest)
        .sidePanel(isPresented: $choosingYears, typing: true) { yearsCard }
    }

    // MARK: Menús

    private var language: some View {
        Menu {
            Picker("Idioma", selection: $filters.language) {
                Text("Todos los idiomas").tag(String?.none)
                ForEach(BookLanguage.common, id: \.self) { Text(BookLanguage.label(for: $0)).tag(Optional($0)) }
            }
            Menu("Otros idiomas") {
                Picker("Otros idiomas", selection: $filters.language) {
                    ForEach(BookLanguage.all.dropFirst(BookLanguage.common.count), id: \.self) {
                        Text(BookLanguage.label(for: $0)).tag(Optional($0))
                    }
                }
            }
        } label: {
            MenuValueLabel(text: filters.language.map(BookLanguage.label(for:)) ?? "Todos los idiomas", systemImage: "character.bubble", active: filters.language != nil)
        }
        .accessibilityLabel("Idioma")
    }

    private var format: some View {
        Menu {
            Picker("Formato", selection: $filters.format) {
                Text("EPUB y PDF").tag(BookOffer.Format?.none)
                Text("Solo EPUB").tag(Optional(BookOffer.Format.epub))
                Text("Solo PDF").tag(Optional(BookOffer.Format.pdf))
            }
        } label: {
            MenuValueLabel(text: filters.format.map { "Solo \($0.label)" } ?? "EPUB y PDF", systemImage: "doc.text", active: filters.format != nil)
        }
        .accessibilityLabel("Formato")
    }

    private var years: some View {
        Menu {
            ForEach(YearRange.presets) { range in
                Button { filters.yearFrom = range.from; filters.yearTo = range.to } label: {
                    if range.matches(filters) { Label(range.title, systemImage: "checkmark") } else { Text(range.title) }
                }
            }
            Divider()
            Button("Elegir años…", systemImage: "calendar") {
                from = filters.yearFrom.map(String.init) ?? ""
                to = filters.yearTo.map(String.init) ?? ""
                choosingYears = true
            }
        } label: {
            MenuValueLabel(text: YearRange.title(from: filters.yearFrom, to: filters.yearTo), systemImage: "calendar",
                            active: filters.yearFrom != nil || filters.yearTo != nil)
        }
        .accessibilityLabel("Años")
    }

    private var order: some View {
        Menu {
            Picker("Orden", selection: $filters.order) {
                ForEach(SearchFilters.Order.allCases, id: \.self) { Label($0.title, systemImage: $0.icon).tag($0) }
            }
        } label: {
            MenuValueLabel(text: filters.order.title, systemImage: "arrow.up.arrow.down", active: filters.order != SearchFilters().order)
        }
        .accessibilityLabel("Orden")
    }

    private var more: some View {
        Menu {
            Toggle("Frase exacta", isOn: $filters.exactPhrase)
            if filters != SearchFilters() {
                Divider()
                Button("Quitar los filtros", systemImage: "arrow.counterclockwise") { filters = SearchFilters() }
            }
        } label: {
            Image(systemName: filters.exactPhrase ? "ellipsis.circle.fill" : "ellipsis.circle")
                .font(.subheadlineMedium)
                .foregroundStyle(filters.exactPhrase ? Theme.ink : Theme.secondaryInk)
                .frame(minWidth: Theme.Size.tapTarget, minHeight: Theme.Size.tapTarget)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(filters.exactPhrase ? "Más filtros, frase exacta puesta" : "Más filtros")
    }

    // MARK: Años a mano

    private var yearsCard: some View {
        BottomCard(title: "Elegir años", message: "Deja uno vacío para no poner límite de ese lado.",
                   leave: "Dejar los años como estaban", confirm: "Usar estos años", confirmDisabled: !yearsValid) {
            HStack(spacing: Theme.Space.s) {
                CardField(prompt: "Desde", text: $from, numeric: true)
                CardField(prompt: "Hasta", text: $to, autofocus: false, numeric: true)
            }
        } onLeave: {
            choosingYears = false
        } onConfirm: {
            filters.yearFrom = Self.year(from)
            filters.yearTo = Self.year(to)
            choosingYears = false
        }
    }

    private var yearsValid: Bool {
        guard let low = Self.year(from), let high = Self.year(to) else { return true }
        return low <= high
    }

    /// Un año de verdad (1 a 4 cifras); lo demás, sin límite.
    static func year(_ text: String) -> Int? {
        let digits = text.filter(\.isNumber)
        guard digits.count <= 4, let year = Int(digits), year > 0 else { return nil }
        return year
    }
}

/// Los años de un toque: los que más se piden.
private struct YearRange: Identifiable {
    let title: String
    let from: Int?
    let to: Int?
    var id: String { title }

    func matches(_ filters: SearchFilters) -> Bool { filters.yearFrom == from && filters.yearTo == to }

    static var presets: [YearRange] {
        let now = Calendar.current.component(.year, from: Date())
        return [
            YearRange(title: "Cualquier año", from: nil, to: nil),
            YearRange(title: "Antes de 1900", from: nil, to: 1899),
            YearRange(title: "Siglo XX", from: 1900, to: 1999),
            YearRange(title: "Desde 2000", from: 2000, to: nil),
            YearRange(title: "Últimos 10 años", from: now - 10, to: nil),
        ]
    }

    /// «Cualquier año», «Desde 2000», «Hasta 1899», «1950–1980».
    static func title(from: Int?, to: Int?) -> String {
        if let preset = presets.first(where: { $0.from == from && $0.to == to }) { return preset.title }
        switch (from, to) {
        case let (low?, high?): return low == high ? String(low) : "\(low)–\(high)"
        case let (low?, nil): return "Desde \(low)"
        case let (nil, high?): return "Hasta \(high)"
        default: return "Cualquier año"
        }
    }
}

extension SearchFilters.Order {
    var title: String { self == .relevance ? "Relevancia" : "Más recientes" }
    var icon: String { self == .relevance ? "text.magnifyingglass" : "calendar" }
}
