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
        public var endOffset: Int
        public var words: Int
        public var endsSentence: Bool
        public var endsClause: Bool
        /// Después de este pedazo acaba su párrafo (o su bloque): con la hendidura en pausa,
        /// el párrafo entero se ve alrededor del pedazo (LR3).
        public var endsBlock = false
        /// Una nota al pie o una imagen que se brincó: solo su seña (NP1).
        public var isMarker: Bool { words == 0 && text == Slit.marker }
    }

    /// La seña de lo que se brincó (una nota al pie, una imagen): pasa sola por la ranura, sin
    /// contar como palabra (NP1). `reader.js` la pone en su propio bloque.
    public static let marker = "✦"

    /// Qué nota es la seña ✦ del pedazo `index` (la primera es 0), o `nil` si ese pedazo no es una seña.
    public static func noteIndex(at index: Int, in chunks: [Chunk]) -> Int? {
        guard chunks.indices.contains(index), chunks[index].isMarker else { return nil }
        return chunks[..<index].filter(\.isMarker).count
    }

    /// Ritmo al empezar, y de cuánto a cuánto se puede mover.
    public static let defaultWordsPerMinute = 260
    public static let wordsPerMinuteRange = 200...1000
    /// De 20 en 20 en todo el rango (8 dic 2026; antes arriba de 400 iba de 50 en 50).
    public static let wordsPerMinuteStep = 20

    /// El ritmo siguiente (o anterior) dentro del rango.
    public static func step(from wpm: Int, up: Bool) -> Int {
        let next = up ? wpm + wordsPerMinuteStep : wpm - wordsPerMinuteStep
        return min(max(next, wordsPerMinuteRange.lowerBound), wordsPerMinuteRange.upperBound)
    }

    /// Por frase, el pedazo nuevo entra con un fundido solo abajo de este ritmo; por palabra, nunca
    /// (FU1): a más velocidad el fundido se come el tiempo de leer.
    public static let fadeBelow = 400
    public static func fades(unit: Unit, wordsPerMinute: Int) -> Bool {
        unit == .phrase && wordsPerMinute < fadeBelow
    }

    /// Lo más largo que puede ser una frase, y desde cuántas palabras se corta
    /// antes de una palabra que abre otra idea.
    static let phraseMax = 4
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
    public static func chunks(_ text: String, unit: Unit, markers: Set<Int>? = nil) -> [Chunk] {
        func marked(_ token: Token) -> Bool {
            token.text == marker && (markers?.contains(token.offset) ?? true)
        }
        let words = tokens(text)
        guard unit == .phrase else {
            return words.map { Chunk(text: $0.text, offset: $0.offset, endOffset: $0.offset + $0.text.utf16.count, words: marked($0) ? 0 : 1,
                                     endsSentence: $0.endsBlock || endsSentence($0.text), endsClause: endsClause($0.text),
                                     endsBlock: $0.endsBlock) }
        }
        var chunks: [Chunk] = []
        var current: [Token] = []
        func close() {
            guard let first = current.first, let last = current.last else { return }
            chunks.append(Chunk(text: current.map(\.text).joined(separator: " "), offset: first.offset,
                                endOffset: last.offset + last.text.utf16.count,
                                words: current.filter { !marked($0) }.count, endsSentence: last.endsBlock || endsSentence(last.text),
                                endsClause: endsClause(last.text), endsBlock: last.endsBlock))
            current = []
        }
        for (index, word) in words.enumerated() {
            current.append(word)
            let next = index + 1 < words.count ? words[index + 1].text : nil
            let opener = next.map { openers.contains(bare($0)) } ?? false
            if marked(word) || (index + 1 < words.count && marked(words[index + 1])) || word.endsBlock || endsSentence(word.text) || endsClause(word.text) || current.count >= phraseMax
                || (current.count >= phraseMin && opener) {
                close()
            }
        }
        close()
        return chunks
    }

    /// Cuánto se queda un pedazo en la ranura a este ritmo, antes de ajustar al capítulo: el tiempo de
    /// sus palabras, un poco más si es una palabra larga y el respiro de su coma o su punto. La seña ✦
    /// dura lo de una palabra más un respiro. `scale` (de `pacing(_:wordsPerMinute:)`) encoge todo
    /// para que los respiros salgan del mismo presupuesto y el capítulo dure lo que dice el ritmo.
    public static func duration(of chunk: Chunk, wordsPerMinute: Int, scale: Double = 1) -> TimeInterval {
        let perWord = 60 / Double(max(wordsPerMinute, 1))
        let pause = pauses(wordsPerMinute: wordsPerMinute)
        guard !chunk.isMarker else { return (perWord + pause.sentence) * scale }
        let letters = chunk.text.filter(\.isLetter).count
        let extraLetters = chunk.words == 1 ? max(0, letters - longWord) : 0
        var seconds = perWord * Double(max(chunk.words, 1)) + Double(extraLetters) * longWordExtra
        if chunk.endsSentence { seconds += pause.sentence } else if chunk.endsClause { seconds += pause.clause }
        return seconds * scale
    }

    /// Cada pedazo sigue al vencimiento previsto del anterior. Si el sistema se demoró
    /// demasiado, se vuelve a contar desde ahora para no pasar palabras de golpe.
    public static func deadline(after previous: ContinuousClock.Instant?, now: ContinuousClock.Instant,
                                duration: TimeInterval) -> ContinuousClock.Instant {
        let interval = Duration.seconds(duration)
        guard let previous, previous <= now, previous.duration(to: now) < interval / 4 else {
            return now.advanced(by: interval)
        }
        return previous.advanced(by: interval)
    }

    /// Lo que se encogen los tiempos de este capítulo para que, en promedio, se lea al ritmo elegido:
    /// sus palabras entre el ritmo es lo que dura, respiros y palabras largas incluidos (8 dic 2026: antes
    /// los respiros y un piso fijo de 0,16 s se sumaban y a 1000 se leía a menos de 400).
    public static func pacing(_ chunks: [Chunk], wordsPerMinute: Int) -> Double {
        let words = chunks.reduce(0) { $0 + $1.words }
        let raw = chunks.reduce(0) { $0 + duration(of: $1, wordsPerMinute: wordsPerMinute) }
        guard words > 0, raw > 0 else { return 1 }
        return Double(words) * 60 / Double(max(wordsPerMinute, 1)) / raw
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

    // MARK: - Dónde empezar y cómo moverse (LR1, SA1, AV1, LR3)

    /// Dónde empieza la hendidura. Con una palabra elegida, en esa palabra; si no, en la primera
    /// oración completa desde `offset` (lo primero de la página que ves): nunca a media oración (IN1).
    /// Si después ya no empieza ninguna, en el pedazo de `offset`.
    public static func startIndex(atOffset offset: Int, in chunks: [Chunk], selection: Bool) -> Int {
        guard !chunks.isEmpty else { return 0 }
        // Lo primero que es palabra desde `offset`: un salto de párrafo justo ahí no cuenta.
        let first = chunks.firstIndex { $0.offset >= offset } ?? chunks.count - 1
        let inside = index(atOffset: offset, in: chunks)
        // `offset` en el espacio o el salto después de un pedazo: cuenta el que sigue.
        let after = chunks[inside].endOffset <= offset
        // Con una palabra elegida, el pedazo que la tiene (por palabra, ella misma).
        if selection { return after ? first : inside }
        if isSentenceStart(inside, in: chunks), chunks[inside].offset >= offset { return inside }
        return (first..<chunks.count).first { isSentenceStart($0, in: chunks) } ?? inside
    }

    /// Si con este pedazo empieza una oración (o un párrafo).
    public static func isSentenceStart(_ index: Int, in chunks: [Chunk]) -> Bool {
        index == 0 || (chunks.indices.contains(index) && chunks[index - 1].endsSentence)
    }

    /// Una oración atrás o adelante (sostener ↑ ↓, ⌥ con las flechas, «↺ oración»). Hacia atrás vuelve
    /// al principio de la oración en la que vas; si ya estás ahí, a la anterior. Hacia adelante, a la
    /// siguiente; en la última, a su último pedazo.
    public static func sentenceIndex(from index: Int, forward: Bool, in chunks: [Chunk]) -> Int {
        guard !chunks.isEmpty else { return 0 }
        let index = min(max(0, index), chunks.count - 1)
        if forward {
            return (index + 1..<chunks.count).first { isSentenceStart($0, in: chunks) } ?? chunks.count - 1
        }
        let start = (0...index).last { isSentenceStart($0, in: chunks) } ?? 0
        guard start == index, index > 0 else { return start }
        return (0...index - 1).last { isSentenceStart($0, in: chunks) } ?? 0
    }

    /// Los pedazos de la oración que empieza en `index` (para marcarla en la página antes de empezar).
    public static func sentence(at index: Int, in chunks: [Chunk]) -> Range<Int> {
        guard chunks.indices.contains(index) else { return 0..<0 }
        let end = (index..<chunks.count).first { chunks[$0].endsSentence } ?? chunks.count - 1
        return index..<end + 1
    }

    /// El párrafo del pedazo `index`: con la hendidura en pausa se abre y se ve entero (LR3).
    public static func paragraph(at index: Int, in chunks: [Chunk]) -> Range<Int> {
        guard chunks.indices.contains(index) else { return 0..<0 }
        let start = index == 0 ? 0 : ((0..<index).last { chunks[$0].endsBlock }.map { $0 + 1 } ?? 0)
        let end = (index..<chunks.count).first { chunks[$0].endsBlock } ?? chunks.count - 1
        return start..<end + 1
    }

    /// Los minutos que faltan para el fin del capítulo a este ritmo, sin contar el pedazo de ahora: lo
    /// que de veras tardan los pedazos que quedan, con sus respiros; 0 si ya no queda nada y 1 si queda
    /// menos de un minuto (la pantalla dice «Menos de 1 min», AV1).
    public static func minutesLeft(after index: Int, in chunks: [Chunk], wordsPerMinute: Int) -> Int {
        guard index + 1 < chunks.count else { return 0 }
        let scale = pacing(chunks, wordsPerMinute: wordsPerMinute)
        let seconds = chunks[(index + 1)...].reduce(0) { $0 + duration(of: $1, wordsPerMinute: wordsPerMinute, scale: scale) }
        guard seconds > 0 else { return 0 }
        return max(1, Int((seconds / 60).rounded()))
    }

    /// Una pasada por capítulo y cambio de ritmo. Consultar al avanzar cuesta lo mismo en cada página.
    public static func minutesByChunk(_ chunks: [Chunk], wordsPerMinute: Int, scale: Double) -> [Int] {
        var result = Array(repeating: 0, count: chunks.count)
        var seconds = 0.0
        for i in chunks.indices.reversed() {
            if seconds > 0 { result[i] = max(1, Int((seconds / 60).rounded())) }
            seconds += duration(of: chunks[i], wordsPerMinute: wordsPerMinute, scale: scale)
        }
        return result
    }

    /// El pedazo de `chunks` donde cae la palabra `word` de `words` (la columna de palabras en pausa
    /// es siempre por palabra, aunque se lea por frase: TX1).
    public static func chunkIndex(forWord word: Int, words: [Chunk], in chunks: [Chunk]) -> Int {
        guard words.indices.contains(word) else { return 0 }
        return index(atOffset: words[word].offset, in: chunks)
    }

    /// La palabra de `words` donde empieza el pedazo `chunk`: ahí se centra la columna.
    public static func wordIndex(forChunk chunk: Int, in chunks: [Chunk], words: [Chunk]) -> Int {
        guard chunks.indices.contains(chunk) else { return 0 }
        return index(atOffset: chunks[chunk].offset, in: words)
    }

    /// Cuánto llevas del capítulo, de 0 a 1 (la línea fina de avance).
    public static func progress(at index: Int, in chunks: [Chunk]) -> Double {
        chunks.count > 1 ? Double(min(max(0, index), chunks.count - 1)) / Double(chunks.count - 1) : 1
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
