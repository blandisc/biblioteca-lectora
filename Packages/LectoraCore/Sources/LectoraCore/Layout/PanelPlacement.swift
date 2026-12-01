import Foundation

/// Dónde se abre un panel (`.sidePanel` de la app): como la hoja de iOS o en una página o mitad de la
/// ventana. Regla 9: nada se abre sobre el pliegue.
/// - Con el pliegue de arriba abajo (abierto y acostado), en una página.
/// - Con el pliegue de lado a lado (abierto de pie, a medio abrir), en una mitad: lo que se escribe
///   arriba, con el teclado abajo (`typing`), y lo demás abajo (ronda 7, B8; ronda 8, C1 y C3). Con
///   `toolsTallSheet` (`-duo.half sheet`, D4-A), lo del libro que no se escribe (Índice, Marcas, «Aa»)
///   como hoja alta; Buscar sigue arriba con el teclado abajo (ronda 9, C10).
/// - En una ventana baja sin pliegue, lo del libro (`lowerHalf`, `beside`) junto a él (ronda 5, A6).
/// - En lo demás (el iPhone, el Duo cerrado de pie), la hoja de iOS.
public enum PanelPlacement: Equatable, Sendable {
    case sheet
    case page
    case upperHalf
    case lowerHalf

    public static func choose(fold: WindowLayout.Fold.Axis?, sideBySide: Bool, lowerHalf: Bool, beside: Bool,
                              typing: Bool, toolsTallSheet: Bool, toolsAsSheets: Bool) -> PanelPlacement {
        if (lowerHalf || beside) && sideBySide { return .page }
        guard !toolsAsSheets, let fold else { return .sheet }
        switch fold {
        case .vertical: return .page
        case .horizontal:
            if typing { return .upperHalf }
            if lowerHalf && toolsTallSheet { return .sheet }
            return .lowerHalf
        }
    }
}
