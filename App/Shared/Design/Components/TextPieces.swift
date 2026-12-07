import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

// MARK: - Texto

/// Un título que nunca parte una palabra con guion (regla 9, auditoría 8: «Wake-/field», «Los
/// detec-/tives», «conquista-/dores» con la letra más grande). SwiftUI parte la palabra que no
/// cabe en el renglón y no deja apagarlo; aquí, si la palabra más ancha no cabe a lo ancho, la
/// letra baja un paso a la vez (el tamaño de texto de iOS, o la escala de una letra de medida
/// fija), como mucho `maxSteps` pasos y, si tu letra es de las grandes de accesibilidad, nunca por
/// debajo de `.large` (auditoría 9, M2: con AX5 el título quedaba diminuto). En el piso, si aún no
/// cabe, el título va en un renglón y termina en «…», sin guion. Lo demás lo pone quien lo usa:
/// `.font`, `.lineLimit`, la alineación. Lo usan todos los títulos de libro y de nota, bajo una
/// portada y en la portada dibujada.
struct WholeWordsText: View {
    /// El texto, con lo que lo marca (lo buscado en verde, en `NoteRow`).
    let text: AttributedString
    /// Para la letra de medida fija (la portada dibujada): la letra a cada escala.
    var fixedFont: ((CGFloat) -> Font)? = nil
    @Environment(\.dynamicTypeSize) private var typeSize
    /// El tope de renglones de quien lo usa: si no cabe, termina en «…» tras una palabra entera.
    @Environment(\.lineLimit) private var lines

    /// Cuántos pasos baja la letra como mucho: así `ViewThatFits` mide pocos candidatos, también en
    /// una lista larga (auditoría 9, B4).
    static let maxSteps = 3

    init(_ text: String, fixedFont: ((CGFloat) -> Font)? = nil) {
        self.init(AttributedString(text), fixedFont: fixedFont)
    }

    init(_ text: AttributedString, fixedFont: ((CGFloat) -> Font)? = nil) {
        self.text = text
        self.fixedFont = fixedFont
    }

    var body: some View {
        // La primera que cabe: la letra de ahora y, si su palabra más ancha no cabe, la siguiente; al
        // final, en el piso, el título en un renglón que termina en «…».
        ViewThatFits(in: .horizontal) {
            if let fixedFont {
                ForEach(Theme.CoverArt.titleScales.prefix(Self.maxSteps + 1), id: \.self) { scale in candidate.font(fixedFont(scale)) }
                floor.font(fixedFont(Theme.CoverArt.titleScales.prefix(Self.maxSteps + 1).last ?? 1))
            } else {
                let steps = Self.steps(from: typeSize)
                ForEach(steps, id: \.self) { size in candidate.dynamicTypeSize(size) }
                floor.dynamicTypeSize(steps.last ?? typeSize)
            }
        }
    }

    /// El título, que a lo ancho dice medir lo que su palabra más ancha (`WordWidthLayout`). Las
    /// palabras se miden con sus marcas (la negrita de lo buscado en `NoteRow`, auditoría 9, B3):
    /// medidas sin ellas, una palabra en negritas parecía caber y se partía.
    private var candidate: some View {
        WordWidthLayout {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(Self.words(text).enumerated()), id: \.offset) { Text($0.element) }
            }
            .fixedSize(horizontal: true, vertical: true)
            .hidden()
            if let lines { WordTailText(text, lines: lines) } else { Text(text) }
        }
    }

    /// En el piso: un renglón que termina en «…» tras una palabra entera, antes que partir una
    /// palabra con guion.
    private var floor: some View {
        WordTailText(text, lines: 1)
    }

    /// Las palabras del texto, sin repetir, cada una con sus marcas.
    static func words(_ text: AttributedString) -> [AttributedString] {
        var seen = Set<AttributedString>()
        var result: [AttributedString] = []
        let characters = text.characters
        var start: AttributedString.Index?
        var index = characters.startIndex
        func close(at end: AttributedString.Index) {
            guard let from = start else { return }
            let word = AttributedString(text[from..<end])
            if seen.insert(word).inserted { result.append(word) }
            start = nil
        }
        while index < characters.endIndex {
            if characters[index].isWhitespace { close(at: index) } else if start == nil { start = index }
            index = characters.index(after: index)
        }
        close(at: characters.endIndex)
        return result
    }

    /// Del tamaño de texto de ahora hacia abajo: como mucho `maxSteps` pasos y, desde uno de
    /// accesibilidad, nunca por debajo de `.large` (la letra normal de iOS).
    static func steps(from size: DynamicTypeSize) -> [DynamicTypeSize] {
        let lower = DynamicTypeSize.allCases.filter { $0 <= size && (!size.isAccessibilitySize || $0 >= .large) }
        return Array(lower.reversed().prefix(maxSteps + 1))
    }
}

