import Combine
import CryptoKit
import Foundation
import Observation
import LectoraCore
import PDFKit
import UniformTypeIdentifiers

// Buscar datos y portadas en internet, uno por uno o en lote, y lo que se completó solo. Parte de `LibraryStore`: las propiedades viven en LibraryStore.swift.

extension LibraryStore {
    // MARK: Buscar en internet

    /// Búsqueda en Open Library (y en Google Books si diste una clave en Ajustes).
    private var service: MetadataService {
        MetadataService(googleKey: MetadataKeys.google)
    }

    /// Busca el libro en internet. Si es claramente el mismo libro, completa lo
    /// que falta (y la portada); si hay dudas, lo deja en «Por revisar». Sin
    /// internet no lo manda a revisar: queda pendiente y se vuelve a intentar.
    /// Con `askAlways` (desde la ficha) siempre deja los candidatos para elegir.
    @discardableResult
    func identify(_ bookID: UUID, askAlways: Bool = false) async -> MetadataService.Decision? {
        guard let book = book(id: bookID), !identifying.contains(bookID) else { return nil }
        // Desde «Elige los datos», con un trabajo de toda la biblioteca corriendo, no busco ni dejo
        // candidatos (se guardarían en la copia que se mueve): digo «ocupado» y la pantalla lo
        // vuelve a buscar sola al terminar (auditoría 7: «Espera un momento» nunca salía).
        if askAlways, lock.current != nil { return .busy }
        identifying.insert(bookID)
        defer { identifying.remove(bookID) }
        let cabinet = root

        let result = await service.lookup(book)
        // Mientras buscaba abriste otro Gabinete o el libro ya no está (auditoría 9, M3): no escribo
        // nada, ni «por revisar» ni «por buscar», en el Gabinete de ahora.
        guard stillHere(bookID, in: cabinet) else { return nil }
        // Empezó un trabajo mientras buscaba: tampoco dejo lo encontrado.
        if askAlways, lock.current != nil { return .busy }
        if result.decision == .unreachable {
            setPending(bookID, true)
            return .unreachable
        }
        // Un registro que ya deshiciste en este libro no se vuelve a poner solo: va a «Por revisar».
        if result.decision == .apply, !askAlways, let best = result.candidates.first,
           AutoFill.allowsAutoApply(best, declined: declined[bookID] ?? []) {
            var cover: Data?
            if !hasCover(book) { cover = await service.cover(for: best, language: book.language, title: book.title) }
            guard stillHere(bookID, in: cabinet) else { return nil }
            // Pudo cambiar mientras se buscaba (lo editaste): se completa lo más reciente.
            let current = self.book(id: bookID) ?? book
            var completed = rules.apply(to: MetadataMatcher.fillMissing(current, from: best))
            // Solo acentos (AG2): «Pedro Paramo» → «Pedro Páramo»; un título distinto no se toca.
            if best.title != current.title, LibraryQuery.fold(best.title) == LibraryQuery.fold(current.title) {
                completed.title = best.title
            }
            do {
                try update(completed, cover: cover)
                recordFilled(before: current, after: completed, from: best, addedCover: cover != nil)
            } catch LibraryError.busy {
                // Mientras muevo el Gabinete no se guarda (auditoría 5): la búsqueda no se pierde,
                // se queda pendiente y se repite cuando termine (`releaseLock`). Se dice «ocupado»,
                // no «sin conexión» (auditoría 6).
                setPending(bookID, true)
                return .busy
            } catch {
                // No se pudo guardar: lo encontrado espera en «Por revisar» en vez de perderse.
                setPending(bookID, false)
                setReview(bookID, candidates: result.candidates)
                return .review
            }
            setPending(bookID, false)
            setReview(bookID, candidates: nil)
        } else {
            setPending(bookID, false)
            setReview(bookID, candidates: result.candidates)
        }
        return result.decision
    }

