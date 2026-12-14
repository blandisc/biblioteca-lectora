import Foundation
import os
import UniformTypeIdentifiers
import WebKit

/// Sirve el lector (HTML + foliate-js) y el libro abierto bajo `lectora://app/…`.
///
/// Usar un esquema propio en lugar de `file://` permite cargar módulos ES y
/// aplicar una Content-Security-Policy que bloquea los scripts de los libros.
final class ReaderSchemeHandler: NSObject, WKURLSchemeHandler {
    static let scheme = "lectora"
    static let readerURL = URL(string: "lectora://app/reader.html")!

    /// URL del libro actual. Lleva la extensión real porque foliate-js la usa
    /// para distinguir formatos (p. ej. CBZ frente a EPUB, ambos ZIP).
    ///
    /// Cada apertura lleva su propia dirección (`book-<uuid>.epub`): con una sola para todos, WebKit podía
    /// devolver el libro anterior al volver a la app (Fer, 11 dic 2026: estaba en uno y regresé a
    /// «La ladrona de libros», el último que había leído el extractor de datos).
    static func bookURL(for file: URL) -> URL {
        URL(string: "lectora://app/book-\(UUID().uuidString).\(file.pathExtension.lowercased())")!
    }

    private let readerDirectory: URL?
    /// Archivo del libro actual (copia local dentro del contenedor de la app).
    var bookFile: URL?

    init(bundle: Bundle = .main) {
        readerDirectory = bundle.url(forResource: "Reader", withExtension: nil)
    }

    /// Pedidos en curso: uno que WebKit detuvo ya no recibe nada (si no, WebKit lanza una excepción).
    private var running = Set<ObjectIdentifier>()

    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url else {
            urlSchemeTask.didFailWithError(URLError(.badURL))
            return
        }
        let fileURL: URL?
        if url.path.hasPrefix("/book-") || url.path.hasPrefix("/book.") {
            fileURL = bookFile
        } else {
            let relative = String(url.path.drop(while: { $0 == "/" }))
            fileURL = readerDirectory.flatMap { directory in
                let candidate = directory.appendingPathComponent(relative).standardizedFileURL
                // No permitir salir de la carpeta del lector con "../". Se comparan carpetas
                // enteras: con texto, «…/Reader» también aceptaba «…/ReaderX» (B9).
                return Self.isInside(candidate, directory) ? candidate : nil
            }
        }
        guard let fileURL else {
            urlSchemeTask.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        // M10: el libro entero (un PDF puede pesar cientos de MB) se lee fuera del hilo de la
        // pantalla y mapeado del disco, no copiado a memoria; antes la app se congelaba al abrirlo.
        let id = ObjectIdentifier(urlSchemeTask)
        running.insert(id)
        // Por partes: el libro entero en memoria se copiaba otra vez a WebKit, y un EPUB ilustrado de
        // cientos de MB ocupaba el doble (revisión 4 dic 2026). Se deja de leer si el lector se cierra.
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let handle = try? FileHandle(forReadingFrom: fileURL),
                  let size = (try? fileURL.resourceValues(forKeys: [.fileSizeKey]))?.fileSize else {
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.running.remove(id) != nil else { return }
                    urlSchemeTask.didFailWithError(URLError(.fileDoesNotExist))
                }
                return
            }
            defer { try? handle.close() }
            let response = HTTPURLResponse(
                url: url,
                statusCode: 200,
                httpVersion: "HTTP/1.1",
                headerFields: [
                    "Content-Type": Self.mimeType(for: fileURL),
                    "Content-Length": String(size),
                    "Cache-Control": "no-store",
                ]
            )
            // AU-2: cada parte se entrega sin esperar al hilo de la pantalla (`main.sync` lo trababa y,
            // si la pantalla esperaba a WebKit, se quedaban esperándose los dos). Para no leer el libro
            // entero a memoria, a lo más `chunksInFlight` partes esperan su turno: el lector espera un
            // lugar libre, nunca a la pantalla. El orden se respeta: la fila de la pantalla es una sola.
            let slots = DispatchSemaphore(value: Self.chunksInFlight)
            let stopped = OSAllocatedUnfairLock(initialState: false)
            var first = true
            while !stopped.withLock({ $0 }) {
                let chunk = (try? handle.read(upToCount: Self.chunkBytes)) ?? nil
                let last = chunk == nil || chunk?.isEmpty == true || (chunk?.count ?? 0) < Self.chunkBytes
                let sendsResponse = first
                first = false
                slots.wait()
                DispatchQueue.main.async { [weak self] in
                    defer { slots.signal() }
                    guard let self, self.running.contains(id) else {
                        stopped.withLock { $0 = true }
                        return
                    }
                    if sendsResponse, let response { urlSchemeTask.didReceive(response) }
                    if let chunk, !chunk.isEmpty { urlSchemeTask.didReceive(chunk) }
                    if last { self.running.remove(id); urlSchemeTask.didFinish() }
                }
                if last { return }
            }
        }
    }

    private static let chunkBytes = 2 * 1024 * 1024
    /// Partes leídas que pueden esperar a la vez su entrega a WebKit (AU-2): tope de memoria de
    /// `chunksInFlight × chunkBytes` y la lectura nunca se adelanta de más.
    private static let chunksInFlight = 3

    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {
        running.remove(ObjectIdentifier(urlSchemeTask))
    }

    /// ¿`file` está dentro de `folder`? Compara carpeta por carpeta, no el texto de la ruta.
    static func isInside(_ file: URL, _ folder: URL) -> Bool {
        let parts = file.standardizedFileURL.pathComponents
        let base = folder.standardizedFileURL.pathComponents
        return parts.count > base.count && Array(parts.prefix(base.count)) == base
    }

    static func mimeType(for url: URL) -> String {
        switch url.pathExtension.lowercased() {
        case "js", "mjs": return "text/javascript"
        case "html": return "text/html"
        case "css": return "text/css"
        case "epub": return "application/epub+zip"
        case "cbz": return "application/vnd.comicbook+zip"
        case "fb2": return "application/x-fictionbook+xml"
        case "mobi", "azw3": return "application/x-mobipocket-ebook"
        default:
            return UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        }
    }
}
