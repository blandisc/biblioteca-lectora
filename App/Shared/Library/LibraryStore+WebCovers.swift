import Foundation
import LectoraCore

extension LibraryStore {
    /// Las portadas que trajo internet para un libro, distintas entre sí y de la tuya (la misma imagen dos veces
    /// no es elección; una más grande que la tuya sí). La usan Editar datos del iPhone y la ficha de la Mac.
    func webCovers(for book: Book) async -> [URL] {
        let web = reviews[book.id] ?? []
        var seen: [URL] = []
        for url in web.flatMap({ [$0.coverURL].compactMap { $0 } + ($0.coverAlternatives ?? []) }) where !seen.contains(url) { seen.append(url) }
        await rememberCovers(seen)
        var urls = CoverImaging.distinct(seen)
        if let current = coverURL(for: book), let data = try? Data(contentsOf: current) {
            CoverImaging.remember(data, for: current)
            let mine = CoverImaging.pixelHeight(current) ?? 0
            urls = urls.filter { !CoverImaging.same($0, as: current) || (CoverImaging.pixelHeight($0) ?? 0) * 4 > mine * 5 }
        }
        return Array(urls.prefix(Theme.Size.editorWebCovers))
    }

    /// La portada guardada de un libro, para poder volver a ella («Antes: tu portada» en la Mac).
    func coverData(for book: Book) -> Data? {
        coverURL(for: book).flatMap { try? Data(contentsOf: $0) }
    }
}