    /// ¿Sigue abierto el mismo Gabinete y está el libro? Lo que vuelve de internet se guarda solo así.
    func stillHere(_ bookID: UUID, in cabinet: URL) -> Bool {
        root == cabinet && book(id: bookID) != nil
    }

    /// Espera a que termine la búsqueda que ya corre de ese libro (la vuelta de lo pendiente o el
    /// lote), sin empezar otra (auditoría 8, B2). Si quien espera se va, deja de esperar.
    func waitUntilSearched(_ bookID: UUID) async {
        // `identifying` vive en `activity` (`@Observable`, AU-2): se espera a cada cambio con
        // `withObservationTracking`, y cancelar suelta la espera como antes.
        while identifying.contains(bookID), !Task.isCancelled {
            let wake = OneWake()
            await withTaskCancellationHandler {
                await withCheckedContinuation { continuation in
                    wake.set(continuation)
                    withObservationTracking { _ = activity.identifying } onChange: { wake.resume() }
                    if Task.isCancelled { wake.resume() }
                }
            } onCancel: { wake.resume() }
        }
    }

    /// «Buscar con otros datos»: otro título, autor o ISBN. Los candidatos
    /// reemplazan a los de «Por revisar» de ese libro.
    @discardableResult
    func search(title: String, author: String?, isbn: String?, for bookID: UUID) async -> MetadataService.Decision? {
        guard let book = book(id: bookID), !identifying.contains(bookID) else { return nil }
        if lock.current != nil { return .busy }
        identifying.insert(bookID)
        defer { identifying.remove(bookID) }
        let cabinet = root
        let result = await service.search(title: title, author: author, isbn: isbn, for: book)
        // Lo mismo que `identify` (auditoría 9, M3): otro Gabinete o el libro ya no está, no escribo.
        guard stillHere(bookID, in: cabinet) else { return nil }
        if lock.current != nil { return .busy }
        if result.decision != .unreachable { setReview(bookID, candidates: result.candidates) }
        return result.decision
    }

    /// Completa un candidato con su sinopsis (para la vista previa).
    func details(for candidate: MetadataCandidate, bookID: UUID) async -> MetadataCandidate {
        guard let book = book(id: bookID) else { return candidate }
        let cabinet = root
        let detailed = await service.withSummary(candidate, for: book)
        if stillHere(bookID, in: cabinet), detailed.summary != candidate.summary, var list = reviews[bookID],
           let index = list.firstIndex(where: { $0.id == candidate.id }) {
            list[index] = detailed
            setReview(bookID, candidates: list)
        }
        return detailed
    }

    /// Qué portada usar al aplicar un candidato.
    enum CoverPick: Hashable {
        /// La que tiene el libro.
        case keep
        /// La mejor que encuentre Lectora.
        case automatic
        /// La que elegiste en la cuadrícula.
        case url(URL)
    }

    /// Elegiste un candidato: sus datos (y la portada que elijas) reemplazan a los del libro.
    func apply(_ candidate: MetadataCandidate, to bookID: UUID, cover pick: CoverPick = .automatic,
               keeping: Set<MetadataMatcher.Field> = []) async throws {
        guard let book = book(id: bookID) else { throw LibraryError.bookNotFound }
        let cabinet = root
        let detailed = await service.withSummary(candidate, for: book)
        let cover: Data?
        switch pick {
        case .keep: cover = nil
        case .automatic: cover = await service.cover(for: detailed, language: book.language)
        case .url(let url): cover = await service.coverData(at: url)
        }
        guard stillHere(bookID, in: cabinet) else { throw LibraryError.bookNotFound }
        let current = self.book(id: bookID) ?? book
        try update(rules.apply(to: MetadataMatcher.replace(current, with: detailed, keeping: keeping)), cover: cover)
        setReview(bookID, candidates: nil)
        forgetFilled(bookID)
        // Lo elegiste tú: los registros que habías rechazado ya no cuentan.
        if declined[bookID] != nil {
            declined[bookID] = nil
            persistDeclined([bookID])
        }
    }

    // MARK: Portadas para elegir

