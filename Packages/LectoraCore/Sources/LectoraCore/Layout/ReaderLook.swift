import Foundation

/// El aire entre renglones del libro (IL1, 8 dic 2026): tres palabras, nunca una cifra.
public enum ReaderLineSpacing: String, CaseIterable, Identifiable, Sendable {
    case tight, normal, wide
    public var id: Self { self }

    public var name: String {
        switch self {
        case .tight: "Junto"
        case .normal: "Normal"
        case .wide: "Amplio"
        }
    }

    /// Lo que mide el renglón en veces la letra (lo que recibe `reader.js`).
    public var lineHeight: Double {
        switch self {
        case .tight: 1.3
        case .normal: 1.45
        case .wide: 1.7
        }
    }
}

/// Cómo se alinea el texto (JU1): «Automático» justifica solo donde el renglón es ancho.
public enum ReaderJustify: String, CaseIterable, Identifiable, Sendable {
    case automatic, left
    public var id: Self { self }

    public var name: String {
        switch self {
        case .automatic: "Automático"
        case .left: "A la izquierda"
        }
    }

    /// Nunca se justifica una columna angosta ni la letra de accesibilidad, elijas lo que elijas:
    /// justificado ahí abre ríos blancos entre palabras.
    public func justifies(wideColumn: Bool, largeText: Bool) -> Bool {
        self == .automatic && wideColumn && !largeText
    }
}

/// El ancho del renglón (AN1), solo donde sobra ancho (la Mac, el Duo abierto).
public enum ReaderTextWidth: String, CaseIterable, Identifiable, Sendable {
    case narrow, normal
    public var id: Self { self }

    public var name: String {
        switch self {
        case .narrow: "Angosto"
        case .normal: "Normal"
        }
    }

    /// Cuánto del renglón normal se usa.
    public var share: Double {
        switch self {
        case .narrow: 0.8
        case .normal: 1
        }
    }

    /// En un iPhone el renglón ya es angosto: la opción no se enseña.
    public static func isShown(wideLayout: Bool) -> Bool { wideLayout }
}

/// Lo que el libro conserva con «Respetar el diseño del libro» (ES1): su letra y su aire; los colores
/// siempre son los de Gabinete, para que se lea.
public struct ReaderBookDesign: Equatable, Sendable {
    public var keepsFont: Bool
    public var keepsSpacing: Bool
    public var keepsColors: Bool

    public static func rules(respectBook: Bool) -> ReaderBookDesign {
        ReaderBookDesign(keepsFont: respectBook, keepsSpacing: respectBook, keepsColors: false)
    }
}

/// Modo tinta (ET1): una capa encima de lo que elegiste, para pantallas de tinta y para quien quiere
/// la página quieta. No toca tus preferencias: al apagarlo vuelve todo como estaba.
public struct InkMode: Equatable, Sendable {
    /// La llave de la preferencia (la leen el lector y las portadas de la biblioteca).
    public static let storageKey = "reader.ink"
    public static let invertKey = "reader.inkInvert"

    public var enabled: Bool
    /// «De noche, invertir»: negro puro con letra blanca cuando el lector está de noche.
    public var invertAtNight: Bool

    public init(enabled: Bool, invertAtNight: Bool = false) {
        self.enabled = enabled
        self.invertAtNight = invertAtNight
    }

    /// Lo que cambia, en un renglón, bajo el interruptor.
    public static let caption = "Blanco y negro puros, la página cambia sin animación, sin vidrio ni sombras, portadas en gris y letra un poco más gruesa."

    /// Fondo y letra (RGB) del modo tinta, o nada si está apagado (se usa la paleta elegida).
    public func colors(isNight: Bool) -> (background: UInt32, text: UInt32)? {
        guard enabled else { return nil }
        return invertAtNight && isNight ? (0x000000, 0xFFFFFF) : (0xFFFFFF, 0x000000)
    }

    /// La página cambia al instante con tinta; con Reducir movimiento, a lo más se funde.
    public func turnIsInstant(chosenIsInstant: Bool) -> Bool { enabled || chosenIsInstant }

    /// Sin vidrio, sombras ni degradados.
    public var plainSurfaces: Bool { enabled }
    /// Portadas en gris.
    public var grayCovers: Bool { enabled }
    /// La letra un poco más gruesa (`reader.js`).
    public var heavierText: Bool { enabled }
    /// La lectura rápida cambia de palabra sin fundido y su línea de avance va sólida.
    public var instantSlit: Bool { enabled }
}

/// Aumentar contraste de iOS: la letra del libro va en negro o blanco puro sobre el fondo elegido.
public enum ReaderContrast {
    public static func text(original: String, increased: Bool, darkBackground: Bool) -> String {
        guard increased else { return original }
        return darkBackground ? "#FFFFFF" : "#000000"
    }
}
