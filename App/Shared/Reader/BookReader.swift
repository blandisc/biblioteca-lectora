import SwiftUI

/// El lector de un libro según su archivo: un PDF o un CBZ se lee cuadro por cuadro (CU-1), lo demás
/// en el lector web.
struct BookReader: View {
    let bookFile: URL
    var bookID: UUID? = nil
    var startCFI: String? = nil

    var body: some View {
        if ComicPages.opens(bookFile) {
            ComicReaderView(bookFile: bookFile, bookID: bookID)
        } else {
            ReaderView(bookFile: bookFile, bookID: bookID, startCFI: startCFI)
        }
    }
}