/// Mide un texto (el segundo) como si su ancho ideal fuera el de su palabra más ancha (el
/// primero, escondido): así `ViewThatFits` sabe si cabe sin partir ninguna palabra.
private struct WordWidthLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        let width = proposal.width ?? subviews[0].sizeThatFits(.unspecified).width
        return subviews[1].sizeThatFits(ProposedViewSize(width: width, height: proposal.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        subviews[0].place(at: bounds.origin, proposal: .zero)
        subviews[1].place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }

    /// Los renglones son los del texto que se ve, no los de la palabra escondida (`WordTailLayout`).
    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize,
                           subviews: Subviews, cache: inout ()) -> CGFloat? {
        guard subviews.count == 2 else { return nil }
        return bounds.minY + subviews[1].dimensions(in: ProposedViewSize(width: bounds.width, height: bounds.height))[guide]
    }
}

/// Cita con la raya de lápiz: «Donde lo dejaste» y los subrayados del Cuaderno.
struct QuoteBlock: View {
    var label: String? = nil
    let text: String
    var note: String? = nil
    var italic = false
    /// Lo que se buscó: va en verde y negritas dentro de la cita.
    var match: String? = nil
    /// Tipográfica (Mesa, ME-2): sin raya; el rótulo en versalitas con una línea fina
    /// hasta la orilla y la comilla de apertura colgada fuera del texto, en verde.
    var hanging = false

    var body: some View {
        if hanging { hangingBody } else { ruledBody }
    }

    /// La comilla de cierre, en el mismo verde que la de apertura: salía en tinta y no hacían par (1 dic 2026).
    private static var closingQuote: AttributedString {
        var quote = AttributedString("»")
        quote.foregroundColor = Theme.highlight
        return quote
    }

    private var hangingBody: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            if let label {
                SectionHeader(label)
            }
            Text(Found.marked(text, match) + Self.closingQuote)
                .font(.quote)
                .lineSpacing(Theme.Space.xs)
                .foregroundStyle(Theme.ink)
                .overlay(alignment: .topLeading) {
                    Text("«")
                        .font(.quote)
                        .foregroundStyle(Theme.highlight)
                        .alignmentGuide(.leading) { $0[.trailing] }
                        .accessibilityHidden(true)
                }
        }
    }

    private var ruledBody: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            if let label {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryInk)
            }
            Text(Found.marked(italic ? "«\(text.isolated)»" : text, match))
                .font(italic ? .quote : .rowTitle)
                .lineSpacing(Theme.Space.xs)
            if let note {
                Label(note, systemImage: "pencil")
                    .font(.subheadline)
                    .foregroundStyle(Theme.highlight)
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(.leading, Theme.Space.rowGap)
        .overlay(alignment: .leading) {
            Rectangle().fill(Theme.highlight).frame(width: Theme.Size.quoteRule)
        }
    }
}

/// Dato del libro en una fila: etiqueta a la izquierda, valor a la derecha.
struct FactRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).foregroundStyle(Theme.secondaryInk)
            Spacer(minLength: Theme.Space.l)
            Text(value).multilineTextAlignment(.trailing).monospacedDigit()
        }
        .font(.subheadline)
        .foregroundStyle(Theme.ink)
        .padding(.vertical, Theme.Space.rowY)
        .overlay(alignment: .bottom) { Hairline() }
    }
}

/// Separador de medio punto.
struct Hairline: View {
    var body: some View {
        Rectangle().fill(Theme.track).frame(height: Theme.Size.hairline)
    }
}

/// Estado vacío: título, explicación y, si aplica, la acción para salir de él.
struct EmptyState: View {
    let title: String
    let message: String
    var actionTitle: String? = nil
    /// El símbolo de la acción, solo si dice lo mismo que ella («plus» para añadir; seguir leyendo no lleva).
    var systemImage: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            SectionHeader(title)
            Text(message)
                .font(.body)
                .foregroundStyle(Theme.secondaryInk)
            if let actionTitle, let action {
                PrimaryButton(title: actionTitle, systemImage: systemImage, action: action)
                    .padding(.top, Theme.Space.s)
            }
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, Theme.Space.xxxl)
    }
}

