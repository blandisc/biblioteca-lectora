import Foundation
import LectoraCore
import PDFKit
import WebKit

/// Lo que trae el archivo de un libro.
struct ExtractedMetadata: Sendable {
    var title: String?
    var authors: [String] = []
    var language: String?
    var publisher: String?
    var published: String?
    var summary: String?
    var tags: [String] = []
    var series: String?
    var seriesIndex: Double?
    var isbn: String?
    /// Imagen tal como viene (JPEG o PNG).
    var cover: Data?
}

extension ExtractedMetadata {
    /// Lo que la fuente de internet dijo, solo donde el archivo no dice nada: un EPUB del Internet Archive suele venir
    /// sin autor y con el título del nombre del archivo («Título - Autor»).
    func filled(from offer: BookOffer) -> ExtractedMetadata {
        var merged = self
        if merged.authors.isEmpty { merged.authors = offer.authors }
        let own = merged.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if own.isEmpty {
            merged.title = offer.title
        } else if let author = offer.authors.first, own.lowercased().hasSuffix(" - \(author.lowercased())") {
            merged.title = String(own.dropLast(author.count + 3)).trimmingCharacters(in: .whitespaces)
        }
        if merged.language == nil { merged.language = offer.language }
        if merged.publisher == nil { merged.publisher = offer.publisher }
        if merged.published == nil, let year = offer.year { merged.published = String(year) }
        return merged
    }
}

/// Lee los datos de EPUB, MOBI, AZW3, FB2 y CBZ con el mismo motor del lector
/// (foliate-js, en un WebView invisible) y los de PDF con PDFKit.
@MainActor
final class MetadataExtractor: NSObject, WKNavigationDelegate {
    /// Un libro dañado puede no terminar nunca de abrirse: después de esto se
    /// importa con los datos del nombre del archivo.
    nonisolated static let timeout: Duration = .seconds(20)

    private let schemeHandler = ReaderSchemeHandler()
    /// La preparación del WebView se comparte: dos llamadas no crean dos WebViews.
    private var ready: Task<WKWebView, Error>?
    private var loading: CheckedContinuation<Void, Error>?

    /// `LibraryStore` llama de una en una (importaciones en fila).
    func extract(from file: URL) async throws -> ExtractedMetadata {
        if file.pathExtension.lowercased() == "pdf" {
            return await Task.detached(priority: .userInitiated) { Self.pdfMetadata(file) }.value
        }
        let webView = try await readyWebView()
        schemeHandler.bookFile = file
        let url = ReaderSchemeHandler.bookURL(for: file).absoluteString
        // El tope de verdad se rinde (P1): antes el grupo de tareas esperaba al WebView atorado y la
        // importación no seguía. Al rendirse se tira el WebView; el siguiente libro arma otro.
        do {
            return try await Deadline.race(Self.timeout, onExpire: { @MainActor [weak self] in
                self?.tearDown(webView)
            }) { @MainActor in
                let result = try await webView.callAsyncJavaScript("return await window.lectora.extract(url)",
                                                                   arguments: ["url": url], contentWorld: .page)
                var metadata = Self.metadata(from: result)
                // Foliate usa la ruta temporal del visor si el cómic no trae título.
                // Sin ese nombre, la importación usa la oferta o el archivo original.
                if let title = metadata.title, title == URL(string: url)?.path {
                    metadata.title = nil
                }
                return metadata
            }
        } catch {
            tearDown(webView)
            throw error
        }
    }

    /// Suelta un WebView atorado: deja de cargar y ya no se reutiliza.
    private func tearDown(_ webView: WKWebView) {
        webView.stopLoading()
        webView.navigationDelegate = nil
        ready = nil
    }

    private static func metadata(from result: Any?) -> ExtractedMetadata {
        guard let values = result as? [String: Any] else { return ExtractedMetadata() }
        var metadata = ExtractedMetadata()
        metadata.title = values["title"] as? String
        metadata.authors = values["authors"] as? [String] ?? []
        metadata.language = values["language"] as? String
        metadata.publisher = values["publisher"] as? String
        metadata.published = values["published"] as? String
        metadata.summary = values["description"] as? String
        metadata.tags = values["subjects"] as? [String] ?? []
        metadata.series = values["series"] as? String
        metadata.seriesIndex = values["seriesIndex"] as? Double
        metadata.isbn = values["isbn"] as? String
        if let dataURL = values["cover"] as? String, let comma = dataURL.firstIndex(of: ",") {
            metadata.cover = Data(base64Encoded: String(dataURL[dataURL.index(after: comma)...]))
        }
        return metadata
    }

    private func readyWebView() async throws -> WKWebView {
        if let ready { return try await ready.value }
        let task = Task { @MainActor in try await self.makeWebView() }
        ready = task
        do {
            return try await task.value
        } catch {
            ready = nil
            throw error
        }
    }

    private func makeWebView() async throws -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.setURLSchemeHandler(schemeHandler, forURLScheme: ReaderSchemeHandler.scheme)
        let webView = WKWebView(frame: CGRect(origin: .zero, size: Theme.Size.offscreenReader), configuration: configuration)
        webView.navigationDelegate = self
        try await withCheckedThrowingContinuation { continuation in
            loading = continuation
            webView.load(URLRequest(url: ReaderSchemeHandler.readerURL))
        }
        // El módulo del lector puede tardar un instante más que la página.
        _ = try await webView.callAsyncJavaScript("""
            await new Promise((resolve, reject) => {
                const start = Date.now()
                const check = () => window.lectora?.extract ? resolve(true)
                    : Date.now() - start > 10000 ? reject(new Error('El lector no cargó'))
                    : setTimeout(check, 50)
                check()
            })
            return true
            """, contentWorld: .page)
        return webView
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loading?.resume()
        loading = nil
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        loading?.resume(throwing: error)
        loading = nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        loading?.resume(throwing: error)
        loading = nil
    }

    /// Suelta el PDF en cuanto termina: importar muchos seguidos no debe acumular archivos abiertos.
    nonisolated static func pdfMetadata(_ file: URL) -> ExtractedMetadata {
        autoreleasepool { readPDFMetadata(file) }
    }

    nonisolated private static func readPDFMetadata(_ file: URL) -> ExtractedMetadata {
        var metadata = ExtractedMetadata()
        guard let document = PDFDocument(url: file) else { return metadata }
        let attributes = document.documentAttributes ?? [:]
        metadata.title = attributes[PDFDocumentAttribute.titleAttribute] as? String
        if let author = attributes[PDFDocumentAttribute.authorAttribute] as? String {
            metadata.authors = author.components(separatedBy: CharacterSet(charactersIn: ";&"))
        }
        if let keywords = attributes[PDFDocumentAttribute.keywordsAttribute] as? [String] {
            metadata.tags = keywords
        }
        if let page = document.page(at: 0) {
            metadata.cover = CoverImaging.jpeg(from: page.thumbnail(of: Theme.Size.pdfCover, for: .mediaBox))
        }
        return metadata
    }
}
