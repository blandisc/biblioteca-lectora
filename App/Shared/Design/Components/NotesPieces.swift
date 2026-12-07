import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

// MARK: - Notas

/// Fila de nota en el Cuaderno y en la ficha: título en serif, las primeras
/// líneas y, abajo, la fecha y los libros que enlaza (en verde).
struct NoteRow: View {
    let note: Note
    /// Detalle en lugar de los libros enlazados («1 cita»).
    var detail: String? = nil
    /// Al buscar: el pasaje de la nota donde aparece, con lo buscado en verde.
    var match: String? = nil
    /// ¿Está ese libro en tu biblioteca? Los que no, se ven en gris (no son enlace).
    var isInLibrary: (String) -> Bool = { _ in true }
    @Environment(\.dynamicTypeSize) private var typeSize

    /// El pasaje donde aparece lo buscado, sin el título (que ya va arriba): con él, el resultado
    /// decía «Ideas sueltas El cuento…» (ronda 3 del Duo, A14).
    private var preview: String {
        guard let match else { return note.preview }
        return Found.excerpt(note.plainBody, around: match) ?? note.preview
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xxs) {
            // Con la letra más grande, el título y la fecha con sus libros en dos renglones.
            let lines = typeSize.isAccessibilitySize ? Theme.Size.labelLines : 1
            WholeWordsText(Found.marked(note.title, match))
                .font(.rowTitle)
                .foregroundStyle(Theme.ink)
                .lineLimit(lines)
            if !preview.isEmpty {
                // Cortada entre palabras: «…el nar…» a media palabra (ronda 3 del Duo, A13).
                WordTailText(Found.marked(preview, match), lines: Theme.Size.summaryLines)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryInk)
            }
            meta
                .font(.captionMedium)
                .spaced(Theme.Tracking.caps, note.bookLinks.joined())
                .monospacedDigit()
                .lineLimit(lines)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Theme.Space.l)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { Hairline() }
    }

    private var meta: Text {
        let date = Text(NoteRow.day(note.modifiedAt).uppercased()).foregroundStyle(Theme.secondaryInk)
        if let detail {
            return Text("\(date)\u{00A0}· \(Text(detail.uppercased()))").foregroundStyle(Theme.secondaryInk)
        }
        let links = note.bookLinks
        guard !links.isEmpty else { return date }
        // En verde solo los libros que están en tu biblioteca: uno que no está no es enlace (RB-7b).
        return links.enumerated().reduce(date) { text, link in
            let found = isInLibrary(link.element)
            let linked = Text(link.element.uppercased()).foregroundStyle(found ? Theme.highlight : Theme.secondaryInk)
            return Text("\(text)\u{00A0}· \(linked)").foregroundStyle(Theme.secondaryInk)
        }
    }

    /// «Hoy», «Ayer» o «3 nov».
    static func day(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Hoy" }
        if calendar.isDateInYesterday(date) { return "Ayer" }
        return date.esDayMonth
    }
}

/// Una nota leída: el título grande, párrafos en serif y citas con la raya
/// verde. Los `[[Libro]]` y «ir al pasaje» son enlaces (los abre `openURL`).
struct NoteBody: View {
    let text: String
    /// Si el título de un `[[Libro]]` está en tu biblioteca. Uno que no está se lee como texto
    /// normal, sin verde ni toque (RB-7b, 26 nov 2026: se veía como enlace y no hacía nada).
    var hasBook: (String) -> Bool = { _ in true }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            ForEach(Array(NoteMarkdown.blocks(text).enumerated()), id: \.offset) { index, block in
                switch block {
                case .heading(let title):
                    WholeWordsText(title)
                        .font(index == 0 ? Font.bookTitle : Font.rowTitleStrong)
                        .padding(.bottom, index == 0 ? Theme.Space.xs : 0)
                case .paragraph(let paragraph):
                    Text(inline(paragraph))
                        .font(.prose)
                        .lineSpacing(Theme.Space.xs)
                case .quote(let quote):
                    quoteView(quote)
                case .code(let code):
                    // Tal cual, renglón por renglón y sin enlaces: es tuyo (auditoría 6). Un renglón
                    // largo no se parte («joined(sepa-/rator:», auditoría 8): el bloque corre de lado.
                    ScrollView(.horizontal) {
                        Text(verbatim: code)
                            .font(.code)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(Theme.Space.s)
                    }
                    .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
                }
            }
        }
        .foregroundStyle(Theme.ink)
        .tint(Theme.accent)
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
    }

    /// La cita y, si la última línea empieza con «—», su fuente en pequeño.
    private func quoteView(_ quote: String) -> some View {
        var lines = quote.components(separatedBy: "\n")
        let source = lines.last?.hasPrefix("—") == true ? lines.removeLast() : nil
        return VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(inline(lines.joined(separator: "\n")))
                .font(.quote)
                .lineSpacing(Theme.Space.xs)
            if let source {
                Text(inline(String(source.dropFirst()).trimmingCharacters(in: .whitespaces)))
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryInk)
            }
        }
        .padding(.leading, Theme.Space.rowGap)
        .overlay(alignment: .leading) {
            Rectangle().fill(Theme.highlight).frame(width: Theme.Size.quoteRule)
        }
    }

    private func inline(_ markdown: String) -> AttributedString {
        Self.inline(markdown, hasBook: hasBook)
    }

    static func inline(_ markdown: String, hasBook: (String) -> Bool = { _ in true }) -> AttributedString {
        let resolved = NoteMarkdown.resolvingLinks(markdown)
        var text = (try? AttributedString(markdown: resolved, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(markdown)
        for run in text.runs {
            guard let url = run.link, case .book(let title) = NoteMarkdown.target(of: url), !hasBook(title) else { continue }
            text[run.range].link = nil
        }
        return text
    }
}
