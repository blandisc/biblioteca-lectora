import Foundation

/// La sesión de Z-Library: lo único que se guarda (nunca tu contraseña). Viaja por tu Llavero de iCloud.
public struct ZLibrarySession: Codable, Equatable, Sendable {
    public var userID: String
    public var userKey: String
    /// El espejo que respondió la última vez.
    public var domain: String

    public init(userID: String, userKey: String, domain: String) {
        self.userID = userID; self.userKey = userKey; self.domain = domain
    }
}

/// Los espejos de Z-Library que Gabinete acepta: tu sesión solo se manda a estos (https). Es la lista que usa `zlib`
/// (github.com/heartleo/zlib), medida a mano: los espejos cambian, y por eso se prueba uno tras otro.
public enum ZLibraryMirrors {
    public static let suffixes = [
        "z-lib.gd", "z-lib.gl", "z-library.ec", "zlib.bz", "z-lib.by", "z-library.qa", "z-library.website",
        "article.sk", "articles.sk", "1lib.sk", "z-lib.fm", "z-lib.sk", "z-library.im", "z-library.sk",
    ]

    /// Con los que se empieza, en orden (los que contestan sin pasar por el filtro anti-bots).
    public static let defaults = [
        "https://z-lib.gd", "https://z-lib.gl", "https://z-library.ec", "https://zlib.bz",
        "https://z-lib.by", "https://z-library.qa", "https://z-library.website", "https://article.sk",
    ]

    /// ¿Se le puede mandar la sesión a esta dirección? Solo https, sin puerto, y de un espejo conocido.
    public static func allows(_ url: URL) -> Bool {
        guard url.scheme == "https", url.port == nil, url.user == nil, let host = url.host?.lowercased() else { return false }
        return suffixes.contains { host == $0 || host.hasSuffix("." + $0) }
    }
}

