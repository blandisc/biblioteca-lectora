import Foundation
import LectoraCore

/// Trae un libro encontrado en internet a un archivo temporal, listo para que la biblioteca lo importe con lo
/// mismo de siempre (duplicados, datos, portada). Nunca toca tu Gabinete: eso lo hace `importFiles`.
///
/// La descarga la hace el sistema (`URLSession.download`): no pasa por el hilo de la interfaz, avisa su avance y se
/// cancela de verdad. Si se corta, lo bajado se guarda y el siguiente intento sigue de ahí.
@MainActor
final class BookFetcher {
    static let shared = BookFetcher()

    private let archive = InternetArchiveSearch()

    /// Carpeta de trabajo: cada descarga tiene la suya y se borra al terminar, falle o no; las que quedaron de una
    /// sesión anterior (la app se cerró a media descarga) se barren al empezar.
    private let work = FileManager.default.temporaryDirectory.appendingPathComponent("gabinete-buscar", isDirectory: true)
    private var swept = false

    /// Lo que se bajó a medias, por libro, para seguir de ahí.
    private var resumable: [String: Data] = [:]
    /// El enlace que una fuente con cuenta ya dio (gastó una descarga del día): un reintento lo reutiliza en vez de
    /// gastar otra.
    private var links: [String: (file: RemoteFile, date: Date)] = [:]
    private static let linkLife: TimeInterval = 10 * 60

    /// Cuánto hay que tener libre, por cada byte del libro: lo bajado, la copia dentro del Gabinete y el margen.
    static let spaceFactor: Int64 = 3

    // MARK: Antes de bajar

    /// Averigua qué archivo se va a bajar y cuánto pesa, sin gastar nada (el Internet Archive publica varios por libro).
    func prepare(_ offer: BookOffer) async throws -> BookOffer {
        guard offer.source == .internetArchive, offer.fileURL == nil else { return offer }
        return try await archive.resolve(offer)
    }

    /// Lo que falta de espacio libre para este libro, o nil si cabe (o no se sabe cuánto pesa).
    func missingSpace(for offer: BookOffer) -> Int64? {
        guard let size = offer.sizeBytes, size > 0 else { return nil }
        let needed = size * Self.spaceFactor
        let probe = FileManager.default.temporaryDirectory
        let free = (try? probe.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?
            .volumeAvailableCapacityForImportantUsage
        guard let free, free < needed else { return nil }
        return needed
    }

    /// Se dejó de querer este libro: lo bajado a medias ya no sirve.
    func forget(_ offer: BookOffer) { resumable[offer.id] = nil }

    // MARK: Bajar

    /// Baja el libro (ya preparado) y devuelve su archivo. `progress` va de 0 a 1 (nil si el servidor no dice el tamaño).
    func fetch(_ offer: BookOffer, progress: @escaping @MainActor (Double?) -> Void) async throws -> URL {
        sweepOldFolders()
        if let needed = missingSpace(for: offer) { throw AcquireError.noSpace(needed: needed) }
        let mine = work.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: mine, withIntermediateDirectories: true)  // fuera del Gabinete (temporal)
        do {
            let file: URL
            if offer.source.isFree {
                guard let url = offer.fileURL else { throw AcquireError.nothingToDownload }
                file = try await download(url, for: offer, as: offer.fileName, into: mine, progress: progress)
            } else {
                guard let personal = Edition.personalSource(for: offer.source) else { throw AcquireError.nothingToDownload }
                let remote = try await remoteFile(for: offer, from: personal)
                file = try await download(remote.url, for: offer, as: offer.fileName, into: mine, headers: remote.headers, progress: progress)
            }
            // Un libro de verdad antes de que entre al Gabinete: una página de error con nombre de libro no pasa.
            let verdict = try DownloadedFileCheck.inspect(file, format: offer.format, expectedSHA256: offer.sha256)
            guard verdict.looksLikeBook else {
                links[offer.id] = nil
                throw AcquireError.corrupt
            }
            Edition.personalSource(for: offer.source)?.noteDownload(of: offer, hashMatched: verdict.hashMatches)
            links[offer.id] = nil
            resumable[offer.id] = nil
            return file
        } catch {
            // Lo que se bajó a medias no se queda en el aparato (antes quedaba hasta que el sistema limpiara).
            try? FileManager.default.removeItem(at: mine)
            throw error
        }
    }

    /// Quita lo que quedó en la carpeta de trabajo (después de importar).
    func clean(_ file: URL) {
        try? FileManager.default.removeItem(at: file.deletingLastPathComponent())
    }

    private func remoteFile(for offer: BookOffer, from personal: any PersonalSource) async throws -> RemoteFile {
        if let known = links[offer.id], Date().timeIntervalSince(known.date) < Self.linkLife { return known.file }
        let remote = try await personal.fileSource(for: offer)
        links[offer.id] = (remote, Date())
        return remote
    }

