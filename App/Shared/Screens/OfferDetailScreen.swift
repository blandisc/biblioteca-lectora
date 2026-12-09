import LectoraCore
import SwiftUI

/// El detalle de un libro encontrado afuera: su título completo, quién lo escribió, de qué trata (si la fuente lo dice)
/// y todas las ediciones que hay, una por fuente, para elegir cuál bajar. Cada edición es la misma fila de la lista, con
/// su propio «Agregar» y su propio avance.
struct OfferDetailScreen<Row: View>: View {
    /// La mejor primero; las demás, sus otras ediciones.
    let offers: [BookOffer]
    @ViewBuilder let row: (BookOffer) -> Row
    /// Lo que se averiguó al abrir (sinopsis y peso del Internet Archive), por edición.
    @State private var resolved: [String: BookOffer] = [:]

    private var lead: BookOffer { resolved[offers[0].id] ?? offers[0] }
    private var summary: String? { offers.lazy.compactMap { resolved[$0.id]?.summary ?? $0.summary }.first }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                HStack(alignment: .top, spacing: Theme.Space.l) {
                    OfferCover(offer: lead, width: Theme.Size.coverHero)
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        Text(lead.title).font(.bookTitleShort).foregroundStyle(Theme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        if !lead.authorLine.isEmpty {
                            Text(lead.authorLine).font(.subheadline).foregroundStyle(Theme.secondaryInk)
                        }
                        DotLine(parts: facts).font(.footnote).foregroundStyle(Theme.tertiaryInk)
                    }
                }
                if let summary {
                    Text(summary).font(.body).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                }
                SectionHeader(offers.count == 1 ? "Edición" : "Ediciones")
                ForEach(offers) { offer in row(resolved[offer.id] ?? offer) }
            }
            .screenContent()
        }
        .pushedScreen("Detalle", sheet: true)
        .task(id: offers.map(\.id)) { await resolveAll() }
    }

    private var facts: [String] {
        let language = lead.language.flatMap(BookLanguage.code(for:)).map(BookLanguage.label(for:))
        return [lead.year.map(String.init), language, lead.publisher, lead.pages.map { $0.counted("página", "páginas") }].compactMap { $0 }
    }

    /// El Internet Archive guarda la sinopsis y el peso en la ficha del libro, no en la búsqueda: se piden aquí, de uno
    /// en uno, y sin gastar nada (no es una descarga).
    private func resolveAll() async {
        for offer in offers where offer.source == .internetArchive && resolved[offer.id] == nil {
            if let ready = try? await BookFetcher.shared.prepare(offer) { resolved[offer.id] = ready }
        }
    }
}
