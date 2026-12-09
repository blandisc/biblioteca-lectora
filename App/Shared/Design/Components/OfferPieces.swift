import LectoraCore
import SwiftUI

/// Lo que pasa con un libro encontrado afuera mientras lo traes.
enum OfferState: Equatable {
    case idle
    /// Bajando; `nil` si la fuente no dice cuánto pesa.
    case fetching(Double?)
    case added
    /// Ya estaba en tu Gabinete.
    case had
    case failed(String)
}

/// Portada de un libro encontrado afuera, con la tipográfica mientras carga o si la fuente no trae.
struct OfferCover: View {
    let offer: BookOffer
    let width: CGFloat

    var body: some View {
        AsyncImage(url: offer.coverURL) { image in
            FittedCover(image: image)
        } placeholder: {
            CoverView(title: offer.title, author: offer.authorLine, style: .generated(for: offer.title))
        }
        .frame(width: width, height: width / Theme.Size.coverAspect)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.cover, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// Un libro encontrado afuera (Project Gutenberg, Internet Archive, Z-Library): portada, título, autor y año, y en
/// una línea de qué fuente viene, en qué formato y cuánto pesa. A la derecha, su única acción: agregarlo a tu
/// Gabinete; mientras baja dice cuánto lleva y después dice que ya está.
struct OfferRow: View {
    let offer: BookOffer
    let state: OfferState
    /// Por qué no se puede agregar ahora (bajando tu biblioteca de iCloud); nil si se puede.
    var blocked: String? = nil
    let add: () -> Void

    private var detail: String {
        let parts: [String?] = [offer.authorLine, offer.year.map(String.init)]
        return parts.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var facts: String {
        let size: String? = offer.sizeBytes.map { Int64($0).formatted(.byteCount(style: .file)) }
        let parts: [String?] = [offer.format?.label, size, offer.source.title]
        return parts.compactMap { $0 }.joined(separator: " · ")
    }

    var body: some View {
        AdaptiveStack(rowAlignment: .top, spacing: Theme.Space.rowGap) {
            HStack(alignment: .top, spacing: Theme.Space.rowGap) {
                OfferCover(offer: offer, width: Theme.Size.coverRow)
                VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                    WholeWordsText(offer.title)
                        .font(.rowTitle)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(Theme.Size.labelLines)
                    if !detail.isEmpty {
                        WordTailText(detail, lines: Theme.Size.summaryLines).font(.footnote).foregroundStyle(Theme.secondaryInk)
                    }
                    Text(facts).font(.caption).foregroundStyle(Theme.tertiaryInk)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            action
        }
        .padding(.vertical, Theme.Space.coverRowY)
        .overlay(alignment: .bottom) { Hairline() }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var action: some View {
        switch state {
        case .idle, .failed:
            TextAction(title: state == .idle ? "Agregar" : "Intentar de nuevo", systemImage: "plus", action: add)
                .disabled(blocked != nil)
                .accessibilityLabel("Agregar «\(offer.title)» a mi Gabinete")
        case .fetching(let done):
            if let done {
                Text(done.formatted(.percent.precision(.fractionLength(0))))
                    .font(.subheadline).monospacedDigit().foregroundStyle(Theme.secondaryInk)
            } else {
                ProgressView()
            }
        case .added:
            Label("En tu Gabinete", systemImage: "checkmark")
                .font(.subheadlineMedium).foregroundStyle(Theme.secondaryInk)
        case .had:
            Label("Ya lo tenías", systemImage: "checkmark")
                .font(.subheadlineMedium).foregroundStyle(Theme.secondaryInk)
        }
    }
}
