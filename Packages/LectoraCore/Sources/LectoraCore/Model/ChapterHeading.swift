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
