import LectoraCore
import SwiftUI

/// El detalle de un libro encontrado afuera, en una tarjeta que sube desde abajo sobre la lista (no es otra pantalla:
/// al cerrarla sigues donde ibas). Arriba la portada, el título completo, quién lo escribió y sus datos; luego de qué
/// trata (si la fuente lo dice) y abajo sus ediciones, una por fuente, cada una con su propio «Agregar» y su avance.
/// Abre a la altura de lo suyo y se sube a todo lo alto si la sinopsis es larga.
struct OfferDetailCard<Row: View>: View {
    /// La mejor primero; las demás, sus otras ediciones.
    let offers: [BookOffer]
    @ViewBuilder let row: (BookOffer) -> Row
    /// Lo que se averiguó al abrir (sinopsis y peso del Internet Archive), por edición.
    @State private var resolved: [String: BookOffer] = [:]
    @State private var contentHeight: CGFloat = Theme.Size.collapsed
    /// La sinopsis larga se lee entera con un toque.
    @State private var showsWholeSummary = false

    private var lead: BookOffer { resolved[offers[0].id] ?? offers[0] }
    /// La sinopsis, si dice algo: el Internet Archive a veces repite el título como «descripción».
    private var summary: String? {
        offers.lazy.compactMap { resolved[$0.id]?.summary ?? $0.summary }
            .first { $0.trimmingCharacters(in: .whitespacesAndNewlines).localizedCaseInsensitiveCompare(lead.title) != .orderedSame }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.xl) {
                heading
                if let summary { summaryBlock(summary) }
                VStack(alignment: .leading, spacing: 0) {
                    // Con una sola edición, su fila va directo: un encabezado para un renglón sobraba.
                    if offers.count > 1 { SectionHeader("\(offers.count) ediciones") }
                    ForEach(offers) { offer in
                        if offer.id != offers[0].id { Hairline() }
                        row(resolved[offer.id] ?? offer)
                    }
                }
            }
            .screenContent(card: true)
            .measuresSheet($contentHeight)
        }
        .fitsSheet(content: contentHeight)
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.paper)
        #if os(iOS)
        .presentationCornerRadius(Theme.Radius.panel)
        #else
        .frame(width: Theme.Mac.sheet.width, height: Theme.Mac.sheet.height)
        #endif
        .task(id: offers.map(\.id)) { await resolveAll() }
    }

    /// Portada a la izquierda; a la derecha, lo que lo identifica. Sin ✕: la tarjeta se baja con el dedo o tocando afuera.
    private var heading: some View {
        HStack(alignment: .top, spacing: Theme.Space.l) {
            OfferCover(offer: lead, width: Theme.Size.coverEditor)
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(lead.title).font(.bookTitleShort).foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if !lead.authorLine.isEmpty {
                    Text(lead.authorLine).font(.subheadline).foregroundStyle(Theme.secondaryInk)
                }
                DotLine(parts: facts).font(.footnote).foregroundStyle(Theme.tertiaryInk)
            }
        }
    }

    private func summaryBlock(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(text).font(.body).foregroundStyle(Theme.ink)
                .lineLimit(showsWholeSummary ? nil : Theme.Size.offerSummaryLines)
                .fixedSize(horizontal: false, vertical: true)
            if !showsWholeSummary && text.count > Theme.Size.offerSummaryShort {
                TextAction(title: "Leer más") { showsWholeSummary = true }
            }
        }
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
