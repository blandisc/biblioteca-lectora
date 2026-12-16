import Combine
import CryptoKit
import Foundation
import LectoraCore
import Observation
import os
import PDFKit
import UniformTypeIdentifiers
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// La biblioteca: una carpeta con la misma forma que una de Calibre
/// (`Autor/Título (id)/archivo + cover.jpg + metadata.opf`) y un catálogo en el
/// registro de cambios de LectoraCore (`.lectora/registro/`). Si mañana quieres
/// volver a Calibre, abres la carpeta en Calibre y restauras la base de datos.
@MainActor
final class LibraryStore: ObservableObject {
    enum ImportOutcome {
        case added(Book)
        case duplicate(Book)
    }

    enum LibraryError: LocalizedError {
        case bookNotFound
        case folderTaken
        case coverUnavailable
        /// RB-4: el archivo no es un libro que se pueda abrir (vacío, roto o de otro tipo).
        case unreadable(name: String, reason: String)
        /// Un archivo del libro sigue en iCloud sin bajar: no se junta hasta que llegue.
        case stillDownloading(title: String)
        /// Otro trabajo de toda la biblioteca está corriendo (auditoría 4): «Ordenar», mover el
        /// Gabinete, traer de Calibre o añadir libros.
        case busy(LibraryWork)
        /// Tu biblioteca sigue bajando de iCloud (auditoría 6): con la lista a medias, lo que traigo
        /// o añado saldría repetido y con el número de Calibre de otro libro.
        case downloadingFromCloud
        /// Algo falló a medias y unos archivos no regresaron a su lugar (P1): quedan en `folder`.
        case leftBehind(files: [String], folder: String)
        /// No cabe en el aparato (AU-3): cuántos bytes faltan.
        case notEnoughSpace(missing: Int64)
        var errorDescription: String? {
            switch self {
            case .notEnoughSpace(let missing): StorageCheck.addBookMessage(missing: missing)
            case .busy(let work): work.reason
            case .downloadingFromCloud: EmptyCopy.addWhileDownloading
            case .stillDownloading(let title):
                "Todavía estoy bajando de iCloud un archivo de «\(title.isolated)». Vuelve a intentarlo en un momento."
            case .unreadable(let name, let reason): "«\(name.isolated)» no entró a tu biblioteca. \(reason)"
            case .bookNotFound: "No encontré ese libro en la biblioteca."
            case .folderTaken: "Ya hay otro libro con ese título y autor en la carpeta."
            case .coverUnavailable: "No pude bajar esa portada. Prueba con otra."
            case .leftBehind(let files, let folder):
                "No terminé y no pude regresar todo a su lugar: \(files.map { "«\($0.isolated)»" }.joined(separator: ", ")) quedó en la carpeta «\(folder.isolated)». Ahí lo encuentras."
            }
        }
    }

    static let shared = LibraryStore()

    static let importableTypes: [UTType] = [
        UTType(filenameExtension: "epub"),
        .pdf,
        UTType(filenameExtension: "mobi"),
        UTType(filenameExtension: "azw3"),
        UTType(filenameExtension: "fb2"),
        UTType(filenameExtension: "cbz"),
    ].compactMap { $0 }

