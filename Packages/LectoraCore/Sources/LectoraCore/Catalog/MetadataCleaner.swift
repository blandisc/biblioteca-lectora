import Foundation

/// Reglas para «pulir» los datos de un libro antes de guardarlo. Son las mismas
/// para lo que trae el archivo, lo que llega de internet y lo que escribes tú.
public enum MetadataCleaner {
    /// - Parameter manual: datos escritos a mano. Se respetan mayúsculas, número
    ///   de etiquetas y fechas tal cual; solo se quitan espacios sobrantes.
    public static func clean(_ book: Book, fileName: String? = nil, manual: Bool = false) -> Book {
        var book = book
        if manual {
            book.title = collapseSpaces(book.title)
            book.authors = book.authors.map(collapseSpaces).filter { !$0.isEmpty }
            book.tags = cleanTags(book.tags)
            book.series = book.series.map(collapseSpaces).flatMap { $0.isEmpty ? nil : $0 }
            book.seriesIndex = book.series == nil ? nil : Book.sanitizedSeriesIndex(book.seriesIndex)
            book.published = book.published.map { cleanDate($0) ?? collapseSpaces($0) }
            if let isbn = book.identifiers["isbn"] { book.identifiers["isbn"] = cleanISBN(isbn) }
            return book
        }
        var title = cleanTitle(book.title, language: book.language.flatMap(cleanLanguage))
        if title.isEmpty, let fileName {
            // «a03.epub» o un hash no son títulos: mejor «Sin título», que va a «Por revisar».
            let fromFile = titleFromFileName(fileName)
            if looksLikeTitle(fromFile) { title = fromFile }
        }
        // «Juego de tronos (Canción de hielo y fuego 1)»: la serie va en su campo.
        if let parsed = SeriesParser.split(title) {
            title = parsed.title
            if book.series == nil {
                book.series = parsed.series
                book.seriesIndex = parsed.index
            }
        }
        book.title = title.isEmpty ? untitled : title
        book.authors = cleanAuthors(book.authors)
        book.language = book.language.flatMap(cleanLanguage)
        book.published = book.published.flatMap(cleanDate)
        book.tags = Array(cleanTags(book.tags).prefix(8))
        book.series = book.series.map(collapseSpaces).flatMap { $0.isEmpty ? nil : $0 }
        book.seriesIndex = book.series == nil ? nil : Book.sanitizedSeriesIndex(book.seriesIndex)
        book.publisher = book.publisher.map(collapseSpaces).flatMap { $0.isEmpty ? nil : $0 }
        if let isbn = book.identifiers["isbn"] {
            book.identifiers["isbn"] = cleanISBN(isbn)
        }
        return book
    }

    /// El título de un libro que no trae ninguno.
    public static let untitled = "Sin título"

    /// Un nombre de archivo que parece título: dos o más palabras de solo letras
    /// («cervantes don quijote»), no «a03», «b3» ni un hash.
    static func looksLikeTitle(_ text: String) -> Bool {
        let words = text.split { $0.isWhitespace || $0 == "-" }
        guard !words.contains(where: { word in word.contains(where: \.isNumber) && word.contains(where: \.isLetter) }) else { return false }
        return words.filter { $0.count >= 2 && $0.allSatisfy { $0.isLetter || $0 == "'" || $0 == "." } }.count >= 2
    }

    /// Quita lo que las tiendas y los archivos le agregan al título.
    public static func cleanTitle(_ title: String, language: String? = nil) -> String {
        var cleaned = title
        let junk = [
            #"\((Spanish|English) Edition\)"#, #"\(Edición española\)"#, #"\[(epub|mobi|pdf|azw3?)\]"#,
            #"\((epub|mobi|pdf)\)"#, #"[ _-]v\d+(\.\d+)?$"#, #" - Copy$"#, #" - copia$"#,
            // «Rayuela - 1. ed.», «El túnel, 2a edición», «Dune (3rd edition)».
            #"[\s,.\-–(]+\d+\s*(a|ª|º|st|nd|rd|th)?\.?\s*(ed|edición|edicion|edition)\.?\)?$"#,
        ]
        for pattern in junk {
            cleaned = cleaned.replacingOccurrences(of: pattern, with: "", options: [.regularExpression, .caseInsensitive])
        }
        cleaned = collapseSpaces(cleaned).trimmingCharacters(in: CharacterSet(charactersIn: " -_.,:;"))
        // TODO EN MAYÚSCULAS (de tiendas y archivos): en español solo va mayúscula
        // al inicio («Cien años de soledad»); en inglés, en cada palabra.
        // Las siglas cortas («SPQR», «IT») se respetan.
        let letters = cleaned.filter(\.isLetter)
        if letters.count > 5, cleaned == cleaned.uppercased(), cleaned != cleaned.lowercased() {
            if language == "en" {
                // «PRIDE AND PREJUDICE» → «Pride and Prejudice»: las palabras cortas, en minúscula.
                let small: Set<String> = ["a", "an", "the", "and", "of", "in", "on", "at", "to", "for", "or", "but", "by", "with"]
                cleaned = cleaned.lowercased().split(separator: " ").enumerated().map { index, word in
                    index > 0 && small.contains(String(word)) ? String(word) : word.prefix(1).uppercased() + word.dropFirst()
                }.joined(separator: " ")
            } else {
                let lower = cleaned.lowercased()
                cleaned = lower.prefix(1).uppercased() + lower.dropFirst()
            }
        }
        return cleaned
    }