    /// Portadas de internet para un candidato (las de sus ediciones primero).
    /// Baja las portadas de la vista previa a la vez y las guarda: se dibujan sin bajarlas otra vez y se sabe
    /// su tamaño para decirlo («Google · grande»).
    func rememberCovers(_ urls: [URL]) async {
        let service = service
        await withTaskGroup(of: Void.self) { group in
            for url in urls where CoverImaging.remembered(url) == nil {
                group.addTask { if let data = await service.coverData(at: url) { CoverImaging.remember(data, for: url) } }
            }
        }
    }

    func coverOptions(for candidate: MetadataCandidate, bookID: UUID) async -> [URL] {
        let book = book(id: bookID)
        return await service.coverOptions(for: candidate, language: book?.language, title: candidate.title, limit: 8)
    }

    /// Portadas de internet para un libro: las de su obra si ya se conoce
    /// (openlibrary: en el catálogo), si no, las de lo que encuentre la búsqueda.
    /// Las que van bajando llegan a `found`, en su orden, sin esperar a las demás (auditoría 9, B2).
    func coverOptions(for bookID: UUID, found: ([URL]) -> Void) async {
        guard let book = book(id: bookID) else { return }
        var candidates: [MetadataCandidate] = []
        if let work = book.identifiers["openlibrary"] {
            candidates = [MetadataCandidate(id: "ol:/works/\(work)", source: .openLibrary, title: book.title,
                                            workKey: "/works/\(work)")]
        } else {
            candidates = Array(await service.lookup(book).candidates.prefix(Theme.Lists.coverSources))
        }
        var urls: [URL] = []
        for candidate in candidates {
            urls += await service.coverOptions(for: candidate, language: book.language, title: book.title, limit: 8)
        }
        // Sin repetir (auditoría 8): por dirección y, ya bajadas, por sus bytes; ni la que ya tiene.
        // El tope de 12 va después de quitar las repetidas (auditoría 9, B2), así que bajo más.
        let wanted = Array(CoverDedupe.distinct(urls).prefix(Theme.Lists.coverDownloads))
        let current = coverURL(for: book).flatMap { try? Data(contentsOf: $0) }
        var collector = CoverDedupe.Collector(limit: Theme.Lists.coverOptions, current: current)
        let service = service
        await withTaskGroup(of: (Int, Data?).self) { group in
            for (rank, url) in wanted.enumerated() {
                group.addTask { (rank, await service.coverData(at: url).flatMap { CoverImaging.jpeg(from: $0) }) }
            }
            // Cada una que baja se enseña ya, sin esperar a las demás, y se guarda para no bajarla
            // otra vez al dibujarla ni al elegirla.
            for await (rank, data) in group {
                let url = wanted[rank]
                if collector.accept(url, data, rank: rank), let data {
                    CoverImaging.remember(data, for: url)
                    found(collector.accepted.map(\.url))
                }
                if collector.isFull {
                    group.cancelAll()
                    break
                }
            }
        }
    }

    /// Cambia la portada por la elegida en la cuadrícula.
    func setCover(_ url: URL, for bookID: UUID) async throws {
        // La que ya bajó la cuadrícula no se baja otra vez.
        let remembered = CoverImaging.remembered(url)
        let cabinet = root
        guard let data = remembered != nil ? remembered : await service.coverData(at: url) else { throw LibraryError.coverUnavailable }
        guard stillHere(bookID, in: cabinet), let book = book(id: bookID) else { throw LibraryError.bookNotFound }
        try update(book, cover: data)
    }

    // MARK: Lo que se completó solo

    private func recordFilled(before: Book, after: Book, from candidate: MetadataCandidate, addedCover: Bool) {
        var changes = FilledField.allCases.compactMap { field -> FilledChange? in
            guard field != .cover else { return nil }
            let old = field.value(in: before), new = field.value(in: after)
            return old == new ? nil : FilledChange(field: field, old: old, new: new)
        }
        if addedCover { changes.append(FilledChange(field: .cover, old: nil, new: "Nueva")) }
        guard !changes.isEmpty else { return }
        filled[before.id] = FilledRecord(date: Date(), changes: changes,
                                         identifiers: AutoFill.identifierChanges(from: before, to: after),
                                         record: AutoFill.recordKeys(candidate),
                                         coverHash: addedCover ? coverURL(for: after).flatMap { try? Self.sha256(of: $0) } : nil)
        persistFilled([before.id])
    }

