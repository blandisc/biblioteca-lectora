import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

// MARK: - Bienvenida

/// Una opción para elegir entre varias: ícono, título, explicación y, si es la
/// elegida, el borde y la marca verdes.
struct OptionRow: View {
    let systemImage: String
    let title: String
    let detail: String
    var selected = false
    /// Apagada se ve apagada, como `LinkRow` (auditoría 5).
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.l) {
            Image(systemName: systemImage)
                .font(.icon)
                .foregroundStyle(selected ? Theme.accent : Theme.secondaryInk)
                .frame(width: Theme.Size.tapTarget)
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                Text(title).font(.rowTitle).foregroundStyle(isEnabled ? Theme.ink : Theme.secondaryInk)
                // Entera, en los renglones que necesite: cortada en dos perdía lo que decía
                // («readwise.io/access_token», ronda 3, A1). El botón del paso ya no se va: queda fijo al pie.
                Text(detail)
                    .font(.subheadline).foregroundStyle(Theme.secondaryInk)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            if selected {
                Image(systemName: "checkmark").font(.bodyStrong).foregroundStyle(Theme.accent)
            }
        }
        .padding(Theme.Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.tile))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.tile)
                .stroke(selected ? Theme.accent : Color.clear, lineWidth: Theme.Size.selection)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Encabezado de un capítulo en los resultados de buscar: su nombre y cuántas veces
/// aparece ahí.
struct SearchChapterHeading: View {
    let title: String
    let count: Int

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.l) {
            Text(title.isEmpty ? "Sección sin título" : title)
                .font(.subheadlineStrong)
                .foregroundStyle(Theme.ink)
                .lineLimit(Theme.Size.labelLines)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("\(count)")
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(Theme.secondaryInk)
        }
        .padding(.top, Theme.Space.l)
        .padding(.bottom, Theme.Space.xs)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(count.counted("resultado", "resultados"))")
        .accessibilityAddTraits(.isHeader)
    }
}

/// Raya verde «Aquí vas · pág. 18» entre resultados: lo de arriba ya lo leíste.
struct HereMark: View {
    let text: String

    var body: some View {
        HStack(spacing: Theme.Space.s) {
            Text(text)
                .font(.captionMedium)
                .foregroundStyle(Theme.accent)
                .layoutPriority(1)
            Capsule().fill(Theme.accent).frame(height: Theme.Size.quoteRule)
        }
        .padding(.vertical, Theme.Space.s)
        .accessibilityElement(children: .combine)
    }
}

/// Una búsqueda reciente: tocarla la repite. A la derecha, cuántos resultados tuvo.
struct RecentSearchRow: View {
    let text: String
    let count: Int
    /// Los atajos de Buscar (BS-B) usan la misma fila con su ícono y cuentan libros.
    var icon = "arrow.counterclockwise"
    var unit = ("resultado", "resultados")
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Space.l) {
                Image(systemName: icon)
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryInk)
                Text(text)
                    .font(.body)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                // Dice qué cuenta: un «3» suelto no decía de qué (ronda 3 del Duo, A54).
                Text(count.counted(unit.0, unit.1))
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(Theme.secondaryInk)
                    .lineLimit(1)
            }
            .frame(minHeight: Theme.Size.tapTarget)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) { Hairline() }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Buscar otra vez «\(text)», \(count.counted("resultado", "resultados"))")
    }
}

