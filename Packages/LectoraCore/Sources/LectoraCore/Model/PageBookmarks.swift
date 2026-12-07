import Foundation

/// Los marcadores de los lectores por página (PDF y cómic): el CFI es «pdf:<página>», con la página
/// contada desde 0, y es el mismo en los dos lectores, así un marcador puesto en el cómic se ve en
/// «Página» y al revés. Antes cada lector escribía y leía ese texto a mano.
public enum PageBookmarks {
    static let prefix = "pdf:"

    /// El CFI del marcador de una página: 11 → «pdf:11».
    public static func cfi(forPage page: Int) -> String {
        prefix + String(page)
    }

    /// La página de un CFI de marcador, o nil si no es de página: «pdf:11» → 11. Solo acepta el
    /// texto exacto que escribe `cfi(forPage:)`.
    public static func page(fromCFI cfi: String) -> Int? {
        guard cfi.hasPrefix(prefix), let page = Int(cfi.dropFirst(prefix.count)), page >= 0,
              self.cfi(forPage: page) == cfi else { return nil }
        return page
    }

    /// El avance (0 a 1) de una página en un documento de `pageCount` páginas: la última es 1.
    public static func fraction(ofPage page: Int, pageCount: Int) -> Double {
        Double(page + 1) / Double(max(1, pageCount))
    }

    /// El marcador de una página entre los del libro, si tiene.
    public static func mark(onPage page: Int, in marks: [Bookmark]) -> Bookmark? {
        marks.first { self.page(fromCFI: $0.cfi) == page }
    }

    /// Las páginas que tienen marcador.
    public static func pages(in marks: [Bookmark]) -> Set<Int> {
        Set(marks.compactMap { page(fromCFI: $0.cfi) })
    }

    /// Un marcador nuevo en una página, con su avance.
    public static func bookmark(bookID: UUID, page: Int, pageCount: Int, excerpt: String?) -> Bookmark {
        Bookmark(bookID: bookID, cfi: cfi(forPage: page), fraction: fraction(ofPage: page, pageCount: pageCount), excerpt: excerpt)
    }
}
