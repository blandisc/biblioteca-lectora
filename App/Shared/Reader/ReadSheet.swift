import LectoraCore
import SwiftUI

extension View {
    /// La tarjeta de «Aa», la misma en el libro, el PDF y el cómic: se abre ya a la altura de lo que trae, con
    /// su asa arriba y sin ✕; al cambiar lo de adentro, crece o se encoge con `Theme.Motion.sheet`, pegada
    /// arriba, y lo nuevo aparece desde abajo. Si no cabe en `Window.peekSheetShare` de la ventana, abre a esa
    /// altura y se desplaza. Con la letra más grande, a todo lo alto (5 dic 2026: la del PDF abría a media
    /// pantalla y luego brincaba a su alto).
    /// Un solo papel para todas: libro, cómic y PDF se ven igual (Fernando, 6 dic 2026).
    /// PC-2 (Fernando, 6 dic 2026): abierta como panel junto al libro, la tarjeta toma el tono del libro
    /// (sepia, noche) con `panelPaper`; en hoja, el papel único.
    func readSheet(panelPaper: Color? = nil) -> some View { modifier(ReadSheet(panelPaper: panelPaper)) }
}

private struct ReadSheet: ViewModifier {
    var panelPaper: Color?
    @Environment(\.openerHeight) private var openerHeight
    /// El de la tarjeta (el cómic la pone de noche), no el de la app.
    @Environment(\.colorScheme) private var scheme
    @Environment(\.closePanel) private var inPanel
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var tall = false
    @State private var detent = PresentationDetent.height(Theme.Size.appearanceSheet)
    @State private var detents: Set<PresentationDetent> = [.height(Theme.Size.appearanceSheet)]
    @State private var measured = false
    /// El aire de la barra de inicio que la hoja añade abajo. Lo de adentro ya cierra con su margen: si la
    /// hoja cabe, se descuenta y la tarjeta baja hasta la orilla (9 dic 2026: quedaba espacio muerto abajo).
    @State private var homeInset: CGFloat = 0
    @State private var lastAsked: CGFloat = 0

    func body(content: Content) -> some View {
        if let close = inPanel {
            ZStack(alignment: .bottom) {
                Theme.shade.opacity(Theme.Emphasis.ghost)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { close() }
                    .accessibilityLabel("Cerrar ajustes de lectura")
                    .accessibilityAddTraits(.isButton)
                FloatingCard(paper: panelPaper ?? Theme.paper, docked: true, close: { close() }) {
                    ViewThatFits(in: .vertical) {
                        content.fixedSize(horizontal: false, vertical: true)
                        ScrollView { content.fixedSize(horizontal: false, vertical: true) }
                            .scrollBounceBehavior(.basedOnSize)
                            .softScrollEdge()
                    }
                }
                .frame(maxWidth: Theme.Window.phoneWidth)
                .padding(.horizontal, Theme.Space.l)
                .padding(.top, max(ReadSheetClock.inset, Theme.Size.tapTarget))
            }
            .ignoresSafeArea(.container, edges: .bottom)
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
            .softScrollEdge()
            .frame(minHeight: Theme.Size.collapsed, maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea(.container, edges: tall ? [] : .bottom)
            // Por fuera del `ignoresSafeArea`: por dentro siempre mide cero.
            .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { inset in
                guard inset > 0, homeInset == 0 else { return }
                homeInset = inset
                if measured, !tall { detent = .height(lastAsked - inset); detents = [detent] }
            }
            .presentationDetents(detents, selection: $detent)
            .presentationDragIndicator(.visible)
            // Deslizar adentro mueve lo de adentro: antes la tarjeta brincaba a pantalla completa.
            .presentationContentInteraction(.scrolls)
            // Papel propio, nunca el vidrio del sistema: sobre un cómic claro el vidrio dejaba mosaicos oscuros
            // en una hoja clara, y libro y PDF salían de distinto color.
            .presentationBackground { Theme.paper.environment(\.colorScheme, scheme) }
        }
    }

    private func resize(to height: CGFloat) {
        // Una medida en cero (antes de acomodarse) dejaba la tarjeta sin alto: no se veía.
        guard height > 0 else { return }
        let share = openerHeight <= Theme.Window.peekSheetSmallWindow ? Theme.Window.peekSheetShareSmall : Theme.Window.peekSheetShare
        let peek = WindowLayout.peekSheet(content: height, opener: openerHeight, share: share)
        tall = peek.tall
        #if DEBUG
        // Para scripts/revisar-tarjetas: cuánto trae la tarjeta y cuánto se ve al abrir.
        if LaunchOptions.screen != nil, let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            try? "contenido \(Int(height)) visible \(Int(peek.height))\n".write(to: docs.appendingPathComponent("revision-tarjeta.txt"), atomically: true, encoding: .utf8)
        }
        #endif
        lastAsked = peek.height
        let target = PresentationDetent.height(peek.height - (tall ? 0 : homeInset))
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

extension View {
    /// La orilla suave de las hojas de iOS 26; en una Mac anterior a macOS 26, la orilla de siempre.
    @ViewBuilder func softScrollEdge() -> some View {
        if #available(macOS 26.0, iOS 26.0, *) { scrollEdgeEffectStyle(.soft, for: .vertical) } else { self }
    }
}
