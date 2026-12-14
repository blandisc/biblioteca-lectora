import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

// MARK: - Filtros y pestañas

/// El conteo de una lista en versalitas («32 LIBROS · 32 EN ESTE IPHONE») y, a la
/// derecha, cómo se ordena si se puede elegir.
struct CountLine<Trailing: View>: View {
    let text: String
    @ViewBuilder var trailing: Trailing
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Con la letra más grande, el orden baja bajo el conteo («TÍT…» ya no se corta).
        AdaptiveStack(spacing: Theme.Space.l) {
            count.frame(maxWidth: .infinity, alignment: .leading)
            // Sus acciones juntas en un renglón: con AX5 el orden y la letra iban cada uno en el suyo
            // y la lista empezaba a media pantalla (ronda 3 del Duo, A31). Si juntas no caben, una bajo
            // otra, enteras: apretadas se partía «TÍTU-LO» con guion (ronda 4, A11).
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Space.l) { trailing }
                VStack(alignment: .leading, spacing: Theme.Space.joined) { trailing }
            }
            // Las acciones toman su ancho primero y el conteo lo que sobra: repartido a la mitad, elegir un
            // género apilaba los íconos aunque cupieran en el renglón (14 dic 2026).
            .layoutPriority(1)
        }
        .frame(minHeight: Theme.Size.tapTarget)
        // Con la letra más grande el conteo es más alto que su renglón de 44 y quedaba pegado a
        // los filtros de arriba: lleva su propio aire.
        .padding(.top, typeSize.isAccessibilitySize ? Theme.Space.s : 0)
    }
}

extension CountLine {
    /// Cada cifra va pegada a su palabra («3 libros» nunca se parte) y, con la letra más grande, si
    /// el conteo no cabe en un renglón cada par baja al suyo, sin el «·» colgando al final
    /// («1 SERIE · / 3 LIBROS», auditoría 3).
    static func pairs(_ text: String) -> [String] {
        text.components(separatedBy: " · ").map {
            $0.replacingOccurrences(of: #"(\d) "#, with: "$1\u{00A0}", options: .regularExpression)
        }
    }

    @ViewBuilder fileprivate var count: some View {
        let pairs = Self.pairs(text)
        if typeSize.isAccessibilitySize, pairs.count > 1 {
            ViewThatFits(in: .horizontal) {
                CapsText(text: pairs.joined(separator: " · "))
                VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                    ForEach(Array(pairs.enumerated()), id: \.offset) { CapsText(text: $0.element) }
                }
            }
        } else {
            CapsText(text: pairs.joined(separator: " · "), lines: Theme.Size.countLines)
        }
    }
}

/// Datos de un renglón separados por « · » («Fundación · libro 1»): si no caben en uno, cada
/// dato baja entero a su renglón y el punto se va. Nunca queda un «·» colgando al final
/// («Fundación ·» / «libro 1» con la letra más grande, iPhone Duo ronda 0).
struct DotLine: View {
    let parts: [String]
    var alignment: HorizontalAlignment = .leading

    var body: some View {
        let parts = parts.filter { !$0.isEmpty }
        ViewThatFits(in: .horizontal) {
            Text(parts.joined(separator: " · ")).lineLimit(1)
            VStack(alignment: alignment, spacing: Theme.Space.xxs) {
                ForEach(Array(parts.enumerated()), id: \.offset) { Text($0.element) }
            }
        }
    }
}

extension CountLine where Trailing == EmptyView {
    init(text: String) {
        self.init(text: text) { EmptyView() }
    }
}

/// Menú para elegir el orden de una lista, en versalitas de tinta con su flecha.
/// Un ícono en el renglón del conteo, del mismo tamaño y tinta que los menús de `SortMenu` compactos.
struct CountLineButton: View {
    let systemImage: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.captionMedium)
                .foregroundStyle(Theme.ink)
                .frame(minWidth: Theme.Size.tapTarget, minHeight: Theme.Size.tapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...Theme.Letter.headerLargest)
        .accessibilityLabel(label)
    }
}

struct SortMenu<Option: Hashable & Identifiable>: View {
    let options: [Option]
    @Binding var selection: Option
    /// Cada opción con su ícono (7 dic 2026): se reconoce de un vistazo.
    let icon: (Option) -> String
    let title: (Option) -> String
    /// El mismo menú sirve para elegir el género de la Biblioteca (11 dic 2026): su nombre, su
    /// ícono y lo que dice mientras no eliges ninguno.
    var name = "Ordenar por"
    var glyph = "arrow.up.arrow.down"
    var label: ((Option) -> String)? = nil
    /// Solo el ícono (14 dic 2026: «Género» y «Recién llegados» en palabras cargaban la Biblioteca). La palabra
    /// vuelve solo cuando dice algo que no se ve: el género que elegiste (`shows`).
    var compact = false
    var shows: (Option) -> Bool = { _ in true }

