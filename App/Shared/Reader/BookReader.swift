import SwiftUI

/// El lector de un libro según su archivo: un PDF o un CBZ se lee cuadro por cuadro (CU-1), lo demás
/// en el lector web.
struct BookReader: View {
    let bookFile: URL
    var bookID: UUID? = nil
    var startCFI: String? = nil

    /// PD1: un PDF se abre como documento salvo que lo hayas pedido (o detectado) como cómic.
    @State private var asComic: Bool?

    var body: some View {
        if bookFile.pathExtension.lowercased() == "pdf", !(asComic ?? PDFReader.opensAsComic(bookFile, bookID: bookID)) {
            PDFDocumentScreen(bookFile: bookFile, bookID: bookID) { asComic = true }
        } else if ComicPages.opens(bookFile) {
            ComicReaderView(bookFile: bookFile, bookID: bookID, readAsPage: bookFile.pathExtension.lowercased() == "pdf" ? {
                PDFReadMode.choose(.document, for: (bookID ?? AnnotationStore.bookID(for: bookFile)).uuidString)
                asComic = false
            } : nil)
        } else {
            ReaderView(bookFile: bookFile, bookID: bookID, startCFI: startCFI)
        }
    }
}

/// Qué lector toma un PDF: lo que elegiste en «Aa» o en la ficha; sin elección, documento. El lector
/// de cómics corrige solo los escaneos sin texto (`ComicPages.looksLikeDocument`).
enum PDFReader {
    static func opensAsComic(_ file: URL, bookID: UUID?) -> Bool {
        let key = bookID?.uuidString ?? file.deletingPathExtension().lastPathComponent
        return PDFReadMode.chosen(for: key) == .comic
    }
}