/// Barrita de vidrio sobre la página tras ir a un resultado: anterior y siguiente sin
/// volver a abrir la lista; tocar el centro la reabre y la ✕ termina la búsqueda.
struct SearchStepper: View {
    let position: String
    let query: String
    let canGoBack: Bool
    let canGoForward: Bool
    let onBack: () -> Void
    let onForward: () -> Void
    let onList: () -> Void
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            arrow("chevron.left", "Resultado anterior", enabled: canGoBack, action: onBack)
            Button(action: onList) {
                VStack(spacing: 0) {
                    Text("\(position) · «\(query.isolated)»")
                        .font(.subheadlineMedium)
                        .monospacedDigit()
                        .lineLimit(1)
                    Text("Toca para ver la lista")
                        .font(.caption)
                        .foregroundStyle(Theme.ink.opacity(Theme.Emphasis.glass))
                }
                .frame(maxWidth: .infinity, minHeight: Theme.Size.tapTarget)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("\(position), «\(query)». Ver la lista")
            arrow("chevron.right", "Resultado siguiente", enabled: canGoForward, action: onForward)
            arrow("xmark", "Terminar la búsqueda", enabled: true, action: onClose)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, Theme.Space.xs)
        .glassPanel(cornerRadius: Theme.Radius.panel)
    }

    private func arrow(_ symbol: String, _ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        StepArrow(symbol: symbol, label: label, enabled: enabled, action: action)
    }
}

/// Una flecha de anterior/siguiente entre resultados: la misma en la barrita sobre la página y en la tarjeta de buscar.
struct StepArrow: View {
    let symbol: String
    let label: String
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.bodyMedium)
                .frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? Theme.Emphasis.full : Theme.Emphasis.muted)
        .accessibilityLabel(label)
    }
}

/// Lo encontrado al buscar: marcarlo en un texto y recortar el pasaje donde aparece.
/// Sin distinguir mayúsculas ni acentos, como el buscador del libro.
enum Found {
    private static let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]

    /// Lo que se marca de una búsqueda: cada palabra por separado (o la frase entre comillas),
    /// sin los filtros como `autor:`.
    static func terms(_ match: String?) -> [String] {
        guard let match = match?.trimmingCharacters(in: .whitespaces), !match.isEmpty else { return [] }
        return LibraryQuery(match).words
    }

    /// El texto con cada vez que aparece cada palabra de `match` en verde y negritas (no solo color).
    static func marked(_ text: String, _ match: String?) -> AttributedString {
        var result = AttributedString(text)
        for term in terms(match) {
            var from = text.startIndex
            while let range = text.range(of: term, options: options, range: from..<text.endIndex) {
                if let lower = AttributedString.Index(range.lowerBound, within: result),
                   let upper = AttributedString.Index(range.upperBound, within: result) {
                    result[lower..<upper].foregroundColor = Theme.accent
                    result[lower..<upper].inlinePresentationIntent = .stronglyEmphasized
                }
                from = range.upperBound
            }
        }
        return result
    }

    /// Unas palabras antes y después de la primera vez que aparece alguna palabra de `match`, en un renglón.
    /// Cortado entre palabras (`String.excerpt`, del paquete, con su prueba).
    static func excerpt(_ text: String, around match: String) -> String? {
        text.excerpt(around: terms(match), reach: Theme.Size.excerptReach)
    }
}

/// Lo que mide algo de ancho sin importar lo que le ofrezcan, hasta `cap`: el nombre de la barra junto al
/// «atrás» (`ScreenHeading`), que iOS ofrecía casi sin ancho.
struct IdealWidthUpTo: ViewModifier {
    let cap: CGFloat

    func body(content: Content) -> some View {
        CappedIdeal(cap: cap) { content }
    }

    private struct CappedIdeal: Layout {
        let cap: CGFloat

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            guard let first = subviews.first else { return .zero }
            let ideal = first.sizeThatFits(.unspecified)
            let width = min(ideal.width, cap)
            return CGSize(width: width, height: first.sizeThatFits(ProposedViewSize(width: width, height: nil)).height)
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }
}