    /// Deshace un dato que se completó solo. Si lo cambiaste después, se respeta lo tuyo. El
    /// registro de internet también se quita y se recuerda: no vuelve a ponerse solo (auditoría 1).
    func undoFilled(_ field: FilledField, for bookID: UUID) throws {
        guard var record = filled[bookID], let change = record.changes.first(where: { $0.field == field }),
              var book = book(id: bookID) else { return }
        // Antes de quitar la portada (auditoría 6, B4): se borraba y luego `update` fallaba por ocupado.
        try ensureCanEdit()
        AutoFill.undo(record.identifiers ?? [], in: &book)
        if field == .cover {
            // Solo la portada que puse yo: si la cambiaste después, la tuya se queda.
            if let url = coverURL(for: book), Self.isStillFilledCover(url, record: record) {
                try FileManager.default.removeItem(at: url)
                CoverImaging.forget(url)
                incompleteCache = nil
            }
        } else if field.value(in: book) == change.new {
            field.restore(change.old, in: &book)
        }
        try update(book)
        if let keys = record.record, !keys.isEmpty {
            declined[bookID, default: []].formUnion(keys)
            persistDeclined([bookID])
        }
        record.changes.removeAll { $0.field == field }
        filled[bookID] = record.changes.isEmpty ? nil : record
        persistFilled([bookID])
    }

    /// Deshace todo lo completado de un libro; si un dato falla, sigue con los demás y avisa al final.
    /// ¿La portada sigue siendo la que se completó sola? Por su huella; en lo guardado antes
    /// (sin huella), si no se cambió después de completarla.
    private static func isStillFilledCover(_ url: URL, record: FilledRecord) -> Bool {
        if let expected = record.coverHash { return (try? sha256(of: url)) == expected }
        let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        return modified.map { $0 <= record.date.addingTimeInterval(filledCoverSlack) } ?? true
    }

    /// Lo que tarda en escribirse la portada después de anotarla (para lo guardado sin huella).
    private static let filledCoverSlack: TimeInterval = 60

    func undoAllFilled(for bookID: UUID) throws {
        var firstError: Error?
        for change in filled[bookID]?.changes ?? [] {
            do { try undoFilled(change.field, for: bookID) } catch { firstError = firstError ?? error }
        }
        if let firstError { throw firstError }
    }

    /// «Está bien»: se queda así y sale de la lista.
    func forgetFilled(_ bookID: UUID) {
        guard filled[bookID] != nil else { return }
        filled[bookID] = nil
        persistFilled([bookID])
    }

    func forgetAllFilled() {
        let keys = Array(filled.keys)
        filled = [:]
        persistFilled(keys)
    }

    /// «Dejar como está»: sale de la bandeja sin cambiar nada.
    func dismissReview(_ bookID: UUID) {
        setReview(bookID, candidates: nil)
    }

    // MARK: Por revisar en lote (UX-5)

    /// Lo que hace falta para deshacer un lote de «Por revisar».
    struct ReviewUndo: Codable {
        /// Las opciones que tenía cada libro en «Por revisar».
        let reviews: [UUID: [MetadataCandidate]]
        /// Lo que ya se había completado solo antes, para dejarlo como estaba.
        let filledBefore: [UUID: FilledRecord]
        /// Los que cambiaron en este lote: se deshacen dato por dato.
        let completed: [UUID]
        /// Lo que este lote anotó en «Lo que completé solo», libro por libro: deshacer solo
        /// quita eso (si después se completó otra cosa, esa no se toca).
        var recorded: [UUID: FilledRecord] = [:]
    }

