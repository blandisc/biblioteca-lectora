import Foundation
import LectoraCore

// MARK: - Marcadores

extension LibraryStore {
    func bookmarks(for bookID: UUID) -> [Bookmark] {
        state.bookmarks(for: bookID)
    }

    func addBookmark(_ bookmark: Bookmark) {
        record(bookmark.changes(clock: clock))
        objectWillChange.send()
    }

    func removeBookmark(id: UUID) {
        record([Bookmark.deletion(id: id, clock: clock)])
        objectWillChange.send()
    }

    /// «Deshacer» tras quitar un marcador: vuelve el mismo, en su lugar, en todos tus aparatos.
    func restoreBookmark(_ bookmark: Bookmark) {
        record(bookmark.restoration(clock: clock))
        objectWillChange.send()
    }

    // Los marcadores por página de PDF y cómic: el mismo formato en los dos lectores (`PageBookmarks`).

    /// El marcador de una página de un PDF o un cómic, si tiene.
    func pageBookmark(bookID: UUID, page: Int) -> Bookmark? {
        PageBookmarks.mark(onPage: page, in: bookmarks(for: bookID))
    }

    /// Pone o quita el marcador de una página; el extracto solo se pide al ponerlo.
    func togglePageBookmark(bookID: UUID, page: Int, pageCount: Int, excerpt: () -> String? = { nil }) {
        if let mark = pageBookmark(bookID: bookID, page: page) {
            removeBookmark(id: mark.id)
        } else {
            addBookmark(PageBookmarks.bookmark(bookID: bookID, page: page, pageCount: pageCount, excerpt: excerpt()))
        }
    }
}
