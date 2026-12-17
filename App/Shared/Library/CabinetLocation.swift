import Foundation
import os
import LectoraCore

/// Dónde vive el Gabinete: una carpeta con la biblioteca (forma de Calibre) y
/// las notas (Markdown), una al lado de la otra:
///
///     Gabinete/
///       Biblioteca/   ← la abre Calibre tal cual
///       Notas/        ← la abre Obsidian o cualquier editor
///
/// Por defecto está en el dispositivo (Archivos › En mi iPhone › Gabinete). Si
/// eliges otra carpeta (por ejemplo en iCloud Drive) se guarda un marcador
/// para volver a abrirla en cada arranque.
enum CabinetLocation {
    static let libraryFolder = "Biblioteca"
    static let notesFolder = "Notas"
    private static let bookmarkKey = "gabinete.bookmark"

    /// Carpeta del Gabinete en el dispositivo.
    static var local: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Gabinete", isDirectory: true)
    }

    /// La carpeta en uso: la de iCloud de la app, la elegida (si sigue disponible) o la local.
    static func current() -> URL {
        if let path = UserDefaults.standard.string(forKey: cloudKey) { return URL(fileURLWithPath: path, isDirectory: true) }
        return resolveBookmark() ?? local
    }

    // MARK: iCloud de la app (IC1)

    static let cloudContainer = "iCloud.mx.iracheta.gabinete"
    /// Ruta de la carpeta de iCloud de la app cuando el Gabinete vive ahí. No necesita marcador:
    /// la carpeta es de la app y su ruta no cambia.
    private static let cloudKey = "gabinete.icloud"
    /// Volviste a la carpeta del dispositivo: ya no se pasa sola a iCloud.
    static let cloudDeclinedKey = "gabinete.icloud.no"

    /// La carpeta «Gabinete» de la app en iCloud Drive, o nil sin cuenta de iCloud. La primera
    /// vez puede tardar: llámala fuera del hilo principal.
    nonisolated static func appCloud() -> URL? {
        FileManager.default.url(forUbiquityContainerIdentifier: cloudContainer)?
            .appendingPathComponent("Documents", isDirectory: true)
    }

    /// La copia en este aparato del registro de una biblioteca (`ChangeLog.cacheDirectory`): una por
    /// biblioteca, nombrada por su ruta.
    nonisolated static func logCopy(for root: URL) -> URL {
        let name = String(PendingWrites.identityPath(for: root).unicodeScalars.reduce(UInt64(1469598103934665603)) { ($0 ^ UInt64($1.value)) &* 1099511628211 }, radix: 36)
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("CopiaRegistro/\(name)", isDirectory: true)
    }

    static func isAppCloud(_ cabinet: URL) -> Bool {
        cabinet.standardizedFileURL.path.contains("iCloud~mx~iracheta~gabinete")
    }

    static func library(in cabinet: URL) -> URL {
        cabinet.appendingPathComponent(libraryFolder, isDirectory: true)
    }

    static func notes(in cabinet: URL) -> URL {
        cabinet.appendingPathComponent(notesFolder, isDirectory: true)
    }

    static func isLocal(_ cabinet: URL) -> Bool {
        cabinet.standardizedFileURL == local.standardizedFileURL
    }

    /// ¿Ya hay una biblioteca de Gabinete en esa carpeta? Pide permiso a la carpeta mientras
    /// mira (A5: en el iPhone, sin permiso, una carpeta de iCloud recién elegida siempre se veía
    /// vacía y se ofrecía «Mover» en vez de «Abrir»).
    static func hasLibrary(in cabinet: URL) -> Bool {
        let accessing = cabinet.startAccessingSecurityScopedResource()
        defer { if accessing { cabinet.stopAccessingSecurityScopedResource() } }
        return FileManager.default.fileExists(atPath: library(in: cabinet).appendingPathComponent(".lectora").path)
    }

    /// «iCloud Drive › Gabinete», «En este iPhone» (o iPad, o Mac), o el nombre de la carpeta.
    static func displayName(_ cabinet: URL) -> String {
        if isLocal(cabinet) { return DeviceKind.current.here }
        if isAppCloud(cabinet) { return "iCloud Drive › Gabinete" }
        let path = cabinet.standardizedFileURL.path
        if let range = path.range(of: "com~apple~CloudDocs/") {
            return "iCloud Drive › " + path[range.upperBound...].replacingOccurrences(of: "/", with: " › ")
        }
        if path.contains("Mobile Documents") { return "iCloud Drive › " + cabinet.lastPathComponent }
        return cabinet.lastPathComponent
    }

    // MARK: Marcador

    /// Recuerda la carpeta elegida. En el Mac el marcador lleva el permiso del
    /// sandbox; en el iPhone, el de la carpeta que elegiste en Archivos.
    static func remember(_ cabinet: URL) throws {
        if isAppCloud(cabinet) {
            UserDefaults.standard.set(cabinet.standardizedFileURL.path, forKey: cloudKey)
            UserDefaults.standard.removeObject(forKey: bookmarkKey)
            return
        }
        UserDefaults.standard.removeObject(forKey: cloudKey)
        #if os(macOS)
        let options: URL.BookmarkCreationOptions = [.withSecurityScope]
        #else
        let options: URL.BookmarkCreationOptions = []
        #endif
        let data = try cabinet.bookmarkData(options: options, includingResourceValuesForKeys: nil, relativeTo: nil)
        UserDefaults.standard.set(data, forKey: bookmarkKey)
    }

    static func forget() {
        UserDefaults.standard.removeObject(forKey: bookmarkKey)
        UserDefaults.standard.removeObject(forKey: cloudKey)
    }

    private static var accessing: URL?

    private static func resolveBookmark() -> URL? {
        guard let data = UserDefaults.standard.data(forKey: bookmarkKey) else { return nil }
        #if os(macOS)
        let options: URL.BookmarkResolutionOptions = [.withSecurityScope]
        #else
        let options: URL.BookmarkResolutionOptions = []
        #endif
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: data, options: options, relativeTo: nil, bookmarkDataIsStale: &stale) else {
            return nil
        }
        startAccessing(url)
        if stale { try? remember(url) }
        return url
    }

    /// Mantiene abierto el permiso de la carpeta mientras se use.
    static func startAccessing(_ url: URL) {
        guard accessing != url else { return }
        accessing?.stopAccessingSecurityScopedResource()
        accessing = url.startAccessingSecurityScopedResource() ? url : nil
    }

    // MARK: Copias a medias (auditoría 7, M2)

    private static let stagingKey = "gabinete.copias"

    /// Anota que este aparato empieza a copiar el Gabinete a `destination` con ese token: si la
    /// app se cierra a media copia, al abrirla sé dónde quedó la carpeta de trabajo y la quito.
    static func rememberStaging(token: String, destination: URL) {
        #if os(macOS)
        let options: URL.BookmarkCreationOptions = [.withSecurityScope]
        #else
        let options: URL.BookmarkCreationOptions = []
        #endif
        guard let data = try? destination.bookmarkData(options: options, includingResourceValuesForKeys: nil, relativeTo: nil) else { return }
        var saved = UserDefaults.standard.dictionary(forKey: stagingKey) as? [String: Data] ?? [:]
        saved[token] = data
        UserDefaults.standard.set(saved, forKey: stagingKey)
    }

    static func forgetStaging(tokens: some Sequence<String>) {
        var saved = UserDefaults.standard.dictionary(forKey: stagingKey) as? [String: Data] ?? [:]
        for token in tokens { saved[token] = nil }
        UserDefaults.standard.set(saved, forKey: stagingKey)
    }

    /// Los movimientos que este aparato empezó y no terminó: su token y a dónde copiaba.
    static func pendingStagings() -> [(token: String, destination: URL?)] {
        let saved = UserDefaults.standard.dictionary(forKey: stagingKey) as? [String: Data] ?? [:]
        #if os(macOS)
        let options: URL.BookmarkResolutionOptions = [.withSecurityScope]
        #else
        let options: URL.BookmarkResolutionOptions = []
        #endif
        return saved.sorted { $0.key < $1.key }.map { token, data in
            var stale = false
            return (token, try? URL(resolvingBookmarkData: data, options: options, relativeTo: nil, bookmarkDataIsStale: &stale))
        }
    }

    // MARK: Migración

    /// Lectora guardaba la biblioteca en «Biblioteca Lectora»: pasa a «Gabinete/Biblioteca».
    static func migrateLegacyFolder() {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let legacy = documents.appendingPathComponent("Biblioteca Lectora", isDirectory: true)
        let target = library(in: local)
        let manager = FileManager.default
        guard manager.fileExists(atPath: legacy.path), !manager.fileExists(atPath: target.path) else { return }
        let hadLocal = manager.fileExists(atPath: local.path)
        do {
            try manager.createDirectory(at: local, withIntermediateDirectories: true)
            try manager.moveItem(at: legacy, to: target)
        } catch {
            // P1: si no se movió, la biblioteca vieja se queda donde estaba y no nace una vacía
            // que la tape la próxima vez.
            Bitacora.archivos.error("No pude mover «Biblioteca Lectora» a Gabinete: \(error.localizedDescription, privacy: .public)")
            if !hadLocal, (try? manager.contentsOfDirectory(atPath: local.path))?.isEmpty == true {
                try? manager.removeItem(at: local)
            }
        }
    }
}

