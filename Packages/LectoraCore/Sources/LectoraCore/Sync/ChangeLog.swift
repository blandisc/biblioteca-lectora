import Foundation

/// Registro de cambios en una carpeta (p. ej. `Biblioteca Lectora/.lectora/registro/`).
///
/// Cada dispositivo escribe solo `<deviceID>.jsonl` (un cambio por línea) y lee
/// los archivos de todos. Como nunca hay dos escritores sobre el mismo archivo,
/// la nube (iCloud Drive, Google Drive…) no puede generar conflictos de edición.
///
/// La coordinación con iCloud (`NSFileCoordinator`) vive en la capa de la app;
/// este tipo solo hace E/S de archivos para poder probarse en cualquier plataforma.
public struct ChangeLog: Sendable {
    public let directory: URL
    public let deviceID: String

    /// Una copia en este aparato de lo último que se leyó de cada registro. Los registros solo
    /// crecen, así que una copia vieja es un principio válido: si iCloud está bajando la versión
    /// nueva (la Mac escribe mientras migra), se lee la copia y la biblioteca no sale vacía
    /// (3 dic 2026). Se sigue avisando que falta bajar el registro, para esperar lo nuevo.
    public let cacheDirectory: URL?

    public init(directory: URL, deviceID: String, cacheDirectory: URL? = nil) {
        self.directory = directory
        self.deviceID = deviceID
        self.cacheDirectory = cacheDirectory
    }

    public var ownFile: URL {
        directory.appendingPathComponent("\(deviceID).jsonl")
    }

    private static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return encoder
    }

    /// El marcador que deja iCloud cuando desaloja el registro propio: `.<id>.jsonl.icloud`.
    public var ownPlaceholder: URL {
        directory.appendingPathComponent(".\(ownFile.lastPathComponent).icloud")
    }

    /// Agrega cambios al registro propio del dispositivo.
    ///
    /// Si iCloud desalojó el registro propio, pide bajarlo y lanza `ownLogNotDownloaded`:
    /// crear uno nuevo con solo lo reciente lo reemplazaría en todos los dispositivos.
    public func append(_ changes: [Change]) throws {
        guard !changes.isEmpty else { return }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: ownFile.path),
           FileManager.default.fileExists(atPath: ownPlaceholder.path) {
            try? FileManager.default.startDownloadingUbiquitousItem(at: ownFile)
            throw ChangeLogError.ownLogNotDownloaded
        }
        let encoder = Self.makeEncoder()
        var data = Data()
        for change in changes {
            data.append(try encoder.encode(change))
            data.append(0x0A)
        }
        try LineFile.append(data, to: ownFile)
    }

    /// Resultado de leer todos los registros.
    public struct ReadResult: Sendable {
        public var changes: [Change]
        /// Líneas que no se pudieron leer (p. ej. un archivo a medio sincronizar).
        /// Se ignoran; se volverán a leer completas en la siguiente pasada.
        public var skippedLines: Int
        /// Archivos que no se pudieron abrir (p. ej. uno de iCloud sin bajar estando
        /// sin conexión). Los demás sí se leen.
        public var skipped: [URL] = []
        /// Registros que iCloud todavía no baja (solo está su marcador `.<id>.jsonl.icloud`),
        /// también el propio (auditoría 3). También van en `skipped`: no se leyeron, no están
        /// vacíos. Quien lee pide bajarlos y vuelve a leer; mientras, no vacía lo que tenía.
        public var notDownloaded: [URL] = []
        /// Se leyó todo lo que hay en la carpeta.
        public var isComplete: Bool { skipped.isEmpty }
    }

    /// Lee los cambios de todos los dispositivos. Solo lanza si no se puede listar la carpeta:
    /// un archivo o una línea dañada se salta y se reporta, sin perder los demás.
    public func readAll() throws -> ReadResult {
        // Sin la carpeta (iCloud aún no la abre al arrancar la app), lo último que se leyó en este
        // aparato: tus libros salen de inmediato y sin internet, como en Libros de Apple (4 dic 2026).
        guard FileManager.default.fileExists(atPath: directory.path),
              let entries = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else {
            return readCopies()
        }
        let files = entries
            .filter { $0.pathExtension == "jsonl" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        // Un registro desalojado por iCloud no se salta en silencio: en el primer arranque, con el
        // propio sin bajar, la biblioteca salía vacía (auditoría 3).
        let present = Set(files.map(\.lastPathComponent))
        let notDownloaded = entries.compactMap { entry -> URL? in
            guard let name = CloudFile.realName(ofPlaceholder: entry.lastPathComponent), name.hasSuffix(".jsonl"),
                  !present.contains(name) else { return nil }
            return directory.appendingPathComponent(name)
        }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        var changes: [Change] = []
        var skipped = 0
        var skippedFiles: [URL] = notDownloaded
        let parse = { (data: Data) in
            let (found, bad) = Self.decode(lines: data.split(separator: 0x0A, omittingEmptySubsequences: true))
            changes += found
            skipped += bad
        }
        if let cacheDirectory { try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true) }
        for file in files {
            guard let data = try? Data(contentsOf: file) else {
                skippedFiles.append(file)
                continue
            }
            parse(data)
            if let copy = cacheDirectory?.appendingPathComponent(file.lastPathComponent),
               (try? copy.resourceValues(forKeys: [.fileSizeKey]).fileSize) != data.count {
                try? data.write(to: copy, options: .atomic)
            }
        }
        // Lo que no se pudo leer de iCloud, de la última copia de este aparato.
        for file in skippedFiles {
            if let copy = cacheDirectory?.appendingPathComponent(file.lastPathComponent),
               let data = try? Data(contentsOf: copy) { parse(data) }
        }
        return ReadResult(changes: changes, skippedLines: skipped, skipped: skippedFiles, notDownloaded: notDownloaded)
    }

    /// Lo que guardé de cada registro en este aparato, marcado como no leído de la carpeta: quien
    /// lee vuelve a intentar con iCloud y, mientras, enseña esto.
    /// Solo la última copia de este aparato, sin tocar iCloud: es instantáneo. Al arrancar, leer un
    /// registro que iCloud está bajando dejaba la app sin abrir ventana (Mac, revisión 4 dic 2026).
    public func readCachedCopies() -> ReadResult { readCopies() }

    private func readCopies() -> ReadResult {
        guard let cacheDirectory,
              let copies = try? FileManager.default.contentsOfDirectory(at: cacheDirectory, includingPropertiesForKeys: nil)
                .filter({ $0.pathExtension == "jsonl" }), !copies.isEmpty else {
            return ReadResult(changes: [], skippedLines: 0)
        }
        var changes: [Change] = []
        var skipped = 0
        for copy in copies {
            guard let data = try? Data(contentsOf: copy) else { continue }
            let (found, bad) = Self.decode(lines: data.split(separator: 0x0A, omittingEmptySubsequences: true))
            changes += found
            skipped += bad
        }
        let missing = copies.map { directory.appendingPathComponent($0.lastPathComponent) }
        return ReadResult(changes: changes, skippedLines: skipped, skipped: missing, notDownloaded: missing)
    }

    /// Descifra las líneas en paralelo, en tramos, uno por núcleo: con años de registro, una por
    /// una tardaba casi medio segundo al abrir la app (4 dic 2026). El orden se conserva.
    static func decode(lines: [Data.SubSequence]) -> (changes: [Change], skipped: Int) {
        let chunk = 512
        let parts = (lines.count + chunk - 1) / chunk
        guard parts > 1 else { return decode(lines[...]) }
        var results = [(changes: [Change], skipped: Int)](repeating: ([], 0), count: parts)
        results.withUnsafeMutableBufferPointer { slots in
            let slots = slots
            DispatchQueue.concurrentPerform(iterations: parts) { part in
                let start = part * chunk
                slots[part] = decode(lines[start..<min(start + chunk, lines.count)])
            }
        }
        return (results.flatMap(\.changes), results.reduce(0) { $0 + $1.skipped })
    }

    private static func decode(_ lines: ArraySlice<Data.SubSequence>) -> (changes: [Change], skipped: Int) {
        let decoder = JSONDecoder()
        var changes: [Change] = []
        changes.reserveCapacity(lines.count)
        var skipped = 0
        for line in lines {
            if let change = try? decoder.decode(Change.self, from: Data(line)) { changes.append(change) } else { skipped += 1 }
        }
        return (changes, skipped)
    }
}

