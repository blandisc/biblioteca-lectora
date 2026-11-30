import Foundation

/// Una lista como texto que se puede volver a separar sin partir nada: «Pérez & Hijos»
/// o «Ciencia, ficción» dentro de un elemento se escapan con «\».
public enum ListText {
    public static func join(_ items: [String], separator: String) -> String {
        items.map { $0.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: separator, with: "\\" + separator) }
            .joined(separator: separator)
    }

    /// Lo contrario de `join`. Un texto sin escapes (guardado antes) se separa como siempre.
    public static func split(_ text: String, separator: String) -> [String] {
        guard !separator.isEmpty, !text.isEmpty else { return text.isEmpty ? [] : [text] }
        var items: [String] = [], current = ""
        var rest = Substring(text)
        while !rest.isEmpty {
            if rest.hasPrefix("\\" + separator) {
                current += separator
                rest = rest.dropFirst(separator.count + 1)
            } else if rest.hasPrefix("\\\\") {
                current += "\\"
                rest = rest.dropFirst(2)
            } else if rest.hasPrefix(separator) {
                items.append(current)
                current = ""
                rest = rest.dropFirst(separator.count)
            } else {
                current.append(rest.removeFirst())
            }
        }
        items.append(current)
        return items
    }
}

extension String {
    /// A lo más `limit` letras, cortado entre palabras y con «…» (auditoría 7): la vista previa de
    /// una nota se cortaba a media palabra y sin «…». Un texto que cabe se queda igual; una sola
    /// palabra más larga que el límite sí se corta, también con «…».
    public func clipped(to limit: Int) -> String {
        guard count > limit, limit > 0 else { return self }
        let head = prefix(limit)
        let cut = self[head.endIndex].isWhitespace ? head[...] : head[..<(head.lastIndex(where: \.isWhitespace) ?? head.endIndex)]
        let words = cut.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ",;:.-–—")))
        return (words.isEmpty ? String(head) : words) + "…"
    }
}

extension String {
    /// Lo que distingue un título cuando no cabe entero: sin su primera palabra («Capítulo primero» →
    /// «primero», «Capítulo 12» → «12»), que suele ser igual en todos (ronda 5 del Duo, C8). Con una
    /// sola palabra, el título.
    public var droppingFirstWord: String {
        let words = split(whereSeparator: \.isWhitespace)
        return words.count > 1 ? words.dropFirst().joined(separator: " ") : self
    }

    /// Unas `reach` letras antes y después de la primera vez que aparece alguno de `terms` (sin
    /// distinguir mayúsculas ni acentos), en un renglón y cortado entre palabras, con «…» donde
    /// falta texto (ronda 3 del Duo, A13: el pasaje terminaba en «Fi…» a media palabra). `nil` si
    /// ninguno aparece.
    public func excerpt(around terms: [String], reach: Int) -> String? {
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        let flat = split(whereSeparator: \.isNewline).joined(separator: " ")
        guard let range = terms.lazy.filter({ !$0.isEmpty }).compactMap({ flat.range(of: $0, options: options) }).first
        else { return nil }
        var start = flat.index(range.lowerBound, offsetBy: -reach, limitedBy: flat.startIndex) ?? flat.startIndex
        var end = flat.index(range.upperBound, offsetBy: reach, limitedBy: flat.endIndex) ?? flat.endIndex
        // Al principio, desde la palabra siguiente; al final, hasta la palabra anterior: nunca media.
        if start > flat.startIndex, !flat[flat.index(before: start)].isWhitespace,
           let space = flat[start..<range.lowerBound].firstIndex(where: \.isWhitespace) {
            start = flat.index(after: space)
        }
        if end < flat.endIndex, !flat[end].isWhitespace,
           let space = flat[range.upperBound..<end].lastIndex(where: \.isWhitespace) {
            end = space
        }
        let words = flat[start..<end].trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: ",;:")))
        return (start > flat.startIndex ? "…" : "") + words + (end < flat.endIndex ? "…" : "")
    }
}
