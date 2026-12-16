import SwiftUI

/// Una tarjeta que sube desde abajo, sin hoja del sistema (el pie del libro se va mientras está): papel, esquinas de
/// tarjeta, el asa arriba y se baja con el dedo o con lo que tenga adentro (`closePanel`). Para cuando una hoja
/// del sistema taparía algo que debe seguir a la vista (lectura guiada, 9 dic 2026).
struct FloatingCard<Content: View>: View {
    var paper: Color = Theme.paper
    var docked = false
    let close: () -> Void
    @ViewBuilder let content: Content
    @State private var drag: CGFloat = 0

    private var outline: UnevenRoundedRectangle {
        let bottom: CGFloat = docked ? 0 : Theme.Radius.panel
        return UnevenRoundedRectangle(topLeadingRadius: Theme.Radius.panel, bottomLeadingRadius: bottom,
                                      bottomTrailingRadius: bottom, topTrailingRadius: Theme.Radius.panel)
    }

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(Theme.track)
                .frame(width: Theme.Size.grabber.width, height: Theme.Size.grabber.height)
                .padding(.top, Theme.Space.s)
                .accessibilityHidden(true)
            content
                .padding(.bottom, docked ? 0 : Theme.Space.xl)
        }
        .frame(maxWidth: .infinity)
        .background(paper, in: outline)
        // Su filo finísimo, como el aviso de una página (C7): en oscuro la sombra no se ve y la tarjeta
        // se perdía sobre la página del libro (14 dic 2026).
        .overlay {
            outline
                .strokeBorder(Theme.track, lineWidth: Theme.Size.hairline)
        }
        .clipShape(outline)
        .compositingGroup()
        .shadow(color: Theme.shade(Theme.CoverArt.crispShadow, dark: Theme.CoverArt.crispShadowDark), radius: Theme.CoverArt.crispShadowRadius, y: Theme.Space.xs)
        .contentShape(outline)
        .gesture(docked ? nil : dismissDrag)
        .overlay(alignment: .top) {
            if docked {
                // El asa se arrastra sin capturar el desplazamiento de los ajustes.
                Color.clear
                    .frame(height: Theme.Size.tapTarget)
                    .contentShape(Rectangle())
                    .gesture(dismissDrag)
                    .accessibilityHidden(true)
            }
        }
        .offset(y: max(0, drag))
        .environment(\.closePanel, CloseButton.Action(action: close))
        .accessibilityAction(.escape) { close() }
    }

    private var dismissDrag: some Gesture {
        DragGesture()
            .onChanged { drag = $0.translation.height }
            .onEnded { value in
                if value.predictedEndTranslation.height > Theme.Space.xxxl { close() }
                withAnimation(Theme.Motion.standard) { drag = 0 }
            }
    }
}
