import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Resultado de pedir una URL a una fuente de metadatos. Se distingue «no
/// existe» de «no se pudo preguntar» para no mandar a «Por revisar» un libro
/// solo porque no había internet.
public enum FetchResult: Sendable {
    case ok(Data)
    case notFound
    case failed

    public var data: Data? {
        if case .ok(let data) = self { return data }
        return nil
    }
}

public protocol MetadataFetching: Sendable {
    func get(_ url: URL) async -> FetchResult
    /// Una petición rápida con su propia identificación y sin reintentos (Wikidata).
    func quickGet(_ url: URL, userAgent: String, timeout: TimeInterval) async -> FetchResult
}

public extension MetadataFetching {
    func quickGet(_ url: URL, userAgent: String, timeout: TimeInterval) async -> FetchResult { await get(url) }
}

/// Peticiones reales: se identifica (Open Library lo pide), espera entre
/// peticiones al mismo servidor y reintenta si el servidor pide calma (429)
/// o falla un momento (5xx).
public struct HTTPFetcher: MetadataFetching {
    public static let userAgent = "Gabinete/0.3 (https://github.com/blandisc/biblioteca-lectora)"
    private let session: URLSession
    private let retries: Int
    private let cache: ResponseCache?

    /// - Parameter cache: respuestas de texto guardadas en disco; `nil`, sin guardar.
    public init(session: URLSession = .shared, retries: Int = 2, cache: ResponseCache? = ResponseCache()) {
        self.session = session
        self.retries = retries
        self.cache = cache
    }

    public func get(_ url: URL) async -> FetchResult {
        if let saved = cache?.read(url) { return .ok(saved) }
        let result = await fetch(url)
        if case .ok(let data) = result { cache?.write(data, for: url) }
        return result
    }

    public func quickGet(_ url: URL, userAgent: String, timeout: TimeInterval) async -> FetchResult {
        if let saved = cache?.read(url) { return .ok(saved) }
        let result = await fetch(url, userAgent: userAgent, timeout: timeout, retries: 0)
        if case .ok(let data) = result { cache?.write(data, for: url) }
        return result
    }

    private func fetch(_ url: URL, userAgent: String = HTTPFetcher.userAgent, timeout: TimeInterval = 15,
                       retries: Int? = nil) async -> FetchResult {
        let retries = retries ?? self.retries
        var delay: UInt64 = 1_500_000_000
        for attempt in 0...retries {
            await RequestPacer.shared.wait(for: url.host ?? "")
            var request = URLRequest(url: url, timeoutInterval: timeout)
            request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
            do {
                let (data, response) = try await session.data(for: request)
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                if status == 200 { return .ok(data) }
                if status == 404 { return .notFound }
                guard status == 429 || (500...599).contains(status), attempt < retries else { return .failed }
                try? await Task.sleep(nanoseconds: delay)
                delay *= 2
            } catch {
                if (error as? URLError)?.code == .notConnectedToInternet || attempt == retries { return .failed }
                try? await Task.sleep(nanoseconds: delay)
                delay *= 2
            }
        }
        return .failed
    }
}

/// Separa las peticiones a un mismo servidor (Open Library limita a unas
/// pocas por segundo sin clave) aunque se importen cientos de libros.
actor RequestPacer {
    static let shared = RequestPacer()
    private var next: [String: Date] = [:]
    private let spacing: TimeInterval = 0.35

    func wait(for host: String) async {
        let now = Date()
        let slot = max(now, next[host] ?? now)
        next[host] = slot.addingTimeInterval(spacing)
        let pause = slot.timeIntervalSince(now)
        if pause > 0 { try? await Task.sleep(nanoseconds: UInt64(pause * 1_000_000_000)) }
    }
}

/// Respuestas de las fuentes (JSON y XML) guardadas en disco por URL: buscar otra vez el
/// mismo libro no vuelve a preguntar. Duran 30 días; si pasan del tope, se borran las
/// más viejas. Las imágenes no se guardan aquí (las portadas tienen su propio lugar).
public struct ResponseCache: Sendable {
    public let directory: URL
    public let lifetime: TimeInterval
    public let maxBytes: Int

    public init(directory: URL? = nil, lifetime: TimeInterval = 30 * 24 * 3600, maxBytes: Int = 20 * 1024 * 1024) {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        self.directory = directory ?? caches.appendingPathComponent("LectoraBuscar", isDirectory: true)
        self.lifetime = lifetime
        self.maxBytes = maxBytes
    }

    /// Nombre de archivo estable para una URL (FNV-1a de 64 bits).
    static func key(_ url: URL) -> String {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in url.absoluteString.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return String(hash, radix: 16) + ".json"
    }

    public func read(_ url: URL, now: Date = Date()) -> Data? {
        let file = directory.appendingPathComponent(Self.key(url))
        guard let date = (try? FileManager.default.attributesOfItem(atPath: file.path))?[.modificationDate] as? Date else { return nil }
        guard now.timeIntervalSince(date) < lifetime else {
            try? FileManager.default.removeItem(at: file)
            return nil
        }
        return try? Data(contentsOf: file)
    }

    public func write(_ data: Data, for url: URL) {
        // Solo texto (JSON o XML): una imagen no es una respuesta que se repita.
        guard let first = data.first(where: { ![0x20, 0x0A, 0x0D, 0x09, 0xEF, 0xBB, 0xBF].contains($0) }),
              first == UInt8(ascii: "{") || first == UInt8(ascii: "[") || first == UInt8(ascii: "<"),
              data.count <= maxBytes, !Self.isEmptyOrError(data) else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: directory.appendingPathComponent(Self.key(url)), options: .atomic)
        trim()
    }

    /// «No encontré nada» o un error no se guarda (revisión del 10 dic 2026): un libro nuevo que aún no estaba
    /// en internet, o una búsqueda durante una caída, seguía diciendo «No lo encontré» un mes entero.
    static func isEmptyOrError(_ data: Data) -> Bool {
        guard let text = String(data: data.prefix(64 * 1024), encoding: .utf8) else { return true }
        let compact = text.replacingOccurrences(of: " ", with: "")
        if compact.contains("\"numFound\":0,") || compact.contains("\"totalItems\":0") || compact.contains("\"docs\":[]")
            || compact.contains("\"error\":") { return true }
        // Un feed de Atom sin ninguna entrada.
        if compact.hasPrefix("<") && compact.contains("<feed") && !compact.contains("<entry") { return true }
        return false
    }

    /// Borra lo vencido y, si aún pasa del tope, las más viejas hasta caber.
    func trim(now: Date = Date()) {
        let keys: [URLResourceKey] = [.contentModificationDateKey, .fileSizeKey]
        guard let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: keys) else { return }
        var entries = files.compactMap { file -> (url: URL, date: Date, size: Int)? in
            guard let values = try? file.resourceValues(forKeys: Set(keys)) else { return nil }
            return (file, values.contentModificationDate ?? .distantPast, values.fileSize ?? 0)
        }
        entries.removeAll { entry in
            guard now.timeIntervalSince(entry.date) >= lifetime else { return false }
            try? FileManager.default.removeItem(at: entry.url)
            return true
        }
        var total = entries.reduce(0) { $0 + $1.size }
        guard total > maxBytes else { return }
        entries.sort { $0.date < $1.date }
        for entry in entries where total > maxBytes {
            try? FileManager.default.removeItem(at: entry.url)
            total -= entry.size
        }
    }
}
