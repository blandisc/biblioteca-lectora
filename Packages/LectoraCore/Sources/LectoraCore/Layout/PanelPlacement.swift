import Foundation

/// Dónde se abre un panel (`.sidePanel` de la app): como la hoja de iOS o en una página o mitad de la
/// ventana. Regla 9: nada se abre sobre el pliegue.
/// - Con el pliegue de arriba abajo (abierto y acostado), en una página.
/// - Con el pliegue de lado a lado (abierto de pie), una pantalla nueva: la hoja de iOS. Antes iba en
///   la mitad de abajo y Ajustes salía apretado bajo el pliegue (3 dic 2026).
/// - En una ventana baja sin pliegue, lo del libro (`lowerHalf`, `beside`) junto a él (ronda 5, A6).
/// - En lo demás (el iPhone, el Duo cerrado de pie), la hoja de iOS.
public enum PanelPlacement: Equatable, Sendable {
    case sheet
    case page
    case upperHalf

    public static func choose(fold: WindowLayout.Fold.Axis?, sideBySide: Bool, lowerHalf: Bool, beside: Bool,
                              typing: Bool, toolsTallSheet: Bool, toolsAsSheets: Bool) -> PanelPlacement {
        if (lowerHalf || beside) && sideBySide { return .page }
        guard !toolsAsSheets, let fold else { return .sheet }
        switch fold {
        case .vertical: return .page
        // Abierto de pie: una pantalla nueva, como en el iPhone. En la mitad de abajo se veía
        // apretado y no se entendía (Ajustes, 3 dic 2026).
        // «Aa» también: la hoja de iOS de su alto, como en el iPhone, con el libro a la vista arriba. En la
        // mitad de abajo era «una tarjeta en una partición rara» (Fernando, 7 dic 2026).
        case .horizontal: return .sheet
        }
    }
}