    /// El último lote de «Por revisar» con su frase, para deshacerlo aunque hayas salido de la
    /// pantalla (P3: vivía en la pantalla y al volver ya no había «Deshacer»).
    struct ReviewBatchRecord: Codable {
        let text: String
        let undo: ReviewUndo
        /// Cuándo se hizo: pasado `reviewBatchExpiry` ya no se ofrece deshacerlo.
        var date = Date()
    }

    /// Hasta cuándo se ofrece deshacer un lote, aunque cierres la app: los mismos días que
    /// «Borrados recientemente».
    static func reviewBatchExpiry(_ batch: ReviewBatchRecord) -> Date {
        Calendar.current.date(byAdding: .day, value: RecentlyDeleted.keepDays, to: batch.date) ?? batch.date
    }

    /// Lo de este aparato para esta biblioteca (`Application Support/estado/<gabinete>/`): nunca
    /// dentro de la carpeta de iCloud, porque deshacer un lote es de quien lo hizo.
    var deviceState: PendingWrites {
        PendingWrites.forCabinet(root.deletingLastPathComponent(), base: FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("estado", isDirectory: true))
    }

    static let reviewBatchName = "ultimo-lote.json"

    /// Guarda el último lote (o lo quita si ya no hay): escritura atómica, un solo archivo pequeño.
    func saveReviewBatch() {
        if !deviceState.set(lastReviewBatch, Self.reviewBatchName) {
            Bitacora.archivos.error("No pude guardar el último lote de «Por revisar»")
        }
    }

    /// Lee el último lote al abrir; si caducó o no se entiende, ya no se ofrece.
    func loadReviewBatch(now: Date = Date()) {
        loadingReviewBatch = true
        defer { loadingReviewBatch = false }
        guard let batch = deviceState.value(Self.reviewBatchName, as: ReviewBatchRecord.self) else {
            lastReviewBatch = nil
            return
        }
        guard now < Self.reviewBatchExpiry(batch) else {
            lastReviewBatch = nil
            loadingReviewBatch = false
            saveReviewBatch()
            return
        }
        lastReviewBatch = batch
    }

    /// Un lote que no se pudo deshacer completo: qué libros quedaron como estaban.
    struct UndoFailed: LocalizedError {
        let titles: [String]
        var errorDescription: String? {
            "No pude deshacer \(titles.count.counted("libro", "libros")): \(titles.map { "«\($0.isolated)»" }.joined(separator: ", ")). "
                + "Los demás sí regresaron a «Por revisar»; vuelve a intentarlo con esos."
        }
    }

    /// «Completar los muy probables»: a cada libro se le llena lo que le falta con su mejor
    /// opción (y la portada si no tenía), como cuando se completa solo, y sale de «Por revisar».
    /// Lo que ya tenía no cambia; queda en «Lo que completé solo» para deshacerlo dato por dato.
    func completeSafeReviews(_ ids: [UUID]) async -> ReviewUndo {
        var saved: [UUID: [MetadataCandidate]] = [:], before: [UUID: FilledRecord] = [:], completed: [UUID] = []
        var recorded: [UUID: FilledRecord] = [:]
        for id in ids {
            // Lo que deshiciste de un lote anterior no se vuelve a poner en lote; eligiéndolo tú, sí.
            guard let candidates = reviews[id], MetadataMatcher.isSafeSuggestion(candidates),
                  let best = candidates.first, AutoFill.allowsAutoApply(best, declined: declined[id] ?? []),
                  let book = book(id: id) else { continue }
            var cover: Data?
            if !hasCover(book) { cover = await service.cover(for: best, language: book.language, title: book.title) }
            // Pudo cambiar mientras se bajaba la portada: se completa lo más reciente.
            let current = self.book(id: id) ?? book
            let filledIn = rules.apply(to: MetadataMatcher.fillMissing(current, from: best))
            saved[id] = candidates
            if let record = filled[id] { before[id] = record }
            if filledIn != current || cover != nil {
                do {
                    try update(filledIn, cover: cover)
                    recordFilled(before: current, after: filledIn, from: best, addedCover: cover != nil)
                    completed.append(id)
                    if let record = filled[id] { recorded[id] = record }
                } catch {
                    // No se guardó (p. ej. mientras muevo el Gabinete): se queda en «Por revisar» (auditoría 5).
                    saved[id] = nil
                    continue
                }
            }
            setReview(id, candidates: nil)
        }
        return ReviewUndo(reviews: saved, filledBefore: before, completed: completed, recorded: recorded)
    }

