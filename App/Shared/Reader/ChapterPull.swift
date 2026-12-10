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

/// CB-1 (Fernando, 7 dic 2026): el paso de capítulo es tinta sobre el papel, sin caja. Una raya crece
/// desde el centro al ritmo de lo que jalas; debajo, en versalitas, a dónde vas («Capítulo 4», «Siguiente
/// parte») y el nombre en cursiva. Llena, la raya se pone verde y suena un toque; nada cambia de lugar ni
/// de tamaño (el toque en la mano lo da el lector, `pullFeedback`). Mide siempre lo mismo a lo ancho (`Theme.Size.readingPanel`) y aparta el lugar de su
/// letrero más largo, así no brinca con el Duo abierto, cerrado, de pie o acostado; al soltar se
/// desvanece en la orilla donde estaba.
struct ChapterPullHint: View {
    @ObservedObject var pull: ChapterPull
    /// El papel del libro: detrás del aviso se funde hacia la orilla, sin caja, para que nunca se lea
    /// encima del texto (Duo cerrado acostado, 7 dic 2026).
    var paper: Color = Theme.paper
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// La última orilla: al soltar (`dir` 0) el aviso se va desde ahí, sin cruzar la pantalla.
    @State private var lastDown = true

    var body: some View {
        let shown = pull.dir != 0 && pull.progress > 0
        let down = pull.dir == 0 ? lastDown : pull.dir > 0
        // Una parte del libro se llama parte, no capítulo («Maneras de amar»).
        let part = pull.title.map(ChapterHeading.isPart) ?? false
        let split = pull.title.flatMap(ChapterHeading.split)
        let kicker = split?.kicker ?? (down ? (part ? "Siguiente parte" : "Siguiente capítulo")
                                            : (part ? "Parte anterior" : "Capítulo anterior"))
        let shownTitle = split?.title ?? pull.title
        VStack {
            if shown {
                VStack(spacing: Theme.Space.xs) {
                    // La raya: crece del centro; llena, verde.
                    Capsule() // ds-exception: forma del lector
                        .fill(pull.full ? Theme.action : Theme.ink)
                        .frame(width: Theme.Size.chapterLine * min(Theme.Emphasis.full, pull.progress), height: Theme.Size.quoteRule)
                        .frame(width: Theme.Size.chapterLine)
                    // El letrero no mueve el aviso: el lugar es el del más largo.
                    ZStack {
                        CapsText(text: "Siguiente capítulo").hidden()
                        CapsText(text: kicker)
                    }
                    if let shownTitle {
                        Text(shownTitle)
                            .font(.quote)
                            .foregroundStyle(Theme.ink)
                            .multilineTextAlignment(.center)
                            .lineLimit(Theme.Size.labelLines)
                    }
                }
                .frame(maxWidth: Theme.Size.readingPanel)
                .padding(down ? .top : .bottom, Theme.Space.xl)
                .frame(maxWidth: .infinity)
                .background {
                    VStack(spacing: 0) {
                        if down { PaperFade(paper: paper, toward: .top, height: Theme.Space.xl); paper } else { paper; PaperFade(paper: paper, toward: .bottom, height: Theme.Space.xl) }
                    }
                    .padding(down ? .bottom : .top, -Theme.Space.xxl)
                    .padding(.horizontal, -Theme.Space.l)
                }
                .opacity(min(Theme.Emphasis.full, pull.progress * Theme.Reader.pullFadeIn))
                .transition(.opacity)
                .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: down ? .bottom : .top)
        .padding(.vertical, Theme.Space.xxl)
        .animation(Theme.Motion.unlessReduced(Theme.Motion.ringFill, reduceMotion), value: shown)
        .animation(Theme.Motion.unlessReduced(Theme.Motion.standard, reduceMotion), value: pull.full)
        .padding(.horizontal, Theme.Space.l)
        .allowsHitTesting(false)
        .onChange(of: pull.dir) { _, dir in if dir != 0 { lastDown = dir > 0 } }
    }
}
