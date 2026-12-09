import Foundation

/// Nombres de autor: cada fuente los escribe a su manera («Cervantes Saavedra, Miguel de», «Miguel de Cervantes
/// Saavedra», con fechas…). Aquí se dicen todos igual, para que un autor no se parta en dos estantes.
public enum AuthorName {
    private static let suffixes: Set<String> = ["jr", "jr.", "sr", "sr.", "ii", "iii", "iv", "inc", "inc.", "ltd", "ltd.", "llc", "co.", "et al.", "et al"]

    /// «Cervantes Saavedra, Miguel de, 1547-1616» → «Miguel de Cervantes Saavedra». Lo que no se puede afirmar
    /// (tres partes, «Anónimo», una organización) se deja como llegó.
    public static func tidy(_ raw: String) -> String {
        var parts = raw.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        // Las fechas de vida sobran: «1547-1616», «b. 1900», «(1547-1616)».
        if let last = parts.last, looksLikeDates(last) { parts.removeLast() }
        guard parts.count == 2, !suffixes.contains(parts[1].lowercased()) else {
            return parts.joined(separator: ", ")
        }
        return parts[1] + " " + parts[0]
    }

    private static func looksLikeDates(_ text: String) -> Bool {
        let stripped = text.trimmingCharacters(in: CharacterSet(charactersIn: "()[] "))
        guard let first = stripped.first else { return false }
        let lower = stripped.lowercased()
        return first.isNumber || stripped.hasPrefix("-") || lower.hasPrefix("b.") || lower.hasPrefix("d.") || lower.hasPrefix("ca.")
    }

    /// Una clave para comparar autores: sin acentos ni mayúsculas, solo el apellido (la última palabra).
    public static func surnameKey(_ author: String) -> String {
        Fold.text(tidy(author)).split(separator: " ").last.map(String.init) ?? ""
    }
}

/// Títulos: Project Gutenberg escribe en mayúscula cada palabra («Vida De Lazarillo De Tormes Y De Sus Fortunas»).
/// En los idiomas donde las palabras de enlace van en minúscula, se devuelven a minúscula.
public enum TitleStyle {
    private static let connectors: [String: Set<String>] = [
        "es": ["de", "del", "la", "las", "el", "los", "y", "e", "o", "u", "en", "con", "por", "para", "a", "al", "un", "una", "que", "se", "sus", "su", "lo", "sin", "sobre"],
        "pt": ["de", "do", "da", "dos", "das", "e", "o", "a", "os", "as", "em", "com", "para", "por"],
        "fr": ["de", "du", "des", "la", "le", "les", "et", "en", "à", "au", "aux", "un", "une", "sur", "dans"],
        "it": ["di", "del", "della", "dei", "delle", "il", "la", "le", "lo", "e", "in", "con", "per", "da", "un", "una"],
        "ca": ["de", "del", "la", "les", "el", "els", "i", "en", "amb", "per", "a", "al", "un", "una"],
    ]

    /// «Vida De Lazarillo De Tormes Y De Sus Fortunas» → «Vida de Lazarillo de Tormes y de sus Fortunas».
    /// Solo cuando hay al menos dos enlaces en mayúscula (uno solo puede ser un nombre propio: «La Mancha»).
    public static func tidy(_ title: String, language: String?) -> String {
        guard let language, let code = BookLanguage.code(for: language), let words = connectors[code] else { return title }
        var tokens = title.components(separatedBy: " ")
        func isConnector(_ token: String) -> Bool { words.contains(token.lowercased()) && token.first?.isUppercase == true }
        guard tokens.indices.dropFirst().filter({ isConnector(tokens[$0]) }).count >= 2 else { return title }
        for index in tokens.indices.dropFirst() where isConnector(tokens[index]) {
            // Después de un punto, dos puntos o raya empieza una frase: ahí la mayúscula es correcta.
            if let previous = tokens[index - 1].last, ".:?!—–".contains(previous) { continue }
            tokens[index] = tokens[index].lowercased()
        }
        return tokens.joined(separator: " ")
    }
}

/// Texto para comparar: sin acentos, sin mayúsculas, sin signos y con un solo espacio.
public enum Fold {
    public static func text(_ raw: String) -> String {
        let folded = raw.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en"))
        let letters = folded.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? Character($0) : " " }
        return String(letters).split(separator: " ").joined(separator: " ")
    }
}

public extension BookOffer {
    /// El libro con sus datos en limpio: autores en «Nombre Apellido» y título sin mayúsculas de más.
    func tidied() -> BookOffer {
        var copy = self
        copy.authors = authors.map(AuthorName.tidy).filter { !$0.isEmpty }
        // El Archive a veces usa el nombre del archivo como título: «lazarillo_de_tormes».
        var named = title
        if !named.contains(" "), named.contains("_") {
            named = named.replacingOccurrences(of: "_", with: " ")
            named = named.prefix(1).uppercased() + named.dropFirst()
        }
        copy.title = TitleStyle.tidy(named, language: language)
        return copy
    }

    /// Lo que hace «el mismo libro» para agrupar ediciones de varias fuentes: título (hasta el subtítulo) + apellido.
    var editionKey: String {
        let main = title.components(separatedBy: CharacterSet(charactersIn: ":(")).first ?? title
        let skipped: Set<String> = ["el", "la", "los", "las", "the", "a", "an", "un", "una"]
        let words = Fold.text(main).split(separator: " ").map(String.init).filter { !skipped.contains($0) }
        let author = authors.first.map(AuthorName.surnameKey) ?? ""
        return words.joined(separator: " ") + "|" + author
    }
}