    /// «Mantener los datos» de varios: salen de «Por revisar» sin cambiar nada.
    func dismissReviews(_ ids: [UUID]) -> ReviewUndo {
        var saved: [UUID: [MetadataCandidate]] = [:]
        for id in ids {
            guard let candidates = reviews[id] else { continue }
            saved[id] = candidates
            setReview(id, candidates: nil)
        }
        return ReviewUndo(reviews: saved, filledBefore: [:], completed: [])
    }

    /// Deshace un lote: lo completado vuelve a como estaba (si lo cambiaste después, se respeta
    /// lo tuyo) y cada libro regresa a «Por revisar» con sus opciones.
    /// Un error en un libro no detiene a los demás (auditoría de medios): se sigue con todos y
    /// al final se dice cuáles no se pudieron. Solo se deshace lo que anotó este lote.
    func undo(_ batch: ReviewUndo) throws {
        var failed: [String] = []
        for id in batch.completed {
            // Lo que completó este lote, si sigue ahí: si después se completó otra vez, eso no se toca.
            let mine = batch.recorded[id]
            guard mine == nil || filled[id]?.date == mine?.date else { continue }
            let ours = mine.map { Set($0.changes.map(\.field)) }
            let fields = (filled[id]?.changes ?? []).map(\.field).filter { ours?.contains($0) ?? true }
            var undone = true
            for field in fields {
                do { try undoFilled(field, for: id) } catch { undone = false }
            }
            guard undone else {
                failed.append(book(id: id)?.title ?? MetadataCleaner.untitled)
                continue
            }
            if let record = batch.filledBefore[id] {
                filled[id] = record
                persistFilled([id])
            }
        }
        for (id, candidates) in batch.reviews where book(id: id) != nil {
            setReview(id, candidates: candidates)
        }
        if !failed.isEmpty { throw UndoFailed(titles: failed) }
        lastReviewBatch = nil
    }

    // MARK: Buscar datos en lote (CB-4)

    /// Los libros a los que les falta portada, sinopsis, ISBN, editorial o año.
    func incompleteBooks() -> [UUID] {
        if let incompleteCache { return incompleteCache }
        let ids = books.filter { BatchLookup.needsData($0, hasCover: hasCover($0)) }.map(\.id)
        incompleteCache = ids
        return ids
    }

    /// Busca datos para muchos libros, uno tras otro y con pausa para no saturar Open Library.
    /// Lo seguro se completa solo; lo dudoso va a «Por revisar». Sin internet, lo que falta
    /// queda pendiente y se reintenta solo. Una búsqueda en lote a la vez.
    func lookUpMany(_ ids: [UUID]) {
        guard batchTask == nil else { return }
        let ids = ids.filter { book(id: $0) != nil }
        guard !ids.isEmpty else { return }
        // Una sola fila de consultas (auditoría 8, M5): la vuelta de lo pendiente se detiene y
        // sigue al terminar el lote. Antes las dos preguntaban a la vez, a veces por el mismo libro.
        stopPendingLookups()
        batch = BatchLookup.Progress(total: ids.count)
        // Cada lote con su ficha: uno detenido que termina tarde no toca al siguiente (RB-5).
        let token = UUID()
        batchToken = token
        batchTask = Task { [weak self] in
            var unreachableInARow = 0
            for (index, id) in ids.enumerated() {
                guard let self, !Task.isCancelled, self.batchToken == token else { break }
                let decision = await self.identify(id)
                guard self.batchToken == token else { break }
                self.batch?.record(decision)
                // Un tropiezo de un servidor no detiene todo; tres seguidos es que no hay internet.
                unreachableInARow = decision == .unreachable ? unreachableInARow + 1 : 0
                if unreachableInARow >= BatchLookup.unreachableLimit {
                    let rest = ids.dropFirst(index + 1)
                    for other in rest { self.setPending(other, true) }
                    self.batch?.pending += rest.count
                    break
                }
                try? await Task.sleep(for: BatchLookup.pause)
            }
            guard let self, self.batchToken == token else { return }
            self.batchTask = nil
            self.batchToken = nil
            // Lo pendiente que esperaba al lote, ahora (si hay internet: si no, el lote ya lo dejó pendiente).
            if self.batch?.stopped != true, unreachableInARow < BatchLookup.unreachableLimit, self.lock.current == nil {
                await self.retryPendingLookups()
            }
        }
    }

