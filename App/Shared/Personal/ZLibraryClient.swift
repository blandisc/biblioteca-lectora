#if GABINETE_PERSONAL
import Foundation
import LectoraCore

/// Z-Library desde la propia app: busca (sin cuenta), entra, pide el enlace del archivo y dice cuántas descargas quedan,
/// con la API que usa `zlib` (github.com/heartleo/zlib, MIT). Solo en la edición personal.
///
/// Es la parte frágil: la API no es pública, las direcciones cambian y el sitio puede pedir comprobar que eres una
/// persona, algo que Gabinete no resuelve ni intenta saltarse. Por eso:
/// - lo que se puede repetir sin costo (buscar, el directorio, el perfil) se pregunta a tres direcciones a la vez y gana
///   la primera que contesta bien;
/// - lo que cuesta algo (entrar con tu contraseña, pedir un archivo, que gasta una descarga del día) va una dirección a
///   la vez, nunca a tres;
/// - tu sesión solo viaja a las direcciones de confianza; la búsqueda no lleva sesión;
/// - cada fallo se vuelve un `Diagnosis`: qué pasó, qué hacer y un informe que se copia.
actor ZLibraryClient: BookSearching {
    nonisolated var source: BookOffer.Source { .zlibrary }
    nonisolated var filterSupport: FilterSupport { [.language, .format, .years, .order, .exactPhrase] }

    static let userAgent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
    static let pageSize = 25
    /// Z-Library no deja pasar de aquí en una búsqueda.
    static let resultCap = 500
    /// Cuántas direcciones anunciadas se guardan del directorio.
    static let announcedLimit = 12
    /// Cuánto se espera antes de reintentar una dirección saturada (700 ms).
    static let busyRetryPause: UInt64 = 700_000_000

    /// Lo que contestó una dirección.
    struct Reply: Sendable {
        let host: String
        let data: Data
        let kind: ZLibraryAttempt.Kind
    }

    /// Todo lo que pasó en una llamada: la respuesta que valió (si hubo) y cada intento.
    struct Outcome: Sendable {
        var reply: Reply?
        var attempts: [ZLibraryAttempt]
    }

    private let transport: HTTPTransport
    private var session: ZLibrarySession?
    private let memory: ZLibraryMemoryStore
    private let seed: [String]
    private let refreshesDirectory: Bool
    private let onSession: @Sendable (ZLibrarySession) -> Void
    private let now: @Sendable () -> Date
    private var refreshing = false

    init(session: ZLibrarySession?, transport: HTTPTransport = URLSession.shared,
         memory: ZLibraryMemoryStore = .shared, seed: [String] = ZLibraryMirrors.seed,
         refreshesDirectory: Bool = true, now: @escaping @Sendable () -> Date = { Date() },
         onSession: @escaping @Sendable (ZLibrarySession) -> Void = { _ in }) {
        self.session = session
        self.transport = transport
        self.memory = memory
        self.seed = seed
        self.refreshesDirectory = refreshesDirectory
        self.now = now
        self.onSession = onSession
    }

    var hasSession: Bool { session != nil }

    // MARK: Entrar

    /// Entra con tu correo y contraseña (que no se guardan) y devuelve la sesión. Una dirección a la vez, solo de confianza:
    /// la contraseña no se manda a tres lugares.
    static func login(email: String, password: String, transport: HTTPTransport = URLSession.shared,
                      memory: ZLibraryMemoryStore = .shared, seed: [String] = ZLibraryMirrors.seed) async throws -> ZLibrarySession {
        let client = ZLibraryClient(session: nil, transport: transport, memory: memory, seed: seed, refreshesDirectory: false)
        let outcome = await client.sequential("/eapi/user/login", method: "POST", authenticated: false, limit: 4,
                                              form: [("email", email.trimmingCharacters(in: .whitespaces)), ("password", password)])
        guard let reply = outcome.reply else { throw await client.diagnosed(outcome, context: .login) }
        guard case .ok = reply.kind, let root = Self.object(reply.data), let user = root["user"] as? [String: Any] else {
            throw await client.diagnosed(outcome, context: .login, forced: .badLogin)
        }
        let userID = text(user["id"])
        let key = text(user["remix_userkey"]).isEmpty ? text(user["remix_user_key"]) : text(user["remix_userkey"])
        guard !userID.isEmpty, !key.isEmpty else { throw await client.diagnosed(outcome, context: .login, forced: .formatChanged) }
        return ZLibrarySession(userID: userID, userKey: key, domain: "https://" + reply.host)
    }

    // MARK: Buscar

    func search(_ query: String) async throws -> [BookOffer] {
        try await search(query, filters: SearchFilters(), page: 1).offers
    }

    func search(_ query: String, filters: SearchFilters, page: Int) async throws -> SearchPage {
        let outcome = await race("/eapi/book/search", method: "POST", form: Self.searchForm(query, filters: filters, page: page), authenticated: false)
        guard let reply = outcome.reply, case .ok = reply.kind, let root = Self.object(reply.data) else {
            throw diagnosed(outcome, context: .search)
        }
        let books = root["books"] as? [[String: Any]] ?? []
        let offers = Self.parse(books, domain: "https://" + (outcome.reply?.host ?? ""))
        let pagination = root["pagination"] as? [String: Any]
        let total = Self.int(pagination?["total_items"]) ?? Self.int(root["exactBooksCount"])
        let hasMore = !books.isEmpty && Self.int(pagination?["next"]) != nil && page * Self.pageSize < Self.resultCap
        recordSuccess(outcome, what: "Búsqueda")
        refreshDirectoryIfStale()
        return SearchPage(offers: offers, total: total, hasMore: hasMore)
    }

    static func searchForm(_ query: String, filters: SearchFilters, page: Int) -> [(String, String)] {
        var form: [(String, String)] = [("message", query), ("page", String(page)), ("limit", String(pageSize))]
        if let language = filters.language, let name = BookLanguage.englishName(for: language) { form.append(("languages[]", name)) }
        let formats: [BookOffer.Format] = filters.format.map { [$0] } ?? [.epub, .pdf]
        form += formats.map { ("extensions[]", $0.rawValue) }
        if let from = filters.yearFrom { form.append(("yearFrom", String(from))) }
        if let to = filters.yearTo { form.append(("yearTo", String(to))) }
        if filters.order == .newest { form.append(("order", "date")) }
        // Sin esto, la búsqueda «parece» aproximada; con esto, la frase exacta.
        if filters.exactPhrase { form.append(("e", "1")) }
        return form
    }

    // MARK: Bajar

    /// El enlace del archivo de este libro. Gasta una de tus descargas del día, así que va una dirección a la vez.
    func fileLink(for offer: BookOffer) async throws -> URL {
        guard session != nil else { throw AcquireError.diagnosed(ZLibraryDiagnosis.make(.needsAccount, attempts: [], hasSession: false)) }
        let parts = offer.reference.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty,
              let id = parts[0].addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let hash = parts[1].addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            throw AcquireError.nothingToDownload
        }
        let outcome = await sequential("/eapi/book/\(id)/\(hash)/file", method: "GET", authenticated: true, limit: 3, form: [])
        guard let reply = outcome.reply else { throw diagnosed(outcome, context: .file) }
        guard case .ok = reply.kind, let root = Self.object(reply.data) else { throw diagnosed(outcome, context: .file) }
        let file = root["file"] as? [String: Any]
        let link = [file?["downloadLink"], root["downloadLink"], root["url"], root["link"]]
            .map(Self.text).first { !$0.isEmpty }
        guard let link, let url = URL(string: link, relativeTo: URL(string: "https://" + reply.host))?.absoluteURL else {
            throw diagnosed(outcome, context: .file, forced: .formatChanged)
        }
        recordSuccess(outcome, what: "Descarga")
        return url
    }

    /// Lo que hace falta mandar al bajar el archivo: el mismo aspecto de navegador y, solo si el enlace es de una dirección
    /// de confianza, tu sesión (los enlaces a la red de entrega ya van firmados y no la necesitan, ni deben verla).
    func downloadHeaders(for url: URL) -> [String: String] {
        var headers = ["User-Agent": Self.userAgent, "Accept-Language": "en-US,en;q=0.9"]
        if let session, ZLibraryMirrors.allows(url) {
            headers["Referer"] = "https://\(url.host ?? "")/"
            headers["Cookie"] = "remix_userid=\(session.userID); remix_userkey=\(session.userKey)"
        }
        return headers
    }

    /// Cuántas descargas llevas y te tocan hoy, leído de tu perfil. `nil` cuando no se sabe: nunca se supone.
    func quota() async -> ZLibraryQuota? {
        guard session != nil else { return nil }
        let outcome = await sequential("/eapi/user/profile", method: "GET", authenticated: true, limit: 2, form: [])
        guard let reply = outcome.reply, case .ok = reply.kind, let root = Self.object(reply.data),
              let user = root["user"] as? [String: Any] else { return nil }
        let used = user["downloads_today"] ?? user["dailyDownloadsCount"]
        let allowed = user["downloads_limit"] ?? user["dailyDownloadLimit"]
        guard let allowed, let limit = Self.int(allowed), limit > 0 else { return nil }
        return ZLibraryQuota(used: Self.int(used) ?? 0, limit: limit)
    }

    // MARK: Comprobar

    /// «¿Está funcionando?»: pregunta al directorio (sin cuenta), y si hay sesión, a tu perfil. Es lo que enseña la
    /// pantalla «Estado de Z-Library».
    func check() async -> Diagnosis {
        let outcome = await race("/eapi/info/domains", method: "GET", form: [], authenticated: false)
        var diagnosis = diagnosisFor(outcome, context: .check)
        if diagnosis.cause == .ok {
            if let reply = outcome.reply { storeDirectory(reply.data) }
            recordSuccess(outcome, what: "Comprobación")
            if session != nil {
                let profile = await sequential("/eapi/user/profile", method: "GET", authenticated: true, limit: 2, form: [])
                if let reply = profile.reply, case .api(let text) = reply.kind, Self.isSessionRejectedText(text) {
                    diagnosis = ZLibraryDiagnosis.make(.sessionExpired, attempts: outcome.attempts, hasSession: true, now: now())
                } else if let quota = await quota(), quota.left == 0 {
                    diagnosis = ZLibraryDiagnosis.make(.quotaSpent, attempts: outcome.attempts, hasSession: true, quota: quota, now: now())
                }
            }
        } else {
            recordFailure(outcome, diagnosis)
        }
        return diagnosis
    }

    // MARK: Hablar con la API

    /// Las direcciones, en orden: la de tu sesión, la que contestó mejor la última vez, las de fábrica y, solo para lo que
    /// no lleva sesión, las que anuncia el directorio. Las que fallaron hace poco van al final.
    func candidates(authenticated: Bool) -> [String] {
        let snapshot = memory.snapshot
        var ordered: [String] = []
        func add(_ host: String?) {
            guard let host = host?.lowercased(), !host.isEmpty, !ordered.contains(host) else { return }
            ordered.append(host)
        }
        if authenticated { add(session.flatMap { URL(string: $0.domain)?.host }) }
        add(snapshot.lastGood)
        seed.forEach { add($0) }
        if !authenticated { snapshot.announced.filter(ZLibraryMirrors.isPlausible).forEach { add($0) } }
        if authenticated { ordered = ordered.filter(ZLibraryMirrors.isTrusted) }
        let recent = now().addingTimeInterval(-600)
        let healthy = ordered.filter { (snapshot.failedAt[$0] ?? .distantPast) < recent }
        return healthy + ordered.filter { !healthy.contains($0) }
    }

    /// Lo que se puede repetir: tres direcciones a la vez, gana la primera que contesta con algo útil. Si ninguna, otras tres.
    func race(_ path: String, method: String, form: [(String, String)], authenticated: Bool) async -> Outcome {
        let hosts = candidates(authenticated: authenticated)
        var attempts: [ZLibraryAttempt] = []
        var start = 0
        while start < min(hosts.count, 6) {
            let group = Array(hosts[start..<min(start + 3, hosts.count)])
            start += 3
            let requests = group.map { ($0, request($0, path: path, method: method, form: form, authenticated: authenticated, timeout: 12)) }
            let transport = self.transport
            var winner: Reply?
            await withTaskGroup(of: (Reply, ZLibraryAttempt).self) { tasks in
                for (host, request) in requests {
                    tasks.addTask { await Self.fetch(transport: transport, host: host, request: request) }
                }
                for await (reply, attempt) in tasks {
                    attempts.append(attempt)
                    if winner == nil, Self.isAnswer(reply.kind) {
                        winner = reply
                        tasks.cancelAll()
                    }
                }
            }
            attempts.removeAll { $0.kind == .cancelled }
            if let winner { return Outcome(reply: winner, attempts: attempts) }
        }
        return Outcome(reply: nil, attempts: attempts)
    }

    /// Lo que cuesta algo: una dirección a la vez. Si una no contesta, la siguiente; en cuanto una contesta, se acabó.
    func sequential(_ path: String, method: String, authenticated: Bool, limit: Int, form: [(String, String)]) async -> Outcome {
        var attempts: [ZLibraryAttempt] = []
        for host in candidates(authenticated: true).prefix(limit) {
            let request = request(host, path: path, method: method, form: form, authenticated: authenticated, timeout: 25)
            let (reply, attempt) = await Self.fetch(transport: transport, host: host, request: request)
            attempts.append(attempt)
            if Self.isAnswer(reply.kind) {
                if authenticated, var current = session, URL(string: current.domain)?.host != host {
                    current.domain = "https://" + host
                    session = current
                    onSession(current)
                }
                return Outcome(reply: reply, attempts: attempts)
            }
            if attempt.kind == .offline { break }
        }
        return Outcome(reply: nil, attempts: attempts)
    }

    /// Una dirección contestó con algo que se puede usar: datos, o un error escrito de verdad (no «Access denied», que
    /// quiere decir que Gabinete le habla mal).
    static func isAnswer(_ kind: ZLibraryAttempt.Kind) -> Bool {
        switch kind {
        case .ok: true
        case .api(let text): !text.lowercased().contains("access denied")
        default: false
        }
    }

    /// Pide a una dirección, con un reintento corto si está saturada.
    static func fetch(transport: HTTPTransport, host: String, request: URLRequest) async -> (Reply, ZLibraryAttempt) {
        let started = Date()
        func millis() -> Int { Int(Date().timeIntervalSince(started) * 1000) }
        for tryNumber in 0..<2 {
            do {
                let (data, response) = try await transport.send(request)
                let kind = classify(response, data)
                if case .busy = kind, tryNumber == 0 {
                    try? await Task.sleep(nanoseconds: Self.busyRetryPause)
                    continue
                }
                return (Reply(host: host, data: data, kind: kind), ZLibraryAttempt(host: host, kind: kind, ms: millis()))
            } catch {
                let kind = kind(of: error)
                return (Reply(host: host, data: Data(), kind: kind), ZLibraryAttempt(host: host, kind: kind, ms: millis()))
            }
        }
        return (Reply(host: host, data: Data(), kind: .busy(503)), ZLibraryAttempt(host: host, kind: .busy(503), ms: millis()))
    }

    static func kind(of error: Error) -> ZLibraryAttempt.Kind {
        if error is CancellationError { return .cancelled }
        guard let error = error as? URLError else { return .refused }
        switch error.code {
        case .cancelled: return .cancelled
        case .notConnectedToInternet, .dataNotAllowed, .internationalRoamingOff: return .offline
        case .cannotFindHost, .dnsLookupFailed: return .dns
        case .timedOut: return .timeout
        case .secureConnectionFailed, .serverCertificateHasBadDate, .serverCertificateUntrusted,
             .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid, .clientCertificateRejected: return .tls
        default: return .refused
        }
    }

    /// Lo que quiso decir la respuesta de una dirección.
    static func classify(_ response: HTTPURLResponse, _ data: Data) -> ZLibraryAttempt.Kind {
        let status = response.statusCode
        let root = object(data)
        let contentType = (response.value(forHTTPHeaderField: "Content-Type") ?? "").lowercased()
        let head = root == nil ? String(decoding: data.prefix(20_000), as: UTF8.self).lowercased() : ""
        let isPage = root == nil && (head.contains("<html") || contentType.contains("html"))
        if status == 513 || status == 517 { return .antiBot(status) }
        if isPage, head.range(of: #"'[0-9a-f]{40}','c_token="#, options: .regularExpression) != nil || head.contains("diamwall") {
            return .antiBot(status)
        }
        if root == nil, [429, 502, 503, 504].contains(status) { return .busy(status) }
        if root == nil, isPage, (200..<400).contains(status) { return .antiBot(status) }
        guard let root else { return status >= 400 ? .http(status) : .notJSON }
        guard root["success"] != nil else { return .shape }
        if int(root["success"]) == 1 { return .ok }
        return .api(text(root["error"]))
    }

    private func request(_ host: String, path: String, method: String, form: [(String, String)], authenticated: Bool,
                         timeout: TimeInterval) -> URLRequest {
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        components.path = path
        let body = form.map { "\(Self.escape($0.0))=\(Self.escape($0.1))" }.joined(separator: "&")
        var request = URLRequest(url: components.url!, timeoutInterval: timeout)
        request.httpMethod = method
        if method != "GET" {
            request.httpBody = Data(body.utf8)
            request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        }
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        // La API responde «Access denied» sin este origen, tengas o no sesión.
        request.setValue("android", forHTTPHeaderField: "source")
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        if authenticated, let session, ZLibraryMirrors.isTrusted(host) {
            request.setValue(session.userID, forHTTPHeaderField: "remix-userid")
            request.setValue(session.userKey, forHTTPHeaderField: "remix-userkey")
            request.setValue("remix_userid=\(session.userID); remix_userkey=\(session.userKey)", forHTTPHeaderField: "Cookie")
        }
        return request
    }

    // MARK: Diagnóstico y memoria

    enum Context { case search, login, file, check }

    func diagnosed(_ outcome: Outcome, context: Context, forced: Diagnosis.Cause? = nil) -> AcquireError {
        let diagnosis = diagnosisFor(outcome, context: context, forced: forced)
        recordFailure(outcome, diagnosis)
        return .diagnosed(diagnosis)
    }

    func diagnosisFor(_ outcome: Outcome, context: Context, forced: Diagnosis.Cause? = nil) -> Diagnosis {
        var cause = forced ?? ZLibraryDiagnosis.cause(of: outcome.attempts)
        var serverText: String?
        var quota: ZLibraryQuota?
        if forced == nil, let reply = outcome.reply, case .api(let text) = reply.kind {
            serverText = text
            if Self.isSessionRejectedText(text) { cause = context == .login ? .badLogin : (session == nil ? .needsAccount : .sessionExpired) }
            else if Self.isQuotaText(text) { cause = .quotaSpent }
            else { cause = .other }
        }
        if cause == .ok, forced == nil, outcome.reply == nil { cause = .unreachable }
        if cause == .ok, let reply = outcome.reply, case .ok = reply.kind, forced == nil, context != .check { cause = .formatChanged }
        if cause == .quotaSpent { quota = nil }
        return ZLibraryDiagnosis.make(cause, attempts: outcome.attempts, hasSession: session != nil, quota: quota,
                                      serverText: serverText, now: now())
    }

    private func recordSuccess(_ outcome: Outcome, what: String) {
        guard let reply = outcome.reply else { return }
        let ms = outcome.attempts.first { $0.host == reply.host }?.ms ?? 0
        let date = now()
        memory.update {
            $0.lastGood = reply.host
            $0.latency[reply.host] = ms
            $0.failedAt[reply.host] = nil
            $0.events.append(.init(date: date, ok: true, text: "\(what): \(reply.host) en \(String(format: "%.1f", Double(ms) / 1000)) s"))
        }
    }

    private func recordFailure(_ outcome: Outcome, _ diagnosis: Diagnosis) {
        let date = now()
        let failed = outcome.attempts.filter { $0.kind != .ok }.map(\.host)
        memory.update {
            for host in failed { $0.failedAt[host] = date }
            $0.events.append(.init(date: date, ok: false, text: diagnosis.headline))
        }
    }

    /// Guarda las direcciones que anuncia el directorio (solo nombres de dominio con pinta de serlo). Se usan para buscar,
    /// nunca para mandar tu sesión.
    private func storeDirectory(_ data: Data) {
        guard let root = Self.object(data), let list = root["domains"] as? [[String: Any]] else { return }
        let hosts = list.compactMap { Self.text($0["domain"]).lowercased() }.filter(ZLibraryMirrors.isPlausible).prefix(Self.announcedLimit)
        guard !hosts.isEmpty else { return }
        let date = now()
        memory.update { $0.announced = Array(hosts); $0.announcedAt = date }
    }

    private func refreshDirectoryIfStale() {
        guard refreshesDirectory, !refreshing else { return }
        let stamp = memory.snapshot.announcedAt
        if let stamp, now().timeIntervalSince(stamp) < 6 * 3600 { return }
        refreshing = true
        Task { [weak self] in
            guard let self else { return }
            let outcome = await self.race("/eapi/info/domains", method: "GET", form: [], authenticated: false)
            if let reply = outcome.reply, case .ok = reply.kind { await self.storeDirectory(reply.data) }
            await self.finishRefreshing()
        }
    }

    private func finishRefreshing() { refreshing = false }

    // MARK: Lo que responde

    static func isSessionRejectedText(_ text: String) -> Bool {
        ["invalid credentials", "please login", "incorrect email or password", "incorrect email or password."]
            .contains(text.lowercased().trimmingCharacters(in: .whitespaces))
    }

    static func isQuotaText(_ text: String) -> Bool {
        let lower = text.lowercased()
        return lower.contains("limit") || lower.contains("quota") || lower.contains("downloads")
    }

    static func parse(_ books: [[String: Any]], domain: String) -> [BookOffer] {
        books.compactMap { book in
            let id = text(book["id"]), hash = text(book["hash"]), title = text(book["title"])
            guard !id.isEmpty, !hash.isEmpty, !title.isEmpty,
                  let format = BookOffer.Format(extension: text(book["extension"])) else { return nil } // solo lo que Gabinete lee
            let authors = text(book["author"]).split(whereSeparator: { ";|".contains($0) })
                .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            let cover = text(book["cover"])
            let isbns = text(book["identifier"]).split(whereSeparator: { ",; ".contains($0) })
                .compactMap { ISBN.normalized(String($0)) }
            let sha = text(book["sha256"]).lowercased()
            return BookOffer(
                id: "zlibrary:\(id):\(hash)", source: .zlibrary, title: title, authors: authors,
                year: int(book["year"]).flatMap { $0 > 0 ? $0 : nil }, language: nonEmpty(text(book["language"])),
                format: format, sizeBytes: size(book["filesize"]) ?? size(book["filesizeString"]),
                coverURL: URL(string: cover, relativeTo: URL(string: domain))?.absoluteURL,
                reference: "\(id):\(hash)", isbns: isbns, sha256: sha.count == 64 ? sha : nil,
                publisher: nonEmpty(text(book["publisher"])), pages: int(book["pages"]).flatMap { $0 > 0 ? $0 : nil })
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
#endif