    private func sweepOldFolders() {
        guard !swept else { return }
        swept = true
        let old = Date().addingTimeInterval(-3600)
        let folders = (try? FileManager.default.contentsOfDirectory(at: work, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        for folder in folders {
            let date = (try? folder.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
            if date < old { try? FileManager.default.removeItem(at: folder) }
        }
        // Lo que el sistema dejó de una descarga cortada porque la app se cerró (`CFNetworkDownload_….tmp`).
        let system = FileManager.default.temporaryDirectory
        for file in (try? FileManager.default.contentsOfDirectory(at: system, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        where file.lastPathComponent.hasPrefix("CFNetworkDownload_") {
            let date = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
            if date < old { try? FileManager.default.removeItem(at: file) }
        }
    }

    private func download(_ url: URL, for offer: BookOffer, as name: String, into folder: URL, headers: [String: String] = [:],
                          progress: @escaping @MainActor (Double?) -> Void) async throws -> URL {
        var request = URLRequest(url: url)
        request.setValue("Gabinete (lector de libros)", forHTTPHeaderField: "User-Agent")
        for (field, value) in headers { request.setValue(value, forHTTPHeaderField: field) }
        request.timeoutInterval = 60
        let part = folder.appendingPathComponent(UUID().uuidString + ".part")
        let job = FileDownload(into: part, progress: progress)
        do {
            let (temporary, response): (URL, URLResponse)
            if let data = resumable[offer.id] {
                resumable[offer.id] = nil
                do { (temporary, response) = try await job.run(resumeData: data) }
                catch let error as URLError where error.code != .cancelled && error.code != .notConnectedToInternet {
                    // Lo guardado ya no sirve (la fuente lo olvidó): se empieza de nuevo.
                    (temporary, response) = try await FileDownload(into: part, progress: progress).run(request: request)
                }
            } else {
                (temporary, response) = try await job.run(request: request)
            }
            let http = response as? HTTPURLResponse
            guard http.map({ (200..<300).contains($0.statusCode) }) ?? true else {
                try? FileManager.default.removeItem(at: temporary)
                throw AcquireError.sourceDown("La fuente")
            }
            if (response.mimeType ?? "").contains("html"), !name.lowercased().hasSuffix(".html") {
                try? FileManager.default.removeItem(at: temporary)
                throw AcquireError.corrupt
            }
            let target = folder.appendingPathComponent(name)
            try? FileManager.default.removeItem(at: target)
            try FileManager.default.moveItem(at: temporary, to: target)  // fuera del Gabinete (temporal)
            let size = (try? target.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            guard size > 0 else { throw AcquireError.nothingToDownload }
            // Un archivo cortado a la mitad no es un libro (solo se compara si el servidor no lo comprimió).
            let expected = response.expectedContentLength
            if expected > 0, http?.value(forHTTPHeaderField: "Content-Encoding") == nil, Int64(size) < expected { throw AcquireError.interrupted }
            progress(1)
            return target
        } catch let error as URLError {
            if let data = (error as NSError).userInfo[NSURLSessionDownloadTaskResumeData] as? Data, error.code != .cancelled || !Task.isCancelled {
                resumable[offer.id] = data
            }
            switch error.code {
            case .cancelled: throw CancellationError()
            case .notConnectedToInternet, .dataNotAllowed: throw AcquireError.offline
            case .networkConnectionLost, .timedOut: throw AcquireError.interrupted
            default: throw AcquireError.failed(error.localizedDescription)
            }
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as AcquireError {
            throw error
        } catch {
            throw AcquireError.failed(error.localizedDescription)
        }
    }
}

/// Una descarga con su propia sesión: avisa su avance, se cancela al instante y, si se corta, entrega lo bajado para
/// seguir de ahí. (`URLSession.download(for:delegate:)` no entrega el avance.)
private final class FileDownload: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let destination: URL
    private let report: @MainActor (Double?) -> Void
    private let lock = NSLock()
    private var last = -1
    private var task: URLSessionDownloadTask?
    private var session: URLSession?
    private var continuation: CheckedContinuation<(URL, URLResponse), Error>?
    private var cancelled = false
    private var moved = false
    private var moveFailure: Error?

    init(into destination: URL, progress: @escaping @MainActor (Double?) -> Void) {
        self.destination = destination
        self.report = progress
    }

    func run(request: URLRequest) async throws -> (URL, URLResponse) { try await start { $0.downloadTask(with: request) } }
    func run(resumeData: Data) async throws -> (URL, URLResponse) { try await start { $0.downloadTask(withResumeData: resumeData) } }

    private func start(_ make: @escaping (URLSession) -> URLSessionDownloadTask) async throws -> (URL, URLResponse) {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                lock.lock()
                let session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
                let task = make(session)
                self.session = session
                self.task = task
                self.continuation = continuation
                let cancelNow = cancelled
                lock.unlock()
                if cancelNow { task.cancel() } else { task.resume() }
            }
        } onCancel: {
            lock.lock()
            cancelled = true
            let task = task
            lock.unlock()
            task?.cancel()
        }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        let fraction = totalBytesExpectedToWrite > 0 ? min(Double(totalBytesWritten) / Double(totalBytesExpectedToWrite), 1) : nil
        let step = fraction?.percentNumber ?? -2
        lock.lock()
        let changed = step != last
        last = step
        lock.unlock()
        guard changed else { return }
        let report = report
        Task { @MainActor in report(fraction) }
    }

    /// El archivo del sistema se borra al volver de aquí: se mueve ya.
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        try? FileManager.default.removeItem(at: destination)
        do {
            try FileManager.default.moveItem(at: location, to: destination)
            moved = true
        } catch {
            moveFailure = error
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        lock.lock()
        let continuation = continuation
        self.continuation = nil
        lock.unlock()
        session.finishTasksAndInvalidate()
        if let error { continuation?.resume(throwing: error) }
        else if moved, let response = task.response { continuation?.resume(returning: (destination, response)) }
        else { continuation?.resume(throwing: moveFailure ?? URLError(.cannotCreateFile)) }
    }
}
