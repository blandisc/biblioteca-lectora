import LectoraCore
import SwiftUI

/// Los filtros de «Buscar libros»: idioma, formato, años y frase exacta. Valen para todas las fuentes: la que puede
/// filtrar por sí misma lo hace; en las demás, Gabinete quita lo que no cumple de lo que llega.
struct FindFiltersScreen: View {
    @Binding var filters: SearchFilters
    @State private var from = ""
    @State private var to = ""

    var body: some View {
        Form {
            Section {
                Picker("Idioma", selection: $filters.language) {
                    Text("Todos").tag(String?.none)
                    ForEach(BookLanguage.common, id: \.self) { Text(BookLanguage.label(for: $0)).tag(Optional($0)) }
                    Divider()
                    ForEach(BookLanguage.all.dropFirst(BookLanguage.common.count), id: \.self) { Text(BookLanguage.label(for: $0)).tag(Optional($0)) }
                }
                Picker("Formato", selection: $filters.format) {
                    Text("EPUB y PDF").tag(BookOffer.Format?.none)
                    Text("Solo EPUB").tag(Optional(BookOffer.Format.epub))
                    Text("Solo PDF").tag(Optional(BookOffer.Format.pdf))
                }
            } header: {
                CapsText(text: "Qué buscas").formEdge()
            }
            Section {
                FieldRow(title: "Desde", prompt: "Año", text: $from)
                FieldRow(title: "Hasta", prompt: "Año", text: $to)
                ToggleRow(title: "Frase exacta", detail: "Solo libros que traen las palabras tal cual, en ese orden.", isOn: $filters.exactPhrase)
            } header: {
                CapsText(text: "Afinar").formEdge()
            } footer: {
                Text("Para un autor, escribe su nombre o toca su nombre en un resultado. Un ISBN también funciona.").formEdge()
            }
            if filters != SearchFilters() {
                Section {
                    FormButton(systemImage: "arrow.counterclockwise") { filters = SearchFilters(); from = ""; to = "" } label: { Text("Quitar los filtros") }
                }
            }
        }
        .formScreen()
        .sheetTitle("Filtros")
        .onAppear {
            from = filters.yearFrom.map(String.init) ?? ""
            to = filters.yearTo.map(String.init) ?? ""
        }
        .onChange(of: from) { _, text in filters.yearFrom = Self.year(text) }
        .onChange(of: to) { _, text in filters.yearTo = Self.year(text) }
    }

    /// Un año de verdad (1 a 4 cifras); lo demás, sin límite.
    static func year(_ text: String) -> Int? {
        let digits = text.filter(\.isNumber)
        guard digits.count <= 4, let year = Int(digits), year > 0 else { return nil }
        return year
    }
}

extension SearchFilters.Order {
    var title: String { self == .relevance ? "Relevancia" : "Más recientes" }
    var icon: String { self == .relevance ? "text.magnifyingglass" : "calendar" }
}