public enum ChangeLogError: Error, Equatable {
    /// El registro propio está en iCloud pero no en este dispositivo; ya se pidió bajarlo.
    case ownLogNotDownloaded
}

/// Archivos de una línea por registro (`.jsonl`): el registro de cambios y el de sesiones.
public enum LineFile {
    /// Agrega líneas al final. Si la última quedó cortada (la app se cerró a media escritura),
    /// primero termina esa línea: así la rota se pierde sola y la nueva no se pega a ella.
    public static func append(_ data: Data, to file: URL) throws {
        // Si estoy moviendo el Gabinete, la última pasada lo copia (auditoría 5).
        defer { WriteJournal.shared.note(file) }
        guard FileManager.default.fileExists(atPath: file.path) else {
            try data.write(to: file, options: .atomic)
            return
        }
        let handle = try FileHandle(forUpdating: file)
        defer { try? handle.close() }
        let end = try handle.seekToEnd()
        var payload = data
        if end > 0 {
            try handle.seek(toOffset: end - 1)
            if try handle.read(upToCount: 1) != Data([0x0A]) { payload.insert(0x0A, at: 0) }
            _ = try handle.seekToEnd()
        }
        try handle.write(contentsOf: payload)
    }
}

/// Lo que escribiste mientras el registro se leía en segundo plano (auditoría de medios): la
/// lectura no lo vio, así que se vuelve a aplicar encima de ella. Sin esto, «traer de iCloud»
/// reemplazaba el catálogo con una lectura vieja y lo recién guardado desaparecía hasta la
/// siguiente lectura (una edición, una posición, un marcador).
public struct WritesDuringRead: Sendable {
    private var open: [UUID: [Change]] = [:]

    public init() {}

    /// Empieza una lectura; devuelve con qué pedir luego lo escrito mientras tanto.
    public mutating func begin() -> UUID {
        let token = UUID()
        open[token] = []
        return token
    }

    /// Anota lo que se acaba de escribir en el registro (para cada lectura en curso).
    public mutating func note(_ changes: [Change]) {
        guard !changes.isEmpty else { return }
        for token in open.keys { open[token, default: []].append(contentsOf: changes) }
    }

    /// Termina la lectura: lo escrito desde que empezó, para aplicarlo encima.
    public mutating func end(_ token: UUID) -> [Change] {
        open.removeValue(forKey: token) ?? []
    }
}
