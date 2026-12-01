/// Un rótulo en romanas (Cinzel) partido en letras y cifras (ronda 3 del Duo, A50): en Cinzel el «1»
/// es una raya y «Nº 1» se leía «Nº I» o «Nº II». Las letras siguen en romanas y las cifras van en la
/// letra de la interfaz, del mismo ancho.
public enum FigureRuns {
    public struct Run: Equatable, Sendable {
        public let text: String
        public let isFigure: Bool
    }

    /// Los tramos del texto, en orden: cada racha de cifras (0–9) aparte de lo demás.
    public static func split(_ text: String) -> [Run] {
        var runs: [Run] = []
        for character in text {
            let figure = character.isASCII && character.isNumber
            if let last = runs.last, last.isFigure == figure {
                runs[runs.count - 1] = Run(text: last.text + String(character), isFigure: figure)
            } else {
                runs.append(Run(text: String(character), isFigure: figure))
            }
        }
        return runs
    }
}