extension View {
    /// Lo que sube al desplazarse se desvanece en `Size.editorFade` bajo su orilla de arriba, en vez de
    /// quedar a medio renglón bajo la raya de arriba (el editor de la nota, ronda 8, A1).
    /// Lo de arriba empieza bajo el fundido (`contentMargins`): sin desplazar, el primer renglón salía lavado
    /// (ronda 9, C2).
    func fadesUnderTop() -> some View {
        contentMargins(.top, Theme.Size.editorFade, for: .scrollContent)
            .mask {
                VStack(spacing: Theme.Space.joined) {
                    LinearGradient(colors: [.clear, Theme.ink], startPoint: .top, endPoint: .bottom)
                        .frame(height: Theme.Size.editorFade)
                    Rectangle()
                }
            }
    }
}


/// IC1 · El dibujo de «tus libros en todos tus aparatos»: este aparato, la nube y el otro, y un
/// libro que viaja de uno a otro por la nube. Se mueve una vez al aparecer (no se repite: nada
/// se queda repintando); con Reducir movimiento queda quieto con el libro en la nube.
struct CloudTripArt: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let device = DeviceKind.current
    /// Dónde va el libro: en este aparato, en la nube o en el otro.
    private enum Stop { case here, cloud, there }
    @State private var stop = Stop.cloud

    var body: some View {
        HStack(spacing: Theme.Space.l) {
            end(device.symbol, holds: stop == .here)
            Image(systemName: "arrow.right").foregroundStyle(Theme.secondaryInk)
            ZStack {
                Image(systemName: "icloud").font(.artGlyph)
                Image(systemName: "book.closed.fill").font(.footnote)
                    .opacity(stop == .cloud ? Theme.Emphasis.full : Theme.Emphasis.gone)
            }
            .foregroundStyle(Theme.accent)
            Image(systemName: "arrow.right").foregroundStyle(Theme.secondaryInk)
            end(device.partner.symbol, holds: stop == .there)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Space.l)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Un libro pasa de tu \(device.name) a iCloud y de ahí a tu \(device.partner.name)")
        .task {
            guard !reduceMotion else { return }
            stop = .here
            for next in [Stop.cloud, .there] {
                try? await Task.sleep(for: Theme.Motion.artStep)
                withAnimation(Theme.Motion.sheet) { stop = next }
            }
        }
    }

    private func end(_ symbol: String, holds: Bool) -> some View {
        ZStack(alignment: .bottomTrailing) {
            Image(systemName: symbol).font(.artGlyph)
                .foregroundStyle(Theme.ink)
            Image(systemName: "book.closed.fill").font(.footnote)
                .foregroundStyle(Theme.accent)
                .opacity(holds ? Theme.Emphasis.full : Theme.Emphasis.gone)
        }
    }
}


/// La biblioteca vacía: un estante con dos libros y el hueco del tuyo, que entra una vez (sin moverse
/// con Reducir movimiento). Mientras baja tu biblioteca de iCloud, el libro espera en la nube.
/// CL1 · «Tus lomos en gris»: mientras tu biblioteca baja de iCloud, la estantería ya está en su
/// lugar, con portadas en gris, y una línea fina arriba dice qué pasa. Igual en la Mesa y en la
/// Biblioteca. Las portadas grises no se mueven; solo la línea recorre, y con Reducir movimiento se
/// queda quieta (3 dic 2026; reemplaza «Bajando tu biblioteca» con su ícono).
struct CloudShelfWaiting: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sweeping = false
    /// Cuántos de los tres libros ya aparecieron: entran uno por uno y vuelven a empezar (4 dic 2026).
    @State private var shown = 0
    @Environment(\.scenePhase) private var scenePhase
    private static let glyphs = ["book.closed", "books.vertical", "book.closed.fill"]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            HStack(alignment: .bottom, spacing: Theme.Space.xs) {
                ForEach(Array(Self.glyphs.enumerated()), id: \.offset) { index, glyph in
                    Image(systemName: glyph)
                        .foregroundStyle(index == Self.glyphs.count - 1 ? Theme.accent : Theme.secondaryInk)
                        .opacity(index < shown ? Theme.Emphasis.full : Theme.Emphasis.gone)
                }
            }
            .font(.artGlyph)
            .accessibilityHidden(true)
            GeometryReader { box in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track)
                    Capsule().fill(Theme.accent)
                        .frame(width: box.size.width * Theme.Size.sweepShare)
                        .offset(x: sweeping ? box.size.width * Theme.Size.sweepTravel : 0)
                }
            }
            .frame(width: Theme.Size.shelfArt, height: Theme.Size.quoteRule)
            .accessibilityHidden(true)
            Text(EmptyCopy.stillDownloading.title)
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryInk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Se mueve solo con la app a la vista y un rato (`Theme.Motion.sweepCycles`): repetir para
        // siempre seguía gastando batería en segundo plano y con la espera larga (revisión de rendimiento).
        .task(id: scenePhase == .active) {
            sweeping = false
            if reduceMotion { shown = Self.glyphs.count; return }
            guard scenePhase == .active else { return }
            withAnimation(Theme.Motion.sweep) { sweeping = true }
            for _ in 0..<Theme.Motion.sweepCycles {
                try? await Task.sleep(for: Theme.Motion.artStep)
                guard !Task.isCancelled else { return }
                withAnimation(Theme.Motion.fade) { shown = shown >= Self.glyphs.count ? 0 : shown + 1 }
            }
            shown = Self.glyphs.count
        }
    }
}

