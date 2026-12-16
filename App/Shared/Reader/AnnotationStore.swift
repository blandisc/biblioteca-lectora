import CryptoKit
import Foundation
import LectoraCore

/// Subrayados y notas en el registro de cambios de este dispositivo (LectoraCore). Viven dentro
/// del Gabinete (`Biblioteca/.lectora/subrayados`), un archivo por aparato como el registro de la
/// biblioteca: en iCloud viajan a tus otros aparatos. Hasta el 3 dic 2026 se quedaban en cada
/// aparato (Application Support) y lo que subrayabas en el iPhone no llegaba a la Mac.
@MainActor
final class AnnotationStore: ObservableObject {
    /// La de la app lee su archivo aparte: leerlo al arrancar tomaba ~0,8 s del hilo principal (perfil del
    /// 10 dic 2026), y casi siempre se cambia enseguida por el de la biblioteca (`use(library:)`).
    static let shared = AnnotationStore(readInBackground: true)

    /// Cambia con cada subrayado guardado o borrado, para refrescar el Cuaderno.
    @Published private(set) var revision = 0

    private var log: ChangeLog
    /// Identifica una apertura, incluso al volver a la misma carpeta después de visitar otra.
    private(set) var openingID = UUID()
    private(set) var preparing = false
    private let clock: HybridLogicalClock
    private var state = LibraryState()

    init(directory: URL = AnnotationStore.defaultDirectory, readInBackground: Bool = false) {
        let device = Self.deviceID
        log = ChangeLog(directory: directory, deviceID: device)
        clock = HybridLogicalClock(node: device)
        if readInBackground {
            let log = log
            Task.detached(priority: .userInitiated) { [weak self] in
                let result = try? log.readAll()
                await self?.adopt(log, result)
            }
            return
        }
        if let result = try? log.readAll() {
            state.apply(result.changes)
            if let latest = state.latest { clock.receive(latest) }
        }
    }

    /// La carpeta de subrayados dentro de una biblioteca.
    nonisolated static func directory(inLibrary root: URL) -> URL {
        root.appendingPathComponent(".lectora/subrayados", isDirectory: true)
    }

    /// Usa los subrayados de esta biblioteca. La primera vez trae los que este aparato guardaba
    /// por su cuenta (nunca pisa un archivo que ya esté ahí), así no se pierde ninguno.
    func use(library root: URL, legacyDirectory: URL = AnnotationStore.defaultDirectory) {
        let destination = Self.directory(inLibrary: root)
        guard destination.standardizedFileURL != log.directory.standardizedFileURL else { return }
        // El cambio de destino no puede esperar a que termine la lectura de iCloud.
        // Mientras se copia el registro anterior, una escritura podría ocupar su nombre.
        let destinationLog = ChangeLog(directory: destination, deviceID: Self.deviceID)
        log = destinationLog
        let opening = UUID()
        openingID = opening
        preparing = true
        state = LibraryState()
        stateStamp &+= 1
        revision += 1
        let local = legacyDirectory
        Task.detached(priority: .utility) { [weak self] in
            let manager = FileManager.default
            try? manager.createDirectory(at: destination, withIntermediateDirectories: true)
            let mine = (try? manager.contentsOfDirectory(at: local, includingPropertiesForKeys: nil)) ?? []
            for file in mine where file.pathExtension == "jsonl" {
                let target = destination.appendingPathComponent(file.lastPathComponent)
                if !manager.fileExists(atPath: target.path) { try? manager.copyItem(at: file, to: target) }
            }
            let result = try? destinationLog.readAll()
            await self?.finishOpening(opening, log: destinationLog, result: result)
        }
    }

    /// Vuelve a leer lo que llegó de tus otros aparatos.
    func refreshFromCloud() {
        let log = log
        Task.detached(priority: .utility) { [weak self] in
            CloudFiles.requestSmallFiles(in: log.directory)
            let result = try? log.readAll()
            await self?.adopt(log, result)
        }
    }

