import SwiftUI

/// El lector de un libro según su archivo: un PDF o un CBZ se lee cuadro por cuadro (CU-1), lo demás
/// en el lector web.
struct BookReader: View {
    let bookFile: URL
    var bookID: UUID? = nil
    var startCFI: String? = nil

    /// PD1: un PDF se abre como documento salvo que lo hayas pedido (o detectado) como cómic.
    @State private var asComic: Bool?
    /// Cambiaste de Página a Cómic (o al revés) desde «Aa»: el otro lector abre con la tarjeta ya puesta,
    /// sin bajarla y volverla a subir, para seguir eligiendo (Fernando, 5 dic 2026).
    @State private var keepLook = false

    var body: some View {
        if bookFile.pathExtension.lowercased() == "pdf", !(asComic ?? PDFReader.opensAsComic(bookFile, bookID: bookID)) {
            PDFDocumentScreen(bookFile: bookFile, bookID: bookID, lookOpen: keepLook) { fromLook in swap(comic: true, fromLook) }
        } else if ComicPages.opens(bookFile) {
            ComicReaderView(bookFile: bookFile, bookID: bookID, readAsPage: bookFile.pathExtension.lowercased() == "pdf" ? {
                PDFReadMode.choose(.document, for: (bookID ?? AnnotationStore.bookID(for: bookFile)).uuidString)
                swap(comic: false, true)
            } : nil, lookOpen: keepLook)
        } else {
            ReaderView(bookFile: bookFile, bookID: bookID, startCFI: startCFI)
        }
    }

    /// Un lector cede su lugar al otro sin animar: la tarjeta de uno se va y la del otro ya está.
    private func swap(comic: Bool, _ fromLook: Bool) {
        var quiet = Transaction()
        quiet.disablesAnimations = true
        withTransaction(quiet) { keepLook = fromLook; asComic = comic }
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