struct EmptyShelfArt: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var placed = false

    var body: some View {
        VStack(spacing: Theme.Space.xs) {
            HStack(alignment: .bottom, spacing: Theme.Space.xs) {
                Image(systemName: "book.closed").foregroundStyle(Theme.secondaryInk)
                Image(systemName: "books.vertical").foregroundStyle(Theme.ink)
                Image(systemName: "book.closed.fill")
                    .foregroundStyle(Theme.accent)
                    .offset(y: placed ? 0 : -Theme.Space.xl)
                    .opacity(placed ? Theme.Emphasis.full : Theme.Emphasis.gone)
            }
            .font(.artGlyph)
            Capsule().fill(Theme.ink).frame(width: Theme.Size.shelfArt, height: Theme.Size.quoteRule)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityHidden(true)
        .task {
            if reduceMotion { placed = true; return }
            try? await Task.sleep(for: Theme.Motion.artStep)
            withAnimation(Theme.Motion.sheet) { placed = true }
        }
    }
}

/// La primera vez que un libro baja de iCloud: la nube, una flecha que late suave hacia el aparato
/// y lo que pesa. Con Reducir movimiento la flecha se queda quieta.
struct FirstDownloadArt: View {
    let text: String
    /// Cuánto lleva (0 a 1): con número, la barra lo enseña; sin él, solo la flecha.
    var done: Double?
    var tone: Color = Theme.ink
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var down = false
    private let device = DeviceKind.current

    var body: some View {
        VStack(spacing: Theme.Space.l) {
            VStack(spacing: Theme.Space.s) {
                Image(systemName: "icloud").font(.artGlyph).foregroundStyle(Theme.accent)
                Image(systemName: "arrow.down")
                    .font(.icon)
                    .foregroundStyle(tone.opacity(Theme.Emphasis.glass))
                    .offset(y: down ? Theme.Space.xs : 0)
                Image(systemName: device.symbol).font(.artGlyph).foregroundStyle(tone)
            }
            if let done {
                GeometryReader { box in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.track)
                        Capsule().fill(Theme.accent)
                            .frame(width: box.size.width * min(max(done, 0), 1))
                    }
                }
                .frame(width: Theme.Size.shelfArt, height: Theme.Size.quoteRule)
                .animation(Theme.Motion.unlessReduced(Theme.Motion.standard, reduceMotion), value: done)
            }
            Text(text)
                .font(.footnote)
                .monospacedDigit()
                .multilineTextAlignment(.center)
                .foregroundStyle(tone)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(Theme.Motion.sheet.repeatCount(Theme.Motion.hintRepeats, autoreverses: true)) { down = true }
        }
    }
}
