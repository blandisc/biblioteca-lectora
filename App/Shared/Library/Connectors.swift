import Foundation
import LectoraCore
import Security

/// Llaves de los servicios en el Llavero, sincronizado por iCloud: se ponen una
/// vez y sirven en el iPhone y en el Mac (arquitectura D6).
enum ConnectorKeychain {
    private static let service = "Gabinete.conectores"

    static func key(for connector: Connector) -> String? { value(connector.rawValue) }
    static func save(_ key: String, for connector: Connector) { set(key, connector.rawValue) }
    static func delete(_ connector: Connector) { remove(connector.rawValue) }

    /// Cualquier llave que deba viajar entre tus aparatos (también la de Google Books).
    static func value(_ account: String) -> String? {
        var query = baseQuery(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func set(_ key: String, _ account: String) {
        remove(account)
        guard !key.isEmpty else { return }
        var item = baseQuery(account)
        item[kSecValueData as String] = Data(key.utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(item as CFDictionary, nil)
    }

    static func remove(_ account: String) {
        SecItemDelete(baseQuery(account) as CFDictionary)
    }

    private static func baseQuery(_ account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrSynchronizable as String: true,
        ]
    }
}

/// Los servicios a los que se conecta Gabinete.
enum Connector: String, CaseIterable, Identifiable {
    case readwise
    case hardcover

    var id: Self { self }

    var title: String {
        switch self {
        case .readwise: "Readwise"
        case .hardcover: "Hardcover"
        }
    }

    /// Qué hace, en una línea.
    var summary: String {
        switch self {
        case .readwise: "Tus subrayados, en las dos direcciones"
        case .hardcover: "Qué lees y tu avance"
        }
    }

    /// Dónde está la llave.
    var keyHelp: String {
        switch self {
        case .readwise: "La encuentras en readwise.io/access_token."
        case .hardcover: "La encuentras en hardcover.app › Ajustes › Hardcover API. Puedes pegarla con o sin «Bearer»."
        }
    }

    var explanation: String {
        switch self {
        case .readwise:
            "Tus subrayados de Gabinete van a Readwise con su libro, su nota y un enlace que vuelve al pasaje. De Readwise llegan los de Kindle, Apple Books y tus otras fuentes. Si borras o editas uno aquí, también allá. Nada se duplica."
        case .hardcover:
            "Al leer, el libro queda como «Leyendo» en tu Hardcover con tu avance, y como «Leído» con su fecha al terminar. Gabinete manda; de Hardcover no traigo nada."
        }
    }
}

/// Ajustes de los conectores (en este dispositivo).
enum ConnectorKeys {
    static let readwiseSend = "readwise.mandar"
    static let readwiseReceive = "readwise.traer"
    static let readwiseLastImport = "readwise.ultimaImportacion"
    static let hardcoverFinish = "hardcover.marcarLeido"
    static let hardcoverSent = "hardcover.enviado"
    /// Calificación mandada por libro (para mandarla otra vez si cambia).
    static let hardcoverRated = "hardcover.calificado"
    /// Páginas de cada libro en Hardcover (para mandar el avance en páginas).
    static let hardcoverPages = "hardcover.paginas"
    static func lastSync(_ connector: Connector) -> String { "\(connector.rawValue).ultimaSincronizacion" }
    static func username(_ connector: Connector) -> String { "\(connector.rawValue).usuario" }
}

/// Readwise ⇄ y Hardcover →, sin servidor: cada dispositivo habla directo con
/// el servicio con tu llave, y los envíos pasan por la lista de trabajos
/// compartida para que solo un dispositivo haga cada uno (D7).
@MainActor
final class ConnectorsStore: ObservableObject {
    /// Cada cuánto se sincronizan los servicios conectados mientras la app está abierta.
    static let syncEvery: Duration = .seconds(60)
    static let shared = ConnectorsStore()

    enum Status: Equatable {
        case off
        case idle
        case syncing
        case failed(String)
    }

    @Published private(set) var status: [Connector: Status] = [:]

    private let library: LibraryStore
    private let annotations: AnnotationStore
    private let sessions: SessionStore
    private let defaults = UserDefaults.standard
    private var syncing = false
    private var loop: Task<Void, Never>?

    enum Kind {
        static let readwiseSend = "readwise.subrayado"
        static let readwiseNote = "readwise.nota"
        static let readwiseDelete = "readwise.borrar"
        static let hardcoverProgress = "hardcover.avance"
        static let readwise: Set<String> = [readwiseSend, readwiseNote, readwiseDelete]
        static let hardcover: Set<String> = [hardcoverProgress]
    }

    // Los valores por defecto se calculan fuera del hilo principal; las tiendas viven en él,
    // así que se resuelven aquí adentro (si no, Swift 6 lo marca como error).
    init(library: LibraryStore? = nil, annotations: AnnotationStore? = nil, sessions: SessionStore? = nil) {
        self.library = library ?? .shared
        self.annotations = annotations ?? .shared
        self.sessions = sessions ?? .shared
        for connector in Connector.allCases {
            status[connector] = isConnected(connector) ? .idle : .off
        }
        self.annotations.onChange = { [weak self] before, after in self?.annotationChanged(before: before, after: after) }
    }

    func isConnected(_ connector: Connector) -> Bool { ConnectorKeychain.key(for: connector) != nil }

    func lastSync(_ connector: Connector) -> Date? { defaults.object(forKey: ConnectorKeys.lastSync(connector)) as? Date }

    func username(_ connector: Connector) -> String? { defaults.string(forKey: ConnectorKeys.username(connector)) }

    func pending(_ connector: Connector) -> Int {
        library.pendingJobs(kinds: connector == .readwise ? Kind.readwise : Kind.hardcover).count
    }

    // MARK: Conectar

    /// Prueba la llave y, si sirve, la guarda y sincroniza.
    func connect(_ connector: Connector, key: String) async throws {
        switch connector {
        case .readwise:
            try await ReadwiseClient(token: key).verify()
        case .hardcover:
            let name = try await HardcoverClient(token: key).verify()
            defaults.set(name, forKey: ConnectorKeys.username(connector))
        }
        ConnectorKeychain.save(key, for: connector)
        status[connector] = .idle
        await sync()
    }

    func disconnect(_ connector: Connector) {
        ConnectorKeychain.delete(connector)
        defaults.removeObject(forKey: ConnectorKeys.lastSync(connector))
        defaults.removeObject(forKey: ConnectorKeys.username(connector))
        status[connector] = .off
    }

    // MARK: Sincronizar

    /// Mientras la app está abierta, cada minuto (los trabajos esperan a que
    /// la toma de este dispositivo se asiente antes de correr).
    func start() {
        guard loop == nil else { return }
        loop = Task { [weak self] in
            while !Task.isCancelled {
                await self?.sync()
                try? await Task.sleep(for: Self.syncEvery)
            }
        }
    }

    func stop() {
        loop?.cancel()
        loop = nil
    }

    func sync() async {
        // Durante la apertura, una lista todavía vacía no significa que se haya
        // borrado un subrayado. Los envíos esperan a que esté su registro.
        guard !syncing, !annotations.preparing else { return }
        syncing = true
        defer { syncing = false }
        if let key = ConnectorKeychain.key(for: .readwise) { await syncReadwise(ReadwiseClient(token: key)) }
        if let key = ConnectorKeychain.key(for: .hardcover) { await syncHardcover(HardcoverClient(token: key)) }
    }

    private func finish(_ connector: Connector, error: Error?) {
        if let error {
            status[connector] = .failed(error.localizedDescription)
        } else {
            status[connector] = .idle
            defaults.set(Date(), forKey: ConnectorKeys.lastSync(connector))
        }
    }

    // MARK: Readwise

    private var sendsToReadwise: Bool { defaults.object(forKey: ConnectorKeys.readwiseSend) as? Bool ?? true }
    private var receivesFromReadwise: Bool { defaults.object(forKey: ConnectorKeys.readwiseReceive) as? Bool ?? true }

    private func syncReadwise(_ client: ReadwiseClient) async {
        status[.readwise] = .syncing
        do {
            if sendsToReadwise {
                for annotation in annotations.allAnnotations() where annotation.isOwn && annotation.readwiseID == nil {
                    library.enqueueJob(kind: Kind.readwiseSend, target: annotation.id.uuidString)
                }
                try await Self.runReadwiseJobs(client, jobs: library.takeJobs(kinds: Kind.readwise),
                                                library: library, annotations: annotations)
            }
            if receivesFromReadwise {
                try await Self.importFromReadwise(client, defaults: defaults, library: library, annotations: annotations)
            }
            finish(.readwise, error: nil)
        } catch {
            finish(.readwise, error: error)
        }
    }

    static func runReadwiseJobs(_ client: ReadwiseClient, jobs: [Job], library: LibraryStore,
                                annotations: AnnotationStore) async throws {
        let opening = annotations.openingID
        // Nuevos, en un solo envío.
        let sends = jobs.filter { $0.kind == Kind.readwiseSend }
        var outgoing: [(Job, ReadwiseClient.Outgoing)] = []
        for job in sends {
            guard let id = UUID(uuidString: job.target), let annotation = annotations.annotation(id: id),
                  annotation.readwiseID == nil
            else { library.completeJob(job); continue }
            let book = library.book(id: annotation.bookID)
            outgoing.append((job, .init(annotationID: id, text: annotation.quote,
                                        title: book?.title ?? annotation.bookTitle ?? MetadataCleaner.untitled,
                                        author: book?.authors.joined(separator: ", ") ?? annotation.bookAuthor,
                                        note: annotation.note, location: nil, highlightedAt: annotation.createdAt)))
        }
        if !outgoing.isEmpty {
            do {
                let ids = try await client.send(outgoing.map(\.1))
                guard opening == annotations.openingID else { throw CancellationError() }
                for (_, highlight) in outgoing {
                    let id = highlight.annotationID
                    guard let readwiseID = ids[id] else { continue }
                    // Hasta ahora no había identificador para encolar el cambio local.
                    // Solo una lápida explícita justifica pedir el borrado en Readwise.
                    if annotations.isDeleted(id: id) {
                        try annotations.recordReadwiseReference(id: id, remoteID: readwiseID)
                        library.enqueueJob(kind: Kind.readwiseDelete, target: readwiseID, reopen: true)
                    } else if var annotation = annotations.annotation(id: id) {
                        annotation.readwiseID = readwiseID
                        try annotations.save(annotation)
                        if annotation.note != highlight.note {
                            library.enqueueJob(kind: Kind.readwiseNote, target: readwiseID,
                                               payload: .string(annotation.note ?? ""), reopen: true)
                        }
                    }
                }
                // Solo dar por entregado el lote después de guardar las referencias locales.
                outgoing.forEach { library.completeJob($0.0) }
            } catch {
                guard opening == annotations.openingID else { throw CancellationError() }
                outgoing.forEach { library.failJob($0.0, error: error) }
                throw error
            }
        }
        // Notas editadas y borrados, uno por uno.
        for job in jobs where job.kind != Kind.readwiseSend {
            do {
                try annotations.requireReady()
                let active = annotations.allAnnotations().first { $0.readwiseID == job.target }
                if job.kind == Kind.readwiseDelete {
                    // «Deshacer» puede haber recuperado la cita mientras esperaba el envío.
                    if active == nil { try await client.delete(id: job.target) }
                } else if let annotation = active {
                    try await client.update(id: job.target, text: nil, note: annotation.note ?? "")
                }
                guard opening == annotations.openingID else { throw CancellationError() }
                library.completeJob(job)
            } catch {
                guard opening == annotations.openingID else { throw CancellationError() }
                library.failJob(job, error: error)
                throw error
            }
        }
    }

    static func importFromReadwise(_ client: ReadwiseClient, defaults: UserDefaults,
                                   library: LibraryStore, annotations: AnnotationStore) async throws {
        try annotations.requireReady()
        let opening = annotations.openingID
        let root = library.root
        let since = defaults.object(forKey: ConnectorKeys.readwiseLastImport) as? Date
        let started = Date()
        let before = annotations.allAnnotations()
        let revision = annotations.revision
        let incoming = try await client.export(updatedAfter: since)
        try Task.checkCancellation()
        guard annotations.openingID == opening, library.root == root else { throw CancellationError() }
        let existing = annotations.allAnnotations()
        // No devolver al Cuaderno una versión vieja de lo que se acaba de editar o borrar.
        // Las demás citas sí se importan. La fecha espera hasta que se pueda conciliar todo.
        var protected = Set(library.pendingJobs(kinds: [Kind.readwiseNote, Kind.readwiseDelete]).map(\.target))
        var changed = Set<UUID>()
        if annotations.revision != revision {
            let previous = Dictionary(uniqueKeysWithValues: before.map { ($0.id, $0) })
            let current = Dictionary(uniqueKeysWithValues: existing.map { ($0.id, $0) })
            for id in Set(previous.keys).union(current.keys) {
                let old = previous[id], new = current[id]
                guard old?.note != new?.note || old?.quote != new?.quote || old?.readwiseID != new?.readwiseID else { continue }
                changed.insert(id)
                if let key = old?.readwiseID { protected.insert(key) }
                if let key = new?.readwiseID { protected.insert(key) }
            }
        }
        let available = incoming.filter { item in
            !protected.contains(item.id) && !(item.gabineteAnnotationID.map(changed.contains) ?? false)
        }
        // Este bloque es síncrono. Lo que llega de Readwise no debe volver a enviarse.
        let hook = annotations.onChange
        annotations.onChange = nil
        defer { annotations.onChange = hook }
        for action in ReadwiseMerge.actions(incoming: available, existing: existing) {
            switch action {
            case .create(let highlight):
                let book = ReadwiseMerge.book(for: highlight, in: library.books)
                let annotation = Annotation(
                    bookID: book?.id ?? ReadwiseMerge.outsideBookID(title: highlight.bookTitle, author: highlight.bookAuthor),
                    cfi: nil, quote: highlight.text, color: "pencil", note: highlight.note,
                    createdAt: highlight.highlightedAt ?? highlight.updatedAt ?? Date(),
                    readwiseID: highlight.id, source: ReadwiseClient.source,
                    bookTitle: highlight.bookTitle, bookAuthor: highlight.bookAuthor)
                try annotations.save(annotation)
            case .update(let id, let text, let note):
                if var annotation = annotations.annotation(id: id) {
                    annotation.quote = text
                    annotation.note = note
                    try annotations.save(annotation)
                }
            case .delete(let id):
                try annotations.delete(id: id)
            }
        }
        if available.count == incoming.count {
            defaults.set(started, forKey: ConnectorKeys.readwiseLastImport)
        }
    }

    /// Editaste la nota o borraste un subrayado que ya está en Readwise: allá también.
    private func annotationChanged(before: Annotation?, after: Annotation?) {
        guard isConnected(.readwise), sendsToReadwise else { return }
        Self.queueReadwiseChange(before: before, after: after, library: library)
    }

    static func queueReadwiseChange(before: Annotation?, after: Annotation?, library: LibraryStore) {
        // «Deshacer» puede recuperar una cita que se descartó antes de su primer envío.
        // Solo se reabre al crear o restaurar, nunca por una descarga parcial del registro.
        if before == nil, let after, after.isOwn, after.readwiseID == nil {
            library.enqueueJob(kind: Kind.readwiseSend, target: after.id.uuidString, reopen: true)
            return
        }
        guard let readwiseID = before?.readwiseID ?? after?.readwiseID else { return }
        if after == nil {
            library.enqueueJob(kind: Kind.readwiseDelete, target: readwiseID, reopen: true)
        } else if before?.note != after?.note {
            library.enqueueJob(kind: Kind.readwiseNote, target: readwiseID, payload: .string(after?.note ?? ""), reopen: true)
        }
    }

    // MARK: Hardcover

    private var marksFinished: Bool { defaults.object(forKey: ConnectorKeys.hardcoverFinish) as? Bool ?? true }

    private func syncHardcover(_ client: HardcoverClient) async {
        let opening = annotations.openingID
        status[.hardcover] = .syncing
        // Lo que se mandó por libro (porcentaje), para no repetir.
        var sent = defaults.dictionary(forKey: ConnectorKeys.hardcoverSent) as? [String: Double] ?? [:]
        var rated = defaults.dictionary(forKey: ConnectorKeys.hardcoverRated) as? [String: Double] ?? [:]
        for book in library.books {
            // Terminado a mano (sin abrirlo o sin llegar a la última página) también viaja: cuenta como 100 %.
            let done = book.readingStatus == .finished
            let fraction = done ? 1 : (library.position(for: book.id)?.fraction ?? 0)
            guard fraction > 0 else { continue }
            let key = book.id.uuidString
            let percent = (fraction * 100).rounded()
            let rating = book.rating ?? 0
            let moved = sent[key].map { abs($0 - percent) >= 1 } ?? true
            let rerated = (rated[key] ?? 0) != rating
            guard moved || rerated else { continue }
            library.enqueueJob(kind: Kind.hardcoverProgress, target: key, payload: .number(fraction), reopen: true)
            sent[key] = percent
            rated[key] = rating
        }
        defaults.set(sent, forKey: ConnectorKeys.hardcoverSent)
        defaults.set(rated, forKey: ConnectorKeys.hardcoverRated)
        do {
            for job in library.takeJobs(kinds: Kind.hardcover) {
                do {
                    try await sendProgress(job, client: client)
                    guard opening == annotations.openingID else { throw CancellationError() }
                    library.completeJob(job)
                } catch {
                    guard opening == annotations.openingID else { throw CancellationError() }
                    library.failJob(job, error: error)
                    throw error
                }
            }
            finish(.hardcover, error: nil)
        } catch {
            finish(.hardcover, error: error)
        }
    }

    private func sendProgress(_ job: Job, client: HardcoverClient) async throws {
        guard let id = UUID(uuidString: job.target), let book = library.book(id: id) else { return }
        let progress = job.payload.doubleValue ?? library.position(for: id)?.fraction ?? 0
        // El libro en Hardcover: el que ya se encontró antes, o se busca una vez.
        var hardcoverID = book.identifiers[HardcoverClient.identifierKey].flatMap(Int.init)
        var pages: Int?
        if hardcoverID == nil {
            let opening = annotations.openingID
            let isbn = book.identifiers["isbn"]
            guard let match = try await client.find(title: book.title, authors: book.authors, isbn: isbn) else {
                throw ConnectorError.unexpected("No encontré «\(book.title.isolated)» en Hardcover.")
            }
            guard opening == annotations.openingID else { throw CancellationError() }
            hardcoverID = match.id
            pages = match.pages
            // Como openlibrary: o google:, queda en el catálogo y en el OPF (Calibre lo respeta).
            // Solo ese dato, sobre el libro de ahora (auditoría 5): mientras preguntaba a Hardcover
            // pudiste editarlo, y guardar la copia de antes revertía tu cambio.
            if var current = library.book(id: id) {
                current.identifiers[HardcoverClient.identifierKey] = String(match.id)
                _ = try? library.update(current)
            }
            var known = defaults.dictionary(forKey: ConnectorKeys.hardcoverPages) as? [String: Int] ?? [:]
            known[String(match.id)] = match.pages
            defaults.set(known, forKey: ConnectorKeys.hardcoverPages)
        } else {
            pages = (defaults.dictionary(forKey: ConnectorKeys.hardcoverPages) as? [String: Int])?[String(hardcoverID ?? 0)]
        }
        guard let hardcoverID else { return }
        // La valoración de ahora, no la de antes de preguntar.
        let latest = library.book(id: id) ?? book
        // Leído al llegar a la última página, aunque esa página no sea el 99 %.
        let finished = (progress >= 0.99 || latest.readingStatus == .finished) && marksFinished
        let started = sessions.sessions(forBook: id).first?.start ?? latest.addedAt
        try await client.apply(.init(
            bookID: hardcoverID,
            status: finished ? .read : HardcoverClient.status(for: min(progress, 0.98)),
            progress: progress, pages: pages,
            startedAt: started, finishedAt: finished ? Date() : nil,
            rating: latest.rating.flatMap { $0 > 0 ? $0 : nil }))
    }

    // MARK: Salida libre

    /// Todos tus subrayados en el CSV que Readwise importa (y cualquier hoja de cálculo).
    func exportCSV() throws -> URL {
        let rows = annotations.allAnnotations().map { annotation in
            let book = library.book(id: annotation.bookID)
            return (annotation, book?.title ?? annotation.bookTitle ?? MetadataCleaner.untitled,
                    book?.authors.joined(separator: ", ") ?? annotation.bookAuthor)
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Gabinete-subrayados.csv")
        try Data(ReadwiseCSV.export(rows).utf8).write(to: url, options: .atomic)
        return url
    }
}