    private func finishOpening(_ opening: UUID, log: ChangeLog, result: ChangeLog.ReadResult?) {
        guard openingID == opening else { return }
        preparing = false
        adopt(log, result)
    }

    /// Una lectura tardía nunca elige la carpeta activa. El registro es acumulativo:
    /// los cambios locales más nuevos y las lápidas ganan incluso si la lectura fue parcial.
    func adopt(_ source: ChangeLog, _ result: ChangeLog.ReadResult?) {
        guard source.directory.standardizedFileURL == log.directory.standardizedFileURL,
              let result else { return }
        state.apply(result.changes)
        if let latest = state.latest { clock.receive(latest) }
        stateStamp &+= 1
        revision += 1
    }

    private struct OpeningError: LocalizedError {
        var errorDescription: String? { "Estoy abriendo los subrayados de esta biblioteca. Vuelve a intentarlo en un momento." }
    }

    func requireReady() throws {
        guard !preparing else {
            throw OpeningError()
        }
    }

    /// Libros que se juntaron en este, también en otro dispositivo (RB-3): sus subrayados
    /// son de este. Lo pone la biblioteca.
    var mergedIDs: (UUID) -> [UUID] = { _ in [] }

    func annotations(forBook bookID: UUID) -> [Annotation] {
        ([bookID] + mergedIDs(bookID)).flatMap { state.annotations(for: $0) }
    }

    /// Todos los subrayados, del más reciente al más antiguo.
    /// Se arma una vez por cambio: Buscar la pedía en cada letra y, con miles de subrayados, el teclado
    /// se trababa al empezar a escribir (Fer, 10 dic 2026).
    func allAnnotations() -> [Annotation] {
        if let cached = allCache, cached.revision == revision, cached.stamp == stateStamp { return cached.list }
        let list = Self.sortedAnnotations(state)
        allCache = (revision, stateStamp, list)
        return list
    }

    /// Arma la lista de `allAnnotations()` fuera del hilo de la pantalla (revisión del 10 dic 2026): con miles de
    /// subrayados, abrir Buscar ya no se detiene. Si algo cambió mientras, se descarta y se arma al pedirla.
    func warmAll() async {
        if let cached = allCache, cached.revision == revision, cached.stamp == stateStamp { return }
        let snapshot = state, stamp = (revision, stateStamp)
        let list = await Task.detached(priority: .userInitiated) { Self.sortedAnnotations(snapshot) }.value
        if stamp == (revision, stateStamp) { allCache = (stamp.0, stamp.1, list) }
    }

    nonisolated private static func sortedAnnotations(_ state: LibraryState) -> [Annotation] {
        state.ids(of: .annotation)
            .compactMap { id in state.fields(of: .annotation, id: id).flatMap { Annotation(id: id, fields: $0) } }
            .sorted { $0.createdAt > $1.createdAt }
    }

    private var allCache: (revision: Int, stamp: Int, list: [Annotation])?
    /// Cambia con cada `state` nuevo, también al leer el registro al arrancar (ahí `revision` no se mueve).
    private var stateStamp = 0

    /// Avisa de cada cambio (antes, después) a quien lo necesite: los conectores
    /// mandan a Readwise las notas editadas y los borrados.
    var onChange: ((_ before: Annotation?, _ after: Annotation?) -> Void)?

    /// Conserva el vínculo para «Deshacer» sin reactivar el subrayado ni tocar su nota.
    func recordReadwiseReference(id: UUID, remoteID: String) throws {
        try requireReady()
        let change = Annotation.readwiseReference(id: id, remoteID: remoteID, clock: clock)
        try log.append([change])
        state.apply(change)
        revision += 1
    }

    func isDeleted(id: UUID) -> Bool {
        state.isDeleted(.annotation, id: id)
    }