/// Archivos de iCloud Drive que aún no están en el dispositivo.
enum CloudFiles {
    /// Lo que se le da a iCloud para bajar los archivos chicos antes de volver a leer.
    static let settle: Duration = .seconds(3)
    /// Cada cuánto se pregunta si ya bajó un archivo.
    static let poll: Duration = .milliseconds(500)
    /// Cuántas veces (cada `settle`) se reintenta escribir lo que espera a iCloud: unos dos
    /// minutos; después, al volver a la app o al abrirla.
    static let waitAttempts = 40

    /// El archivo no está bajado: en su lugar hay un «.nombre.icloud».
    static func isPlaceholder(_ file: URL) -> Bool { CloudFile.isPlaceholder(file) }

    /// Si dos aparatos cambiaron el mismo archivo a la vez (una portada), iCloud guarda las dos versiones
    /// en conflicto: se queda la más nueva y las demás se descartan, sin copias sueltas (SY-1, 7 dic 2026).
    /// Solo portadas (P1): un catálogo o unos subrayados en conflicto no se deciden por la fecha.
    static func settleConflicts(_ url: URL) {
        guard CloudFile.isCover(url) else {
            assertionFailure("settleConflicts solo es para portadas: \(url.lastPathComponent)")
            return
        }
        guard let conflicts = NSFileVersion.unresolvedConflictVersionsOfItem(at: url), !conflicts.isEmpty,
              let current = NSFileVersion.currentVersionOfItem(at: url) else { return }
        do {
            try resolveCover(current: current.modificationDate, versions: conflicts,
                             date: { $0.modificationDate },
                             replace: { _ = try $0.replaceItem(at: url) },
                             resolve: { $0.isResolved = true })
        } catch {
            // La portada ganadora podría seguir sin descargar. Se reintenta al volver a leerla.
            Bitacora.archivos.error("Sigue pendiente una portada de iCloud: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Si falla la sustitución, ninguna versión se da por resuelta. Una versión nueva
    /// que llegue entre tanto queda fuera de este lote y se mira la próxima vez.
    static func resolveCover<T>(current: Date?, versions: [T], date: (T) -> Date?,
                                replace: (T) throws -> Void, resolve: (T) -> Void) rethrows {
        guard let current, !versions.isEmpty else { return }
        var winner: T?
        var latest = current
        for version in versions {
            guard let stamp = date(version) else { return }
            if stamp > latest { latest = stamp; winner = version }
        }
        if let winner { try replace(winner) }
        for version in versions { resolve(version) }
    }

    /// ¿Está el archivo en el dispositivo? (Fuera de iCloud, siempre.)
    static func isDownloaded(_ url: URL) -> Bool {
        if CloudFile.isPlaceholder(url) { return false }
        return statusWithoutPlaceholder(url).downloaded
    }

    /// Dónde está un libro, en una sola consulta: armar la Biblioteca preguntaba tres veces por
    /// libro y, con cientos en iCloud, se trababa al cambiar de pantalla (3 dic 2026).
    struct Status: Equatable {
        var inCloud: Bool
        var downloaded: Bool
    }

    static func freshValues(_ url: URL, keys: Set<URLResourceKey>) -> URLResourceValues? {
        // Foundation conserva el estado en la URL. La misma ruta podía seguir como
        // «sin descargar» un minuto después de que iCloud ya hubiera entregado la imagen.
        var current = url
        current.removeAllCachedResourceValues()
        return try? current.resourceValues(forKeys: keys)
    }

    static func status(_ url: URL) -> Status {
        if CloudFile.isPlaceholder(url) { return Status(inCloud: true, downloaded: false) }
        return statusWithoutPlaceholder(url)
    }

    private static func statusWithoutPlaceholder(_ url: URL) -> Status {
        guard let values = freshValues(url, keys: [.isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey]),
              values.isUbiquitousItem == true else { return Status(inCloud: false, downloaded: true) }
        // Para leer un libro basta la copia local. Una portada cambiada en otro equipo
        // necesita la versión vigente, no la anterior que iCloud llama «downloaded».
        let status = values.ubiquitousItemDownloadingStatus
        let outdatedCover = status == .downloaded && CloudFile.isCover(url)
        return Status(inCloud: true, downloaded: status != .notDownloaded && !outdatedCover)
    }

    /// Lo que pesa el archivo aunque no esté en el aparato (AL1: la nube dice cuánto bajaría).
    /// En el Mac lo da el archivo; en el iPhone, su marcador «.nombre.icloud».
    static func size(of url: URL) -> Int64? {
        if let size = freshValues(url, keys: [.fileSizeKey])?.fileSize { return Int64(size) }
        guard let data = try? Data(contentsOf: CloudFile.placeholder(for: url)),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let size = plist["NSURLFileSizeKey"] as? NSNumber else { return nil }
        return size.int64Value
    }

    /// «47 MB», como lo dice Archivos.
    static func sizeText(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    /// Un libro de más de esto avisa cuánto pesa antes de bajarlo (AL1).
    static let heavy: Int64 = 50_000_000

    /// ¿El archivo vive en iCloud (se puede quitar del aparato y volver a bajar)?
    static func isInCloud(_ url: URL) -> Bool {
        status(url).inCloud
    }

    /// Lo quita de este aparato; sigue en iCloud y en tu biblioteca.
    static func removeFromDevice(_ url: URL) throws {
        try FileManager.default.evictUbiquitousItem(at: url)
    }

    /// Lo baja a este aparato sin abrirlo.
    static func keepOnDevice(_ url: URL) {
        try? FileManager.default.startDownloadingUbiquitousItem(at: url)
    }

    /// Pide bajarlo y espera (hasta `timeout`) a que llegue.
    static func ensureDownloaded(_ url: URL, timeout: TimeInterval = 120) async -> Bool {
        guard !Task.isCancelled else { return false }
        if isDownloaded(url) { return true }
        try? FileManager.default.startDownloadingUbiquitousItem(at: url)
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            do { try await Task.sleep(for: CloudFiles.poll) }
            catch { return false }
            guard !Task.isCancelled else { return false }
            if isDownloaded(url) { return true }
        }
        return isDownloaded(url)
    }

    /// Pide bajar (sin esperar) los archivos pequeños que la app necesita a
    /// mano: registros del catálogo, portadas, metadata.opf y notas. Los libros
    /// se bajan al abrirlos.
    static func requestSmallFiles(in folder: URL, preserveNotes: Bool = false) {
        // Fuera de iCloud no hay nada que bajar.
        guard isInCloud(folder) else { return }
        let manager = FileManager.default
        // Lo que dice iCloud de cada archivo viene con el recorrido: preguntarlo otra vez por archivo (y buscar su
        // marcador) eran tres consultas al disco por libro en cada arranque (con 5000 libros, ~1 s, 10 dic 2026).
        var keys: Set<URLResourceKey> = [.isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey]
        if preserveNotes { keys.insert(.ubiquitousItemHasUnresolvedConflictsKey) }
        guard let walker = manager.enumerator(at: folder, includingPropertiesForKeys: Array(keys),
                                              options: []) else { return }
        var conflicts: [URL] = []
        var covers: [URL] = []
        for case let url as URL in walker {
            let name = url.lastPathComponent
            // Un archivo que no está en el dispositivo aparece como «.nombre.icloud»: se pide el de verdad.
            let wanted: URL
            if let real = CloudFile.realName(ofPlaceholder: name) {
                wanted = url.deletingLastPathComponent().appendingPathComponent(real)
            } else {
                guard isSmall(name), let values = try? url.resourceValues(forKeys: keys),
                      values.isUbiquitousItem == true else { continue }
                if preserveNotes, values.ubiquitousItemHasUnresolvedConflicts == true,
                   url.pathExtension.lowercased() == NoteFolder.fileExtension,
                   url.deletingLastPathComponent().standardizedFileURL.path == folder.standardizedFileURL.path {
                    conflicts.append(url)
                }
                guard values.ubiquitousItemDownloadingStatus == .notDownloaded else { continue }
                wanted = url
            }
            guard isSmall(wanted.lastPathComponent) else { continue }
            if CloudFile.isCover(wanted) { covers.append(wanted) } else { try? manager.startDownloadingUbiquitousItem(at: wanted) }
        }
        requestCoversLater(covers)
        // Fuera del recorrido para no enumerar las copias que acabamos de crear.
        let notes = NoteFolder(url: folder)
        for file in conflicts {
            for version in NSFileVersion.unresolvedConflictVersionsOfItem(at: file) ?? [] {
                // Si falta descargarla, se vuelve a examinar al regresar a la app.
                guard version.hasLocalContents else { continue }
                do {
                    try notes.preserveConflict(of: file, bytes: Data(contentsOf: version.url))
                } catch {
                    Bitacora.archivos.error("Sigue pendiente una copia de nota en conflicto: \(error.localizedDescription, privacy: .private)")
                }
            }
        }
    }

    /// Las portadas se piden después: pedir mil al abrir formaba en la fila de iCloud a las que tienes en
    /// pantalla, que tardaban mucho en aparecer (14 dic 2026). Las que se ven las pide la portada misma.
    private static func requestCoversLater(_ covers: [URL]) {
        guard !covers.isEmpty else { return }
        Task.detached(priority: .background) {
            try? await Task.sleep(for: coversLater)
            // Lotes pequeños para no tapar las descargas que pide la persona.
            let batch = 8
            for start in stride(from: 0, to: covers.count, by: batch) {
                guard !Task.isCancelled else { return }
                await withTaskGroup(of: Void.self) { group in
                    for cover in covers[start...].prefix(batch) {
                        group.addTask {
                            if await ensureDownloaded(cover, timeout: 8) { CoverImaging.refreshPreview(cover) }
                        }
                    }
                }
            }
        }
    }

    /// Cuánto se espera para pedir las portadas que no estás viendo.
    static let coversLater: Duration = .seconds(1)

    private static func isSmall(_ name: String) -> Bool {
        name.hasSuffix(".jsonl") || name.hasSuffix(".json") || name == "cover.jpg" || name == "metadata.opf" || name.lowercased().hasSuffix(".md")
    }
}

extension ChangeLogError: @retroactive LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .ownLogNotDownloaded:
            "Tu biblioteca todavía se está bajando de iCloud. Espera un momento y vuelve a intentarlo."
        }
    }
}

extension NoteFolderError: @retroactive LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .notDownloaded:
            "Esta nota todavía se está bajando de iCloud. Espera un momento y vuelve a intentarlo."
        }
    }
}
