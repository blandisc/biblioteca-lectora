import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

// MARK: - Sesiones de lectura

/// Cómo se escriben los números de una sesión.
enum ReadingFormat {
    /// «840», «4,4 mil», «1,1 M».
    static func words(_ count: Int) -> String {
        count.formatted(.number.notation(.compactName).precision(.fractionLength(0...1)).locale(.gabineteNumbers))
    }

    /// «19:37» (minutos y segundos), para la sesión en curso.
    static func clock(_ seconds: TimeInterval) -> String {
        let total = Swift.max(0, seconds.safeInt ?? 0)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    /// El año en números romanos (MMXXVI), para el rótulo del diario.
    static func roman(_ number: Int) -> String {
        let table: [(Int, String)] = [(1000, "M"), (900, "CM"), (500, "D"), (400, "CD"), (100, "C"), (90, "XC"),
                                      (50, "L"), (40, "XL"), (10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")]
        var rest = number
        var text = ""
        for (value, letters) in table {
            while rest >= value { text += letters; rest -= value }
        }
        return text
    }

    /// «20 min», «1 h 21 min».
    static func duration(_ seconds: TimeInterval) -> String {
        let minutes = Swift.max(0, (seconds / 60).safeInt ?? 0)
        if minutes < 60 { return "\(minutes) min" }
        return minutes % 60 == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(minutes % 60) min"
    }
}

/// Una sola cifra protagonista. El contexto baja entero en las columnas angostas.
struct ReadingHeadline: View {
    let value: String
    let context: [String]
    private var figure: AttributedString {
        FigureRuns.split(value).reduce(into: AttributedString()) { result, run in
            var part = AttributedString(run.text)
            part.font = run.isFigure ? .readingDuration : .rowTitleMedium
            part.foregroundColor = run.isFigure ? Theme.ink : Theme.secondaryInk
            result += part
        }
    }

    var body: some View {
        VStack(spacing: Theme.Space.s) {
            Text(figure)
                .fixedSize(horizontal: false, vertical: true)
            DotLine(parts: context, alignment: .center)
                .font(.body)
                .foregroundStyle(Theme.secondaryInk)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Tres números grandes en serif con su leyenda («4,4 mil · palabras»).
struct StatTrio: View {
    struct Item: Identifiable {
        let value: String
        let label: String
        var id: String { label }
    }

    let items: [Item]
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.windowLayout) private var window

    var body: some View {
        // Con la letra más grande, una cifra bajo otra: en un tercio de pantalla «6,5 mil» se
        // cortaba en «6,5…» y «PALABRAS» se partía a media palabra (auditoría 2).
        let stacked = typeSize.isAccessibilitySize
        // Lado a lado, cada cifra con su aire: sin él «PALABRAS/MIN» tocaba la orilla y las cifras se
        // juntaban (ronda 3, A49).
        AdaptiveStack(rowAlignment: .top, spacing: stacked ? Theme.Space.l : Theme.Space.s) {
            ForEach(items) { item in
                VStack(alignment: stacked ? .leading : .center, spacing: Theme.Space.xs) {
                    // En una ventana baja, la cifra de la ventana baja: en la columna del Duo cerrado
                    // acostado «6,5 mil», «13 min» y «231» casi se tocaban (ronda 10, A21).
                    Text(item.value)
                        .font(window.isShort ? .bookTitleShort : .bookTitle)
                        .monospacedDigit()
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Scale.labelMin)
                    // En un tercio de pantalla, la leyenda larga baja a otro renglón: antes
                    // «LIBROS TERMI…» se cortaba (UX-4c).
                    CapsText(text: item.label, lines: Theme.Size.labelLines)
                        .multilineTextAlignment(stacked ? .leading : .center)
                }
                .frame(maxWidth: .infinity, alignment: stacked ? .leading : .center)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// La sesión como una barra partida en sus etapas.
struct StageBar: View {
    let segments: [StageSegment]
    var height = Theme.Size.stageBar

    var body: some View {
        GeometryReader { geometry in
            let total = max(segments.reduce(0) { $0 + $1.duration }, 1)
            HStack(spacing: Theme.Size.stageGap) {
                ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                    Rectangle()
                        .fill(Theme.stage(segment.stage))
                        .frame(width: max(geometry.size.width * segment.duration / total - Theme.Size.stageGap, Theme.Size.stageGap))
                }
            }
        }
        .frame(height: height)
        .clipShape(Capsule())
        .accessibilityHidden(true)
    }
}

/// Duración acumulada en cada rango de lectura continua.
struct StageLegend: View {
    let seconds: (ReadingStage) -> TimeInterval

    var body: some View {
        FlowRow {
            ForEach(ReadingStage.allCases.reversed(), id: \.self) { stage in
                let time = seconds(stage)
                if time >= 30 {
                    HStack(spacing: Theme.Space.xs) {
                        RoundedRectangle(cornerRadius: Theme.Radius.cover)
                            .fill(Theme.stage(stage))
                            .frame(width: Theme.Size.legendSwatch, height: Theme.Size.legendSwatch)
                            // «Interrumpida» es del color de las pistas: sin su filo no se veía (ronda 3, A53).
                            .overlay { RoundedRectangle(cornerRadius: Theme.Radius.cover).stroke(Theme.tertiaryInk, lineWidth: Theme.Size.hairline) }
                        DotLine(parts: [stage.title, time < 60 ? "menos de 1 min" : ReadingFormat.duration(time)])
                    }
                }
            }
        }
        .font(.caption)
        .foregroundStyle(Theme.secondaryInk)
    }
}

/// Fila que pasa a la siguiente línea cuando no cabe: las piezas que caben se quedan y solo las demás bajan (antes
/// bajaban todas, una por renglón). Nunca se corta en la orilla (los filtros de «Internet» decían «Cualqu…»).
struct FlowRow<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        WrapLayout(spacing: Theme.Space.l, lineSpacing: Theme.Space.xs) { content }
    }
}

private struct WrapLayout: Layout {
    let spacing: CGFloat
    let lineSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let lines = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = lines.map(\.height).reduce(0, +) + lineSpacing * CGFloat(max(lines.count - 1, 0))
        return CGSize(width: proposal.width ?? (lines.map(\.width).max() ?? 0), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for line in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in line.items {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y + (line.height - size.height) / 2), proposal: .unspecified)
                x += size.width + spacing
            }
            y += line.height + lineSpacing
        }
    }

    private struct Line { var items: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Line] {
        var lines = [Line()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            var line = lines[lines.count - 1]
            if !line.items.isEmpty && line.width + spacing + size.width > width {
                lines.append(Line())
                line = Line()
            }
            line.width = line.items.isEmpty ? size.width : line.width + spacing + size.width
            line.height = max(line.height, size.height)
            line.items.append(index)
            lines[lines.count - 1] = line
        }
        return lines
    }
}

/// Cada tramo tiene su hora de inicio, duración y escala común. La pausa queda fuera.
struct StageChart: View {
    let session: ReadingSession
    @State private var expanded = false

    var body: some View {
        let runs = session.readingRuns
        let maximum = runs.map { $0.seconds }.max() ?? 0
        let count = expanded ? runs.count : min(Theme.Lists.detailSessions, runs.count)
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            AdaptiveStack {
                Text("Inicio")
                Spacer(minLength: 0)
                Text("Duración")
            }
            .font(.footnoteMedium)
            .foregroundStyle(Theme.secondaryInk)
            ForEach(0..<count, id: \.self) { index in
                let run = runs[index]
                AdaptiveStack(spacing: Theme.Space.l) {
                    Text(run.start.es(.dateTime.hour().minute()))
                        .foregroundStyle(Theme.secondaryInk)
                    ThinProgress(value: run.seconds / max(1, maximum), height: Theme.Size.stageBar)
                        .accessibilityHidden(true)
                    Text(ReadingFormat.clock(run.seconds))
                        .font(.bodyMedium)
                        .foregroundStyle(Theme.ink)
                }
                .font(.body)
                .monospacedDigit()
                .accessibilityElement(children: .combine)
            }
            if runs.count > Theme.Lists.detailSessions {
                TextAction(title: expanded ? "Ver menos" : "Ver todos los tramos") { expanded.toggle() }
                    .frame(minHeight: Theme.Size.tapTarget)
            }
        }
    }
}

/// El contador de palabras del lector: discreto, en verde hoja, abajo a la izquierda.
struct WordCounter: View {
    let words: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Space.s) {
                Circle().fill(Theme.accent).frame(width: Theme.Size.legendSwatch, height: Theme.Size.legendSwatch)
                Text(ReadingFormat.words(words))
                    .monospacedDigit()
            }
            .font(.captionStrong)
            .foregroundStyle(Theme.accent)
            .padding(.horizontal, Theme.Space.rowY)
            .frame(minHeight: Theme.Size.tapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("\(words.counted("palabra", "palabras")) en esta sesión. Ver la sesión")
    }
}
