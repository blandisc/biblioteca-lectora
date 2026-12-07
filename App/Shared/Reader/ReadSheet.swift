import LectoraCore
import SwiftUI

extension View {
    /// La tarjeta de «Aa», la misma en el libro, el PDF y el cómic: se abre ya a la altura de lo que trae, con
    /// su asa arriba y sin ✕; al cambiar lo de adentro, crece o se encoge con `Theme.Motion.sheet`, pegada
    /// arriba, y lo nuevo aparece desde abajo. Si no cabe en `Window.peekSheetShare` de la ventana, abre a esa
    /// altura y se desplaza. Con la letra más grande, a todo lo alto (5 dic 2026: la del PDF abría a media
    /// pantalla y luego brincaba a su alto).
    /// `paper`: el papel de la tarjeta, el mismo fondo que elegiste para leer (hoja y panel).
    func readSheet(paper: Color? = nil) -> some View { modifier(ReadSheet(paper: paper)) }
}

private struct ReadSheet: ViewModifier {
    let paper: Color?
    @Environment(\.openerHeight) private var openerHeight
    @Environment(\.closePanel) private var inPanel
    @Environment(\.panelBelowClock) private var panelBelowClock
    @State private var panelHeight: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var tall = false
    @State private var detent = PresentationDetent.height(Theme.Size.appearanceSheet)
    @State private var detents: Set<PresentationDetent> = [.height(Theme.Size.appearanceSheet)]
    @State private var measured = false

    func body(content: Content) -> some View {
        if inPanel != nil {
            // En una página o en la mitad de abajo del Duo (abierto de pie): la tarjeta mide lo que trae
            // (`PanelIdealHeight`), se desplaza si no cabe, baja lo que ocupa la hora y no se estira de
            // orilla a orilla. Antes medía justo la mitad, no se desplazaba y sus mosaicos se estiraban.
            ScrollView {
                content
                    .frame(maxWidth: Theme.Size.readingPanel)
                    .frame(maxWidth: .infinity)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { panelHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .preference(key: PanelIdealHeight.self, value: panelHeight + Theme.Space.xxl)
            .contentMargins(.top, panelBelowClock ? ReadSheetClock.inset : 0, for: .scrollContent)
            .background((paper ?? Theme.paper).ignoresSafeArea())
        } else if typeSize.isAccessibilitySize {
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
            // Lo que se desplaza bajo la orilla se desvanece, como en las hojas de iOS, en vez de cortarse.
            .scrollEdgeEffectStyle(.soft, for: .vertical)
            .frame(minHeight: Theme.Size.collapsed, maxHeight: .infinity, alignment: .top)
            .presentationDetents(detents, selection: $detent)
            .presentationDragIndicator(.visible)
            // Deslizar adentro mueve lo de adentro: antes la tarjeta brincaba a pantalla completa.
            .presentationContentInteraction(.scrolls)
            .modifier(SheetPaper(color: paper))
        }
    }

    private func resize(to height: CGFloat) {
        // Una medida en cero (antes de acomodarse) dejaba la tarjeta sin alto: no se veía.
        guard height > 0 else { return }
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

/// El papel de la tarjeta como hoja: el del fondo que elegiste (Blanco, Noche…); sin él, el de la app.
private struct SheetPaper: ViewModifier {
    let color: Color?
    func body(content: Content) -> some View {
        if let color { content.presentationBackground(color) } else { content }
    }
}

/// Lo que ocupa la hora arriba de la ventana: un panel que empieza en la orilla la baja.
enum ReadSheetClock {
    static var inset: CGFloat {
        #if os(iOS)
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows).first(where: \.isKeyWindow)?.safeAreaInsets.top ?? 0
        #else
        0
        #endif
    }
}
