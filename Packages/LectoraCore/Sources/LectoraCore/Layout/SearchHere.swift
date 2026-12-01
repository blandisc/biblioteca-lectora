import Foundation

/// Dónde va «Aquí vas» entre los resultados de una búsqueda en el libro: antes del primero de tu página o
/// de una después, así nunca parte en dos los de una misma página (ronda 7, A19; ronda 8, C10). Sin
/// número de página, antes del primero que queda después de donde vas. Si todos quedan después, ninguno.
public enum SearchHere {
    public static func markBefore(pages: [Int?], fractions: [Double], here: Double, page: Int?) -> Int? {
        let index = fractions.indices.first { i in
            if let page, let found = pages[i] { return found >= page }
            return fractions[i] > here
        }
        guard let index, index > 0 else { return nil }
        return index
    }
}
