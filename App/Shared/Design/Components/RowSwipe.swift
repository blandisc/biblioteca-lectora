import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

// MARK: - Deslizar la fila (iOS 27)

// `swipeActionsContainer()` es de Apple (SDK 27): las filas de una lista que no es `List` (nuestras
// `LazyVStack` con papel) se deslizan para mostrar sus acciones, como en Mail. Cada fila pone las suyas
// con `swipeActions`; sin el contenedor no hacen nada. En Xcode 26 y en macOS 26 se queda como antes:
// lo mismo sigue a mano en la pantalla que abre la fila.

extension View {
    /// El contenedor cuyas filas se deslizan (`swipeActions` en cada fila).
    @ViewBuilder
    func swipeableRows() -> some View {
        #if compiler(>=6.4)
        if #available(iOS 27.0, macOS 27.0, *) {
            swipeActionsContainer()
        } else {
            self
        }
        #else
        self
        #endif
    }
}

/// La acción que aparece al deslizar una fila (`swipeActions` dentro de `swipeableRows()`): su dibujo y una
/// palabra. La de borrar va en el rojo del sistema; las demás en el gris de los campos, con el dibujo en
/// tinta: con la tinta de fondo el dibujo, también en tinta, no se veía.
struct SwipeRowAction: View {
    let title: String
    let systemImage: String
    var role: ButtonRole?
    let action: () -> Void

    var body: some View {
        Button(role: role, action: action) { Label(title, systemImage: systemImage) }
            .tint(role == .destructive ? nil : Theme.field)
    }
}
