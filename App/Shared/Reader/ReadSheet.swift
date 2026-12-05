import LectoraCore
import SwiftUI

extension View {
    /// La tarjeta de «Aa», la misma en el libro, el PDF y el cómic: se abre ya a la altura de lo que trae, con
    /// su asa arriba y sin ✕; al cambiar lo de adentro, crece o se encoge con `Theme.Motion.sheet`, pegada
    /// arriba, y lo nuevo aparece desde abajo. Si no cabe en `Window.peekSheetShare` de la ventana, abre a esa
    /// altura y se desplaza. Con la letra más grande, a todo lo alto (5 dic 2026: la del PDF abría a media
    /// pantalla y luego brincaba a su alto).
    func readSheet() -> some View { modifier(ReadSheet()) }
}

private struct ReadSheet: ViewModifier {
    @Environment(\.openerHeight) private var openerHeight
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var tall = false
    @State private var detent = PresentationDetent.height(Theme.Size.appearanceSheet)
    @State private var detents: Set<PresentationDetent> = [.height(Theme.Size.appearanceSheet)]
    @State private var measured = false

    func body(content: Content) -> some View {
        if typeSize.isAccessibilitySize {
            ScrollView { content }
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        } else {
            ScrollView {
                content
                    // Nunca se aprieta: mientras la hoja cambia de alto, los textos que se encogen para caber
                    // se achicaban y volvían a crecer.
                    .fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { resize(to: $0) }
            }
            .scrollDisabled(!tall)
            .scrollBounceBehavior(.basedOnSize)
            .frame(minHeight: Theme.Size.collapsed, maxHeight: .infinity, alignment: .top)
            .presentationDetents(detents, selection: $detent)
            .presentationDragIndicator(.visible)
        }
    }

    private func resize(to height: CGFloat) {
        let share = openerHeight <= Theme.Window.peekSheetSmallWindow ? Theme.Window.peekSheetShareSmall : Theme.Window.peekSheetShare
        let peek = WindowLayout.peekSheet(content: height, opener: openerHeight, share: share)
        tall = peek.tall
        let target = PresentationDetent.height(peek.height)
        // Más alta que su tope, también se puede subir a todo lo alto.
        let settled: Set<PresentationDetent> = tall ? [target, .large] : [target]
        // Ya la subiste a todo lo alto: se queda ahí.
        guard target != detent, !(tall && detent == .large) else { detents = settled; return }
        // Al abrir, sin animación: la hoja sale ya con su alto.
        guard measured else { measured = true; detents = settled; detent = target; return }
        detents = settled.union([detent])
        Task { @MainActor in
            withAnimation(Theme.Motion.sheet) { detent = target }
            try? await Task.sleep(for: .seconds(Theme.Motion.sheetSettle))
            if detent == target { detents = settled }
        }
    }
}
