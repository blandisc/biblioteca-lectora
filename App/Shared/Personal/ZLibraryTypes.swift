#if GABINETE_PERSONAL
import Foundation
import LectoraCore

// Z-Library: solo la edición personal. Esta carpeta entera (`App/Shared/Personal`) se deja fuera de la edición de la
// tienda (docs/buscar-libros.md): sin estos archivos la app compila y no queda ni su nombre en el programa.

extension BookOffer.Source {
    static let zlibrary = BookOffer.Source(id: "zlibrary", title: "Z-Library", isFree: false)
}

/// La sesión que deja entrar: ni el correo ni la contraseña, solo lo que Z-Library entrega al iniciar.
struct ZLibrarySession: Codable, Equatable, Sendable {
    var userID: String
    var userKey: String
    /// La dirección con la que se entró, para empezar por ella.
    var domain: String
}

/// Cuántas descargas lleva y cuántas le tocan hoy (leído de su perfil, nunca supuesto).
struct ZLibraryQuota: Equatable, Sendable {
    let used: Int
    let limit: Int
    var left: Int { max(limit - used, 0) }
}

/// A qué direcciones se les puede hablar y a cuáles se les puede mandar la sesión.
enum ZLibraryMirrors {
    /// Las de confianza: solo a ellas viaja tu sesión. Z-Library admite espejos de terceros y puede haber clones.
    static let suffixes = [
        "z-lib.gd", "z-lib.gl", "z-library.ec", "zlib.bz", "z-lib.by", "z-library.qa", "z-library.website",
        "article.sk", "articles.sk", "1lib.sk", "z-lib.fm", "z-lib.sk", "z-library.im", "z-library.sk",
    ]

    /// Con las que se empieza, en orden (las que hoy contestan sin pasar por el filtro anti-robots).
    static let seed = [
        "z-lib.gd", "z-lib.gl", "z-library.ec", "zlib.bz", "z-lib.by", "z-library.qa", "z-library.website",
        "article.sk", "articles.sk",
    ]

    /// Donde se abre una cuenta nueva (en el navegador: Z-Library pide ahí su propia verificación).
    static let signUp = URL(string: "https://z-library.sk/registration")!

    static func isTrusted(_ host: String) -> Bool {
        let host = host.lowercased()
        return suffixes.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    /// ¿Se le puede mandar la sesión a esta dirección? Solo https, sin puerto, y de un espejo conocido.
    static func allows(_ url: URL) -> Bool {
        guard url.scheme == "https", url.port == nil, url.user == nil, let host = url.host else { return false }
        return isTrusted(host)
    }

    /// Un nombre de dominio que tiene pinta de serlo: sirve para no guardar basura que anuncie el directorio.
    static func isPlausible(_ host: String) -> Bool {
        guard host.count <= 60, host.contains("."), host == host.lowercased() else { return false }
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789.-")
        guard host.unicodeScalars.allSatisfy(allowed.contains), !host.hasPrefix("."), !host.hasPrefix("-"), !host.hasSuffix(".") else { return false }
        // Una dirección numérica (IP) no es un espejo.
        return !host.split(separator: ".").allSatisfy { $0.allSatisfy(\.isNumber) }
    }
}

/// Lo que pasó al intentar con una dirección.
struct ZLibraryAttempt: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case ok
        case offline
        case dns
        case tls
        case timeout
        case refused
        /// El filtro anti-robots (estado 513/517, o una página de verificación).
        case antiBot(Int?)
        case busy(Int)
        case http(Int)
        case notJSON
        /// Contestó JSON, pero no con la forma que Gabinete espera.
        case shape
        /// Contestó con un error escrito («Please login»).
        case api(String)
        case cancelled
    }

    let host: String
    let kind: Kind
    let ms: Int

    /// Una línea para los detalles técnicos y el informe.
    var line: String {
        let what: String
        switch kind {
        case .ok: what = String(format: "respondió en %.1f s", Double(ms) / 1000)
        case .offline: what = "sin internet"
        case .dns: what = "no existe en tu red (DNS)"
        case .tls: what = "certificado no válido o vencido"
        case .timeout: what = "no contestó a tiempo"
        case .refused: what = "rechazó la conexión"
        case .antiBot(let status): what = "filtro anti-robots" + (status.map { " (\($0))" } ?? "")
        case .busy(let status): what = "saturada (\(status))"
        case .http(let status): what = "error \(status)"
        case .notJSON: what = "devolvió una página en vez de datos"
        case .shape: what = "devolvió datos distintos a los esperados"
        case .api(let text): what = "dijo: «\(text)»"
        case .cancelled: what = "no hizo falta"
        }
        return "\(host) · \(what)"
    }

    /// Una dirección que ni siquiera contestó.
    var wasUnreachable: Bool {
        switch kind { case .dns, .tls, .timeout, .refused, .offline: true; default: false }
    }
}

/// Lo que Gabinete recuerda de Z-Library en este aparato: cuál dirección contestó mejor, las que anuncia el
/// directorio y las últimas comprobaciones. Nada de esto es privado ni lleva sesión.
final class ZLibraryMemoryStore: @unchecked Sendable {
    struct Event: Codable, Equatable {
        var date: Date
        var ok: Bool
        var text: String
    }

    struct Snapshot: Codable, Equatable {
        var lastGood: String?
        /// Cuánto tardó la última vez cada dirección, en milisegundos.
        var latency: [String: Int] = [:]
        var failedAt: [String: Date] = [:]
        var announced: [String] = []
        var announcedAt: Date?
        var events: [Event] = []
    }

    static let shared = ZLibraryMemoryStore(defaults: .standard)

    private let defaults: UserDefaults
    private let key = "zlibrary.memory"
    private let lock = NSLock()

    init(defaults: UserDefaults) { self.defaults = defaults }

    var snapshot: Snapshot {
        lock.lock(); defer { lock.unlock() }
        return read()
    }

    func update(_ change: (inout Snapshot) -> Void) {
        lock.lock(); defer { lock.unlock() }
        var value = read()
        change(&value)
        value.events = Array(value.events.suffix(12))
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key) }
    }

    func forget() {
        lock.lock(); defer { lock.unlock() }
        defaults.removeObject(forKey: key)
    }

    private func read() -> Snapshot {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Snapshot.self, from: $0) } ?? Snapshot()
    }
}
#endif
