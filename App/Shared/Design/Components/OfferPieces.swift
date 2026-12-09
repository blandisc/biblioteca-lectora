import LectoraCore
import SwiftUI

/// Lo que pasa con un libro encontrado afuera mientras lo traes.
enum OfferState: Equatable {
    case idle
    /// Averiguando qué archivo es y cuánto pesa.
    case preparing
    /// Esperando tu respuesta (pesa mucho o estás con datos).
    case asking
    /// Bajando; `nil` si la fuente no dice cuánto pesa.
    case fetching(Double?)
    /// Ya bajó; entrando a tu Gabinete.
    case importing
    case added
    /// Ya estaba en tu Gabinete.
    case had
    case failed(String)
}

/// Qué hace la acción de una fila: libros libres se agregan; los de una fuente con cuenta se bajan, y sin cuenta lo dicen
/// con un candado (el candado avisa antes de tocar, no después).
enum OfferVerb: Equatable {
    case add
    case download
    case locked

    var title: String { self == .add ? "Agregar" : "Bajar" }
    var symbol: String {
        switch self {
        case .add: "plus"
        case .download: "arrow.down"
        case .locked: "lock"
        }
    }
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
    var verb: OfferVerb = .add
    /// Tocar el autor busca más de él; `nil` si no hay autor o no se puede.
    var searchAuthor: (() -> Void)? = nil
    /// Cuántas ediciones más del mismo libro hay en otras fuentes.
    var otherEditions = 0
    /// Tocar el libro abre su detalle.
    var open: (() -> Void)? = nil
    /// Abrir el libro ya agregado; `nil` si no se sabe cuál es.
    var read: (() -> Void)? = nil
    var cancel: (() -> Void)? = nil
    /// En la tarjeta del detalle, cada fila es una edición: sin portada (ya está arriba), con la fuente por título.
    var asEdition = false
    let add: () -> Void

    private var detail: [String] {
        [offer.authorLine, offer.year.map(String.init)].compactMap { $0 }.filter { !$0.isEmpty }
    }

    private var facts: String {
        let size: String? = offer.sizeBytes.map { Int64($0).formatted(.byteCount(style: .file)) }
        let language = offer.language.flatMap(BookLanguage.code(for:)).map(BookLanguage.label(for:))
        let more = otherEditions > 0 ? "\(otherEditions.counted("edición", "ediciones")) más" : nil
        let year = asEdition ? offer.year.map(String.init) : nil
        let parts: [String?] = asEdition ? [offer.format?.label, size, language, year] : [offer.format?.label, size, language, offer.source.title, more]
        return parts.compactMap { $0 }.joined(separator: " · ")
    }

    /// Cuánto lleva, si la fuente lo dice: la barra va bajo los datos del libro, a lo ancho de la fila.
    private var fraction: Double? {
        if case .fetching(let done) = state { return done }
        return nil
    }

    /// Por qué no se pudo, en una línea bajo los datos (antes solo cambiaba el botón y no se sabía qué pasó).
    private var failure: String? {
        if case .failed(let reason) = state, !reason.isEmpty { return reason }
        return nil
    }

    var body: some View {
        AdaptiveStack(rowAlignment: .top, spacing: Theme.Space.rowGap) {
            HStack(alignment: .top, spacing: Theme.Space.rowGap) {
                if !asEdition { cover }
                VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                    if asEdition {
                        Text(offer.source.title).font(.rowTitle).foregroundStyle(Theme.ink)
                    } else {
                        titleBlock
                        if !detail.isEmpty {
                            detailLine
                        }
                    }
                    Text(facts).font(.caption).foregroundStyle(Theme.tertiaryInk)
                    if let failure {
                        Text(failure).font(.caption).foregroundStyle(Theme.danger)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let fraction {
                        ProgressView(value: fraction)
                            .tint(Theme.ink)
                            .padding(.top, Theme.Space.xs)
                            .accessibilityHidden(true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            action
        }
        .padding(.vertical, Theme.Space.coverRowY)
        // En la tarjeta del libro la raya va entre ediciones, no bajo la última (quedaba colgando).
        .overlay(alignment: .bottom) { if !asEdition { Hairline() } }
        .accessibilityElement(children: .contain)
    }

    /// La portada también abre el detalle: es lo primero que se toca.
    @ViewBuilder private var cover: some View {
        if let open {
            Button(action: open) { OfferCover(offer: offer, width: Theme.Size.coverRow) }
                .buttonStyle(.plain)
                .accessibilityHidden(true)
        } else {
            OfferCover(offer: offer, width: Theme.Size.coverRow)
        }
    }

    /// El título abre el detalle: ahí se ve completo, con su sinopsis y sus otras ediciones.
    @ViewBuilder private var titleBlock: some View {
        let title = WholeWordsText(offer.title)
            .font(.rowTitle)
            .foregroundStyle(Theme.ink)
            .lineLimit(Theme.Size.labelLines)
        if let open {
            Button(action: open) { title.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityLabel("\(offer.title.isolated), ver el detalle")
        } else {
            title
        }
    }

    /// Autor y año en un renglón (o cada uno en el suyo, sin un «·» colgando). Con el autor tocable, busca más de él.
    @ViewBuilder private var detailLine: some View {
        if let searchAuthor, !offer.authors.isEmpty {
            Button(action: searchAuthor) { DotLine(parts: detail).font(.footnote).foregroundStyle(Theme.secondaryInk) }
                .buttonStyle(.plain)
                .accessibilityHint("Busca más libros de este autor")
        } else {
            DotLine(parts: detail).font(.footnote).foregroundStyle(Theme.secondaryInk)
        }
    }

    /// Lo que hay a la derecha. Cada estado lleva su palabra (nunca solo un círculo girando) y, mientras baja, su salida.
    @ViewBuilder private var action: some View {
        switch state {
        case .idle, .failed:
            TextAction(title: state == .idle ? verb.title : "Intentar de nuevo", systemImage: verb.symbol, action: add)
                .disabled(blocked != nil)
                .accessibilityLabel(verb == .add ? "Agregar «\(offer.title.isolated)» a mi Gabinete"
                                    : verb == .download ? "Bajar «\(offer.title.isolated)» a mi Gabinete"
                                    : "Bajar «\(offer.title.isolated)»: pide conectar tu cuenta")
        case .preparing, .asking:
            progress(label: state == .asking ? "Esperando tu respuesta" : "Preparando…", fraction: nil)
        case .fetching(let done):
            progress(label: done?.percentText ?? "Bajando…", fraction: done)
        case .importing:
            progress(label: "Añadiendo…", fraction: nil, cancellable: false)
        case .added, .had:
            VStack(alignment: .trailing, spacing: 0) {
                Label(state == .added ? "En tu Gabinete" : "Ya lo tenías", systemImage: "checkmark")
                    .font(.subheadlineMedium).foregroundStyle(Theme.secondaryInk)
                if let read { TextAction(title: "Leer", systemImage: "book", action: read) }
            }
        }
    }

    private func progress(label: String, fraction: Double?, cancellable: Bool = true) -> some View {
        // El porcentaje y una ✕ chica: con «Cancelar descarga» escrito, el título se apretaba a «Mundo en…».
        HStack(spacing: 0) {
            Text(label).font(.subheadline).monospacedDigit().foregroundStyle(Theme.secondaryInk)
                .accessibilityValue(fraction?.percentText ?? "")
            if let cancel, cancellable {
                Button(action: cancel) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.icon)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(Theme.secondaryInk)
                        .frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cancelar descarga")
            }
        }
    }
}
