import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

// MARK: - Fechas y números en español

extension Locale {
    /// La app está en español, aunque el dispositivo esté en otro idioma.
    static let gabinete = Locale(identifier: "es_MX")
    /// Para cifras compactas: «17,8 mil» (con es_MX saldría «17.8 k»).
    static let gabineteNumbers = Locale(identifier: "es")
}

extension Date {
    /// Fecha en español: `fecha.es(.dateTime.day().month(.wide))` → «22 de noviembre».
    func es(_ style: Date.FormatStyle) -> String {
        formatted(style.locale(.gabinete))
    }

    /// La fecha corta, igual en toda la app: «3 oct 2024».
    var esShort: String { es(.dateTime.day().month(.abbreviated).year()) }
    /// Día y mes: «12 nov».
    var esDayMonth: String { es(.dateTime.day().month(.abbreviated)) }
    /// En cifras, para una columna angosta: «26/11/26».
    var esNumeric: String { es(.dateTime.day(.twoDigits).month(.twoDigits).year(.twoDigits)) }
}

extension Double {
    /// El entero más cercano, o nada si no es finito o se sale de ±1e9: `Int(inf)` o
    /// `Int(1e20)` cierran la app (C5, 26 nov 2026: un tomo «inf» la cerraba en cada arranque).
    var safeInt: Int? {
        guard isFinite, Swift.abs(self) < 1e9 else { return nil }
        return Int(rounded())
    }

    /// 57 (de 0,57), redondeado igual en toda la app.
    var percentNumber: Int { Int((Swift.min(1, Swift.max(0, self)) * 100).rounded()) }

    /// «57 %»: con espacio (como en español) que no se parte, igual en toda la app.
    /// Antes la Mesa decía «2 %» y el lector «3%» del mismo libro.
    var percentText: String { "\(percentNumber)\u{00A0}%" }

    /// Segundos en milisegundos, para las esperas que se mandan al lector web.
    var milliseconds: Int { Int((self * 1000).rounded()) }
}