    func annotation(id: UUID) -> Annotation? {
        guard !isDeleted(id: id) else { return nil }
        return state.fields(of: .annotation, id: id).flatMap { Annotation(id: id, fields: $0) }
    }

    /// Guarda un subrayado nuevo o actualiza uno existente (mismo `id`).
    func save(_ annotation: Annotation) throws {
        try requireReady()
        let before = self.annotation(id: annotation.id)
        // Solo lo que cambió: cambiar el color aquí no pisa la nota que se escribió en otro dispositivo (RB-3).
        let previous = Dictionary((before?.changes(clock: clock) ?? []).map { ($0.field, $0.value) }, uniquingKeysWith: { a, _ in a })
        let changes = annotation.changes(clock: clock).filter { previous[$0.field] != $0.value }
        guard !changes.isEmpty else { return }
        try log.append(changes)
        state.apply(changes)
        revision += 1
        onChange?(before, annotation)
    }

    func delete(id: UUID) throws {
        try requireReady()
        let before = annotation(id: id)
        let change = Annotation.deletion(id: id, clock: clock)
        try log.append([change])
        state.apply(change)
        revision += 1
        onChange?(before, nil)
    }

    /// «Deshacer» tras quitar un subrayado (P1): la lápida se levanta con un cambio más nuevo, así
    /// vuelve el mismo subrayado (con su nota) en todos tus aparatos.
    func restore(_ annotation: Annotation) throws {
        try requireReady()
        let change = Change(hlc: clock.tick(), entity: .annotation, entityID: annotation.id,
                            field: Change.deletedField, value: .bool(false))
        try log.append([change])
        state.apply(change)
        revision += 1
        onChange?(nil, self.annotation(id: annotation.id) ?? annotation)
    }

    nonisolated static var defaultDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Registro", isDirectory: true)
    }

    /// Identificador estable de este dispositivo para su archivo de registro. Va con la huella
    /// del aparato (`DeviceFingerprint`): un respaldo restaurado en otro iPhone, o la Mac nueva
    /// del Asistente de Migración, toman uno nuevo en vez de escribir en el registro del otro (M7).
    nonisolated static let deviceID: String = {
        let defaults = UserDefaults.standard
        let (idKey, fingerprintKey) = ("registro.deviceID", "registro.deviceFingerprint")
        let stored = DeviceIdentity.Stored(id: defaults.string(forKey: idKey), fingerprint: defaults.string(forKey: fingerprintKey))
        let resolved = DeviceIdentity.resolve(stored, fingerprint: DeviceFingerprint.current())
        if resolved != stored {
            defaults.set(resolved.id, forKey: idKey)
            defaults.set(resolved.fingerprint, forKey: fingerprintKey)
        }
        if let old = DeviceIdentity.replaced(stored, by: resolved) { defaults.set(old, forKey: previousIDKey) }
        return resolved.id ?? UUID().uuidString
    }()

    private nonisolated static let previousIDKey = "registro.previousDeviceID"

    /// El id que este aparato usaba antes de tomar uno nuevo, hasta que suelte lo que tenía
    /// tomado con él (auditoría 3). nil si no cambió.
    nonisolated static var previousDeviceID: String? {
        _ = deviceID
        return UserDefaults.standard.string(forKey: previousIDKey)
    }

    nonisolated static func forgetPreviousDeviceID() {
        UserDefaults.standard.removeObject(forKey: previousIDKey)
    }

    /// ID de libro provisional, derivado del nombre del archivo. Con el catálogo
    /// (S3/S4) cada libro tendrá su propio ID en LectoraCore.
    nonisolated static func bookID(for file: URL) -> UUID {
        let digest = Array(SHA256.hash(data: Data(file.lastPathComponent.utf8)))
        return UUID(uuid: (digest[0], digest[1], digest[2], digest[3], digest[4], digest[5], digest[6], digest[7],
                           digest[8], digest[9], digest[10], digest[11], digest[12], digest[13], digest[14], digest[15]))
    }
}
