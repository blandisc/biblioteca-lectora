import Combine
import LectoraCore
import SwiftUI

/// Libro abierto en el lector.
struct OpenBook: Identifiable, Hashable, Codable {
    let url: URL
    var bookID: UUID?
    /// Pasaje donde abrir (un subrayado enlazado desde una nota) en vez de donde lo dejaste.
    var startCFI: String?
    /// Si se abrió desde la portada de la Mesa: el libro «sale» de esa portada.
    var fromCover = false
    var id: URL { url }
}

/// Estado compartido de la app, sobre la biblioteca real (`LibraryStore`).
@MainActor
final class AppModel: ObservableObject {
    let library: LibraryStore
    let daily = DailyExplore()
    let annotations: AnnotationStore
    let notes: NotesStore
    @Published var importing = false
    /// Pide ir a Buscar con «Internet» elegido (desde el menú o un botón): la raíz cambia de pestaña y lo apaga.
    @Published var findingBooks = false
    /// Dónde busca Buscar: en tu Gabinete o en internet (el selector de arriba, como en Música).
    @Published var searchScope: SearchScope = .library
    @Published var openBook: OpenBook? {
        // Al cerrar el libro se ponen al día las posiciones que esperaban (`refreshPosition`).
        didSet { if openBook == nil, oldValue != nil { flushPositions() } }
    }
    /// Las ventanas de libro que abriste en esta sesión (en la Mac): no se revisan como las que la
    /// Mac restaura al arrancar (auditoría 8, A1).
    var openedWindows: Set<OpenBook> = []
    /// Resumen de una importación con duplicados o errores.
    @Published var importReport: String?
    /// AL1: lo que acabas de añadir, si todo entró bien.
    @Published var arrival: Arrival?
    /// La tarjeta de llegada pide abrir una ficha o «Por revisar» en la Biblioteca.
    @Published var libraryRequest: LibraryRequest?
    /// «Volver a la bienvenida» desde una biblioteca que no bajó de iCloud (auditoría 4): la raíz la abre.
    @Published var welcomeRequested = false
    /// Ajustes abierto. Vive aquí y no en el engrane: en el Duo la cabecera se rehace sola (iCloud, el
    /// pliego) y con ella se perdía el «abierto», así que Ajustes se cerraba solo a los segundos.
    @Published var settingsShown = false
    /// Libro que suena en el mini reproductor. Por ahora solo la interfaz: el audio llega con el modo audiolibro.
    @Published var listening: ShelfBook?
    /// Una nota que pidieron abrir Siri o Spotlight (su archivo): la raíz va al Cuaderno y la abre.
    @Published var requestedNote: String?
    private var observations: [AnyCancellable] = []
    /// Spotlight se pone al día una vez por racha de cambios, no en cada uno.
    private var indexing: Task<Void, Never>?