/// Índice A–Z al costado de una lista larga, como el de Contactos: la columna entera se
/// toca y se recorre con el dedo, en 44 de ancho (cada letra sola medía 18 × 13). En tinta:
/// es una acción, no el verde de «dónde estás» (regla 1). Cabe en el alto que le dejan: su
/// letra tiene tope y, si aun así no caben las 27, enseña una de cada dos o de cada tres
/// (el dedo sigue llegando a todas). Quien lo pone le deja libre su columna
/// (`Space.letterIndex`) y no lo enseña con la letra más grande (`shows`), donde tapaba las
/// filas de arriba abajo (auditoría 1, 27 nov 2026).
struct LetterIndex: View {
    let onSelect: (String) -> Void
    static let letters = "ABCDEFGHIJKLMNÑOPQRSTUVWXYZ".map(String.init)
    /// De cuántas en cuántas letras se enseña, de más a menos, hasta que quepa.
    private static let strides = [1, 2, 3]
    @State private var height: CGFloat = 0
    @State private var current: String?
    /// La letra en la que va VoiceOver.
    @State private var spoken: String?

    /// Con la letra más grande (AX1 a AX5) el índice no cabe sin tapar las filas.
    static func shows(at size: DynamicTypeSize) -> Bool { !size.isAccessibilitySize }

    var body: some View {
        let letters = Self.letters
        ViewThatFits(in: .vertical) {
            ForEach(Self.strides, id: \.self) { step in
                VStack(spacing: Theme.Space.hair) {
                    ForEach(Array(stride(from: 0, to: letters.count, by: step)), id: \.self) { index in
                        Text(letters[index])
                            .font(.badge) // ds-exception: índice A–Z
                            .foregroundStyle(Theme.ink)
                    }
                }
            }
        }
        .dynamicTypeSize(...Theme.Letter.fixedShapeLargest)
        .frame(width: Theme.Size.tapTarget)
        .contentShape(Rectangle())
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { touch in
                guard height > 0 else { return }
                let index = Int(touch.location.y / height * CGFloat(letters.count))
                let letter = letters[min(max(index, 0), letters.count - 1)]
                if letter != current { current = letter; onSelect(letter) }
            }
            .onEnded { _ in current = nil })
        .sensoryFeedback(.selection, trigger: current) { _, new in new != nil }
        // Para VoiceOver es un solo control que se ajusta letra por letra, las 27, aunque se
        // vea una de cada dos o tres: antes solo se alcanzaban las que se dibujaban.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Índice alfabético")
        .accessibilityValue(spoken ?? "")
        .accessibilityHint("Desliza hacia arriba o abajo para elegir una letra")
        .accessibilityAdjustableAction { direction in
            let at = spoken.flatMap(letters.firstIndex) ?? -1
            let next = direction == .increment ? at + 1 : at - 1
            guard letters.indices.contains(next) else { return }
            spoken = letters[next]
            onSelect(letters[next])
        }
    }
}

/// «Ir a la letra…»: con la letra más grande el índice A–Z no cabe a la orilla
/// (`LetterIndex.shows`); este menú junto al orden salta a cualquier letra con libros.
struct LetterJumpMenu: View {
    /// Las letras que tienen algo, en orden.
    let letters: [String]
    let onSelect: (String) -> Void

    var body: some View {
        Menu {
            ForEach(letters, id: \.self) { letter in
                Button(letter) { onSelect(letter) }
            }
        } label: {
            HStack(spacing: Theme.Space.xs) {
                // Corto y con la flecha del orden: «Ir a la letra…» se partía en dos renglones con la
                // letra más grande y su ícono de letras se dibujaba como un «Abc» enorme (auditoría 3).
                // «Letra», no «A–Z»: junto a «TÍTULO ⇅» se leía como otro orden (auditoría 4).
                CapsText(text: "Letra", tone: Theme.ink)
                Image(systemName: "chevron.down")
                    .font(.captionMedium)
                    .foregroundStyle(Theme.ink)
            }
            // Entero, nunca partido con guion (ronda 4, A11): en un renglón y, si no cabe, un poco más
            // chico; con ancho fijo se salía de la orilla con la letra más grande (ronda 5, C9).
            .lineLimit(1)
            .minimumScaleFactor(Theme.Emphasis.labelMinScale)
            .frame(minHeight: Theme.Size.tapTarget)
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .dynamicTypeSize(...Theme.Letter.headerLargest)
        .accessibilityLabel("Ir a la letra")
    }
}

extension String {
    /// ¿Se le pueden espaciar las letras? Solo a las latinas, griegas y cirílicas: el árabe, el
    /// hebreo y las escrituras que unen sus letras se rompen espaciadas («الـف لـيـلـة», UX-1c).
    var isSpaceable: Bool {
        range(of: #"[^\P{L}\p{Latin}\p{Greek}\p{Cyrillic}]"#, options: .regularExpression) == nil
    }

    /// Primera letra sin acentos, en mayúscula; la Ñ se respeta.
    var firstLetter: String {
        guard let first else { return "" }
        let letter = String(first).uppercased()
        return letter == "Ñ" ? letter : letter.folding(options: .diacriticInsensitive, locale: nil)
    }
}