/// Z-Library desde la propia app (L3): inicia sesión, busca y pide el enlace del archivo con la misma API que usa
/// `zlib` (github.com/heartleo/zlib, MIT), sin ningún programa de por medio. Solo en la versión personal.
///
/// Es la parte frágil: la API no es pública, los espejos cambian y el sitio puede pedir un captcha, que Gabinete no
/// resuelve. Por eso cada fallo se dice en palabras y se prueba otro espejo antes de rendirse.
public actor ZLibraryClient: BookSearching {
    public nonisolated var source: BookOffer.Source { .zlibrary }

    static let userAgent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"

    private let transport: HTTPTransport
    private var session: ZLibrarySession?
    private let mirrors: [String]
    /// Para avisar a quien guarda la sesión cuando cambia el espejo que sirve.
    private let onSession: @Sendable (ZLibrarySession) -> Void

    public init(session: ZLibrarySession?, transport: HTTPTransport = URLSession.shared, mirrors: [String] = ZLibraryMirrors.defaults,
                onSession: @escaping @Sendable (ZLibrarySession) -> Void = { _ in }) {
        self.session = session
        self.transport = transport
        self.mirrors = mirrors
        self.onSession = onSession
    }

    // MARK: Entrar

    /// Entra con tu correo y contraseña (que no se guardan) y devuelve la sesión.
    public static func login(email: String, password: String, transport: HTTPTransport = URLSession.shared,
                             mirrors: [String] = ZLibraryMirrors.defaults) async throws -> ZLibrarySession {
        let client = ZLibraryClient(session: nil, transport: transport, mirrors: mirrors)
        let (data, domain) = try await client.perform("/eapi/user/login", method: "POST",
                                                      form: [("email", email.trimmingCharacters(in: .whitespaces)), ("password", password)])
        guard let root = Self.object(data), Self.int(root["success"]) == 1,
              let user = root["user"] as? [String: Any] else {
            throw AcquireError.badLogin
        }
        let userID = Self.text(user["id"])
        let key = Self.text(user["remix_userkey"]).isEmpty ? Self.text(user["remix_user_key"]) : Self.text(user["remix_userkey"])
        guard !userID.isEmpty, !key.isEmpty else { throw AcquireError.badLogin }
        return ZLibrarySession(userID: userID, userKey: key, domain: domain)
    }

    // MARK: Buscar

    public func search(_ query: String) async throws -> [BookOffer] {
        let form: [(String, String)] = [("message", query), ("page", "1"), ("limit", "20"),
                                        ("extensions[]", "epub"), ("extensions[]", "pdf")]
        let (data, domain) = try await perform("/eapi/book/search", method: "POST", form: form)
        guard let root = Self.object(data) else { throw AcquireError.failed("Z-Library respondió algo que no entiendo.") }
        guard Self.int(root["success"]) == 1 else { throw Self.failure(for: Self.text(root["error"])) }
        return Self.parse(root["books"] as? [[String: Any]] ?? [], domain: domain)
    }

    // MARK: Bajar

    /// El enlace del archivo de este libro. Gasta una de tus descargas del día.
    public func fileLink(for offer: BookOffer) async throws -> URL {
        let parts = offer.reference.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty,
              let id = parts[0].addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let hash = parts[1].addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            throw AcquireError.nothingToDownload
        }
        let (data, domain) = try await perform("/eapi/book/\(id)/\(hash)/file", method: "GET", form: [])
        guard let root = Self.object(data) else { throw AcquireError.failed("Z-Library respondió algo que no entiendo.") }
        guard Self.int(root["success"]) == 1 else { throw Self.failure(for: Self.text(root["error"])) }
        let file = root["file"] as? [String: Any]
        let link = [file?["downloadLink"], root["downloadLink"], root["url"], root["link"]]
            .map(Self.text).first { !$0.isEmpty }
        guard let link, let url = URL(string: link, relativeTo: URL(string: domain))?.absoluteURL else { throw AcquireError.nothingToDownload }
        return url
    }

    /// Lo que hace falta mandar al bajar el archivo: el mismo aspecto de navegador y, solo si el enlace es del propio
    /// espejo, tu sesión (los enlaces a la red de entrega ya van firmados y no la necesitan, ni deben verla).
    public func downloadHeaders(for url: URL) -> [String: String] {
        var headers = ["User-Agent": Self.userAgent, "Accept-Language": "en-US,en;q=0.9"]
        if let session, let base = URL(string: session.domain), url.scheme == base.scheme,
           url.host?.lowercased() == base.host?.lowercased(), ZLibraryMirrors.allows(url) {
            headers["Referer"] = session.domain + "/"
            headers["Cookie"] = "remix_userid=\(session.userID); remix_userkey=\(session.userKey)"
        }
        return headers
    }

    /// Cuántas descargas te quedan hoy, si Z-Library lo dice. `nil` cuando no se sabe (cero no significa «ya no hay»).
    public func remainingDownloads() async -> Int? {
        guard let (data, _) = try? await perform("/eapi/user/profile", method: "GET", form: []),
              let root = Self.object(data), Self.int(root["success"]) == 1,
              let user = root["user"] as? [String: Any] else { return nil }
        let used = user["downloads_today"] ?? user["dailyDownloadsCount"]
        let allowed = user["downloads_limit"] ?? user["dailyDownloadLimit"]
        guard let allowed, let limit = Self.int(allowed) else { return nil }
        return max(0, limit - (Self.int(used) ?? 0))
    }

    // MARK: Hablar con la API

    /// Manda la petición al espejo de la sesión y, si no contesta o se cierra con el filtro anti-bots, a los demás.
    /// Devuelve la respuesta y el espejo que la dio.
    func perform(_ path: String, method: String, form: [(String, String)]) async throws -> (Data, String) {
        var order: [String] = []
        for domain in [session?.domain].compactMap({ $0 }) + mirrors where !order.contains(domain) { order.append(domain) }
        var last: Error = AcquireError.mirrorDown
        for domain in order {
            guard let base = URL(string: domain), ZLibraryMirrors.allows(base) else { continue }
            do {
                let (data, response) = try await transport.send(request(base, path: path, method: method, form: form))
                if Self.isBlocked(response, data) { last = AcquireError.mirrorDown; continue }
                if path != "/eapi/user/login", session != nil, Self.isSessionRejected(data) { throw AcquireError.notSignedIn }
                guard response.statusCode < 500 || Self.object(data) != nil else { last = AcquireError.mirrorDown; continue }
                if var current = session, current.domain != domain {
                    current.domain = domain
                    session = current
                    onSession(current)
                }
                return (data, domain)
            } catch let error as URLError where error.code == .notConnectedToInternet || error.code == .dataNotAllowed {
                throw AcquireError.offline
            } catch is URLError {
                last = AcquireError.mirrorDown
            }
        }
        throw last
    }

    private func request(_ base: URL, path: String, method: String, form: [(String, String)]) -> URLRequest {
        var components = URLComponents(url: base, resolvingAgainstBaseURL: false)!
        components.path = path
        let body = form.map { "\(Self.escape($0.0))=\(Self.escape($0.1))" }.joined(separator: "&")
        var request = URLRequest(url: components.url!, timeoutInterval: 25)
        request.httpMethod = method
        if method != "GET" {
            request.httpBody = Data(body.utf8)
            request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        }
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        // La búsqueda responde «Access denied» sin este origen, tengas o no sesión.
        request.setValue("android", forHTTPHeaderField: "source")
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        if let session {
            request.setValue(session.userID, forHTTPHeaderField: "remix-userid")
            request.setValue(session.userKey, forHTTPHeaderField: "remix-userkey")
            request.setValue("remix_userid=\(session.userID); remix_userkey=\(session.userKey)", forHTTPHeaderField: "Cookie")
        }
        return request
    }

    // MARK: Lo que responde

    /// Un espejo detrás del filtro anti-bots: estados 513 y 517, o una página con el reto en lugar de JSON.
    static func isBlocked(_ response: HTTPURLResponse, _ data: Data) -> Bool {
        if response.statusCode == 513 || response.statusCode == 517 { return true }
        let isJSON = (response.value(forHTTPHeaderField: "Content-Type") ?? "").contains("json")
        if isJSON || data.first == UInt8(ascii: "{") { return false }
        let head = String(decoding: data.prefix(20_000), as: UTF8.self)
        return head.lowercased().contains("<html") || head.range(of: #"'[0-9A-Fa-f]{40}','c_token="#, options: .regularExpression) != nil
    }

    /// «Invalid credentials» / «Please login»: la sesión ya no sirve y hay que volver a entrar.
    static func isSessionRejected(_ data: Data) -> Bool {
        guard let root = object(data), int(root["success"]) == 0 else { return false }
        return ["invalid credentials", "please login"].contains(text(root["error"]).lowercased().trimmingCharacters(in: .whitespaces))
    }

    static func failure(for message: String) -> AcquireError {
        let lower = message.lowercased()
        if lower.contains("limit") || lower.contains("quota") { return .quotaSpent }
        if lower.contains("login") || lower.contains("credentials") || lower.contains("authorized") { return .notSignedIn }
        return .failed("Z-Library no pudo con esto. Intenta de nuevo más tarde.")
    }

    static func parse(_ books: [[String: Any]], domain: String) -> [BookOffer] {
        books.compactMap { book in
            let id = text(book["id"]), hash = text(book["hash"]), title = text(book["title"])
            guard !id.isEmpty, !hash.isEmpty, !title.isEmpty,
                  let format = BookOffer.Format(extension: text(book["extension"])) else { return nil } // solo lo que Gabinete lee
            let authors = text(book["author"]).split(whereSeparator: { ";|".contains($0) })
                .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            let cover = text(book["cover"])
            return BookOffer(
                id: "zlibrary:\(id):\(hash)", source: .zlibrary, title: title, authors: authors,
                year: int(book["year"]).flatMap { $0 > 0 ? $0 : nil }, language: nonEmpty(text(book["language"])),
                format: format, sizeBytes: size(book["filesize"]) ?? size(book["filesizeString"]),
                coverURL: URL(string: cover, relativeTo: URL(string: domain))?.absoluteURL,
                reference: "\(id):\(hash)")
        }
    }

    // MARK: Datos sueltos (la API mezcla números y textos)

    static func object(_ data: Data) -> [String: Any]? { try? JSONSerialization.jsonObject(with: data) as? [String: Any] }

    static func text(_ value: Any?) -> String {
        switch value {
        case let value as String: value
        case let value as NSNumber: value.stringValue
        default: ""
        }
    }

    static func nonEmpty(_ text: String) -> String? { text.isEmpty ? nil : text }

    static func int(_ value: Any?) -> Int? {
        if let number = value as? Int { return number }
        if let number = value as? Double { return Int(number) }
        if let text = value as? String { return Int(text.filter(\.isNumber)) }
        return nil
    }

    /// El tamaño llega en bytes (número) o como texto («2.1 MB»): se entiende de las dos maneras.
    static func size(_ value: Any?) -> Int64? {
        if let number = value as? Int64 { return number }
        if let number = value as? Int { return Int64(number) }
        guard let text = value as? String else { return nil }
        let lower = text.lowercased().trimmingCharacters(in: .whitespaces)
        guard let amount = Double(lower.filter { $0.isNumber || $0 == "." }) else { return nil }
        let factor: Double = lower.contains("gb") ? 1_000_000_000 : lower.contains("mb") ? 1_000_000
            : lower.contains("kb") ? 1_000 : 1
        return Int64(amount * factor)
    }

    /// Como `url.Values.Encode` de Go: solo letras, números y «-._~»; lo demás, en %XX (también los corchetes).
    static func escape(_ text: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return text.addingPercentEncoding(withAllowedCharacters: allowed) ?? text
    }
}
