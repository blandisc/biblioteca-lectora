import Foundation
import Network

/// IC1: tu Gabinete vive en su carpeta de iCloud Drive («Gabinete», en Archivos y en el Finder)
/// sin que tengas que moverlo, para que lo que añades en un aparato llegue a los demás.
///
/// - Sin cuenta de iCloud, o si volviste a la carpeta del dispositivo, no hace nada.
/// - El primer aparato pasa su biblioteca a iCloud con `move(toCabinet:)`: copia, comprueba y solo
///   entonces quita la copia de aquí.
/// - Los demás encuentran la biblioteca ya en iCloud: la usan y le añaden los libros que tenían
///   aquí (los repetidos no se duplican). Su carpeta de antes se queda donde estaba, sin tocar.
extension LibraryStore {
    /// Cuánto espero a que baje la lista de iCloud antes de añadirle tus libros de aquí.
    private static let joinWait: Duration = .seconds(120)

    func joinAppCloud() async {
        guard isLocal, !UserDefaults.standard.bool(forKey: CabinetLocation.cloudDeclinedKey) else { return }
        guard let cloud = await Task.detached(priority: .utility, operation: { CabinetLocation.appCloud() }).value else { return }
        // La carpeta de iCloud de la app (no la de un libro).
        let destination = cloud
        try? FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        guard await Task.detached(priority: .utility, operation: { CabinetLocation.hasLibrary(in: cloud) }).value else {
            // Primer aparato: la biblioteca de aquí se pasa entera (también una vacía).
            do { try await move(toCabinet: cloud) } catch { cloudJoinFailed(error) }
            return
        }
        // Otro aparato ya la puso en iCloud: la uso y le añado los libros que tenía aquí.
        let mine = books.compactMap { fileURL(for: $0) }
        let localNotes = CabinetLocation.notes(in: cabinet)
        do { try use(cabinet: cloud) } catch { cloudJoinFailed(error); return }
        guard !mine.isEmpty || FileManager.default.fileExists(atPath: localNotes.path) else { return }
        // Mientras baja la lista de iCloud no se añade nada (auditoría 6): espero a que termine.
        let deadline = ContinuousClock.now + Self.joinWait
        while waitingForCloud, ContinuousClock.now < deadline {
            try? await Task.sleep(for: CloudFiles.settle)
        }
        guard !waitingForCloud else { return }
        if !mine.isEmpty { _ = await importFiles(mine) }
        Self.copyMissingNotes(from: localNotes, to: CabinetLocation.notes(in: cloud))
    }

    /// Las notas de aquí que no están en iCloud se copian (nunca se pisa una que ya está).
    private static func copyMissingNotes(from source: URL, to cloudNotes: URL) {
        let manager = FileManager.default
        guard let walker = manager.enumerator(at: source, includingPropertiesForKeys: nil) else { return }
        for case let file as URL in walker where file.pathExtension == "md" {
            let relative = file.path.replacingOccurrences(of: source.path + "/", with: "")
            let target = cloudNotes.appendingPathComponent(relative)
            guard !manager.fileExists(atPath: target.path) else { continue }
            let destination = target.deletingLastPathComponent()
            try? manager.createDirectory(at: destination, withIntermediateDirectories: true)
            try? manager.copyItem(at: file, to: target)
        }
    }

    /// No se pudo pasar a iCloud: tu biblioteca sigue aquí, intacta, y se vuelve a intentar al abrir la app.
    private func cloudJoinFailed(_ error: Error) {
        NSLog("Gabinete IC1: %@", String(describing: error))
        explain("Tu biblioteca sigue en este aparato", error.localizedDescription
            + " Lo vuelvo a intentar la próxima vez que abras Gabinete.")
    }
}

/// AL1 · Espacio: cuánto pesa tu biblioteca en iCloud y cuánto ocupa en este aparato.
struct SpaceUsage: Equatable {
    var total: Int64 = 0
    var here: Int64 = 0
    var booksHere = 0
    /// Libros terminados que están en este aparato y se pueden dejar solo en iCloud.
    var finishedHere: [URL] = []
    var finishedBytes: Int64 = 0

    /// Lee los tamaños fuera de la pantalla: con mil libros tarda.
    static func measure(_ files: [(url: URL, finished: Bool)]) -> SpaceUsage {
        var usage = SpaceUsage()
        for (url, finished) in files {
            let size = CloudFiles.size(of: url) ?? 0
            usage.total += size
            guard CloudFiles.isDownloaded(url) else { continue }
            usage.here += size
            usage.booksHere += 1
            if finished, CloudFiles.isInCloud(url) {
                usage.finishedHere.append(url)
                usage.finishedBytes += size
            }
        }
        return usage
    }
}

extension LibraryStore {
    func measureSpace() async -> SpaceUsage {
        let files = books.compactMap { book in fileURL(for: book).map { ($0, book.readingStatus == .finished) } }
        return await Task.detached(priority: .utility) { SpaceUsage.measure(files) }.value
    }
}


extension CloudFiles {
    /// Cada cuánto vuelvo a ver si ya hay Wi-Fi.
    static let wifiCheck: Duration = .seconds(5)
}

/// AL1: un libro pesado (más de `CloudFiles.heavy`) con datos móviles pregunta antes de bajar.
enum CellularGate {
    /// La red de ahora cuesta (datos móviles o Wi-Fi compartido del teléfono).
    static func isExpensive() async -> Bool {
        await withCheckedContinuation { done in
            let monitor = NWPathMonitor()
            monitor.pathUpdateHandler = { path in
                monitor.cancel()
                done.resume(returning: path.isExpensive)
            }
            monitor.start(queue: .global(qos: .utility))
        }
    }

    /// Espera a una red que no cuesta (Wi-Fi). Se acaba si cancelan la tarea.
    static func waitForWiFi() async {
        while !Task.isCancelled, await isExpensive() {
            try? await Task.sleep(for: CloudFiles.wifiCheck)
        }
    }
}
