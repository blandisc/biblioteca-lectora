import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

// MARK: - Herramientas del lector

/// Una entrada del índice del libro: sangría por nivel y, si es donde vas, un punto verde.
struct ContentsRow: View {
    let label: String
    var depth = 0
    var isCurrent = false

    var body: some View {
        HStack(spacing: Theme.Space.s) {
            // Una parte del libro va como encabezado («Primera parte» encima, en gris), no como capítulo.
            if ChapterHeading.isPart(label), let part = ChapterHeading.split(label) {
                VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                    Text(part.kicker).font(.footnoteMedium).foregroundStyle(Theme.secondaryInk)
                    Text(part.title).font(.subheadline).foregroundStyle(Theme.secondaryInk)
                }
                .multilineTextAlignment(.leading)
            } else {
            Text(label)
                .font(depth == 0 ? .rowTitle : .subheadline)
                .foregroundStyle(depth == 0 ? Theme.ink : Theme.secondaryInk)
                .multilineTextAlignment(.leading)
            }
            Spacer(minLength: Theme.Space.s)
            if isCurrent {
                Circle().fill(Theme.accent).frame(width: Theme.Size.legendSwatch, height: Theme.Size.legendSwatch)
                    .accessibilityLabel("Aquí vas")
            }
        }
        .padding(.leading, Theme.Space.indent(depth))
        .padding(.vertical, Theme.Space.rowY)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { Hairline() }
    }
}

/// Un resultado de buscar en el libro: el capítulo y el texto alrededor, con lo buscado resaltado.
struct SearchResultRow: View {
    let before: String
    let match: String
    let after: String
    /// «pág. 22» a la derecha (o el porcentaje si el libro no trae páginas).
    let place: String
    /// El que está a la vista en el libro (en la tarjeta de buscar, que se queda abierta): una raya verde a la izquierda.
    var current = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.l) {
            // Lo encontrado en verde y en negritas, como en la Biblioteca (`Found`).
            WordTailText(Found.marked(Self.lead(before) + match + Self.tail(after), match), lines: Theme.Size.resultLines)
                .font(.prose)
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(place)
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(Theme.secondaryInk)
        }
        .padding(.vertical, Theme.Space.rowY)
        .frame(maxWidth: .infinity, minHeight: Theme.Size.tapTarget, alignment: .leading)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { Hairline() }
        .overlay(alignment: .leading) {
            if current {
                Capsule().fill(Theme.accent)
                    .frame(width: Theme.Reader.searchCurrentBar)
                    .padding(.vertical, Theme.Space.rowY)
                    .offset(x: -Theme.Space.s)
            }
        }
        .accessibilityAddTraits(current ? .isSelected : [])
    }

    /// Lo que se quita de los bordes de un pasaje cortado: espacios y puntos suspensivos.
    private static let cut = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ".…"))

    /// Un pasaje es un solo renglón corrido: los saltos de línea del libro se vuelven espacios.
    private static func flat(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline).joined(separator: " ")
    }

    /// El texto de foliate ya puede traer «...» o «…»: se quitan y se pone uno solo,
    /// y ninguno si el pasaje empieza o termina ahí.
    static func lead(_ text: String) -> String {
        let core = flat(text).trimmingCharacters(in: Self.cut)
        return core.isEmpty ? "" : "…" + core + (text.last?.isWhitespace == true ? " " : "")
    }

    static func tail(_ text: String) -> String {
        let core = flat(text).trimmingCharacters(in: Self.cut)
        return core.isEmpty ? "" : (text.first?.isWhitespace == true ? " " : "") + core + "…"
    }
}

/// Campo de búsqueda sobre `field`, con lupa y botón para borrar.
struct SearchField: View {
    let prompt: String
    /// Con la letra más grande, la pista corta («Buscar»): la larga no cabía y el campo la achicaba
    /// mientras la lupa crecía.
    var shortPrompt: String? = nil
    @Binding var text: String
    var focused: FocusState<Bool>.Binding
    let onSubmit: () -> Void
    var onClear: () -> Void = {}
    /// Solo la lupa (CB-B, Fer, 9 dic 2026): junto a «‹ 5 de 68 ›» el campo no cabía y se leía «cr…».
    /// Tocarla abre el campo con lo que buscabas. El campo sigue ahí, sin ancho, para recibir el foco.
    var compact = false
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Lo que mide la pista larga y lo que hay para ella: si no cabe, la corta. Antes solo con la letra
    /// más grande, y en el Duo cerrado se leía «Buscar en libros, subrayados y no…» (ronda 1).
    @State private var promptWidth: CGFloat = 0
    @State private var room: CGFloat = .infinity

    private var shownPrompt: String {
        guard let shortPrompt else { return prompt }
        return typeSize.isAccessibilitySize || promptWidth > room ? shortPrompt : prompt
    }

    var body: some View {
        HStack(spacing: Theme.Space.s) {
            Image(systemName: "magnifyingglass").foregroundStyle(compact ? Theme.secondaryInk : Theme.tertiaryInk)
            TextField(prompt, text: $text, prompt: Text(shownPrompt).foregroundStyle(Theme.tertiaryInk))
                .labelsHidden()
                // Con AX5 lo escrito no cabía y se leía «Cortá…» (ronda 3 del Duo, A31).
                .dynamicTypeSize(...Theme.Letter.fieldLargest)
                .background(alignment: .leading) {
                    Text(prompt)
                        .fixedSize(horizontal: true, vertical: false)
                        .hidden()
                        .onGeometryChange(for: CGFloat.self) { $0.size.width.rounded(.up) } action: { promptWidth = $0 }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.width.rounded(.down) } action: { room = $0 }
                .focused(focused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .onSubmit(onSubmit)
                .frame(maxWidth: compact ? .zero : .infinity)
                .opacity(compact ? Theme.Emphasis.gone : Theme.Emphasis.full)
            if !text.isEmpty && !compact {
                Button { text = ""; onClear() } label: { Image(systemName: "xmark.circle.fill").sizeTarget() }
                    .buttonStyle(.plain)
                    // Se toca en 44; el dibujo queda en su lugar, junto a la orilla del campo.
                    .padding(.trailing, -Theme.Size.tapBleed)
                    .foregroundStyle(Theme.tertiaryInk)
                    .accessibilityLabel("Borrar la búsqueda")
            }
        }
        .padding(.horizontal, Theme.Space.l)
        .frame(minHeight: Theme.Size.control)
        .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
        .onTapGesture { if compact { focused.wrappedValue = true } }
        .accessibilityElement(children: compact ? .ignore : .contain)
        .accessibilityLabel(compact ? "Buscar «\(text)»" : prompt)
        .accessibilityAddTraits(compact ? .isButton : [])
        .accessibilityAction { if compact { focused.wrappedValue = true } }
    }
}

/// Un campo suelto (el de un aviso que pide un nombre): en el gris de los campos de la app, como el
/// buscador, con la pista en el gris que se lee. El `.roundedBorder` del sistema era otro campo (C30).
struct PaperFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, Theme.Space.l)
            .frame(minHeight: Theme.Size.control)
            .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
    }
}

/// Un interruptor de las hojas del lector («Aa»), con su nota de una línea debajo.
struct ReaderSwitch: View {
    let title: String
    @Binding var isOn: Bool
    var note: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Toggle(title, isOn: $isOn).font(.subheadline).tint(Theme.accent)
                .frame(minHeight: Theme.Size.tapTarget)
            if let note {
                Text(note).font(.footnote).foregroundStyle(Theme.secondaryInk).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