    /// «cervantes_don-quijote» → «cervantes don quijote».
    public static func titleFromFileName(_ fileName: String) -> String {
        let base = (fileName as NSString).deletingPathExtension
        return cleanTitle(base.replacingOccurrences(of: "[_]+", with: " ", options: .regularExpression))
    }

    /// «Cortázar, Julio» → «Julio Cortázar»; sin repetidos ni «Desconocido».
    /// «Anónimo» sí es un autor y se queda como viene.
    public static func cleanAuthors(_ authors: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for raw in authors.flatMap({ $0.components(separatedBy: " & ") }) {
            var name = collapseSpaces(raw)
            let parts = name.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            // «Martin Luther King, Jr.» y «Planeta, S.A.» no se invierten.
            let suffixes: Set<String> = ["jr", "jr.", "sr", "sr.", "ii", "iii", "iv", "s.a.", "s.l.", "inc.", "ltd."]
            if parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty, !suffixes.contains(parts[1].lowercased()),
               !parts[1].contains(" ") || parts[0].split(separator: " ").count == 1 {
                name = "\(parts[1]) \(parts[0])"
            }
            let key = name.lowercased()
            guard !name.isEmpty, !["unknown", "desconocido"].contains(key), seen.insert(key).inserted else { continue }
            result.append(name)
        }
        return result
    }

    /// «spa», «es-MX», «Spanish» → «es».
    public static func cleanLanguage(_ language: String) -> String? {
        let lower = language.lowercased().trimmingCharacters(in: .whitespaces)
        let names = ["spanish": "es", "español": "es", "castellano": "es", "english": "en", "inglés": "en"]
        if let code = names[lower] { return code }
        let short = CalibreOPF.iso639_1(lower)
        if short.count == 2 { return short }
        let prefix = short.split(separator: "-").first.map(String.init) ?? short
        return prefix.count == 2 ? prefix : (short.isEmpty ? nil : short)
    }

    /// Fechas a «AAAA» o «AAAA-MM-DD»; descarta lo que no sea fecha.
    public static func cleanDate(_ date: String) -> String? {
        let trimmed = date.trimmingCharacters(in: .whitespaces)
        if trimmed.contains("T"), let day = CalibreOPF.calendarDay(trimmed) {
            return day.hasSuffix("-01-01") ? String(day.prefix(4)) : day
        }
        guard let match = trimmed.range(of: #"^\d{4}(-\d{2}(-\d{2})?)?"#, options: .regularExpression) else { return nil }
        let value = String(trimmed[match])
        if value.hasSuffix("-01-01") { return String(value.prefix(4)) }
        if value.count == 7 { return value + "-01" }
        return value
    }

    public static func cleanTags(_ tags: [String]) -> [String] {
        var seen = Set<String>()
        return tags
            .flatMap { $0.components(separatedBy: CharacterSet(charactersIn: ",;/")) }
            .map(collapseSpaces)
            .filter { !$0.isEmpty && $0.count <= 40 }
            .filter { seen.insert($0.lowercased()).inserted }
    }

    /// Solo dígitos (y X final); si no tiene 10 o 13, se deja como venía.
    public static func cleanISBN(_ isbn: String) -> String {
        let digits = isbn.uppercased().filter { $0.isNumber || $0 == "X" }
        return [10, 13].contains(digits.count) ? digits : isbn
    }

    /// Una sinopsis lista para leer. Las de Calibre y los EPUB traen HTML, y las de Google Books
    /// llegan pegadas («dos prólogos.La crítica») y recortadas con « ...»: se separan las frases
    /// y el corte se vuelve «…», como en el resto de la app (barrida del Duo, 1 dic 2026).
    public static func readableSummary(_ html: String) -> String {
        html.replacingOccurrences(of: "<br\\s*/?>|</p>", with: "\n", options: .regularExpression)
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&nbsp;", with: " ")
            // Una frase que termina pegada a la siguiente: minúscula, punto y mayúscula.
            .replacingOccurrences(of: "(\\p{Ll}{2})([.!?])(\\p{Lu}\\p{Ll})", with: "$1$2 $3", options: .regularExpression)
            .replacingOccurrences(of: "\\s*(\\.\\.\\.|…)\\s*$", with: "…", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func collapseSpaces(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