    /// Detiene la búsqueda en lote (tu botón «Detener»); lo ya completado se queda. Lo que esperaba
    /// conexión no se queda sin buscar hasta volver a abrir la app (auditoría 9, B7): la vuelta de lo
    /// pendiente, que el lote había pausado, sigue en cuanto no hay otro trabajo (si lo hay, al
    /// terminar, `releaseLock`).
    func stopBatch() {
        haltBatch()
        if lock.current == nil, !pendingLookup.isEmpty {
            Task { [weak self] in await self?.retryPendingLookups() }
        }
    }

    /// Detiene el lote y la vuelta de lo pendiente, sin retomar nada: al mover el Gabinete o abrir otro.
    func haltBatch() {
        batchTask?.cancel()
        batchTask = nil
        batchToken = nil
        batch?.stopped = true
        stopPendingLookups()
    }

    /// Detiene la vuelta de lo pendiente (al mover el Gabinete o cambiar de biblioteca).
    private func stopPendingLookups() {
        lookupRetry?.cancel()
        lookupRetry = nil
        lookupRetryToken = nil
    }

    /// Quita el aviso del resultado.
    func clearBatch() {
        guard batchTask == nil else { return }
        batch = nil
    }

    /// Vuelve a buscar los libros que se quedaron sin buscar por falta de internet. Una vuelta a la
    /// vez (si ya hay una, espera a esa), con la misma pausa entre libros que la búsqueda en lote,
    /// y se puede detener (auditoría 7, M4).
    func retryPendingLookups() async {
        if let lookupRetry { return await lookupRetry.value }
        guard !pendingLookup.isEmpty, batchTask == nil else { return }
        let token = UUID()
        lookupRetryToken = token
        let task = Task { [weak self] in
            guard let ids = self?.pendingLookup.sorted(by: { $0.uuidString < $1.uuidString }) else { return }
            var asked = false
            for id in ids {
                guard let self, !Task.isCancelled, self.lookupRetryToken == token else { break }
                guard self.pendingLookup.contains(id), self.book(id: id) != nil else { continue }
                if asked {
                    try? await Task.sleep(for: BatchLookup.pause)
                    guard !Task.isCancelled, self.lookupRetryToken == token else { break }
                }
                asked = true
                let decision = await self.identify(id)
                if decision == .unreachable || decision == .busy { break }
            }
            if self?.lookupRetryToken == token {
                self?.lookupRetry = nil
                self?.lookupRetryToken = nil
            }
        }
        lookupRetry = task
        await task.value
    }
}

/// Despierta una sola vez a quien espera (el cambio o la cancelación, lo que llegue primero).
private final class OneWake: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Void, Never>?
    private var woken = false

    func set(_ continuation: CheckedContinuation<Void, Never>) {
        lock.lock()
        if woken { lock.unlock(); continuation.resume(); return }
        self.continuation = continuation
        lock.unlock()
    }

    func resume() {
        lock.lock()
        woken = true
        let waiting = continuation
        continuation = nil
        lock.unlock()
        waiting?.resume()
    }
}
