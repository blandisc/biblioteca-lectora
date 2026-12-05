import SwiftUI

/// En continuo, cuánto jalas en la orilla del capítulo: `dir` 1 abajo (al siguiente), -1 arriba (al
/// anterior), 0 sin jalar; `progress` de 0 a 1. Lo manda el lector web (`pull`).
final class ChapterPull: ObservableObject {
    @Published var dir = 0
    @Published var progress = 0.0
    /// Ya jalaste lo bastante: pasa de capítulo.
    var full: Bool { progress >= 1 }
}

/// «Siguiente capítulo» (o «Capítulo anterior») en la orilla hacia donde jalas, como «jalar para
/// actualizar»: aparece con lo que jalas, su anillo se llena y, lleno, el lector pasa de capítulo.
struct ChapterPullHint: View {
    @ObservedObject var pull: ChapterPull
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let shown = pull.dir != 0 && pull.progress > 0
        let down = pull.dir > 0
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
                    Text(down ? "Siguiente capítulo" : "Capítulo anterior").font(.footnoteMedium)
                }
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
        .allowsHitTesting(false)
    }
}
