import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

// MARK: - Columna de pestañas

/// Una pestaña de la app: su nombre, su dibujo y el lugar al que lleva.
struct TabItem<Value: Hashable>: Identifiable {
    let title: String
    let systemImage: String
    let value: Value
    var id: Value { value }
}

extension View {
    /// Lo de adentro de una pestaña del iPhone: esconde la
    /// barra de pestañas mientras un panel tapa una página.
    func tabPage() -> some View { modifier(TabPage()) }
}

private struct TabPage: ViewModifier {
    @Environment(\.panelHost) private var host
    /// Un panel de esta pestaña tapa una página (`PanelCoversKey`).
    @State private var covered = false

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            // Con un panel en una página, la barra de pestañas se hace a un lado, como con una hoja de iOS:
            // si no, media barra quedaba en la página atenuada, cortada por el pliegue (#6).
            .toolbar(covered || host?.shown != nil ? .hidden : .automatic, for: .tabBar)
            .onPreferenceChange(PanelCoversKey.self) { covered = $0 }
        #else
        content
        #endif
    }
}

extension View {
    /// Lo que se ve chico pero se toca en 44 × 44 (SB-4): las «A» del tamaño de letra, la ✕ de buscar.
    func sizeTarget() -> some View {
        frame(minWidth: Theme.Size.tapTarget, minHeight: Theme.Size.tapTarget).contentShape(Rectangle())
    }
}

extension ScreenHeading where Trailing == EmptyView {
    init(title: String) {
        self.init(title: title) { EmptyView() }
    }
}
