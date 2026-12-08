import Foundation

/// La hendidura (HE): el texto pasa por una ranura, un pedazo a la vez.
/// Palabra por palabra (HE-A) o en frases cortas que respetan dónde respira
/// la oración (HE-B). Lo que dice la investigación: hasta unas 300–350 palabras
/// por minuto se entiende igual que leyendo normal, y una pausa en cada punto
/// quita casi toda la pérdida (Masson, 1983). Por eso el ritmo tiene tope y
/// cada oración termina con un respiro.
public enum Slit {
    public enum Unit: String, CaseIterable, Sendable {
        /// Una palabra a la vez, con su letra de enfoque (HE-A).
        case word
        /// Tres a cinco palabras, cortadas en comas y antes de «que», «y»… (HE-B).
        case phrase
    }

    /// Un pedazo del texto: lo que se ve en la ranura y dónde empieza en el
    /// texto original (en unidades UTF-16, como las cuenta JavaScript).
    public struct Chunk: Equatable, Sendable {
        public var text: String
        public var offset: Int
        public var words: Int
        public var endsSentence: Bool
        public var endsClause: Bool
    }

    /// Ritmo al empezar, y de cuánto a cuánto se puede mover.
    public static let defaultWordsPerMinute = 260
    public static let wordsPerMinuteRange = 200...1000
    /// Hasta 400 de 20 en 20; arriba, de 50 en 50 (`step(from:up:)`).
    public static let wordsPerMinuteStep = 20
    public static let wordsPerMinuteFastStep = 50
    public static let wordsPerMinuteFastFrom = 400

    /// El ritmo siguiente (o anterior) dentro del rango.
    public static func step(from wpm: Int, up: Bool) -> Int {
        let size = (up ? wpm >= wordsPerMinuteFastFrom : wpm > wordsPerMinuteFastFrom) ? wordsPerMinuteFastStep : wordsPerMinuteStep
        let next = up ? wpm + size : wpm - size
        return min(max(next, wordsPerMinuteRange.lowerBound), wordsPerMinuteRange.upperBound)
    }

    /// Lo más largo que puede ser una frase, y desde cuántas palabras se corta
    /// antes de una palabra que abre otra idea.
    static let phraseMax = 5
    static let phraseMin = 3
    /// Respiros: al final de la oración y en una coma; y lo mínimo que una
    /// palabra suelta se queda en la ranura.
    /// Crecen con el tiempo de una palabra (a más ritmo, más cortos: a 1000 una pausa fija se sentía como
    /// un atorón, 7 dic 2026): nunca más que estos topes ni menos que su piso.
    static let sentencePause: TimeInterval = 0.45
    static let clausePause: TimeInterval = 0.15
    static let sentencePauseWords = 1.5
    static let clausePauseWords = 0.5
    static let sentencePauseFloor: TimeInterval = 0.12
    static let clausePauseFloor: TimeInterval = 0.05

    /// El respiro de una oración y el de una coma a este ritmo.
    public static func pauses(wordsPerMinute: Int) -> (sentence: TimeInterval, clause: TimeInterval) {
        let perWord = 60 / Double(max(wordsPerMinute, 1))
        return (min(sentencePause, max(sentencePauseFloor, perWord * sentencePauseWords)),
                min(clausePause, max(clausePauseFloor, perWord * clausePauseWords)))
    }
    static let wordFloor: TimeInterval = 0.16
    /// Palabras largas: un poco más de tiempo por cada letra arriba de esto.
    static let longWord = 8
    static let longWordExtra: TimeInterval = 0.02

    /// Antes de estas palabras empieza otra idea: buen lugar para cortar una frase.
    static let openers: Set<String> = [
        "que", "y", "e", "o", "u", "pero", "sino", "aunque", "porque", "pues", "como", "cuando",
        "donde", "mientras", "para", "por", "con", "sin", "sobre", "entre", "hacia", "hasta",
        "and", "or", "but", "that", "which", "because", "when", "while", "with", "for",
    ]

