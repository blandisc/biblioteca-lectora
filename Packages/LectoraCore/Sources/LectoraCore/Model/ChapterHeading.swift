import Foundation

/// La portadilla de un libro suele llamarse como el libro: entonces el «capítulo» no dice nada nuevo
/// y el lector no lo repite debajo del título (6 dic 2026).
public enum ChapterHeading {
    public static func repeatsTitle(chapter: String, title: String) -> Bool {
        let fold: (String) -> String = {
            $0.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
                .components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ")
        }
        let c = fold(chapter), t = fold(title)
        return !c.isEmpty && (c == t || t.hasPrefix(c) || c.hasPrefix(t))
    }
}

/// Una parte del libro («PRIMERA PARTE Equipo de herramientas…», «Parte II») agrupa capítulos: nunca se
/// presenta como un capítulo más, ni en el lector ni en el índice ni en el aviso de continuo
/// («Maneras de amar», 6 dic 2026).
extension ChapterHeading {
    private static let ordinals = "primera|segunda|tercera|cuarta|quinta|sexta|s[eé]ptima|octava|novena|d[eé]cima|first|second|third|fourth|fifth|sixth|seventh|eighth|ninth|tenth"

    /// Lo de encima y el título de una entrada del índice: «Primera parte» o «Capítulo 3»; `nil` si la
    /// entrada no dice qué es.
    public static func split(_ label: String) -> (kicker: String, title: String)? {
        let text = label.trimmingCharacters(in: .whitespacesAndNewlines)
        if let part = partPrefix(text) {
            let rest = text.dropFirst(part.count).trimmingCharacters(in: CharacterSet(charactersIn: " .:-–—").union(.whitespacesAndNewlines))
            let kicker = part.prefix(1).uppercased() + part.dropFirst().lowercased()
            return (kicker.replacingOccurrences(of: "  ", with: " "), rest.isEmpty ? kicker : rest)
        }
        let numbered = try! Regex("^(\\d+|[IVXLCDM]+)[.:)]?\\s+(.+)$")
        if let match = text.firstMatch(of: numbered), let number = match.output[1].substring, let rest = match.output[2].substring {
            return ("Capítulo \(number)", String(rest))
        }
        return nil
    }

    /// Si la entrada es una parte del libro, no un capítulo.
    public static func isPart(_ label: String) -> Bool {
        partPrefix(label.trimmingCharacters(in: .whitespacesAndNewlines)) != nil
    }

    private static func partPrefix(_ text: String) -> String? {
        let ordinal = try! Regex("^(?i)(\(ordinals))\\s+(parte|part)\\b")
        if let match = text.firstMatch(of: ordinal) { return String(text[match.range]) }
        let numbered = try! Regex("^(?i)(parte|part)\\s+(\\d+|[IVXLCDM]+|uno|dos|tres|cuatro|cinco|one|two|three|four|five)\\b")
        if let match = text.firstMatch(of: numbered) {
            return String(text[match.range])
        }
        return nil
    }

    /// El índice con las partes como encabezados: sus capítulos suben un nivel, para que un capítulo se vea
    /// como capítulo aunque el libro lo guarde dentro de una parte.
    public static func contentsDepths(labels: [String], depths: [Int]) -> [Int] {
        var partDepths: [Int] = []
        return zip(labels, depths).map { label, depth in
            partDepths.removeAll { $0 >= depth }
            let shown = max(0, depth - partDepths.count)
            if isPart(label) { partDepths.append(depth) }
            return shown
        }
    }
}
