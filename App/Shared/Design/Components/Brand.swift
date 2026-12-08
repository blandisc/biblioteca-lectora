import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

// MARK: - Marca

/// «GABINETE» en mayúsculas romanas, centrado arriba de la Mesa.
struct BrandMark: View {
    var alignment: Alignment = .center

    var body: some View {
        Text("GABINETE")
            .font(.brandMark)
            .spaced(Theme.Tracking.brandMark, "GABINETE")
            .foregroundStyle(Theme.ink)
            // La marca es una palabra: si no cabe se achica un poco, nunca se parte.
            .lineLimit(1)
            .minimumScaleFactor(Theme.Emphasis.labelMinScale)
            .frame(maxWidth: .infinity, alignment: alignment)
            .accessibilityAddTraits(.isHeader)
            .dynamicTypeSize(...Theme.Letter.brandLargest)
    }
}

/// Encabezado de la Mesa (MT-F, 25 nov 2026): el nombre a la izquierda, la fecha de hoy
/// a la derecha y, debajo, una línea finísima que acaba en un trazo verde. El encabezado
/// de una libreta fina, vuelto pantalla.
struct DeskHeader: View {
    var date = Date()
    /// El «+» de agregar libros (EN2); sin él, apagado (bajando tu biblioteca de iCloud).
    var add: (() -> Void)? = nil

    /// «MIÉ · 25 NOV».
    private var dateLine: String {
        let day = date.es(.dateTime.weekday(.abbreviated))
        let month = date.es(.dateTime.day().month(.abbreviated))
        return "\(day) · \(month)".replacingOccurrences(of: ".", with: "").uppercased()
    }

    var body: some View {
        #if os(macOS)
        // En la Mac la Mesa ya se llama así en la barra de la ventana: sin encabezado repetido (MX-B).
        EmptyView()
        #else
        VStack(spacing: Theme.Space.s) {
            HStack(alignment: .center, spacing: Theme.Space.s) {
                // Con la letra más grande, la fecha baja bajo el nombre (antes «GABI / NETE»); y si en una
                // columna angosta no caben los dos, también: la marca nunca se corta («GABINE…», ronda 3, A6).
                ViewThatFits(in: .horizontal) {
                    AdaptiveStack(rowAlignment: .firstTextBaseline, spacing: Theme.Space.s) {
                        BrandMark(alignment: .leading)
                        CapsText(text: dateLine)
                            .layoutPriority(1)
                    }
                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        BrandMark(alignment: .leading)
                        CapsText(text: dateLine)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                // Agregar también desde la Mesa (EN2), sin acento: el verde es de la Biblioteca.
                IconButton(systemImage: "plus", label: "Agregar libros") { add?() }
                    .disabled(add == nil)
                // El engrane de Ajustes, como en las otras pestañas (AJ1).
                SettingsButton()
            }
            Hairline()
                .overlay(alignment: .trailing) {
                    Capsule()
                        .fill(Theme.accent)
                        .frame(width: Theme.Size.deskMark.width, height: Theme.Size.deskMark.height)
                }
        }
        // La marca nunca más chica que la fecha (ronda 5, A5).
        .dynamicTypeSize(...Theme.Letter.headerLargest)
        #endif
    }
}

/// Rótulo de sección en mayúsculas romanas pequeñas («EN LA MESA»).
struct SectionLabel: View {
    let text: String
    /// Sobre el vidrio del lector va en tinta tenue; en las pantallas, el gris de siempre.
    var tone: Color = Theme.secondaryInk

    var body: some View {
        Text(lettered)
            .font(.sectionLabel)
            .spaced(Theme.Tracking.sectionLabel, text)
            .foregroundStyle(tone)
            // Un título largo (o la letra más grande) no se vuelve una columna de versalitas.
            .lineLimit(Theme.Size.labelLines)
            .accessibilityAddTraits(.isHeader)
            .dynamicTypeSize(...Theme.Letter.headerLargest)
    }

