import LectoraCore
import SwiftUI

/// En continuo, cuánto jalas en la orilla del capítulo: `dir` 1 abajo (al siguiente), -1 arriba (al
/// anterior), 0 sin jalar; `progress` de 0 a 1. Lo manda el lector web (`pull`).
final class ChapterPull: ObservableObject {
    @Published var dir = 0
    @Published var progress = 0.0
    /// El nombre del capítulo al que vas, si el índice lo tiene.
    @Published var title: String?
    /// Ya jalaste lo bastante: pasa de capítulo.
    var full: Bool { progress >= 1 }
}

/// «Siguiente capítulo» (o «Capítulo anterior») en la orilla hacia donde jalas, como «jalar para
/// actualizar»: aparece con lo que jalas, su anillo se llena y, lleno, el lector pasa de capítulo.
/// No brinca (Duo cerrado, 6 dic 2026): mide siempre lo mismo a lo ancho (`Theme.Size.readingPanel`), aparta
/// el lugar de su letrero más largo y, al soltar, se desvanece en la orilla donde estaba.
struct ChapterPullHint: View {
    @ObservedObject var pull: ChapterPull
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// La última orilla: al soltar (`dir` 0) el aviso se va desde ahí, sin cruzar la pantalla.
    @State private var lastDown = true

    var body: some View {
        let shown = pull.dir != 0 && pull.progress > 0
        let down = pull.dir == 0 ? lastDown : pull.dir > 0
        // Una parte del libro se llama parte, no capítulo («Maneras de amar»).
        let part = pull.title.map(ChapterHeading.isPart) ?? false
        let noun = part ? "parte" : "capítulo"
        let label = pull.full ? (down ? (part ? "Pasando a la siguiente" : "Pasando al siguiente") : "Regresando")
                              : (down ? "Siguiente \(noun)" : (part ? "Parte anterior" : "Capítulo anterior"))
        let shownTitle = pull.title.map { ChapterHeading.split($0)?.title ?? $0 }
        VStack {
            if shown {
                HStack(spacing: Theme.Space.s) {
                    ZStack {
                        Circle().stroke(Theme.track, lineWidth: Theme.Size.quoteRule)
                        Circle().trim(from: 0, to: pull.progress)
                            .stroke(Theme.ink, style: StrokeStyle(lineWidth: Theme.Size.quoteRule, lineCap: .round))
                            .rotationEffect(Theme.Size.ringStart)
                        Image(systemName: down ? "arrow.down" : "arrow.up").font(.badge)
                    }
                    .frame(width: Theme.Size.pullRing, height: Theme.Size.pullRing)
                    VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                        // El letrero cambia sin mover el aviso: el lugar es el del más largo.
                        ZStack(alignment: .leading) {
                            Text("Pasando a la siguiente").hidden()
                            Text(label).contentTransition(.opacity)
                        }
                        .font(.footnoteMedium)
                        .lineLimit(1)
                        if let shownTitle {
                            Text(shownTitle).font(.footnote).foregroundStyle(Theme.ink.opacity(Theme.Emphasis.glassText)).lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxWidth: Theme.Size.readingPanel)
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, Theme.Space.l)
                .padding(.vertical, Theme.Space.s)
                .glassPanel(cornerRadius: Theme.Radius.panel, clipped: false)
                .opacity(min(Theme.Emphasis.rest, pull.progress * Theme.Reader.pullFadeIn))
                .scaleEffect(pull.full ? Theme.Emphasis.knobGrow : Theme.Emphasis.rest)
                .transition(.opacity)
                .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: down ? .bottom : .top)
        .padding(.vertical, Theme.Space.xxl)
        .animation(Theme.Motion.unlessReduced(Theme.Motion.select, reduceMotion), value: pull.full)
        .animation(Theme.Motion.unlessReduced(Theme.Motion.ringFill, reduceMotion), value: shown)
        .padding(.horizontal, Theme.Space.l)
        .allowsHitTesting(false)
        .onChange(of: pull.dir) { _, dir in if dir != 0 { lastDown = dir > 0 } }
    }
}