    var body: some View {
        Menu {
            Picker(name, selection: $selection) {
                ForEach(options) { Label(title($0), systemImage: icon($0)).tag($0) }
            }
        } label: {
            HStack(spacing: Theme.Space.xs) {
                if !compact || shows(selection) {
                    CapsText(text: (label ?? title)(selection), tone: Theme.ink)
                }
                Image(systemName: glyph)
                    .font(.captionMedium)
                    .foregroundStyle(Theme.ink)
            }
            // Entero, nunca partido con guion (ronda 4, A11): en un renglón y, si no cabe, un poco más
            // chico; con ancho fijo se salía de la orilla con la letra más grande (ronda 5, C9).
            .lineLimit(1)
            .minimumScaleFactor(Theme.Scale.labelMin)
            .frame(minWidth: compact ? Theme.Size.tapTarget : nil, minHeight: Theme.Size.tapTarget)
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .dynamicTypeSize(...Theme.Letter.headerLargest)
        .accessibilityLabel("\(name): \(title(selection))")
    }
}

/// Filtros en texto (SD-3, 26 nov 2026): la elegida en tinta con un trazo verde debajo,
/// las demás en gris; sin píldoras. Filtros de la Biblioteca y partes del Cuaderno.
/// En un renglón, o el elegido con su menú si no cabe: antes corría de lado y el último se leía
/// cortado en la orilla («Si…», UX-2b), y luego el que bajaba solo parecía subtítulo (ronda 4, A37).
struct FilterBar<Item: Hashable & Identifiable>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let items: [Item]
    @Binding var selection: Item
    let title: (Item) -> String
    /// Pestañas de una hoja (Índice, Buscar y Marcas en el libro): letra de cuerpo y más alto para el dedo
    /// (`Size.toolTab`); se tocaban chicas (6 dic 2026).
    var large = false
    @Namespace private var mark
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Con la letra más grande y muchas opciones, el elegido con su menú: la fila partida llenaba
        // la pantalla y en una ventana baja no se veía ni un libro (D6-B, ronda 1).
        if typeSize.isAccessibilitySize && items.count > Theme.Lists.filtersInline {
            menu.dynamicTypeSize(...Theme.Letter.headerLargest)
        } else {
            // Un renglón o el menú, nunca dos renglones: el que bajaba solo («Posibles duplicados» con
            // el Duo cerrado) se leía como un subtítulo y no como otro filtro (ronda 4, A37).
            ViewThatFits(in: .horizontal) {
                row
                menu
            }
            .dynamicTypeSize(...Theme.Letter.headerLargest)
        }
    }

    private var menu: some View {
        Menu {
            ForEach(items) { item in
                Button { withAnimation(Theme.Motion.unlessReduced(Theme.Motion.select, reduceMotion)) { selection = item } } label: {
                    if item == selection { Label(title(item), systemImage: "checkmark") } else { Text(title(item)) }
                }
            }
        } label: {
            HStack(spacing: Theme.Space.s) {
                Text(title(selection))
                    .font(large ? .bodyMedium : .subheadlineMedium)
                    .foregroundStyle(Theme.ink)
                    // El trazo mide lo que la palabra: con la letra grande, uno corto quedaba bajo la
                    // primera letra como un subrayado sin querer (ronda 4, A35).
                    .frame(minHeight: large ? Theme.Size.toolTab : Theme.Size.tapTarget)
                    .overlay(alignment: .bottom) { selectedMark }
                Image(systemName: "chevron.down")
                    .font(.footnoteStrong)
                    .foregroundStyle(Theme.secondaryInk)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Filtro: \(title(selection))")
        .accessibilityHint("Elige otro filtro")
    }

    /// El trazo verde bajo la elegida, del ancho de su palabra (ronda 4, A35).
    private var selectedMark: some View {
        Capsule()
            .fill(Theme.accent)
            .frame(maxWidth: .infinity)
            .frame(height: Theme.Size.tabMark.height)
    }

    private var row: some View {
        HStack(spacing: Theme.Space.xl) {
            ForEach(items) { item in
                let selected = item == selection
                Button { withAnimation(Theme.Motion.unlessReduced(Theme.Motion.select, reduceMotion)) { selection = item } } label: {
                    Text(title(item))
                        .font(large ? .bodyMedium : .subheadlineMedium)
                        .foregroundStyle(selected ? Theme.ink : Theme.secondaryInk)
                        .frame(minHeight: large ? Theme.Size.toolTab : Theme.Size.tapTarget)
                        .overlay(alignment: .bottom) {
                            if selected { selectedMark.matchedGeometryEffect(id: "trazo", in: mark) }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}

/// Lo que dice un menú de un renglón de filtros («Español ⌄», «Desde 2000 ⌄»): su valor y una flechita, sin cápsula.
/// Lo puesto va en tinta; lo de fábrica, en gris (así se sabe qué filtra sin abrir nada).
struct MenuValueLabel: View {
    let text: String
    /// Qué filtra (idioma, formato…), en dibujo: se reconoce sin leer.
    var systemImage: String? = nil
    let active: Bool

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.footnoteStrong)
                    .foregroundStyle(active ? Theme.accent : Theme.secondaryInk)
                    .accessibilityHidden(true)
            }
            // Todos en tinta: en gris, los de fábrica parecían apagados. El que cambiaste lleva su dibujo en verde.
            Text(text).lineLimit(1)
                .font(.subheadlineMedium)
                .foregroundStyle(Theme.ink)
            Image(systemName: "chevron.down")
                .font(.footnoteStrong)
                .foregroundStyle(Theme.secondaryInk)
        }
        .frame(minHeight: Theme.Size.tapTarget)
        .contentShape(Rectangle())
    }
}

