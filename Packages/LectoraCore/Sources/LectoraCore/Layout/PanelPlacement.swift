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
    case lowerHalf

    public static func choose(fold: WindowLayout.Fold.Axis?, sideBySide: Bool, lowerHalf: Bool, beside: Bool,
                              typing: Bool, toolsTallSheet: Bool, toolsAsSheets: Bool,
                              livePreview: Bool = false) -> PanelPlacement {
        if (lowerHalf || beside) && sideBySide { return .page }
        guard !toolsAsSheets, let fold else { return .sheet }
        switch fold {
        case .vertical: return .page
        // Abierto de pie: una pantalla nueva, como en el iPhone. En la mitad de abajo se veía
        // apretado y no se entendía (Ajustes, 3 dic 2026).
        // Salvo «Aa» (BT2): abajo, con el libro a la vista arriba, para ver la letra cambiar en vivo.
        case .horizontal: return livePreview ? .lowerHalf : .sheet
        }
    }
}