    @Published var books: [Book] = [] {
        // Lo que se calcula sobre toda la biblioteca se recalcula solo cuando cambian los libros (RB, A8).
        didSet {
            duplicatesCache = nil; incompleteCache = nil; booksVersion &+= 1
            // AU-2: si solo cambiaron unos libros (editar uno), se ponen al día esos y no los cinco mil.
            if let changed = BookChanges.changed(from: oldValue, to: books, limit: Theme.Lists.incrementalShelf) {
                for book in books where changed.contains(book.id) {
                    booksByID[book.id] = book
                    searchKeysCache?[book.id] = LibraryQuery.searchKey(book)
                }
                bookChanges = bookChanges.adding(.some(changed))
            } else {
                searchKeysCache = nil
                booksByID = Dictionary(books.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
                bookChanges = .all
            }
            if oldValue.isEmpty, !books.isEmpty { Perf.end("Ver tu biblioteca") }
        }
    }
    /// Lo que cambió en `books` desde que el estante lo tomó (`takeBookChanges`).
    private var bookChanges: BookChanges<UUID> = .all

    /// Lo que cambió desde la última vez que se preguntó (el estante de `AppModel`), y empieza de cero.
    func takeBookChanges() -> BookChanges<UUID> {
        defer { bookChanges = .some([]) }
        return bookChanges
    }
    /// Buscar un libro por su id no recorre toda la biblioteca (se usa en ~50 lugares).
    private var booksByID: [UUID: Book] = [:]
    var duplicatesCache: [[Book]]?
    var searchKeysCache: [UUID: String]?
    /// Cambia con cada lista de libros nueva: las vistas lo comparan en vez de comparar mil libros.
    private(set) var booksVersion = 0

    /// El texto de cada libro ya plegado para buscar (`LibraryQuery.searchKey`): se pliega una vez
    /// cuando cambian los libros, no con cada tecla (revisión de rendimiento, 7 dic 2026).
    func searchKeys() -> [UUID: String] {
        if let searchKeysCache { return searchKeysCache }
        let keys = Dictionary(books.map { ($0.id, LibraryQuery.searchKey($0)) }, uniquingKeysWith: { first, _ in first })
        searchKeysCache = keys
        return keys
    }
    /// Pliega el texto de los libros fuera del hilo de la pantalla (al abrir Buscar): con miles de libros, armarlo
    /// en `searchKeys()` la primera vez detenía la primera búsqueda (13 dic 2026). Si los libros cambian mientras,
    /// se descarta.
    func warmSearchKeys() async {
        guard searchKeysCache == nil else { return }
        let snapshot = books, version = booksVersion
        let keys = await Task.detached(priority: .userInitiated) {
            Dictionary(snapshot.map { ($0.id, LibraryQuery.searchKey($0)) }, uniquingKeysWith: { first, _ in first })
        }.value
        if version == booksVersion, searchKeysCache == nil { searchKeysCache = keys }
    }
    var incompleteCache: [UUID]?
    /// «Por revisar»: libros con datos dudosos y sus candidatos de internet.
    @Published var reviews: [UUID: [MetadataCandidate]] = [:]
    /// Libros que se están buscando en internet ahora mismo. Vive en `activity` (AU-2).
    var identifying: Set<UUID> {
        get { activity.identifying }
        set { activity.identifying = newValue }
    }
    /// Libros que no se pudieron buscar en internet (sin conexión); se reintentan.
    @Published var pendingLookup: Set<UUID> = []
    /// Lo que se completó solo desde internet, para revisarlo y deshacerlo.
    @Published var filled: [UUID: FilledRecord] = [:]
    /// Reglas de autores y etiquetas (en la carpeta: viajan con la biblioteca).
    @Published var rules = MetadataRules()
    /// Estantes: búsquedas guardadas con nombre (CB-1). En la carpeta: viajan con la biblioteca.
    @Published var shelves: [SavedShelf] = []
    /// Buscar datos de muchos libros a la vez (CB-4): cómo va. Sigue aunque cierres la ventana.
    /// Vive en `activity` (AU-2).
    var batch: BatchLookup.Progress? {
        get { activity.batch }
        set { activity.batch = newValue }
    }
    /// Lo que avanza a cada rato (el lote, «buscando…»), aparte: cada avance ya no redibuja la Mesa
    /// ni la cuadrícula, solo lo que lo lee (AU-2, 9 dic 2026).
    let activity = LibraryProgress()
    /// Parejas que dijiste que no son el mismo libro (CB-3).
    @Published var notDuplicates: Set<DuplicateFinder.Pair> = [] {
        didSet { duplicatesCache = nil }
    }
    var batchTask: Task<Void, Never>?
    var batchToken: UUID?
    /// La vuelta que busca de nuevo lo pendiente (auditoría 7, M4): una a la vez.
    var lookupRetry: Task<Void, Never>?
    var lookupRetryToken: UUID?
    /// Registros de internet que deshiciste en un libro («openlibrary:OL1W»): ya no se le
    /// aplican solos; si vuelven a salir, van a «Por revisar» (auditoría 1).
    var declined: [UUID: Set<String>] = [:]
    /// Lo que espera a que iCloud baje su archivo (auditoría 1), guardado en el dispositivo y
    /// por Gabinete: no se pierde aunque cierres la app (auditoría 2).
    var pendingWrites: PendingWrites
    /// Los JSON de `.lectora/` se escriben aparte y juntando ráfagas (AU-2): ver `persist`.
    let sideWriter = CoalescingWriter(label: "gabinete.lectora", delay: Theme.Motion.sideFileSettle)
    /// Las claves que esperan su escritura, por archivo: el siguiente trabajo las lleva todas.
    // El escritor termina antes de que llegue su aviso al hilo principal. Al cambiar de carpeta
    // importa el resultado real de la escritura, incluso si la pantalla aún no lo ha recibido.
    private final class WriteFailures: @unchecked Sendable {
        private let lock = NSLock()
        private var files: Set<String> = []
        func record(_ file: String, backed: Bool) {
            lock.lock()
            defer { lock.unlock() }
            if backed { files.remove(file) } else { files.insert(file) }
        }
        var names: Set<String> {
            lock.lock()
            defer { lock.unlock() }
            return files
        }
    }
    private let writeFailures = WriteFailures()
    private var notifiedFailures: Set<String> = []
    private var waitingKeys: [String: Set<AnyHashable>] = [:]
    /// Cuántas veces se pidió escribir cada archivo: solo el último adopta lo del disco.
    private var writeGeneration: [String: Int] = [:]
    /// Reintenta lo pendiente cada poco mientras iCloud baja.
    var retryTask: Task<Void, Never>?
    /// Libro que se quedó → los que se juntaron en él (RB-3: sus subrayados lo siguen).
    var mergedInto: [UUID: [UUID]] = [:]
    /// Lo escrito mientras el registro se lee en segundo plano (auditoría de medios).
    private var writesDuringRead = WritesDuringRead()
    /// Un aviso para ti (p. ej. un archivo de `.lectora/` que no puedo leer). La interfaz lo
    /// enseña con `noticeAlert` y lo vuelve a nil.
    @Published var notice: String?
    /// El título de ese aviso: cada aviso con el suyo (auditoría 5: el de iCloud decía «No pude
    /// leer un archivo de tu Gabinete»).
    @Published var noticeTitle = LibraryStore.damagedNoticeTitle
    /// Los libros que acabas de borrar, mientras «Deshacer» sigue a la vista (B2).
    @Published var justDeleted: [UUID] = []
    /// El libro que acabas de agregar y se completó solo (AG2): «Agregué … · Deshacer».
    @Published var justFilled: UUID?
    static let damagedNoticeTitle = "No pude leer un archivo de tu Gabinete"
    /// Dice lo mismo que el aviso: algo sí llegó, falta lo demás (auditoría 6: «no ha bajado» y
    /// luego «ya llegaron 12»).
    static let cloudGaveUpTitle = "Falta parte de tu biblioteca"
    /// Los archivos dañados de los que ya te avisé en esta sesión.
    var damagedNoticed: Set<String> = []
    /// Avance de una importación en curso. Vive en `activity` (AU-2): un aviso por libro importado.
    var progress: (done: Int, total: Int)? {
        get { activity.importing }
        set { activity.importing = newValue }
    }
    /// Pediste «Dejar de añadir» en la importación en curso (P3).
    var importCancelled = false
    /// El último lote de «Por revisar» (`ReviewBatchRecord`): se deshace también al volver a la
    /// pantalla y después de cerrar la app (se guarda en `.lectora/ultimo-lote.json`; caduca a los 30 días).
    @Published var lastReviewBatch: ReviewBatchRecord? {
        didSet { if !loadingReviewBatch { saveReviewBatch() } }
    }
    /// Leyendo el lote del disco: no se vuelve a escribir.
    var loadingReviewBatch = false
    /// Buscar en internet los datos de lo que acabas de añadir; las pruebas (`GabineteAppTests`) lo apagan.
    var identifiesAfterImport = true

    /// «Añadiendo 3 de 32…» mientras se importa; la misma frase en la Biblioteca y la bienvenida.
    var progressLine: String? {
        progress.map { "Añadiendo \(min($0.done + 1, $0.total)) de \($0.total)…" }
    }

    /// Lo hecho de la importación en curso, de 0 a 1.
    var progressFraction: Double? {
        progress.map { $0.total > 0 ? Double($0.done) / Double($0.total) : 0 }
    }

    /// Carpeta de la biblioteca (`Gabinete/Biblioteca`): cambia si eliges otra.
    @Published private(set) var root: URL { didSet { pathCache = [:] } }
    /// Rutas ya armadas, relativas a `root` (se vacía al cambiar de carpeta).
    private var pathCache: [String: URL] = [:]
    /// Ya se quitaron en este arranque las preferencias de libros borrados (AU-3).
    private var sweptBookPreferences = false
    /// Moviendo la biblioteca a otra carpeta.
    var moving: Bool { lock.current == .moving }
    /// Un trabajo de toda la biblioteca a la vez (auditoría 4): mientras «Ordenar», mover el
    /// Gabinete, traer de Calibre o añadir libros corre, lo demás de esa lista no empieza (y lo
    /// que añades espera su turno). Lo que editas sí se guarda, sobre lo más reciente.
    @Published var lock = WorkLock()
    /// Por qué no puedo empezar otro de esos trabajos ahora (nil si puedo).
    var busyReason: String? { lock.current?.reason }
    /// Lo que espera a que se suelte el candado (lo que añadiste mientras ordenaba).
    var lockWaiters: [CheckedContinuation<Void, Never>] = []

    /// Toma el candado, esperando a que termine el trabajo que lo tenga.
    /// Si quien espera se va (se canceló su tarea), deja de esperar y devuelve false sin el candado
    /// (P1, como `waitUntilIdle`): antes se quedaba colgado hasta que el otro trabajo terminara.
    @discardableResult
    func waitForLock(_ work: LibraryWork) async -> Bool {
        while !lock.begin(work) {
            guard !Task.isCancelled else { return false }
            let id = UUID()
            await withTaskCancellationHandler {
                await withCheckedContinuation { continuation in
                    if Task.isCancelled { continuation.resume() } else { idleWaiters[id] = continuation }
                }
            } onCancel: {
                Task { @MainActor [weak self] in self?.idleWaiters.removeValue(forKey: id)?.resume() }
            }
        }
        return true
    }

    /// Espera a que ningún trabajo de toda la biblioteca tenga el candado (sin tomarlo). Si quien
    /// espera se va (cerraste la pantalla), deja de esperar ya (auditoría 8, B3): antes se quedaba
    /// colgado hasta que el trabajo terminara.
    func waitUntilIdle() async {
        while lock.current != nil, !Task.isCancelled {
            let id = UUID()
            await withTaskCancellationHandler {
                await withCheckedContinuation { continuation in
                    if Task.isCancelled { continuation.resume() } else { idleWaiters[id] = continuation }
                }
            } onCancel: {
                Task { @MainActor [weak self] in self?.idleWaiters.removeValue(forKey: id)?.resume() }
            }
        }
    }
    /// Lo que espera a que la biblioteca esté libre, cada uno con su ficha para soltarlo si se va.
    private var idleWaiters: [UUID: CheckedContinuation<Void, Never>] = [:]

    /// Toma el candado ya, o falla con el porqué.
    private func takeLock(_ work: LibraryWork) throws {
        if let current = lock.current { throw LibraryError.busy(current) }
        _ = lock.begin(work)
    }

    func releaseLock(_ work: LibraryWork) {
        lock.end(work)
        let waiting = lockWaiters
        lockWaiters = []
        waiting.forEach { $0.resume() }
        let idle = idleWaiters
        idleWaiters = [:]
        idle.values.forEach { $0.resume() }
        // Lo que se quedó sin guardar mientras corría (auditoría 6, M2) se busca de nuevo ya, no
        // hasta volver a abrir la app.
        // Una sola vuelta a la vez y con pausa entre libros (auditoría 7, M4): antes cada candado
        // que se soltaba lanzaba otra, sin pausa, y salían cientos de consultas seguidas.
        if lock.current == nil, !pendingLookup.isEmpty, lookupRetry == nil {
            Task { [weak self] in await self?.retryPendingLookups() }
        }
    }

    /// Mientras muevo el Gabinete no se guarda ningún cambio de un libro: una carpeta que cambia
    /// de nombre se quedaría en la copia vieja. Se mira antes de tocar nada (auditoría 6, B4).
    func ensureCanEdit() throws {
        if lock.current == .moving { throw LibraryError.busy(.moving) }
    }

    /// Un aviso con su título (lo que no hice y por qué), en el iPhone y en la Mac.
    func explain(_ title: String, _ message: String) {
        noticeTitle = title
        notice = message
    }

    /// Falla con el porqué si otro trabajo de toda la biblioteca está corriendo.
    func ensureIdle() throws {
        if let current = lock.current { throw LibraryError.busy(current) }
    }
    private var log: ChangeLog
    let clock: HybridLogicalClock
    var state = LibraryState()
    lazy var extractor = MetadataExtractor()
    /// Importaciones en fila: una termina antes de que empiece la siguiente.
    var lastImport: Task<[Result<ImportOutcome, Error>], Never>?

    init(root: URL = LibraryStore.defaultRoot) {
        Perf.begin("Ver tu biblioteca")
        self.root = root
        pendingWrites = PendingWrites.forCabinet(root.deletingLastPathComponent())
        Self.makeFolder(root.deletingLastPathComponent().appendingPathComponent(CabinetLocation.notesFolder))
        let device = AnnotationStore.deviceID
        log = ChangeLog(directory: root.appendingPathComponent(".lectora/registro", isDirectory: true), deviceID: device, cacheDirectory: CabinetLocation.logCopy(for: root))
        clock = HybridLogicalClock(node: device)
        startFromThisDevice()
        removeLeftoverCopies()
        // Al cerrarse la app, lo que esperaba su turno en `sideWriter` se escribe antes (AU-2).
        let writer = sideWriter
        NotificationCenter.default.addObserver(forName: Self.willTerminate, object: nil, queue: nil) { _ in writer.flush() }
    }

    #if os(iOS)
    private static let willTerminate = UIApplication.willTerminateNotification
    #else
    private static let willTerminate = NSApplication.willTerminateNotification
    #endif

    /// Quita las carpetas de trabajo que dejó un movimiento que no terminó (la app se cerró o se
    /// trabó a media copia, auditoría 7, M2): en el Gabinete en uso y en cada carpeta a la que
    /// este aparato empezó a copiar. Solo las de nombre exacto `.gabinete-copia-<token>-…`; las de
    /// otro aparato, cuando llevan un día sin tocarse (podría estar copiando ahora).
    private func removeLeftoverCopies() {
        let pending = CabinetLocation.pendingStagings()
        let mine = Set(pending.map(\.token))
        let places = [cabinet] + pending.compactMap(\.destination)
        let folders = [CabinetLocation.libraryFolder, CabinetLocation.notesFolder]
        Task.detached(priority: .utility) {
            for place in places {
                let accessing = place.startAccessingSecurityScopedResource()
                StagedMove.removeLeftovers(in: place, folders: folders, mine: mine)
                if accessing { place.stopAccessingSecurityScopedResource() }
            }
            await MainActor.run { CabinetLocation.forgetStaging(tokens: mine) }
        }
    }

    /// La biblioteca del Gabinete en uso: la carpeta que elegiste (p. ej. en
    /// iCloud Drive) o «En mi iPhone › Gabinete › Biblioteca» en Archivos.
    nonisolated static var defaultRoot: URL {
        CabinetLocation.migrateLegacyFolder()
        return CabinetLocation.library(in: CabinetLocation.current())
    }

    /// Carpeta del Gabinete (la biblioteca y las notas viven dentro).
    var cabinet: URL { root.deletingLastPathComponent() }
    var isLocal: Bool { CabinetLocation.isLocal(cabinet) }

    // MARK: Dónde vive el Gabinete (B3)

    enum LocationError: LocalizedError {
        case alreadyHasLibrary
        case incomplete(copied: Int, expected: Int)
        /// Ya hay una carpeta Biblioteca o Notas ahí: nunca se borra lo que no es tuyo de Gabinete.
        case occupied(String)
        /// Moverlo dentro de sí mismo (o al revés) lo copiaría sin fin.
        case insideItself
        /// Hay archivos en iCloud sin bajar: copiarlos copiaría marcadores vacíos, no los libros.
        case stillInCloud(Int)
        /// Hay cambios guardados en el dispositivo que todavía no llegan a la carpeta: en la
        /// carpeta nueva se quedarían fuera (auditoría 3).
        case pendingChanges
        /// Tu biblioteca sigue bajando de iCloud (auditoría 8, A2): moverla copiaría una lista a
        /// medias, y cambiar de carpeta dejaría a medias lo que baja.
        case downloadingLibrary
        /// La copia no cabe en el aparato (AU-3): cuántos bytes faltan.
        case notEnoughSpace(missing: Int64)
        var errorDescription: String? {
            switch self {
            case .notEnoughSpace(let missing): StorageCheck.moveCabinetMessage(missing: missing)
            case .occupied(let folder):
                "Esa carpeta ya tiene una carpeta «\(folder.isolated)». Para no tocarla, elige otra carpeta o crea una nueva para tu Gabinete."
            case .insideItself:
                "No puedo mover el Gabinete dentro de sí mismo. Elige una carpeta que esté fuera de él."
            case .alreadyHasLibrary:
                "Esa carpeta ya tiene una biblioteca de Gabinete. Ábrela en vez de mover la tuya encima."
            case .incomplete(let copied, let expected):
                "Solo copié \(copied) de \(expected) elementos. Tu biblioteca sigue donde estaba."
            case .downloadingLibrary:
                EmptyCopy.cabinetWhileDownloading
            case .pendingChanges:
                "Todavía estoy guardando en tu Gabinete cambios que esperan a iCloud. No moví nada: "
                    + "vuelve a intentarlo en un momento, con conexión y la app abierta."
            case .stillInCloud(let count):
                "Todavía estoy bajando de iCloud \(count.counted("archivo", "archivos")) de tu Gabinete. No moví nada: "
                    + "vuelve a intentarlo cuando terminen de bajar (con conexión, la app abierta)."
            }
        }
    }

    /// Lleva la biblioteca (y las notas) a otra carpeta y la usa desde ahí. Se
    /// copia todo, se comprueba y solo entonces se borra la copia local.
    func move(toCabinet destination: URL) async throws {
        // Mientras bajo tu biblioteca de iCloud no muevo ni cambio de Gabinete (auditoría 8, A2).
        guard !waitingForCloud else { throw LocationError.downloadingLibrary }
        CabinetLocation.startAccessing(destination)
        guard !CabinetLocation.hasLibrary(in: destination) else { throw LocationError.alreadyHasLibrary }
        try Self.checkMove(from: cabinet, to: destination)
        // Un trabajo a la vez (auditoría 4): lo que añades espera a que termine.
        try takeLock(.moving)
        defer { releaseLock(.moving) }
        // Lo que se escribiera a medio camino se quedaría en la copia vieja.
        haltBatch()
        let source = cabinet
        let wasLocal = isLocal
        // Lo que sigue en iCloud se baja primero; si no termina, no se mueve nada (auditoría de medios).
        let folders = [CabinetLocation.libraryFolder, CabinetLocation.notesFolder].map { source.appendingPathComponent($0) }
        let waiting = await Self.downloadAll(in: folders)
        guard waiting == 0 else { throw LocationError.stillInCloud(waiting) }
        // Lo que esperaba a iCloud se escribe ahora en la carpeta vieja, para que viaje en la copia:
        // lo pendiente vive en el dispositivo por Gabinete y, tras el cambio, nadie lo escribiría.
        retryWaitingFiles()
        flushWrites()
        SessionStore.shared.writePending()
        guard !hasWaitingFiles, !pendingWrites.has(SessionStore.pendingName) else { throw LocationError.pendingChanges }
        // Lo que guardes mientras copio (la página, una sesión, una nota) se pasa a la copia antes
        // de borrar la vieja (auditoría 4): se copia lo cambiado desde que empecé.
        let started = Date().addingTimeInterval(-Self.catchUpMargin)
        let topFolders = [CabinetLocation.libraryFolder, CabinetLocation.notesFolder]
        let catchUp = Self.catchUpFolders
        // Se copia a carpetas de trabajo hermanas y solo al final se ponen en su lugar (auditoría 6):
        // todo lo que tienen es de esta corrida. Antes se copiaba directo a «Biblioteca» y «Notas»;
        // si iCloud bajaba ahí las de otro aparato a media copia, se contaban como mías y, si algo
        // fallaba, se borraban. Si falla, se quitan solo las de trabajo.
        let staged = StagedMove(destination: destination, folders: topFolders)
        // Si la app se cierra a media copia, al abrirla quito la carpeta de trabajo (auditoría 7).
        let earlier = Set(CabinetLocation.pendingStagings().map(\.token))
        CabinetLocation.rememberStaging(token: staged.token, destination: destination)
        defer { CabinetLocation.forgetStaging(tokens: [staged.token]) }
        // Lo que la app escribe mientras muevo queda anotado: la última pasada copia solo eso.
        let journal = WriteJournal.shared
        journal.begin()
        defer { journal.end() }
        do {
            // `OffMain` (AU-2): si se cancela el movimiento, la copia se detiene entre carpetas y la de
            // trabajo se quita abajo; con `Task.detached` seguía copiando hasta el final. Lo que deshace
            // (`takeBack`, `discard`) va con `Task.detached`: eso tiene que terminar aunque se cancele.
            let incomplete = try await OffMain.run(priority: .userInitiated) { () -> (copied: Int, expected: Int)? in
                let manager = FileManager.default
                // ¿Cabe la copia? Antes de empezar, no a media copia (AU-3).
                let needed = topFolders.reduce(Int64(0)) { $0 + StorageCheck.size(of: source.appendingPathComponent($1)) }
                if let missing = StorageCheck.shortfall(needed: needed, available: StorageCheck.available(at: destination)) {
                    throw LocationError.notEnoughSpace(missing: missing)
                }
                try manager.createDirectory(at: destination, withIntermediateDirectories: true)
                // Lo que dejó ahí un movimiento anterior que no terminó, antes de copiar (auditoría 7).
                StagedMove.removeLeftovers(in: destination, folders: topFolders, mine: earlier)
                var expected = 0, copied = 0, complete = true
                for folder in topFolders {
                    try Task.checkCancellation()
                    let from = source.appendingPathComponent(folder), to = staged.staging(folder)
                    guard manager.fileExists(atPath: from.path) else { continue }
                    try LibraryStore.coordinatedCopy(from: from, to: to)
                    // La cuenta sale de la misma lectura que la copia (auditoría 5): una nota que
                    // creas justo después no la hace fallar; la pasa la última pasada. La carpeta de
                    // trabajo es toda de esta corrida: lo que sobre se quita y la cuenta lo comprueba.
                    let pass = try FolderCatchUp.sync(from: from, to: to, since: started)
                    expected += pass.expected
                    copied += pass.present
                    complete = complete && pass.isComplete
                }
                return complete ? nil : (copied, expected)
            }
            // Ni de menos ni de más: cada cosa del origen está en la copia y la copia no tiene nada
            // que no esté en el origen.
            if let incomplete { throw LocationError.incomplete(copied: incomplete.copied, expected: incomplete.expected) }
            // El recorrido grande de lo que se escribe mientras usas la app, en segundo plano
            // (auditoría 5): antes iba en el hilo de la interfaz y la app se trababa. Lo que
            // escribas mientras recorro lo anota el diario y lo copio abajo.
            _ = journal.drain()
            var mine = try await OffMain.run(priority: .userInitiated) { () -> [String: Set<String>] in
                var mine: [String: Set<String>] = [:]
                for folder in catchUp {
                    try Task.checkCancellation()
                    let from = source.appendingPathComponent(folder), to = staged.staged(folder)
                    guard FileManager.default.fileExists(atPath: from.path) else { continue }
                    var copied = FolderCatchUp.snapshot(of: to)
                    try FolderCatchUp.sync(from: from, to: to, since: started, copied: &copied)
                    mine[folder] = copied
                }
                return mine
            }
            // Lo que escribiste durante el recorrido (pocos archivos), antes de ponerlas en su lugar;
            // lo que escribas mientras las pongo lo copio después, ya sin soltar el hilo.
            let written = journal.drain()
            for folder in catchUp {
                let from = source.appendingPathComponent(folder), to = staged.staged(folder)
                guard FileManager.default.fileExists(atPath: from.path) else { continue }
                try FolderCatchUp.copy(written, from: from, to: to, copied: &mine[folder, default: []])
            }
            // A su lugar, sin pisar lo que haya llegado mientras tanto. Fuera del hilo de la interfaz
            // (auditoría 8, M2): con iCloud, avisarle a cada proveedor puede tardar y la app se trababa.
            let placed: [String]
            do {
                placed = try await Task.detached(priority: .userInitiated) { try staged.place() }.value
            } catch StagedMove.Failure.occupied(let folder) {
                throw LocationError.occupied(folder)
            }
            // Cada carpeta que copié está en su lugar: si una carpeta de trabajo desapareció (la quitó
            // alguien más), no doy el movimiento por hecho ni borro tu copia de aquí.
            let missing = topFolders.filter {
                FileManager.default.fileExists(atPath: source.appendingPathComponent($0).path) && !placed.contains($0)
            }
            guard missing.isEmpty else {
                await Task.detached(priority: .userInitiated) { staged.takeBack(placed) }.value
                throw LocationError.incomplete(copied: placed.count, expected: placed.count + missing.count)
            }
            // Lo que guardaste mientras las ponía en su lugar (el hilo quedó libre) va ya a su lugar
            // nuevo, sin soltar el hilo hasta el cambio: nada se queda en la copia vieja.
            let late = journal.drain()
            do {
                for folder in catchUp where placed.contains(String(folder.split(separator: "/")[0])) {
                    let from = source.appendingPathComponent(folder), to = destination.appendingPathComponent(folder)
                    guard FileManager.default.fileExists(atPath: from.path) else { continue }
                    try FolderCatchUp.copy(late, from: from, to: to, copied: &mine[folder, default: []])
                }
                flushWrites()
                guard !hasWaitingFiles else { throw LocationError.pendingChanges }
                try CabinetLocation.remember(destination)
            } catch {
                // Lo que puse en su lugar es de esta corrida: regresa a la de trabajo y se quita.
                await Task.detached(priority: .userInitiated) { staged.takeBack(placed) }.value
                throw error
            }
        } catch {
            await Task.detached(priority: .utility) { staged.discard() }.value
            throw error
        }
        staged.finish()
        open(cabinet: destination)
        if wasLocal {
            for folder in topFolders {
                do { try FileManager.default.removeItem(at: source.appendingPathComponent(folder)) } catch {
                    // Ya está en su lugar nuevo: lo viejo se queda y se dice, no se pierde nada.
                    Bitacora.archivos.error("No pude quitar \(folder, privacy: .public) de donde estaba: \(error.localizedDescription, privacy: .public)")
                }
            }
        }
    }

    /// Lo que se escribe mientras se usa la app (registros, sesiones, notas): al mover, se
    /// vuelve a pasar a la copia justo antes del cambio.
    static let catchUpFolders = [CabinetLocation.libraryFolder + "/.lectora", CabinetLocation.notesFolder]
    /// Margen para la hora de modificación de los archivos (el disco la redondea).
    static let catchUpMargin: TimeInterval = 2

    /// Usa la biblioteca que ya está en esa carpeta (p. ej. la que creó tu Mac).
    func use(cabinet destination: URL) throws {
        try ensureIdle()
        try protectUnsaved()
        guard !waitingForCloud else { throw LocationError.downloadingLibrary }
        CabinetLocation.startAccessing(destination)
        try CabinetLocation.remember(destination)
        open(cabinet: destination)
    }

    /// Vuelve a la carpeta del dispositivo (no copia nada).
    func useLocalCabinet() throws {
        try ensureIdle()
        try protectUnsaved()
        guard !waitingForCloud else { throw LocationError.downloadingLibrary }
        CabinetLocation.forget()
        UserDefaults.standard.set(true, forKey: CabinetLocation.cloudDeclinedKey)
        open(cabinet: CabinetLocation.local)
    }

    /// Vuelve a iCloud (TG1): quita el «no» de antes y hace lo que hace la app al abrir (IC1).
    func useAppCloud() async throws {
        try ensureIdle()
        try protectUnsaved()
        guard !waitingForCloud else { throw LocationError.downloadingLibrary }
        UserDefaults.standard.removeObject(forKey: CabinetLocation.cloudDeclinedKey)
        if !isLocal {
            CabinetLocation.forget()
            open(cabinet: CabinetLocation.local)
        }
        await joinAppCloud()
    }

    private func open(cabinet: URL) {
        // Lo que esperaba su turno es del Gabinete de antes: se escribe allá antes de cambiar.
        flushWrites()
        waitingKeys = [:]
        root = CabinetLocation.library(in: cabinet)
        Self.makeFolder(CabinetLocation.notes(in: cabinet))
        log = ChangeLog(directory: root.appendingPathComponent(".lectora/registro", isDirectory: true), deviceID: AnnotationStore.deviceID,
                        cacheDirectory: CabinetLocation.logCopy(for: root))
        // Otra biblioteca: lo de la anterior no se queda aunque la nueva esté vacía.
        state = LibraryState()
        books = []
        reviews = [:]
        // Una búsqueda en lote que seguía corriendo escribiría en este Gabinete lo del anterior
        // (auditoría 9, M3): se detiene, y lo que vuelva de internet ya no se guarda (`identify`).
        haltBatch()
        pendingLookup = []
        filled = [:]
        declined = [:]
        loadingReviewBatch = true
        lastReviewBatch = nil
        loadingReviewBatch = false
        rules = MetadataRules()
        shelves = []
        notDuplicates = []
        // Lo pendiente de este Gabinete (no el de la anterior) vuelve y se reintenta.
        pendingWrites = PendingWrites.forCabinet(cabinet)
        pendingCache = nil
        listedLogs.removeAll()
        warnedPartial = false
        retryTask?.cancel()
        retryTask = nil
        // Lo que esperaba a iCloud era de la anterior (auditoría 4): no se queda esperando aquí.
        rereadTask?.cancel()
        rereadTask = nil
        repairTask?.cancel()
        waitingForCloud = false
        cloudGaveUp = false
        startFromThisDevice()
        refreshFromCloud()
    }

    /// Trae lo que cambió en otros dispositivos: pide a iCloud los registros,
    /// portadas y metadatos que falten y vuelve a leer el catálogo.
    func refreshFromCloud() {
        retryWaitingFiles()
        // Sin libros todavía, iCloud aún no dice cuáles hay: «Bajando tu biblioteca», nunca una
        // pantalla vacía (en el iPhone no salía nada unos segundos, 3 dic 2026). La lectura lo corrige.
        let listsCloud = !isLocal && books.isEmpty
        if listsCloud { waitingForCloud = true }
        let folder = root, log = log
        // Lo que guardes mientras se lee no se pierde: se aplica encima de la lectura.
        let token = writesDuringRead.begin()
        // Lo que ya está en este aparato se enseña enseguida: antes esperaba hasta 30 s la lista de
        // iCloud y la biblioteca salía vacía al abrir (3 dic 2026).
        let quick = listsCloud ? writesDuringRead.begin() : nil
        Task.detached(priority: .utility) { [weak self] in
            if let quick {
                if let here = try? log.readAll(), !here.changes.isEmpty {
                    await self?.reload(with: here, token: quick, ifStillAt: folder)
                } else {
                    await MainActor.run { [weak self] in _ = self?.writesDuringRead.end(quick) }
                }
            }
            CloudFiles.requestSmallFiles(in: folder)
            // Sin libros, la carpeta puede verse vacía aunque iCloud tenga tus registros: se le pregunta a él.
            let stillEmpty = await MainActor.run { [weak self] in self?.books.isEmpty ?? false }
            let listed = listsCloud && stillEmpty ? await CloudListing.pendingLogs(in: folder.appendingPathComponent(".lectora/registro")) : []
            listed.forEach(CloudFile.requestDownload)
            try? await Task.sleep(for: CloudFiles.settle)
            // El registro se lee fuera del hilo de la interfaz: con años de lectura pesa (RB, A7).
            let result = try? log.readAll()
            await self?.expectLogs(listed, for: folder)
            await self?.reload(with: result, token: token, ifStillAt: folder)
        }
    }

    private func reload(with result: ChangeLog.ReadResult?, token: UUID, ifStillAt folder: URL) {
        let written = writesDuringRead.end(token)
        guard root == folder else { return }
        apply(result.map { $0.changes + written }, notDownloaded: result?.notDownloaded ?? [], incomplete: result?.isComplete == false)
    }

    /// Escribe en el registro y lo anota para las lecturas en curso (`refreshFromCloud`).
    private func appendToLog(_ changes: [Change]) throws {
        try log.append(changes)
        writesDuringRead.note(changes)
    }

    /// El archivo del libro, bajado de iCloud si hacía falta.
    func downloadedFile(for book: Book) async -> URL? {
        guard let url = fileURL(for: book) else { return nil }
        return await CloudFiles.ensureDownloaded(url) ? url : nil
    }

    /// RB-2: no se mueve encima de carpetas que ya existen ni dentro de sí mismo.
    nonisolated static func checkMove(from source: URL, to destination: URL) throws {
        switch FolderMove.problem(from: source, to: destination,
                                  folders: [CabinetLocation.libraryFolder, CabinetLocation.notesFolder]) {
        case .insideItself: throw LocationError.insideItself
        case .occupied(let folder): throw LocationError.occupied(folder)
        case nil: break
        }
    }

    /// Cuánto espera mover el Gabinete a que iCloud baje lo que falta.
    static let moveDownloadWait: Duration = .seconds(90)

    /// Pide bajar todo lo que sigue en iCloud y espera (hasta `moveDownloadWait`). Devuelve
    /// cuántos archivos siguen sin bajar.
    private static func downloadAll(in folders: [URL]) async -> Int {
        let pending = { await Task.detached(priority: .userInitiated) { folders.flatMap(CloudFile.waiting(in:)) }.value }
        var waiting = await pending()
        guard !waiting.isEmpty else { return 0 }
        waiting.forEach(CloudFile.requestDownload)
        let deadline = ContinuousClock.now + moveDownloadWait
        while !waiting.isEmpty, ContinuousClock.now < deadline {
            try? await Task.sleep(for: CloudFiles.settle)
            waiting = await pending()
        }
        return waiting.count
    }

    /// Las escrituras de los registros (`LineFile`) pasan por NSFileCoordinator (AU-3): agregar
    /// al final con `.forMerging` y compactar con `.forReplacing`, así iCloud no sube ni baja el
    /// archivo a media escritura. Se pone una vez al arrancar la app.
    nonisolated static func coordinateLineFiles() {
        LineFile.coordinator = { file, replacing, write in
            var coordinationError: NSError?
            var writeError: Error?
            NSFileCoordinator().coordinate(writingItemAt: file, options: replacing ? .forReplacing : .forMerging,
                                           error: &coordinationError) { url in
                do { try write(url) } catch { writeError = error }
            }
            if let error = coordinationError ?? writeError { throw error }
        }
    }

    /// Copia con NSFileCoordinator: iCloud sabe que se está escribiendo. Nunca
    /// reemplaza: si el destino ya existe, falla sin tocarlo.
    nonisolated static func coordinatedCopy(from source: URL, to destination: URL) throws {
        var coordinationError: NSError?
        var copyError: Error?
        NSFileCoordinator().coordinate(readingItemAt: source, options: [], writingItemAt: destination,
                                       options: [], error: &coordinationError) { from, to in
            do {
                try FileManager.default.copyItem(at: from, to: to)
            } catch {
                copyError = error
            }
        }
        if let error = coordinationError ?? copyError { throw error }
    }

    /// Al abrir: en iCloud, lo último que se leyó en este aparato, al instante; el registro de iCloud se
    /// lee después, fuera de la pantalla (`refreshFromCloud`). Leerlo aquí congelaba el arranque si
    /// iCloud lo estaba bajando: la app de la Mac no abría su ventana (revisión 4 dic 2026).
    /// En este aparato (no iCloud) también sale primero la copia guardada y el registro se lee aparte:
    /// leerlo aquí, antes del primer dibujo, retrasaba abrir la app con años de lectura (revisión de
    /// rendimiento, 7 dic 2026). Sin copia (la primera vez) se lee aquí, como antes.
    private func startFromThisDevice() {
        let cached = log.readCachedCopies()
        guard isLocal else {
            apply(cached.changes, notDownloaded: [])
            return
        }
        guard !cached.changes.isEmpty else { reload(); return }
        apply(cached.changes, notDownloaded: [])
        let folder = root, log = log
        let token = writesDuringRead.begin()
        Task.detached(priority: .userInitiated) { [weak self] in
            let result = try? log.readAll()
            await self?.reload(with: result, token: token, ifStillAt: folder)
        }
    }

    func reload() {
        let result = try? log.readAll()
        apply(result?.changes, notDownloaded: result?.notDownloaded ?? [], incomplete: result?.isComplete == false)
    }

    /// Algún registro sigue en iCloud sin bajar (también el tuyo, en el primer arranque): la
    /// biblioteca dice que está bajando en vez de «Todavía no hay libros» (auditoría 3).
    @Published private(set) var waitingForCloud = false
    /// Esperé a iCloud y no bajó todo (auditoría 4): ya no digo «Bajando tu biblioteca» para
    /// siempre; te enseño lo que llegó y puedes añadir libros. Vuelvo a leer al volver a la app.
    @Published private(set) var cloudGaveUp = false
    private var rereadTask: Task<Void, Never>?
    /// Ya te avisé en esta sesión de que iCloud no bajó todo.
    private var cloudGaveUpNoticed = false

    /// Un registro sin bajar no es un registro vacío (auditoría 3): se pide, se vuelve a leer en
    /// un momento y, mientras, no se quita nada de lo que ya tenías. Si después de esperar sigue
    /// sin bajar, dejo de esperar y te lo digo una vez (auditoría 4).
    private func waitForLogs(_ notDownloaded: [URL]) {
        #if DEBUG
        // Capturas: `-screenshot.cloud downloading|gaveUp` (auditoría 5).
        if let simulated = LaunchOptions.cloud {
            waitingForCloud = simulated == "downloading" || simulated == "gaveUp"
            cloudGaveUp = false
            // «gaveUp» pasa por el mismo camino que de verdad (auditoría 6): así se ve su aviso.
            // Después de leer los libros: con la lista aún vacía el aviso no salía (ronda 1 del Duo).
            if simulated == "gaveUp" { Task { @MainActor [weak self] in self?.giveUpOnCloud() } }
            return
        }
        #endif
        guard !notDownloaded.isEmpty else {
            waitingForCloud = false
            cloudGaveUp = false
            rereadTask?.cancel()
            rereadTask = nil
            return
        }
        notDownloaded.forEach(CloudFile.requestDownload)
        guard rereadTask == nil else { return }
        waitingForCloud = true
        cloudGaveUp = false
        let folder = root
        rereadTask = Task { [weak self] in
            for _ in 0..<CloudFiles.waitAttempts {
                try? await Task.sleep(for: CloudFiles.settle)
                guard !Task.isCancelled, let self, self.root == folder, self.waitingForCloud else { return }
                self.reload()
            }
            guard !Task.isCancelled, let self, self.root == folder else { return }
            self.rereadTask = nil
            self.giveUpOnCloud()
        }
    }

    /// Esperé lo que podía: lo que bajó ya se ve; lo demás llega cuando vuelvas a la app.
    private func giveUpOnCloud() {
        guard waitingForCloud else { return }
        waitingForCloud = false
        cloudGaveUp = true
        // Sin libros, el vacío ya lo dice con sus salidas (auditoría 5): el aviso lo tapaba y decía
        // «te enseño lo que ya llegó» sin que llegara nada.
        if !cloudGaveUpNoticed, !books.isEmpty {
            cloudGaveUpNoticed = true
            noticeTitle = Self.cloudGaveUpTitle
            notice = Self.cloudGaveUpNotice(books.count)
        }
    }

    static func cloudGaveUpNotice(_ count: Int) -> String {
        "Todavía no baja de iCloud todo el registro de tu biblioteca. Te enseño \(count == 1 ? "el libro que ya llegó" : "los \(count.counted("libro", "libros")) que ya llegaron") "
            + "y vuelvo a leerlo cuando regreses a la app, con conexión."
    }

    /// Registros que iCloud dijo que hay y aún no bajan (`CloudListing`): se sigue esperando por ellos
    /// aunque la carpeta todavía no muestre ni su marcador.
    private var warnedPartial = false
    private var listedLogs: Set<URL> = []

    fileprivate func expectLogs(_ logs: [URL], for folder: URL) {
        guard folder == root else { return }
        listedLogs.formUnion(logs)
    }

    private func apply(_ changes: [Change]?, notDownloaded: [URL] = [], incomplete: Bool = false) {
        listedLogs = listedLogs.filter { !CloudFiles.isDownloaded($0) }
        waitForLogs(notDownloaded + listedLogs.filter { listed in !notDownloaded.contains { $0.lastPathComponent.contains(listed.lastPathComponent) } })
        var fresh = LibraryState()
        // Con algún registro sin bajar, lo que llegó se suma a lo que ya tenías (auditoría 4): se
        // aplican los registros que sí bajaron, las reglas, los estantes y «Por revisar», y ningún
        // libro se quita solo porque falta un registro.
        if !notDownloaded.isEmpty { fresh = state }
        if incomplete || !listedLogs.isEmpty {
            fresh = state
            if notDownloaded.isEmpty && !warnedPartial {
                warnedPartial = true
                explain("Falta parte de la biblioteca", "Conservo lo que ya estaba en este dispositivo. Volveré a leer el registro al regresar a la app.")
            }
        } else { warnedPartial = false }
        // Sin lectura (el registro no se pudo leer) se parte de lo que ya tenías (auditoría 5): antes
        // se armaba desde cero con solo lo pendiente y los demás libros desaparecían.
        if let changes { fresh.apply(changes) } else { fresh = state }
        // Lo que espera a que tu registro baje también cuenta (auditoría 2).
        fresh.apply(pendingChanges)
        // Si el registro no se pudo leer (iCloud sin bajar, sin red), la biblioteca no se
        // vacía: se queda lo que había (RB-3).
        if fresh.allIDs(of: .book).isEmpty, !books.isEmpty { return }
        if let latest = fresh.latest { clock.receive(latest) }
        state = fresh
        books = fresh.books()
        rebuildMergedInto()
        // «Ordenar» ya corrige las rutas: no se cruzan dos correcciones a la vez (auditoría 4).
        if lock.current != .tidying { repairPathCase() }
        removeSourceMarks()
        // Estantes, reglas y «Por revisar» también pudieron cambiar en otro dispositivo.
        loadReviews()
        // B2: lo que cumplió 30 días en «Borrados recientemente» se vacía, solo con todo el registro
        // leído (un registro sin bajar podría traer que lo recuperaste en otro aparato).
        if notDownloaded.isEmpty, changes != nil {
            purgeExpiredDeletions()
            sweepBookPreferences()
        }
    }

    /// Una vez por arranque, con todo el registro leído: lo que este aparato recordaba de libros
    /// borrados para siempre (la vista del cómic, cómo se ve el PDF, lo que buscaste) se quita
    /// (AU-3). Solo los que tienen lápida en este Gabinete: los de otro Gabinete no se tocan.
    private func sweepBookPreferences() {
        guard !sweptBookPreferences else { return }
        sweptBookPreferences = true
        let state = state
        BookPreferences.sweep { state.isDeleted(.book, id: $0) }
    }

    func book(id: UUID) -> Book? { booksByID[id] }

    /// Rutas guardadas antes con otras mayúsculas que las del disco: se corrigen al abrir, no
    /// solo al editar u «Ordenar» (auditoría de medios). Solo mira los libros que «no están».
    /// Fuera del hilo de la interfaz, con un solo índice del disco, y se guardan todas juntas
    /// (auditoría 3: con 5,000 libros sin bajar congelaba el arranque 18 s y podía cerrar la app).
    func repairPathCase() {
        let folder = root
        let paths = Dictionary(books.compactMap { book in book.filePath.map { (book.id, $0) } }, uniquingKeysWith: { a, _ in a })
        repairTask?.cancel()
        repairTask = Task { [weak self] in
            let fixes = await Task.detached(priority: .utility) { FolderMove.repairedSpellings(of: paths, in: folder) }.value
            guard !Task.isCancelled, let self, self.root == folder, !fixes.isEmpty else { return }
            self.recordRepairs(fixes, from: paths)
        }
    }
    private var repairTask: Task<Void, Never>?

    /// Guarda de una vez las rutas corregidas; un libro que cambió mientras tanto no se toca.
    private func recordRepairs(_ fixes: [UUID: String], from paths: [UUID: String]) {
        var changes: [Change] = []
        for (id, real) in fixes {
            // Lo más reciente del registro, no la lista que se ve (puede esperar a armarse).
            guard var book = current(id), book.filePath == paths[id] else { continue }
            let before = book
            book.filePath = real
            changes += book.changes(from: before, clock: clock)
        }
        guard !changes.isEmpty else { return }
        // Si el registro no se deja escribir, la corrección espera guardada como cualquier cambio (P3).
        appendOrKeep(changes)
        state.apply(changes)
        books = state.books()
    }

    /// La firma de la página de descarga («Z-Library», «Downloaded from Z-Library https://…») se quita sola
    /// de los libros que ya tienes, no solo de los que llegan (Fer, 11 dic 2026). Se guardan todos juntos;
    /// un libro sin firma no se toca.
    func removeSourceMarks() {
        var changes: [Change] = []
        for book in books where MetadataCleaner.hasSourceMark(book) {
            guard let before = current(book.id) else { continue }
            var after = before
            after.title = MetadataCleaner.cleanTitle(before.title, language: before.language)
            if after.title.isEmpty { after.title = MetadataCleaner.untitled }
            after.summary = before.summary.flatMap(MetadataCleaner.cleanSummary)
            after.publisher = before.publisher.map(MetadataCleaner.withoutSourceMarks).flatMap { $0.isEmpty ? nil : $0 }
            after.tags = MetadataCleaner.cleanTags(before.tags)
            changes += after.changes(from: before, clock: clock)
        }
        guard !changes.isEmpty else { return }
        appendOrKeep(changes)
        state.apply(changes)
        books = state.books()
    }

    /// La misma corrección para un solo libro, ya (al deshacer un cambio de carpeta).
    func repairPathCase(of book: Book) {
        guard var book = current(book.id), let path = book.filePath,
              let real = FolderMove.repairedSpelling(of: path, in: root) else { return }
        book.filePath = real
        do { try record(book) } catch {
            Bitacora.archivos.error("No pude anotar la carpeta corregida de un libro: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func rebuildMergedInto() {
        var table: [UUID: [UUID]] = [:]
        for id in state.allIDs(of: .book) {
            if let target = state.fields(of: .book, id: id)?[Self.mergedIntoField]?.stringValue.flatMap(UUID.init(uuidString:)) {
                table[target, default: []].append(id)
            }
        }
        mergedInto = table
    }

    func fileURL(for book: Book) -> URL? {
        // Con `directoryHint` no se pregunta al disco si es carpeta: con mil libros eso trababa la estantería.
        book.filePath.map { url($0, folder: false) }
    }

    /// Las rutas de cada libro, armadas una vez: armar el estante las pedía todas (archivo, lectura, portada)
    /// y con 5000 libros eran ~250 ms del hilo principal cada vez (perfil del 10 dic 2026).
    private func url(_ relative: String, folder: Bool, file: String? = nil) -> URL {
        let key = file.map { "\(relative)/\($0)" } ?? relative
        if let known = pathCache[key] { return known }
        var made = root.appending(path: relative, directoryHint: folder ? .isDirectory : .notDirectory)
        if let file { made = made.appending(path: file, directoryHint: .notDirectory) }
        if pathCache.count > 40_000 { pathCache.removeAll(keepingCapacity: true) }
        pathCache[key] = made
        return made
    }

    /// El archivo que se abre al leer: el principal o, si Gabinete no lo abre, otro formato que sí.
    func readingURL(for book: Book) -> URL? {
        book.readingPath.map { url($0, folder: false) }
    }

    /// Su portada está en iCloud y todavía no baja a este aparato (PB1: aún no se acomoda en el estante).
    /// Tiene portada aquí o en camino desde iCloud: nunca se baja una de internet encima de la que viene.
    func hasCover(_ book: Book) -> Bool { coverURL(for: book) != nil || coverIsComing(for: book) }

    func coverIsComing(for book: Book) -> Bool {
        coverFile(for: book).map(CloudFile.isPlaceholder) ?? false
    }

    /// Dónde va la portada del libro, esté o no en este aparato.
    func coverFile(for book: Book) -> URL? {
        book.folderPath.map { url($0, folder: true, file: CalibreLayout.coverFileName) }
    }

    func coverURL(for book: Book) -> URL? {
        guard let folder = book.folderPath else { return nil }
        let url = root.appendingPathComponent(folder).appendingPathComponent(CalibreLayout.coverFileName)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    // Propiedades de las partes en LibraryStore+*.swift (las extensiones no guardan nada).

    /// Cuántas veces se escribió la portada de cada libro: la estantería relee el disco cuando cambia.
    /// Una portada que llega después (al completar datos) cae en la misma ruta y no se notaba (8 dic 2026).
    /// Publicado: elegir otra portada no cambia los datos del libro, y sin este aviso la ficha seguía con la
    /// de antes (10 dic 2026, Mac: la portada de internet elegida no aparecía).
    @Published var coverWrites: [UUID: Int] = [:]

    /// Cómo fue el último «Ordenar» (auditoría 4): vive aquí, no en Ajustes, así no se pierde si
    /// sales de Ajustes antes de que termine. Ajustes lo enseña al volver y lo quita al cerrarlo.
    @Published var tidyReport: TidyReport?

    /// Un libro guardó dónde vas; el estante cambia solo ese libro.
    let positionSaved = PassthroughSubject<UUID, Never>()

    // MARK: Archivos de .lectora (por revisar, reglas, estantes…) y su espera a iCloud

    private var reviewsURL: URL {
        root.appendingPathComponent(".lectora/por-revisar.json")
    }

    private var filledURL: URL {
        root.appendingPathComponent(".lectora/completados.json")
    }

    var rulesURL: URL {
        root.appendingPathComponent(".lectora/reglas.json")
    }

    var notDuplicatesURL: URL {
        root.appendingPathComponent(".lectora/no-duplicados.json")
    }

    var shelvesURL: URL {
        root.appendingPathComponent(".lectora/estantes.json")
    }

    private var pendingURL: URL {
        root.appendingPathComponent(".lectora/por-buscar.json")
    }

    /// Los registros de internet que deshiciste en cada libro: ya no se aplican solos.
    private var declinedURL: URL {
        root.appendingPathComponent(".lectora/rechazados.json")
    }

    func setReview(_ bookID: UUID, candidates: [MetadataCandidate]?) {
        reviews[bookID] = candidates
        persistReviews([bookID])
    }

    private func persistReviews(_ keys: [UUID]) {
        persist(reviews, keys: keys, to: reviewsURL,
                read: { try? JSONDecoder().decode([UUID: [MetadataCandidate]].self, from: $0) },
                write: { try? JSONEncoder().encode($0) },
                adopt: { [weak self] in self?.adopt(\.reviews, $0) })
    }

    func persistFilled(_ keys: [UUID]) {
        persist(filled, keys: keys, to: filledURL,
                read: { try? JSONDecoder().decode([UUID: FilledRecord].self, from: $0) },
                write: { try? JSONEncoder().encode($0) },
                adopt: { [weak self] in self?.adopt(\.filled, $0) })
    }

    func persistDeclined(_ keys: [UUID]) {
        persist(declined, keys: keys, to: declinedURL,
                read: { try? JSONDecoder().decode([UUID: Set<String>].self, from: $0) },
                write: { try? JSONEncoder().encode($0) },
                adopt: { [weak self] in self?.adopt(\.declined, $0) })
    }

    func setPending(_ bookID: UUID, _ pending: Bool) {
        guard pendingLookup.contains(bookID) != pending else { return }
        if pending { pendingLookup.insert(bookID) } else { pendingLookup.remove(bookID) }
        persistPending([bookID])
    }

    private func persistPending(_ keys: [UUID]) {
        let table = Dictionary(uniqueKeysWithValues: pendingLookup.map { ($0, true) })
        persist(table, keys: keys, to: pendingURL,
                read: { (try? JSONDecoder().decode(Set<UUID>.self, from: $0)).map { Dictionary(uniqueKeysWithValues: $0.map { ($0, true) }) } },
                write: { try? JSONEncoder().encode(Set($0.keys)) },
                adopt: { [weak self] in self?.adopt(\.pendingLookup, Set($0.keys)) })
    }

    /// RB-3: escribe solo las claves que cambiaron aquí, encima de lo que ya hay en el
    /// disco. Lo que otro dispositivo guardó mientras tanto (por iCloud) no se pisa. Si el
    /// archivo sigue en iCloud sin bajar o no se pudo leer, no se escribe (auditoría 1): el
    /// cambio se guarda en el dispositivo y se reintenta solo en cuanto baja, al volver a la
    /// app o al abrirla otra vez (auditoría 2).
    ///
    /// AU-2 (9 dic 2026): ya no en el hilo de la pantalla. La memoria ya tiene el cambio; el disco
    /// lo recibe en `sideWriter` tras una pausa corta, junto con los cambios de la misma ráfaga
    /// (las claves se acumulan por archivo). Al terminar, lo juntado con el disco (lo de otros
    /// aparatos) se adopta con `adopt`, salvo que haya llegado otro cambio de ese archivo: ese
    /// trae lo suyo y lo adopta al terminar.
    func persist<K: Codable & Hashable, V: Codable>(_ mine: [K: V], keys: some Sequence<K>, to url: URL,
                                                    read: @escaping (Data) -> [K: V]?, write: @escaping ([K: V]) -> Data?,
                                                    adopt: @escaping ([K: V]) -> Void) {
        let name = url.lastPathComponent
        var waiting = waitingKeys[name] ?? []
        waiting.formUnion(keys.map(AnyHashable.init))
        waitingKeys[name] = waiting
        let changed = waiting.compactMap { $0.base as? K }
        let generation = (writeGeneration[name] ?? 0) &+ 1
        writeGeneration[name] = generation
        let pendingWrites = pendingWrites, folder = root
        let failures = writeFailures
        sideWriter.schedule(name) { [weak self] in
            let result = SideFile.persist(mine, keys: changed, at: url, pending: pendingWrites, decode: read, encode: write)
            failures.record(name, backed: result.backed)
            Task { @MainActor [self] in
                self?.finishWrite(name, folder: folder, generation: generation, written: result.written,
                                  aside: result.aside, backed: result.backed, adopt: { adopt(result.table) })
            }
        }
    }

    /// Lo que vuelve del escritor, ya en el hilo de la pantalla.
    private func finishWrite(_ name: String, folder: URL, generation: Int, written: Bool, aside: URL?, backed: Bool, adopt: () -> Void) {
        // De otro Gabinete (lo cambiaste mientras se escribía): ya no es de aquí.
        guard folder == root else { return }
        if writeGeneration[name] == generation {
            if backed {
                waitingKeys[name] = nil
                notifiedFailures.remove(name)
            } else if notifiedFailures.insert(name).inserted {
                explain("Cambios sin guardar", "No pude guardar estos cambios ni su respaldo. Mantén la app abierta y revisa el espacio disponible mientras vuelvo a intentarlo.")
            }
            adopt()
        }
        if !written { keepRetrying() }
        // Estaba dañado: lo aparté como `.corrupt` y lo escribí de nuevo. Te lo digo una vez.
        if aside != nil, damagedNoticed.insert(name).inserted {
            noticeTitle = Self.damagedNoticeTitle
            notice = SideFile.damagedNotice(name)
        }
    }

    /// Pone lo que volvió del disco solo si es distinto: cada aviso de `@Published` rehace lo que
    /// lo escucha (los descartes de duplicados rehacen el estante).
    func adopt<T: Equatable>(_ path: ReferenceWritableKeyPath<LibraryStore, T>, _ value: T) {
        if self[keyPath: path] != value { self[keyPath: path] = value }
    }

    /// Escribe ya lo que esperaba su turno en `sideWriter` (al irse la app al fondo o cerrarse,
    /// antes de mover o cambiar de Gabinete).
    func flushWrites() {
        sideWriter.flush()
    }

    /// Cómo reintentar cada archivo de `.lectora/` (por su nombre).
    private var sideFileRetries: [String: () -> Void] {
        [reviewsURL.lastPathComponent: { [weak self] in self?.persistReviews([]) },
         filledURL.lastPathComponent: { [weak self] in self?.persistFilled([]) },
         declinedURL.lastPathComponent: { [weak self] in self?.persistDeclined([]) },
         pendingURL.lastPathComponent: { [weak self] in self?.persistPending([]) },
         rulesURL.lastPathComponent: { [weak self] in self?.persistRules([]) },
         shelvesURL.lastPathComponent: { [weak self] in self?.persistShelves([]) },
         notDuplicatesURL.lastPathComponent: { [weak self] in self?.persistNotDuplicates([]) },
         Self.pendingChangesName: { [weak self] in self?.writePendingChanges() }]
    }

    /// Vuelve a intentar lo que esperaba a iCloud (también lo de antes de cerrar la app).
    private func retryWaitingFiles() {
        let retries = sideFileRetries
        var names = Set(pendingWrites.names).union(writeFailures.names)
        if !unbacked.isEmpty { names.insert(Self.pendingChangesName) }
        for name in names { retries[name]?() }
    }

    /// Queda algo de la biblioteca esperando a iCloud (las sesiones esperan aparte).
    private var hasWaitingFiles: Bool {
        let retries = sideFileRetries
        return !unbacked.isEmpty || !writeFailures.names.isEmpty || pendingWrites.names.contains { retries[$0] != nil }
    }

    /// Mientras quede algo pendiente, reintenta cada poco (iCloud suele bajarlo en segundos).
    private func keepRetrying() {
        guard retryTask == nil else { return }
        let folder = root
        retryTask = Task { [weak self] in
            for _ in 0..<CloudFiles.waitAttempts {
                try? await Task.sleep(for: CloudFiles.settle)
                guard !Task.isCancelled, let self, self.root == folder, self.hasWaitingFiles else { break }
                self.retryWaitingFiles()
            }
            if !Task.isCancelled { self?.retryTask = nil }
        }
    }

    /// Lo del disco, salvo que aquí haya cambios que todavía no se pudieron escribir: esos mandan.
    private func settled(_ url: URL) -> Data? {
        // Un archivo de iCloud que aún no baja no se espera aquí: llega después y se vuelve a leer.
        guard waitingKeys[url.lastPathComponent] == nil else { return nil }
        guard !pendingWrites.has(url.lastPathComponent) else { return nil }
        guard CloudFiles.isDownloaded(url) else {
            try? FileManager.default.startDownloadingUbiquitousItem(at: url)
            return nil
        }
        return try? Data(contentsOf: url)
    }

    /// Lee un archivo de `.lectora/`. Si está dañado no detiene la carga: lo anoto en la
    /// bitácora y sigo con los demás (al guardar, se aparta como `.corrupt`).
    private func loaded<T: Decodable>(_ url: URL, as type: T.Type) -> T? {
        guard let data = settled(url) else { return nil }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            Bitacora.archivos.error("\(url.lastPathComponent, privacy: .public) no se entiende y lo salto: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    private func loadReviews() {
        retryWaitingFiles()
        if let saved = loaded(reviewsURL, as: [UUID: [MetadataCandidate]].self) {
            reviews = books.isEmpty ? saved : saved.filter { book(id: $0.key) != nil }
        }
        if let saved = loaded(pendingURL, as: Set<UUID>.self) {
            pendingLookup = books.isEmpty ? saved : saved.filter { book(id: $0) != nil }
        }
        if let saved = loaded(filledURL, as: [UUID: FilledRecord].self) {
            filled = books.isEmpty ? saved : saved.filter { book(id: $0.key) != nil }
        }
        if let saved = loaded(rulesURL, as: MetadataRules.self) {
            rules = saved
        }
        if let saved = loaded(shelvesURL, as: [SavedShelf].self) {
            shelves = Self.ordered(Self.shelfTable(saved))
        }
        if let saved = loaded(declinedURL, as: [UUID: Set<String>].self) {
            declined = saved
        }
        if let saved = loaded(notDuplicatesURL, as: Set<DuplicateFinder.Pair>.self) {
            notDuplicates = saved
        }
        loadReviewBatch()
    }

    // MARK: Interno

    /// En `pendientes/`: cambios del catálogo que esperan a que tu registro baje de iCloud.
    static let pendingChangesName = "registro.json"

    /// Lo que espera, en memoria y en el dispositivo a la vez (auditoría 3): cada guardado solo
    /// agrega sus renglones al archivo pendiente. Antes se leía, decodificaba y reescribía todo lo
    /// pendiente en cada página asentada (cada vez más lento mientras iCloud no bajaba).
    private var pendingChanges: [Change] {
        if let pendingCache { return pendingCache }
        let saved = pendingWrites.lines(Self.pendingChangesName, as: Change.self)
        pendingCache = saved
        return saved
    }
    /// nil: todavía no se lee del dispositivo (al abrir otro Gabinete se vuelve a leer).
    private var pendingCache: [Change]?
    private var unbacked: [Change] = []

    private func protectUnsaved() throws {
        if !unbacked.isEmpty { writePendingChanges() }
        flushWrites()
        guard unbacked.isEmpty, writeFailures.names.isEmpty else { throw LocationError.pendingChanges }
    }

    /// Agrega al registro. Si no se puede (tu registro sigue en iCloud sin bajar), los cambios
    /// esperan guardados en el dispositivo y se escriben en cuanto baja: nunca se pierden en
    /// silencio, aunque cierres la app (auditoría 2).
    func appendOrKeep(_ changes: [Change]) {
        writePendingChanges()
        guard !pendingChanges.isEmpty || (try? appendToLog(changes)) == nil else { return }
        pendingCache = pendingChanges + changes
        if !unbacked.isEmpty || !pendingWrites.appendLines(changes, Self.pendingChangesName) {
            if unbacked.isEmpty {
                explain("Cambios sin guardar", "No pude guardar los cambios aquí ni en tu Gabinete. Mantén la app abierta y revisa el espacio disponible mientras vuelvo a intentarlo.")
            }
            unbacked += changes
        }
        keepRetrying()
    }

    /// Escribe en el registro lo que esperaba.
    func writePendingChanges() {
        let waiting = pendingChanges
        guard !waiting.isEmpty else { return }
        do { try appendToLog(waiting) } catch {
            if !unbacked.isEmpty, pendingWrites.appendLines(unbacked, Self.pendingChangesName) {
                unbacked = []
            }
            return
        }
        unbacked = []
        pendingWrites.removeLines(Self.pendingChangesName)
        pendingCache = []
    }

    /// Agrega al registro ya, o falla: para lo que viene antes de tirar algo (la lápida al juntar).
    func recordNow(_ changes: [Change]) throws {
        try appendToLog(changes)
        state.apply(changes)
        if changes.contains(where: { $0.field == Self.mergedIntoField }) { rebuildMergedInto() }
    }

    func writeOPF(_ book: Book, hasCover: Bool) throws {
        guard let folder = book.folderPath else { return }
        let url = root.appendingPathComponent(folder).appendingPathComponent(CalibreLayout.opfFileName)
        try Data(CalibreOPF.write(book, hasCover: hasCover).utf8).write(to: url, options: .atomic)
    }

    func record(_ book: Book) throws {
        // Solo los campos que cambiaron: una copia vieja de otro dispositivo no pisa lo demás (RB-3).
        let changes = book.changes(from: current(book.id), clock: clock)
        guard !changes.isEmpty else { return }
        try appendToLog(changes)
        state.apply(changes)
        // En «Ordenar» y al traer de Calibre los libros se arman al final, no uno por uno (auditoría 3).
        // Lo que tú cambias mientras tanto sí se ve ya: no parece que no se guardó (auditoría 4).
        if !deferringBooks.isActive || !bulkWriting { books = state.books() }
    }

    /// Cuántos trabajos piden armar `books` al final (auditoría 4, M4): el primero que termina no
    /// los arma mientras otro sigue.
    private var deferringBooks = DeferCount()
    /// Lo escribe el trabajo largo mismo («Ordenar», traer de Calibre), no tú.
    private var bulkWriting = false
    /// El índice del disco del trabajo largo en curso («Ordenar», traer de Calibre): tus cambios
    /// pasan por él, así el trabajo sabe de las carpetas que crean (auditoría 5).
    var activeSpelling: SpellingIndex?

    func deferBooks() { deferringBooks.begin() }

    /// Termina uno; con el último, los libros se arman una vez.
    func resumeBooks() {
        if deferringBooks.end() { books = state.books() }
    }

    /// Lo que el trabajo largo escribe por su cuenta (sin armar los libros en cada uno).
    func bulk<T>(_ body: () throws -> T) rethrows -> T {
        bulkWriting = true
        defer { bulkWriting = false }
        return try body()
    }

    /// El libro tal como quedó en el registro (también mientras `books` espera a armarse).
    func current(_ id: UUID) -> Book? {
        guard deferringBooks.isActive else { return book(id: id) }
        guard !state.isDeleted(.book, id: id) else { return nil }
        return state.fields(of: .book, id: id).flatMap { Book(id: id, fields: $0) }
    }

    func removeIfEmpty(_ folder: URL) {
        let contents = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? ["?"]
        guard contents.filter({ $0 != ".DS_Store" }).isEmpty else { return }
        do { try FileManager.default.removeItem(at: folder) } catch {
            Bitacora.archivos.error("No pude quitar una carpeta vacía: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Crea una carpeta del Gabinete; si no se puede, lo dice en la bitácora en vez de callarlo (P3).
    static func makeFolder(_ destination: URL) {
        do { try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true) } catch {
            Bitacora.archivos.error("No pude crear \(destination.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }

    nonisolated static func sha256(of file: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - Trabajos para servicios externos (arquitectura D7)

extension LibraryStore {
    /// Lista compartida de trabajos: cada uno lo hace un solo dispositivo.
    nonisolated static let jobBoard = JobBoard()

    /// Anota un trabajo (si ya existía y está hecho, lo vuelve a abrir con los datos nuevos).
    func enqueueJob(kind: String, target: String, payload: JSONValue = .null, reopen: Bool = false) {
        let id = JobBoard.jobID(kind: kind, target: target)
        var changes = Self.jobBoard.enqueue(kind: kind, target: target, payload: payload, in: state, clock: clock)
        if changes.isEmpty, reopen, let job = JobBoard.job(id: id, in: state), job.done || job.payload != payload {
            changes = Self.jobBoard.reopen(id, payload: payload, clock: clock)
        }
        record(changes)
    }

    /// Toma los trabajos libres de estos tipos y devuelve los que ya le tocan a este dispositivo.
    func takeJobs(kinds: Set<String>) -> [Job] {
        let device = AnnotationStore.deviceID
        // Con un id nuevo, lo que este aparato tenía tomado con el de antes se suelta (auditoría 3).
        if let previous = AnnotationStore.previousDeviceID {
            record(Self.jobBoard.release(claimsOf: previous, in: state, clock: clock))
            AnnotationStore.forgetPreviousDeviceID()
        }
        for job in Self.jobBoard.claimable(in: state, device: device) where kinds.contains(job.kind) {
            record(Self.jobBoard.claim(job.id, device: device, clock: clock))
        }
        return Self.jobBoard.runnable(in: state, device: device).filter { kinds.contains($0.kind) }
    }

    func pendingJobs(kinds: Set<String>) -> [Job] {
        JobBoard.jobs(in: state).filter { !$0.done && kinds.contains($0.kind) }
    }

    /// Una edición puede reemplazar el contenido mientras el aparato espera la respuesta.
    /// Solo el envío que sigue vigente se confirma o entra en espera para reintentar.
    private func isCurrent(_ job: Job) -> Bool {
        guard let current = JobBoard.job(id: job.id, in: state) else { return false }
        return !current.done && current.payload == job.payload
    }

    func completeJob(_ job: Job) {
        guard isCurrent(job) else { return }
        record(Self.jobBoard.complete(job.id, device: AnnotationStore.deviceID, clock: clock))
    }

    func failJob(_ job: Job, error: Error) {
        guard isCurrent(job) else { return }
        record(Self.jobBoard.fail(job, device: AnnotationStore.deviceID, error: error.localizedDescription, clock: clock))
    }

    func record(_ changes: [Change]) {
        guard !changes.isEmpty else { return }
        appendOrKeep(changes)
        state.apply(changes)
        if changes.contains(where: { $0.field == Self.mergedIntoField }) { rebuildMergedInto() }
    }
}

/// El avance de la biblioteca (el lote de «Buscar datos» y los libros que se buscan), aparte de
/// `LibraryStore` (AU-2, 9 dic 2026), con lo que va de una importación: con `@Published` en la tienda, cada libro del lote avisaba
/// a todo lo que mira la biblioteca (la Mesa, la cuadrícula de cinco mil portadas). Con
/// `@Observable`, solo se redibuja la vista que lee `batch` o `identifying`.
@MainActor
@Observable
final class LibraryProgress {
    var batch: BatchLookup.Progress?
    var identifying: Set<UUID> = []
    /// Lo que va de una importación (`LibraryStore.progress`).
    var importing: (done: Int, total: Int)?
}