    init(library: LibraryStore? = nil, annotations: AnnotationStore? = nil, notes: NotesStore? = nil) {
        self.library = library ?? .shared
        self.annotations = annotations ?? .shared
        self.notes = notes ?? .shared
        observations = [
            // La estantería se rehace solo con lo que la cambia (los libros, los duplicados que
            // descartaste), no con cada aviso de la biblioteca: «buscando datos», el avance de un lote
            // o una búsqueda pendiente rehacían mil libros (revisión de rendimiento, 7 dic 2026).
            self.library.$books.dropFirst().sink { [weak self] _ in self?.scheduleShelfRebuild() },
            // Una portada nueva en la misma ruta: el libro es el mismo, pero su portada no.
            self.library.$coverWrites.dropFirst().removeDuplicates().sink { [weak self] _ in self?.scheduleShelfRebuild(full: true) },
            self.library.$notDuplicates.dropFirst().sink { [weak self] _ in self?.scheduleShelfRebuild(full: true) },
            // Lo demás de la biblioteca (avisos, «buscando…») solo se vuelve a dibujar.
            self.library.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() },
            // «Bajando 2 libros…» en la Biblioteca: solo cuando cambia cuántas hay, no con cada punto de avance.
            OfferDownloads.shared.$active.dropFirst().sink { [weak self] _ in self?.objectWillChange.send() },
            self.library.positionSaved.sink { [weak self] id in self?.positionChanged(id) },
            // Un libro terminó de bajar o se quitó: cambian su nube y los filtros de descargados.
            NotificationCenter.default.publisher(for: DownloadCenter.changed)
                .sink { [weak self] _ in
                    // Lo del disco se vuelve a leer: el libro es el mismo, pero ya no está igual.
                    self?.factsKey = []
                    self?.scheduleShelfRebuild(full: true)
                },
            self.annotations.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() },
            self.notes.objectWillChange.sink { [weak self] _ in
                self?.objectWillChange.send()
                self?.scheduleSpotlight()
            },
            // Otro Gabinete (Ajustes › Gabinete): sus notas van con él.
            self.library.$root.dropFirst().sink { [weak self] root in
                self?.notes.use(cabinet: root.deletingLastPathComponent())
                self?.annotations.use(library: root)
                SessionStore.shared.use(root: root)
            },
        ]
        // Los subrayados de un libro que se juntó en otro (también en otro dispositivo) lo siguen.
        self.annotations.mergedIDs = { [weak library = self.library] id in library?.booksMerged(into: id) ?? [] }
        #if os(iOS)
        SpotlightIndex.register(self)
        #endif
        self.annotations.use(library: self.library.root)
        rebuildShelf()
        if Features.audiobook, LaunchOptions.listening { listening = currentBook }
    }

    /// Todos los libros, en el orden del catálogo.
    @Published private(set) var shelf: [ShelfBook] = [] {
        didSet {
            // Lo ordenado antes se queda a la vista mientras se ordena lo nuevo aparte (AU-2).
            previousSorted.merge(sortedShelves) { $1 }
            sortedShelves = [:]
            sortTasks.values.forEach { $0.cancel() }
            sortTasks = [:]
            authorShortcutsCache = nil; shelfVersion &+= 1
        }
    }
    /// Cambia con cada estante nuevo: comparar esto es gratis; comparar mil libros, no.
    private(set) var shelfVersion = 0
    private var shelfByID: [String: ShelfBook] = [:]
    /// Los más recientes primero (lo último que añadiste).
    private var recent: [ShelfBook] = []

    private var shelfRebuildPending = false
    /// Algo que no son los libros (los descartes, el disco) pidió rehacer el estante entero.
    private var shelfRebuildFull = false

    /// Muchos cambios seguidos (un lote, una página que se asienta) rehacen la estantería una sola vez.
    /// Si solo cambiaron unos libros (editar uno), se ponen al día esos (AU-2, `updateShelf`).
    private func scheduleShelfRebuild(full: Bool = false) {
        shelfRebuildFull = shelfRebuildFull || full
        guard !shelfRebuildPending else { return }
        shelfRebuildPending = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            shelfRebuildPending = false
            let full = shelfRebuildFull
            shelfRebuildFull = false
            if !full, case .some(let ids) = library.takeBookChanges() {
                updateShelf(ids)
            } else {
                rebuildShelf()
            }
        }
    }

    /// Pone al día solo los libros que cambiaron, en su lugar (`shelfIndex`), sin rehacer los demás.
    private func updateShelf(_ ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        Perf.begin("Poner al día el estante")
        defer { Perf.end("Poner al día el estante") }
        var updated = shelf
        for id in ids {
            guard let index = shelfIndex[id.uuidString], index < updated.count,
                  let book = library.book(id: id) else { return rebuildShelf() }
            var shelfBook = ShelfBook(book: book, library: library, facts: fileFacts[id] ?? .unknown)
            shelfBook.possibleDuplicate = duplicateIDs.contains(id)
            updated[index] = shelfBook
            shelfByID[shelfBook.id] = shelfBook
            pendingPositions.remove(id)
        }
        shelf = updated
        recent = LibrarySort.recent.sorted(shelf)
        recomputeDesk()
        scheduleSpotlight()
        refreshFileFacts()
        refreshDuplicates()
    }

    /// El estante filtrado y ordenado, guardado hasta que el estante cambie: la biblioteca lo pedía en
    /// cada dibujo y ordenar mil libros por título cuesta (revisión 4 dic 2026).
    /// AU-2: con cinco mil libros, ordenar de nuevo se hace aparte; mientras, se queda el orden de
    /// antes (`previousSorted`). Solo la primera vez, sin nada que enseñar, se ordena aquí.
    func shelf(sortedBy sort: LibrarySort, filter: LibraryFilter, genre: GenreChoice = .any) -> [ShelfBook] {
        let key = "\(sort)|\(filter)|\(genre)"
        if let kept = sortedShelves[key] { return kept }
        if let previous = previousSorted[key] {
            sortAside(sort, filter: filter, genre: genre, key: key)
            return previous
        }
        let sorted = sort.sorted(shelf.filter { filter.includes($0) && genre.includes($0) })
        sortedShelves[key] = sorted
        return sorted
    }
    private var sortedShelves: [String: [ShelfBook]] = [:]
    /// Lo último ordenado de cada clave, del estante anterior: lo que se ve mientras se ordena el nuevo.
    private var previousSorted: [String: [ShelfBook]] = [:]
    private var sortTasks: [String: Task<Void, Never>] = [:]

    /// Ordena fuera del hilo de la pantalla y, si el estante no cambió mientras, lo pone y redibuja.
    private func sortAside(_ sort: LibrarySort, filter: LibraryFilter, genre: GenreChoice, key: String) {
        guard sortTasks[key] == nil else { return }
        let books = shelf, version = shelfVersion
        sortTasks[key] = Task { [weak self] in
            let sorted = await OffMain.run(priority: .userInitiated) { sort.sorted(books.filter { filter.includes($0) && genre.includes($0) }) }
            guard let self, !Task.isCancelled, version == shelfVersion else { return }
            sortTasks[key] = nil
            sortedShelves[key] = sorted
            objectWillChange.send()
        }
    }

    /// En portadas, cada serie se ve como una sola pila con su número de libros, en el lugar de su
    /// libro más reciente según el orden elegido. Guardado como `shelf(sortedBy:filter:)`: la misma
    /// lista (sin copiarla) deja que la cuadrícula no se vuelva a dibujar si nada cambió.
    func coverItems(sortedBy sort: LibrarySort, filter: LibraryFilter, genre: GenreChoice = .any) -> [ShelfBook] {
        let key = "portadas|\(sort)|\(filter)|\(genre)"
        if let kept = sortedShelves[key] { return kept }
        let books = shelf(sortedBy: sort, filter: filter, genre: genre)
        // Lo de abajo aún se ordena aparte: se quedan las pilas de antes y no se guarda nada a medias.
        if sortedShelves["\(sort)|\(filter)|\(genre)"] == nil, let previous = previousSorted[key] { return previous }
        let groups = Dictionary(grouping: books.filter { $0.series != nil }) { SeriesRef($0)! }
        var seen = Set<SeriesRef>()
        let items: [ShelfBook] = books.compactMap { book in
            guard let ref = SeriesRef(book), let members = groups[ref], members.count > 1 else { return book }
            guard seen.insert(ref).inserted else { return nil }
            var stack = members.min { ($0.seriesIndex ?? 0) < ($1.seriesIndex ?? 0) } ?? book
            stack.seriesCount = members.count
            return stack
        }
        if sortedShelves["\(sort)|\(filter)"] != nil { sortedShelves[key] = items }
        return items
    }

    /// Libros cuya posición cambió y aún no se ven en el estante.
    private var pendingPositions: Set<UUID> = []
    private var positionTask: Task<Void, Never>?

    /// Pasar de página guarda la posición: mientras el libro está abierto no se toca el estante (lo
    /// que lo dibuja, la Mesa y la tabla de la Mac se rehacían con cada página); se pone al día al
    /// cerrar el libro o, en la Mac, cuando dejas de pasar páginas un momento.
    private func positionChanged(_ id: UUID) {
        pendingPositions.insert(id)
        guard openBook == nil else { return }
        positionTask?.cancel()
        positionTask = Task { [weak self] in
            try? await Task.sleep(for: Theme.Motion.macTableSettle)
            guard !Task.isCancelled else { return }
            self?.flushPositions()
        }
    }

    /// Rehace solo los libros que se leyeron, buscándolos por id (sin recorrer ni reordenar el estante).
    private func flushPositions() {
        positionTask?.cancel()
        let ids = pendingPositions
        pendingPositions = []
        guard !ids.isEmpty else { return }
        var updated = shelf
        for id in ids {
            guard let index = shelfIndex[id.uuidString], index < updated.count,
                  let book = library.book(id: id) else { continue }
            var shelfBook = ShelfBook(book: book, library: library, facts: fileFacts[id] ?? .unknown)
            shelfBook.possibleDuplicate = updated[index].possibleDuplicate
            updated[index] = shelfBook
            shelfByID[shelfBook.id] = shelfBook
        }
        shelf = updated
        recomputeDesk()
    }

    func rebuildShelf() {
        Perf.begin("Armar estante")
        defer { Perf.end("Armar estante") }
        pendingPositions = []
        // Todo se rehace: lo que esperaba por libro ya va incluido.
        _ = library.takeBookChanges()
        let duplicates = duplicateIDs
        shelf = library.books.map { book in
            var shelfBook = ShelfBook(book: book, library: library, facts: fileFacts[book.id] ?? .unknown)
            shelfBook.possibleDuplicate = duplicates.contains(book.id)
            return shelfBook
        }
        // Un id repetido no debe cerrar la app al abrirla: se queda el primero.
        shelfByID = Dictionary(shelf.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        shelfIndex = Dictionary(shelf.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
        recent = LibrarySort.recent.sorted(shelf)
        recomputeDesk()
        scheduleSpotlight()
        refreshFileFacts()
        refreshDuplicates()
    }

    /// Dónde está cada libro en `shelf`: poner al día uno no recorre los mil.
    private var shelfIndex: [String: Int] = [:]

    /// Los libros que parecen estar dos veces (`DuplicateFinder`), calculados fuera de la pantalla:
    /// al abrir la app se calculaban antes del primer dibujo.
    private var duplicateIDs: Set<UUID> = []
    private var duplicatesTask: Task<Void, Never>?
    private var duplicatesInput: (books: [Book], dismissed: Set<DuplicateFinder.Pair>)?

    private func refreshDuplicates() {
        let books = library.books, dismissed = library.notDuplicates
        if let input = duplicatesInput, input.books == books, input.dismissed == dismissed { return }
        duplicatesInput = (books, dismissed)
        duplicatesTask?.cancel()
        duplicatesTask = Task { [weak self] in
            // `OffMain`: al cancelar, se deja de buscar (con `Task.detached` seguía hasta el final, AU-2).
            let ids = await OffMain.run(priority: .utility) {
                Set(DuplicateFinder.groups(books, dismissed: dismissed).joined().map(\.id))
            }
            guard let self, !Task.isCancelled, ids != duplicateIDs else { return }
            duplicateIDs = ids
            rebuildShelf()
        }
    }

    /// Lo que se sabe del disco de cada libro (`FileFacts`), leído fuera del hilo de la pantalla.
    private var fileFacts: [UUID: FileFacts] = [:]
    private var factsTask: Task<Void, Never>?
    private var factsKey: [String] = []

    /// Relee el disco de todos los libros aparte y rehace la estantería solo si algo cambió.
    private func refreshFileFacts() {
        // Releer el disco de mil libros solo si cambió qué libros hay o dónde están: antes se releía con
        // cualquier cambio (una nota, un dato editado), miles de lecturas en iCloud (revisión 4 dic 2026).
        // Y si se escribió una portada nueva en la misma ruta (`coverWrites`): si no, se quedaba la tapa dibujada.
        let writes = library.coverWrites
        // Con lo que ya es texto en cada libro: pedir `URL.path` de 10 000 rutas tomaba ~140 ms (10 dic 2026).
        let key = [library.root.path] + library.books.map { "\($0.id)\($0.filePath ?? "")\(writes[$0.id] ?? 0)" }
        if key == factsKey, factsTask != nil { return }
        factsKey = key
        // La portada vive en la carpeta del archivo: con la ruta del archivo en la llave basta.
        let wanted = library.books.map { (id: $0.id, file: library.fileURL(for: $0), cover: library.coverFile(for: $0)) }
        let root = library.root
        factsTask?.cancel()
        factsTask = Task { [weak self] in
            // `OffMain` lleva la cancelación adentro: `factsTask?.cancel()` ya detiene la lectura del
            // disco (con `Task.detached`, `Task.isCancelled` de adentro nunca se prendía, AU-2).
            let fresh = await OffMain.run(priority: .utility) { () -> [UUID: FileFacts] in
                var facts: [UUID: FileFacts] = [:]
                let inCloud = CloudFiles.isInCloud(root)
                for book in wanted {
                    if Task.isCancelled { return facts }
                    facts[book.id] = FileFacts.read(file: book.file, cover: book.cover, inCloudFolder: inCloud)
                }
                return facts
            }
            guard let self, !Task.isCancelled, fresh != fileFacts else { return }
            fileFacts = fresh
            rebuildShelf()
        }
    }

    /// Tus libros y notas en la búsqueda del iPhone (Spotlight), al día con lo que hay.
    private func scheduleSpotlight() {
        #if os(iOS)
        indexing?.cancel()
        indexing = Task { [weak self] in
            try? await Task.sleep(for: Theme.Motion.spotlightSettle)
            guard !Task.isCancelled, let self else { return }
            SpotlightIndex.update(books: shelf, notes: notes.notes)
        }
        #endif
    }

    /// Abre una nota en el Cuaderno (Siri, Spotlight).
    func requestNote(_ fileName: String) {
        openBook = nil
        requestedNote = fileName
    }

    func shelfBook(id: String) -> ShelfBook? { shelfByID[id] }

    /// El libro de un enlace `[[Título]]`, sin distinguir mayúsculas ni acentos.
    func shelfBook(titled title: String) -> ShelfBook? {
        shelf.first { $0.title.compare(title, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }
    }

    /// El libro de la Mesa: el último que abriste o, si aún no lees ninguno, el último que añadiste.
    /// Se calcula al armar el estante, no cada vez que una pantalla lo pide (la Mesa lo pedía tres veces por dibujo).
    private(set) var currentBook: ShelfBook?

    /// Lo siguiente en la pila: los más recientes, sin el actual, en el orden que les diste
    /// arrastrando (`DeskOrder`: lo nuevo va primero).
    /// La Mesa es tu escritorio de los últimos días: lo que fijaste y, después, lo último que abriste
    /// (no lo último que añadiste: un libro que importas no se cuela si no lo abres).
    private(set) var desk: [ShelfBook] = []
    /// Buscar › «Abiertos hace poco»: lo último que abriste, con su avance.
    private(set) var recentlyOpened: [ShelfBook] = []

    /// Buscar › «Para empezar»: los autores con más de un libro, de más a menos.
    var authorShortcuts: [(name: String, count: Int)] {
        if let authorShortcutsCache { return authorShortcutsCache }
        var counts: [String: Int] = [:]
        for book in shelf where !book.author.isEmpty && book.author != ShelfBook.unknownAuthor { counts[book.author, default: 0] += 1 }
        let many: [(name: String, count: Int)] = counts.filter { $0.value > 1 }.map { (name: $0.key, count: $0.value) }
        let ranked = many.sorted { $0.count != $1.count ? $0.count > $1.count : $0.name < $1.name }
        let shortcuts = Array(ranked.prefix(Theme.Reader.authorShortcuts))
        authorShortcutsCache = shortcuts
        return shortcuts
    }
    private var authorShortcutsCache: [(name: String, count: Int)]?

    private func recomputeDesk() {
        let opened = shelf.filter { $0.lastReadAt != nil }.sorted { $0.lastReadAt! > $1.lastReadAt! }
        let current = opened.first ?? recent.first
        currentBook = current
        daily.prepare(shelf, version: shelfVersion, current: current?.coverImage, scope: library.root.path)
        recentlyOpened = Array(opened.prefix(Theme.Reader.recentBooks))
        let rest = opened.filter { $0.id != current?.id }
        let pinned = deskPinned.compactMap { shelfByID[$0] }.filter { $0.id != current?.id }
        let picked = DeskOrder.pick(opened: rest, pinned: pinned, id: \.id, limit: Theme.Lists.desk)
        desk = DeskOrder.arrange(picked, id: \.id, order: deskOrder)
    }

    /// Lo que fijaste en la Mesa (mantén apretada una portada): se queda aunque abras otros.
    @Published private(set) var deskPinned = UserDefaults.standard.stringArray(forKey: DeskKeys.pinned) ?? [] {
        didSet { UserDefaults.standard.set(deskPinned, forKey: DeskKeys.pinned); recomputeDesk() }
    }

    func isPinnedOnDesk(_ id: String) -> Bool { deskPinned.contains(id) }

    /// Fija o suelta un libro de la Mesa.
    func togglePinOnDesk(_ id: String) {
        if let index = deskPinned.firstIndex(of: id) { deskPinned.remove(at: index) } else { deskPinned.append(id) }
    }

    /// Cómo acomodaste «En la mesa», en este dispositivo.
    @Published private(set) var deskOrder = UserDefaults.standard.stringArray(forKey: DeskKeys.order) ?? [] {
        didSet { UserDefaults.standard.set(deskOrder, forKey: DeskKeys.order); recomputeDesk() }
    }

    /// Soltaste libros de la Mesa antes de otro (o al final, con `nil`).
    func moveOnDesk(_ ids: [String], before target: String?) {
        deskOrder = DeskOrder.move(desk.map(\.id), moving: ids, before: target)
    }

    func book(for shelfBook: ShelfBook) -> Book? {
        shelfBook.bookID.flatMap(library.book(id:))
    }

    /// Abre el libro si está en este dispositivo; si no, devuelve `false`.
    @discardableResult
    func open(_ book: ShelfBook, fromCover: Bool = false) -> Bool {
        guard let file = book.file else { return false }
        openBook = OpenBook(url: file, bookID: book.bookID, fromCover: fromCover)
        return true
    }

    /// «Ir al pasaje» de una nota: abre el libro en ese subrayado.
    func openPassage(annotationID: UUID) {
        guard let annotation = annotations.allAnnotations().first(where: { $0.id == annotationID }),
              let book = shelfBook(id: annotation.bookID.uuidString),
              let file = book.file
        else { return }
        openBook = OpenBook(url: file, bookID: book.bookID, startCFI: annotation.cfi)
    }

    func continueReading() {
        if let book = currentBook, open(book, fromCover: true) { return }
        addBooks()
    }

    /// Por qué no puedo añadir libros ahora (nil si puedo): mientras bajo tu biblioteca de iCloud,
    /// añadirlos los duplicaría (auditoría 5). Lo dicen el «+», la barra de la Mac y el menú.
    var addBooksBlocked: String? {
        library.waitingForCloud ? EmptyCopy.addWhileDownloading : nil
    }

    /// Por qué no puedo mover tu Gabinete ni cambiar de carpeta ahora (nil si puedo): mientras bajo
    /// tu biblioteca de iCloud (auditoría 8, A2). Lo dicen Ajustes y la biblioteca misma.
    var cabinetChangeBlocked: String? {
        library.waitingForCloud ? EmptyCopy.cabinetWhileDownloading : nil
    }

    /// El único camino para elegir libros que añadir (auditoría 5): el «+» de la Biblioteca, el de
    /// la Mac, Archivo › Añadir libros…, los vacíos y «Seguir leyendo» sin libro pasan por aquí.
    func addBooks() {
        // Nunca en silencio (auditoría 6): «Seguir leyendo» sin libro también llega aquí.
        if let reason = addBooksBlocked {
            library.explain(EmptyCopy.addWhileDownloadingTitle, reason)
            return
        }
        importing = true
    }

    /// «Buscar libros»: lo que hay en internet para agregar. Mientras bajo tu biblioteca de iCloud, no (como añadir).
    func findBooks() {
        if let reason = addBooksBlocked {
            library.explain(EmptyCopy.addWhileDownloadingTitle, reason)
            return
        }
        searchScope = .internet
        findingBooks = true
    }

    func finishImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            importReport = error.localizedDescription
        case .success(let urls):
            Task { await importBooks(urls) }
        }
    }

    /// Un libro que otra app abrió en Gabinete. AirDrop y Mail lo dejan en «Documents/Inbox»
    /// (que se ve en Archivos): ya copiado a la biblioteca, esa copia sobra.
    func importOpened(_ url: URL) async {
        report(await library.importOpened(url))
    }

    func importBooks(_ urls: [URL]) async {
        report(await library.importFiles(urls))
    }

    /// El resumen de una importación: duplicados, lo que no entró y lo que dejaste de añadir.
    private func report(_ results: [Result<LibraryStore.ImportOutcome, Error>]) {
        var duplicates: [String] = []
        var failures: [Error] = []
        var cancelled = 0
        var added: [UUID] = []
        for result in results {
            switch result {
            case .success(.duplicate(let book)): duplicates.append(book.title)
            case .success(.added(let book)): added.append(book.id)
            case .failure(is CancellationError): cancelled += 1
            case .failure(let error): failures.append(error)
            }
        }
        var lines: [String] = []
        if !duplicates.isEmpty {
            lines.append(duplicates.count == 1
                ? "«\(duplicates[0].isolated)» ya estaba en tu biblioteca."
                : "\(duplicates.count.counted("libro", "libros")) ya estaban en tu biblioteca.")
        }
        // Qué archivo no entró y por qué (RB-4), no solo cuántos.
        if failures.count == 1, let failure = failures.first {
            lines.append(failure.localizedDescription)
        } else if !failures.isEmpty {
            // Agrupados por su porqué (auditoría 7): no todo lo que no entró es un libro que no abrí.
            lines += ImportFailure.lines(failures.map(Self.importFailure), preview: Theme.Lists.preview)
        }
        if cancelled > 0 {
            lines.append("Dejé de añadir: \(cancelled.counted("libro", "libros")) no entraron.")
        }
        // Si algo entró, sube la tarjeta y lo que no entró va dentro de ella: una sola hoja a la vez.
        if !added.isEmpty {
            arrival = Arrival(books: added, notes: lines)
        } else if !lines.isEmpty {
            importReport = lines.joined(separator: " ")
        }
    }

    /// Por qué no entró un archivo, para agruparlo con los que no entraron por lo mismo.
    static func importFailure(_ error: Error) -> ImportFailure {
        switch error {
        case LibraryStore.LibraryError.unreadable(let name, _): .unreadable(name: name)
        case LibraryStore.LibraryError.stillDownloading(let title): .stillDownloading(title: title)
        default: .refused(reason: error.localizedDescription)
        }
    }

    /// Capturas automáticas: importa los libros de `Documents/Semilla` si la biblioteca está vacía.
    func seedForScreenshotsIfNeeded() async {
        #if DEBUG
        // `-screenshot.import Carpeta`: los libros de `Documents/Carpeta`, aunque ya haya otros.
        if let name = LaunchOptions.importFolder {
            await library.importFolder(URL.documentsDirectory.appendingPathComponent(name, isDirectory: true), removing: true)
            rebuildShelf()
        }
        // La semilla de las capturas nunca corre en lo que llega a la App Store (P1).
        guard LaunchOptions.seed, library.books.isEmpty else { return }
        await library.importFolder(URL.documentsDirectory.appendingPathComponent("Semilla", isDirectory: true), removing: true)
        DebugSeed.plant(library: library, annotations: annotations, notes: notes,
                        sessions: .shared, bookID: currentBook?.bookID)
        // Un estante guardado de muestra, para la pantalla del estante (`-screenshot.screen shelf`).
        if library.shelves.isEmpty { library.saveShelf(SavedShelf(name: "Cortázar", query: "Cortázar")) }
        #if os(iOS)
        SpotlightIndex.register(self)
        #endif
        rebuildShelf()
        if Features.audiobook, LaunchOptions.listening { listening = currentBook }
        #endif
    }
}

enum DeskKeys {
    /// El orden de «En la mesa» que dejaste arrastrando.
    static let order = "mesa.orden"
    /// Los libros que fijaste en la Mesa.
    static let pinned = "mesa.fijados"
}

/// Dónde busca la pestaña Buscar.
enum SearchScope: String, Hashable, Identifiable, CaseIterable {
    case library, internet
    var id: String { rawValue }
    var title: String { self == .library ? SearchWording.scopeLibrary : SearchWording.scopeInternet }
    var icon: String { self == .library ? "books.vertical" : "globe" }
}
