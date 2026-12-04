import Foundation

/// DT2: cómo se abre un PDF sin que lo hayas elegido. Se miran páginas repartidas por todo el libro,
/// no solo las primeras: la portada, los créditos y el índice casi no traen texto y una novela se
/// abría como cómic (lote 1 de Calibre: «Wintergirls», «Winning»).
public enum PDFKind {
    /// Cuántas páginas se miran, repartidas del principio al final.
    public static let sampledPages = 8
    /// Letras seleccionables para contar una página como «de texto».
    static let textPage = 200
    /// Un escaneado sin texto de más páginas que esto es un libro, no un cómic.
    static let longScan = 200

    /// Las páginas que se miran en un PDF de `pageCount` páginas.
    public static func samples(pageCount: Int) -> [Int] {
        guard pageCount > 0 else { return [] }
        let count = min(pageCount, sampledPages)
        return (0..<count).map { $0 * pageCount / count + pageCount / (2 * count) }.map { min($0, pageCount - 1) }
    }

    /// Documento si al menos un tercio de las páginas miradas trae texto, o si es un escaneado largo.
    public static func isDocument(lettersPerSample letters: [Int], pageCount: Int) -> Bool {
        guard !letters.isEmpty else { return false }
        let textPages = letters.filter { $0 >= textPage }.count
        if textPages * 3 >= letters.count { return true }
        return textPages == 0 && pageCount > longScan
    }

    // MARK: CQ1 · ¿Tiene cuadros?

    /// Cuántas páginas se miran, una sola vez, al pedir «Leer como cómic».
    public static let panelSamples = 12

    /// Las páginas donde se buscan cuadros: repartidas, sin la portada.
    public static func panelSamplePages(pageCount: Int) -> [Int] {
        guard pageCount > 1 else { return pageCount == 1 ? [0] : [] }
        let count = min(pageCount - 1, panelSamples)
        return (0..<count).map { 1 + $0 * (pageCount - 1) / count }
    }

    /// Es cómic si al menos la mitad de las páginas miradas trae dos cuadros o más.
    public static func hasPanels(panelsPerSample panels: [Int]) -> Bool {
        guard !panels.isEmpty else { return false }
        return panels.filter { $0 > 1 }.count * 2 >= panels.count
    }
}