    /// Corta el texto en pedazos. Los espacios no cuentan; un salto de renglón separa dos
    /// bloques (el título del capítulo y su primera frase, dos párrafos): ningún pedazo los
    /// junta y el último de un bloque termina con el respiro de una oración (UX-8b).
    public static func chunks(_ text: String, unit: Unit) -> [Chunk] {
        let words = tokens(text)
        guard unit == .phrase else {
            return words.map { Chunk(text: $0.text, offset: $0.offset, words: 1,
                                     endsSentence: $0.endsBlock || endsSentence($0.text), endsClause: endsClause($0.text)) }
        }
        var chunks: [Chunk] = []
        var current: [Token] = []
        func close() {
            guard let first = current.first, let last = current.last else { return }
            chunks.append(Chunk(text: current.map(\.text).joined(separator: " "), offset: first.offset,
                                words: current.count, endsSentence: last.endsBlock || endsSentence(last.text),
                                endsClause: endsClause(last.text)))
            current = []
        }
        for (index, word) in words.enumerated() {
            current.append(word)
            let next = index + 1 < words.count ? words[index + 1].text : nil
            let opener = next.map { openers.contains(bare($0)) } ?? false
            if word.endsBlock || endsSentence(word.text) || endsClause(word.text) || current.count >= phraseMax
                || (current.count >= phraseMin && opener) {
                close()
            }
        }
        close()
        return chunks
    }

    /// Cuánto se queda un pedazo en la ranura a este ritmo.
    public static func duration(of chunk: Chunk, wordsPerMinute: Int) -> TimeInterval {
        let perWord = 60 / Double(max(wordsPerMinute, 1))
        let letters = chunk.text.filter(\.isLetter).count
        let extraLetters = chunk.words == 1 ? max(0, letters - longWord) : 0
        var seconds = max(wordFloor, perWord * Double(chunk.words)) + Double(extraLetters) * longWordExtra
        let pause = pauses(wordsPerMinute: wordsPerMinute)
        if chunk.endsSentence { seconds += pause.sentence } else if chunk.endsClause { seconds += pause.clause }
        return seconds
    }

    /// La letra en la que se fija el ojo (palabra por palabra): un poco antes de
    /// la mitad, contando solo letras; índice en `Character`s de la palabra.
    public static func focusIndex(of word: String) -> Int {
        let characters = Array(word)
        let letters = characters.indices.filter { characters[$0].isLetter || characters[$0].isNumber }
        guard !letters.isEmpty else { return 0 }
        let target = letters.count <= 1 ? 0 : letters.count <= 5 ? 1 : (letters.count - 1) * 35 / 100
        return letters[min(target, letters.count - 1)]
    }

    /// El pedazo que contiene una posición del texto (para volver a donde ibas).
    public static func index(atOffset offset: Int, in chunks: [Chunk]) -> Int {
        chunks.lastIndex { $0.offset <= offset } ?? 0
    }

    // MARK: - Palabras

    /// Una palabra, dónde empieza y si después de ella acaba su bloque (un salto de renglón).
    private struct Token {
        var text: String
        var offset: Int
        var endsBlock = false
    }

    private static func tokens(_ text: String) -> [Token] {
        var result: [Token] = []
        var start: String.Index?
        for index in text.indices {
            if text[index].isWhitespace {
                if let begin = start {
                    result.append(Token(text: String(text[begin..<index]), offset: begin.utf16Offset(in: text)))
                    start = nil
                }
                if text[index].isNewline, !result.isEmpty { result[result.count - 1].endsBlock = true }
            } else if start == nil {
                start = index
            }
        }
        if let begin = start { result.append(Token(text: String(text[begin...]), offset: begin.utf16Offset(in: text))) }
        return result
    }

    private static func bare(_ word: String) -> String {
        word.lowercased().trimmingCharacters(in: .punctuationCharacters.union(.symbols))
    }

    private static func endsSentence(_ word: String) -> Bool {
        let trimmed = word.trimmingCharacters(in: CharacterSet(charactersIn: "»”\"’')]"))
        return trimmed.hasSuffix(".") || trimmed.hasSuffix("?") || trimmed.hasSuffix("!") || trimmed.hasSuffix("…")
    }

    private static func endsClause(_ word: String) -> Bool {
        let trimmed = word.trimmingCharacters(in: CharacterSet(charactersIn: "»”\"’')]"))
        return trimmed.hasSuffix(",") || trimmed.hasSuffix(";") || trimmed.hasSuffix(":")
    }
}
