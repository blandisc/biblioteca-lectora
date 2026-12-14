import SwiftUI

/// Una tarjeta que sube desde abajo, sin hoja del sistema (el pie del libro se va mientras está): papel, esquinas de
/// tarjeta, el asa arriba y se baja con el dedo o con lo que tenga adentro (`closePanel`). Para cuando una hoja
/// del sistema taparía algo que debe seguir a la vista (lectura guiada, 9 dic 2026).
struct FloatingCard<Content: View>: View {
    let close: () -> Void
    @ViewBuilder let content: Content
    @State private var drag: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(Theme.track)
                .frame(width: Theme.Size.grabber.width, height: Theme.Size.grabber.height)
                .padding(.top, Theme.Space.s)
                .accessibilityHidden(true)
            content
                .padding(.bottom, Theme.Space.xl)
        }
        .frame(maxWidth: .infinity)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: Theme.Radius.panel, style: .continuous))
        // Su filo finísimo, como el aviso de una página (C7): en oscuro la sombra no se ve y la tarjeta
        // se perdía sobre la página del libro (14 dic 2026).
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.panel, style: .continuous)
                .strokeBorder(Theme.track, lineWidth: Theme.Size.hairline)
        }
        .shadow(color: Theme.shade(Theme.CoverArt.crispShadow, dark: Theme.CoverArt.crispShadowDark), radius: Theme.CoverArt.crispShadowRadius, y: Theme.Space.xs)
        .offset(y: max(0, drag))
        .gesture(
            DragGesture()
                .onChanged { drag = $0.translation.height }
                .onEnded { value in
                    if value.predictedEndTranslation.height > Theme.Space.xxxl { close() }
                    withAnimation(Theme.Motion.standard) { drag = 0 }
                }
        )
        .environment(\.closePanel, CloseButton.Action(action: close))
        .accessibilityAction(.escape) { close() }
    }
}
