import Foundation
import LectoraCore

/// Trae un libro encontrado en internet a un archivo temporal, listo para que la biblioteca lo importe con lo
/// mismo de siempre (duplicados, datos, portada). Nunca toca tu Gabinete: eso lo hace `importFiles`.
@MainActor
final class BookFetcher {
    static let shared = BookFetcher()

    private let archive = InternetArchiveSearch()

    /// Carpeta de trabajo: se vacía sola al empezar cada descarga y al terminar de importar.
    private let work = FileManager.default.temporaryDirectory.appendingPathComponent("gabinete-buscar", isDirectory: true)

    /// Baja el libro y devuelve su archivo. `progress` va de 0 a 1 (nil si el servidor no dice el tamaño).
    func fetch(_ offer: BookOffer, progress: @escaping @MainActor (Double?) -> Void) async throws -> URL {
        let folder = work.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)  // fuera del Gabinete (temporal)
        let file: URL
        if offer.source.isFree {
            let ready = offer.source == .internetArchive ? try await archive.resolve(offer) : offer
            guard let url = ready.fileURL else { throw AcquireError.nothingToDownload }
            file = try await download(url, as: ready.fileName, into: folder, progress: progress)
        } else {
            guard let personal = Edition.personalSource(for: offer.source) else { throw AcquireError.nothingToDownload }
            let remote = try await personal.fileSource(for: offer)
            file = try await download(remote.url, as: offer.fileName, into: folder, headers: remote.headers, progress: progress)
        }
        // Un libro de verdad antes de que entre al Gabinete: una página de error con nombre de libro no pasa.
        let verdict = try DownloadedFileCheck.inspect(file, format: offer.format, expectedSHA256: offer.sha256)
        if !verdict.looksLikeBook {
            try? FileManager.default.removeItem(at: folder)
            throw AcquireError.corrupt
        }
        Edition.personalSource(for: offer.source)?.noteDownload(of: offer, hashMatched: verdict.hashMatches)
        return file
    }

    /// Quita lo que quedó en la carpeta de trabajo (después de importar).
    func clean(_ file: URL) {
        try? FileManager.default.removeItem(at: file.deletingLastPathComponent())
    }

    private func download(_ url: URL, as name: String, into folder: URL, headers: [String: String] = [:],
                          progress: @escaping @MainActor (Double?) -> Void) async throws -> URL {
        var request = URLRequest(url: url)
        request.setValue("Gabinete (lector de libros)", forHTTPHeaderField: "User-Agent")
        for (field, value) in headers { request.setValue(value, forHTTPHeaderField: field) }
        request.timeoutInterval = 60
        do {
            let (bytes, response) = try await URLSession.shared.bytes(for: request)
            guard (response as? HTTPURLResponse).map({ (200..<300).contains($0.statusCode) }) ?? true else {
                throw AcquireError.sourceDown("La fuente")
            }
            if (response.mimeType ?? "").contains("html"), !name.lowercased().hasSuffix(".html") { throw AcquireError.corrupt }
            let total = response.expectedContentLength > 0 ? Double(response.expectedContentLength) : nil
            let target = folder.appendingPathComponent(name)
            FileManager.default.createFile(atPath: target.path, contents: nil)
            let handle = try FileHandle(forWritingTo: target)  // fuera del Gabinete (temporal)
            defer { try? handle.close() }
            var buffer = Data()
            var received = 0.0
            for try await byte in bytes {
                buffer.append(byte)
                if buffer.count >= 64 * 1024 {
                    try handle.write(contentsOf: buffer)
                    received += Double(buffer.count)
                    buffer.removeAll(keepingCapacity: true)
                    progress(total.map { min(received / $0, 1) })
                }
            }
            try handle.write(contentsOf: buffer)
            let size = (try? target.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            guard size > 0 else { throw AcquireError.nothingToDownload }
            // Un archivo cortado a la mitad no es un libro (solo se compara si el servidor no lo comprimió).
            if let total, (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Encoding") == nil, Double(size) < total { throw AcquireError.corrupt }
            return target
        } catch let error as URLError where error.code == .notConnectedToInternet {
            throw AcquireError.offline
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as AcquireError {
            throw error
        } catch {
            throw AcquireError.failed(error.localizedDescription)
        }
    }
}