    /// Las letras en romanas y las cifras en la letra de la interfaz: en Cinzel «Nº 1» se leía «Nº I».
    /// Las cifras y el «Nº» van juntos, sin el espaciado de las letras: «Nº 11» se leía «N º 1 1»
    /// (ronda 6, A10). Lo que dice el texto manda sobre `.spaced`.
    private var lettered: AttributedString {
        var whole = FigureRuns.split(text.uppercased()).reduce(into: AttributedString()) { whole, run in
            var part = AttributedString(run.text)
            if run.isFigure {
                part.font = .sectionFigures
                part.tracking = Theme.Tracking.none
            }
            whole += part
        }
        if let number = whole.range(of: "Nº") { whole[number].tracking = Theme.Tracking.none }
        return whole
    }
}

extension View {
    /// Letras espaciadas, solo si la escritura lo aguanta (`String.isSpaceable`). Todo
    /// espaciado de la app pasa por aquí: un título en árabe queda junto, como se escribe.
    func spaced(_ amount: CGFloat, _ text: String) -> some View {
        tracking(text.isSpaceable ? amount : 0)
    }
}

/// Versalitas de interfaz: mayúsculas chicas, espaciadas, con cifras del mismo ancho
/// para que nada baile («32 LIBROS · 32 EN ESTE IPHONE», «MIÉ · 25 NOV»). Toda versalita
/// de la app sale de aquí.
struct CapsText: View {
    let text: String
    var tone: Color = Theme.secondaryInk
    /// Un conteo que puede crecer («Buscando datos en internet…») baja a otro renglón.
    var lines = 1
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Text(text.uppercased())
            .font(.captionMedium)
            .spaced(Theme.Tracking.caps, text)
            .monospacedDigit()
            .foregroundStyle(tone)
            // Con la letra más grande baja de renglón en vez de cortarse.
            .lineLimit(typeSize.isAccessibilitySize ? nil : lines)
            // Un rótulo crece hasta AX1: con AX5 «18 LIBROS», «TÍTULO» y «LETRA» llenaban la pantalla de
            // la Biblioteca y no se veía ningún libro (ronda 5, A5).
            .dynamicTypeSize(...Theme.Letter.headerLargest)
    }
}

/// Cómo se anuncia toda sección (regla 3): versalitas, una línea finísima hasta la orilla y,
/// si hace falta, lo que va a la derecha: una acción, una cifra o cerrar («NOTAS ——— Nota
/// nueva»). Separa sin cajas. Antes había tres maneras (Cinzel sin línea, versalitas con
/// línea y texto gris a mano) y en la misma Mesa se veían dos (SD-2, 26 nov 2026).
struct SectionHeader<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: Trailing
    @Environment(\.dynamicTypeSize) private var typeSize

    /// La acción de la derecha no se parte en renglones: si no cabe junto al rótulo,
    /// baja a su propio renglón («Darlos por buenos» se partía en tres). Junto al rótulo no lo
    /// empuja hacia abajo: su toque (44 pt) cuelga sobre el renglón sin hacerlo más alto, así el
    /// rótulo de una página queda a la altura del título de la otra («ESTA SEMANA» caía 13 pt más
    /// abajo que «GABINETE» en la Mesa del Duo abierto, ronda 1).
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Theme.Space.l) {
                heading
                // Aparta su ancho; se dibuja encima, centrada en el renglón.
                trailing.fixedSize(horizontal: true, vertical: false).hidden().frame(height: Theme.Size.collapsed)
            }
            .overlay(alignment: .trailing) { trailing.fixedSize(horizontal: true, vertical: false) }
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                heading
                trailing
            }
        }
    }

    /// Con la letra más grande el rótulo ocupa dos renglones y la raya de al lado quedaba en un
    /// pedacito (auditoría 6): ahí va debajo, a todo lo ancho.
    @ViewBuilder
    private var heading: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                CapsText(text: title)
                    .accessibilityAddTraits(.isHeader)
                Hairline()
                    .accessibilityHidden(true)
            }
        } else {
            HStack(spacing: Theme.Space.l) {
                CapsText(text: title)
                    .layoutPriority(1)
                    .accessibilityAddTraits(.isHeader)
                Hairline()
                    .accessibilityHidden(true)
            }
        }
    }
}

extension SectionHeader where Trailing == EmptyView {
    init(_ title: String) {
        self.init(title: title) { EmptyView() }
    }
}
