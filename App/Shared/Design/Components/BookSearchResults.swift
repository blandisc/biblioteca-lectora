import LectoraCore
import SwiftUI

/// Lo que se encuentra al buscar en el libro: cuánto lleva, los resultados juntos por capítulo con «Aquí vas», el
/// aviso si no aparece y las búsquedas recientes. Una sola pieza para la hoja de herramientas y para la media
/// tarjeta que sube en lugar del pie (BU-A, 9 dic 2026). `onPick` dice qué pasa al tocar un resultado: la hoja se
/// cierra; la tarjeta se queda y marca cuál estás viendo (`marksCurrent`).
struct BookSearchResults: View {
    @ObservedObject var controller: ReaderController
    let bookID: UUID?
    @Binding var query: String
    var marksCurrent = false
    let onPick: () -> Void
    @State private var recents: [RecentSearches.Item] = []

    /// Los resultados juntos por capítulo, en el orden del libro.
    private struct ChapterGroup: Identifiable {
        let chapter: String
        var results: [ReaderController.SearchResult]
        /// Su propio nombre, no el de su primer resultado: en la misma lista perezosa, dos filas con el
        /// mismo nombre dejan una en blanco; el primer resultado de cada capítulo no se veía (ronda 4, A26).
        var id: String { "capítulo \(results.first?.id ?? 0)" }
    }

    private var groups: [ChapterGroup] {
        controller.searchResults.reduce(into: []) { groups, result in
            if groups.last?.chapter == result.chapter {
                groups[groups.count - 1].results.append(result)
            } else {
                groups.append(ChapterGroup(chapter: result.chapter, results: [result]))
            }
        }
    }

    /// Dónde va «Aquí vas» (`SearchHere`, del paquete, con su prueba): antes de los resultados de tu
    /// página, nunca entre ellos (ronda 7, A19; ronda 8, C10).
    private var nextAhead: Int? {
        guard let here = controller.location?.fraction else { return nil }
        let results = controller.searchResults
        return SearchHere.markBefore(pages: results.map(\.page), fractions: results.map(\.fraction),
                                     here: here, page: controller.location?.page).map { results[$0].id }
    }

    private var searchIsEmpty: Bool {
        !controller.searchedQuery.isEmpty && controller.searchProgress == nil && controller.searchResults.isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            if let progress = controller.searchProgress {
                // Cuánto lleva: los resultados van apareciendo abajo mientras busca.
                HStack(spacing: Theme.Space.s) {
                    ThinProgress(value: progress)
                    Text("\(progress.percentText) del libro · \(foundText)")
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(Theme.secondaryInk)
                        .layoutPriority(1)
                }
            } else if !controller.searchResults.isEmpty {
                Text(resultsLine)
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryInk)
            }
            if searchIsEmpty && controller.searchedQuery.count >= 2 {
                EmptyState(title: "No aparece «\(controller.searchedQuery.isolated)» en este libro",
                           message: "Busqué en todo el libro, sin importar acentos ni mayúsculas. Revisa cómo se escribe o prueba con una sola palabra.")
            }
            if controller.searchResults.isEmpty && controller.searchProgress == nil {
                recentList
            }
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(groups) { group in
                    SearchChapterHeading(title: group.chapter, count: group.results.count)
                    ForEach(group.results) { result in
                        if result.id == nextAhead, let page = controller.location?.page {
                            HereMark(text: "Aquí vas · pág. \(page)")
                        }
                        Button {
                            if let index = controller.searchResults.firstIndex(of: result) {
                                controller.goToResult(index)
                            }
                            onPick()
                        } label: {
                            SearchResultRow(before: result.before, match: result.match, after: result.after,
                                            place: place(of: result),
                                            current: marksCurrent && controller.searchIndex.map { controller.searchResults[$0] } == result)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(accessibilityLabel(for: result))
                    }
                }
            }
        }
        // Busca sola al dejar de escribir (desde tres letras); la tecla «Buscar» también.
        .task(id: query) {
            let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard text.count >= Theme.Reader.searchMinLetters, text != controller.searchedQuery else { return }
            try? await Task.sleep(for: .seconds(Theme.Reader.searchPause))
            guard !Task.isCancelled else { return }
            controller.search(text)
        }
        .onAppear { recents = RecentSearches.load(bookID) }
        .onChange(of: controller.searchProgress == nil) { _, _ in recents = RecentSearches.load(bookID) }
    }

    /// Las búsquedas recientes de este libro (sin lo que se está buscando ahora).
    @ViewBuilder
    private var recentList: some View {
        let shown = recents.filter { $0.text != controller.searchedQuery }
        if !shown.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader("Búsquedas recientes")
                    .padding(.top, Theme.Space.l)
                    .padding(.bottom, Theme.Space.xs)
                ForEach(shown) { item in
                    RecentSearchRow(text: item.text, count: item.count) {
                        query = item.text
                        controller.search(item.text)
                    }
                }
                Button("Borrar recientes") {
                    RecentSearches.clear(bookID)
                    recents = []
                }
                .font(.footnote)
                .foregroundStyle(Theme.secondaryInk)
                .frame(minHeight: Theme.Size.tapTarget)
                .buttonStyle(.plain)
            }
        }
    }

    private func place(of result: ReaderController.SearchResult) -> String {
        if let page = result.page { return "pág. \(page)" }
        return result.fraction.percentText
    }

    private func accessibilityLabel(for result: ReaderController.SearchResult) -> String {
        let number = (controller.searchResults.firstIndex(of: result) ?? 0) + 1
        let place = [result.chapter, result.page.map { "página \($0)" }].compactMap { $0 }.joined(separator: ", ")
        return "Resultado \(number) de \(controller.searchResults.count), \(place). "
            + result.before + result.match + result.after
    }

    private var foundText: String {
        controller.searchResults.count.counted("encontrado", "encontrados")
    }

    private var resultsLine: String {
        let count = controller.searchResults.count, chapters = groups.count
        if count >= 300 { return "Los primeros 300 resultados: prueba con más palabras." }
        let results = count.counted("resultado", "resultados")
        return chapters <= 1 ? results : "\(results) en \(chapters.counted("capítulo", "capítulos"))"
    }
}
