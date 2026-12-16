#if os(macOS)
import AppKit
import LectoraCore
import SwiftUI

/// La tabla de la biblioteca (MG-1): ordenas por cualquier columna, eliges qué columnas ver
/// (clic derecho en el encabezado), eliges varios libros y la ficha de la derecha los edita.
/// Arrastrar archivos a la ventana los importa; doble clic abre el libro.
struct MacBookTable: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.openSettings) private var openSettings
    @ObservedObject var library: LibraryStore
    let section: MacSection
    /// Volver a «Todos» desde una sección que no deja nada.
    var showAll: () -> Void = {}

    @State private var selection = Set<UUID>()
    @State private var deleting: [UUID]?
    /// Los libros elegidos que van a un estante nuevo (clic derecho › Poner en estante › Estante nuevo…).
    @State private var newShelfFor: [UUID]?
    @State private var shelfMessage: String?
    @State private var sortOrder = [KeyPathComparator(\MacBookRow.titleKey)]
    @State private var query = ""
    /// Lo escrito, cuando dejas de teclear un instante: la tabla se filtra con esto, no con cada tecla.
    @State private var searchTerm = ""
    /// «Guardar como estante» con la búsqueda escrita (CB-1).
    @State private var savingShelf: String?
    @AppStorage("mac.ficha") private var showsInspector = true
    /// Cada tabla guarda sus columnas aparte (auditoría 4): compartidas, la de la ficha abierta
    /// tomaba los anchos de la ancha y lo de las columnas que no tiene se podía perder.
    @SceneStorage("mac.columnas") private var columns = TableColumnCustomization<MacBookRow>()
    @SceneStorage("mac.columnas.ficha") private var narrowColumns = TableColumnCustomization<MacBookRow>()
    /// El ancho que tiene la tabla, en pasos de `Mac.column`: al cambiar (la ventana, la ficha) la
    /// tabla se vuelve a armar y reparte de nuevo sus columnas. Antes se quedaban con los anchos de
    /// la primera vez y «Serie», «Estado» y «Formato» quedaban bajo la ficha (auditoría 4).
    @State private var widthStep = 0
    /// Cómo está armada la tabla: con o sin ficha y con qué ancho ya quieto (auditorías 5 y 6). Se
    /// rearma una sola vez cuando el ancho se queda quieto, también al abrir la ficha (antes se
    /// rearmaba al abrirla y otra vez 350 ms después, al terminar de cambiar el ancho).
    @State private var layout: TableLayoutKey?
    /// Las filas que se ven ahora (auditoría 6, A2): en una caja que SwiftUI no observa. Como
    /// `@State` de un conjunto, cada fila que entraba al desplazarte volvía a armar la vista entera.
    @State private var visible = VisibleRows()
    /// Las filas filtradas y ordenadas: se vuelven a calcular solo si cambia lo que las arma.
    @State private var cache = RowCache()

    /// La ficha y las acciones solo abarcan libros incluidos por el filtro actual.
    static func visibleSelection(_ ids: Set<UUID>, in rows: some Sequence<UUID>) -> Set<UUID> {
        ids.isEmpty ? [] : ids.intersection(rows)
    }

    var body: some View {
        let parsed = LibraryQuery(query)
        let rows = currentRows()
        let selected = Self.visibleSelection(selection, in: rows.lazy.map(\.id))
        table(rows, selected: selected)
            .overlay {
                if rows.isEmpty {
                    if searchTerm.isEmpty {
                        if library.books.isEmpty {
                            EmptyState(library: LibraryEmptyKind(waitingForCloud: library.waitingForCloud, cloudGaveUp: library.cloudGaveUp), style: .mac,
                                          add: { model.addBooks() }, welcome: { model.welcomeRequested = true })
                        } else {
                            EmptyState(title: EmptyCopy.noMatch(section.title).title, message: EmptyCopy.noMatch(section.title).message,
                                          actionTitle: EmptyCopy.showAll, action: showAll, style: .mac)
                        }
                    } else {
                        ContentUnavailableView.search(text: searchTerm)
                    }
                }
            }
            .navigationTitle(section.title)
            // Si el orden es de una columna que no se ve (la tabla con la ficha no la tiene, o la
            // escondiste), se dice en la barra: si no, el orden no tenía encabezado (auditoría 4).
            // Mientras bajo tu biblioteca de iCloud no digo «0 libros» (auditoría 5).
            .navigationSubtitle([library.books.isEmpty && (library.waitingForCloud || library.cloudGaveUp) ? nil : rows.count.counted("libro", "libros"), hiddenSortLine]
                .compactMap { $0 }.joined(separator: " · "))
            // La pista en palabras; los filtros (`autor:`, `serie:`…) se ponen desde su menú.
            .searchable(text: $query, placement: .toolbar, prompt: "Buscar en la biblioteca")
            .task(id: query) {
                // Borrar se ve al instante; lo demás, cuando dejas de teclear.
                if !query.isEmpty { try? await Task.sleep(for: .seconds(Theme.Reader.searchSettle)) }
                guard !Task.isCancelled else { return }
                searchTerm = query
            }
            .inspector(isPresented: $showsInspector) {
                MacBookInspector(library: library, ids: selected)
                    .inspectorColumnWidth(min: Theme.Mac.inspectorMin, ideal: Theme.Mac.inspector)
            }
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    // Los filtros de la búsqueda, con su nombre: elegir uno lo escribe en el buscador.
                    Menu {
                        ForEach(LibraryFilterHelp.all, id: \.token) { filter in
                            Button("\(filter.title) (\(filter.token))") { query = LibraryFilterHelp.adding(filter.token, to: query) }
                        }
                    } label: {
                        Label("Buscar por autor, serie, etiqueta…", systemImage: "line.3.horizontal.decrease.circle")
                    }
                    .macToolbarInk(active: !parsed.filters.isEmpty)
                    .help("Buscar solo en un dato: autor, serie, etiqueta, idioma, editorial, estado, ISBN o título")
                    Button { model.addBooks() } label: { Label(LibraryAction.addBooks.title, systemImage: LibraryAction.addBooks.symbol) }
                        // Mientras bajo tu biblioteca de iCloud, no: añadirlos los duplicaría (auditoría 5).
                        .disabled(library.waitingForCloud)
                        .help(model.addBooksBlocked ?? "\(LibraryAction.addBooks.title) (⌘O)")
                    Button { savingShelf = query } label: { Label("Guardar como estante", systemImage: "rectangle.stack.badge.plus") }
                        .disabled(LibraryQuery(query).isEmpty)
                        .help("Guardar esta búsqueda como un estante que se llena solo")
                    Button { lookUp(selected) } label: { Label(LibraryAction.findData(count: selected.count), systemImage: LibraryAction.findData.symbol) }
                        .disabled(selected.isEmpty)
                        .help("Buscar portada y datos en internet para lo elegido")
                    Button { showsInspector.toggle() } label: { Label("Ficha", systemImage: "sidebar.right") }
                        .keyboardShortcut("i", modifiers: [.command, .option])
                        .help("Mostrar u ocultar la ficha (⌥⌘I)")
                }
            }
            #if DEBUG
            // Capturas: `-screenshot.demo macOne` abre con un libro elegido; `macMany`, con tres.
            .task {
                // `-screenshot.pick Título` elige los libros cuyo título lo contiene; `-screenshot.size 900x600` cambia la ventana.
                if let size = UserDefaults.standard.string(forKey: "screenshot.size")?.split(separator: "x").compactMap({ Double($0) }), size.count == 2 {
                    NSApp.windows.first { $0.isVisible }?.setContentSize(NSSize(width: size[0], height: size[1]))
                }
                if LaunchOptions.screen == "settings" {
                    openSettings()
                }
                // Se elige cuando ya hay filas (auditoría 7): `rows` era la lista del primer momento,
                // vacía si la biblioteca aún no llegaba, y no quedaba nada elegido.
                // `-screenshot.bench 5000`: cronometra ordenar por título N renglones, con la llave guardada y con
                // la de antes (quitar acentos en cada comparación). Escribe el resultado en la salida.
                let bench = UserDefaults.standard.integer(forKey: "screenshot.bench")
                if bench > 0 { Self.benchSort(await loadedRows(), count: bench) }
                if let pick = UserDefaults.standard.string(forKey: "screenshot.pick") {
                    let found = await loadedRows().filter { $0.title.localizedCaseInsensitiveContains(pick) }
                    selection = Set(found.map(\.id))
                    return
                }
                guard let demo = LaunchOptions.demo, demo.hasPrefix("mac") else { return }
                selection = Set(await loadedRows().prefix(demo == "macMany" ? 3 : 1).map(\.id))
            }
            #endif
            .saveShelfAlert(query: $savingShelf) { library.saveShelf($0) }
            .dropDestination(for: URL.self) { urls, _ in
                guard !urls.isEmpty else { return false }
                // Mientras bajo tu biblioteca no los añado, pero te digo por qué (auditoría 6).
                if let reason = model.addBooksBlocked {
                    library.explain(EmptyCopy.addWhileDownloadingTitle, reason)
                    return false
                }
                Task { await model.importBooks(urls) }
                return true
            }
    }

    /// Las columnas se encogen hasta `Mac.narrowColumn` y cortan con «…»: con su mínimo de antes
    /// la tabla no cabía junto a la ficha, corría de lado y la última se veía cortada sin «…».
    /// Con la ficha abierta no caben todas: van solo título, autor, serie, estado y formato
    /// («Formato» quedaba cortada sin «…» y la tabla corría de lado); el título cede antes que el
    /// autor y la serie, que no bajan de `Mac.nameColumn` (auditoría 3). Son dos tablas y no columnas
    /// escondidas: una columna escondida seguía ocupando su ancho al repartir el de la tabla.
    /// Las filas de la sección, filtradas y ordenadas; de la caché si nada cambió.
    private func currentRows() -> [MacBookRow] {
        let base = RowCache.BaseKey(books: library.booksVersion, shelf: model.shelfVersion, reviews: library.reviews,
                                    section: section, sortOrder: sortOrder)
        return cache.rows(base: base, query: searchTerm) {
            Self.rows(library: library, shelf: model.shelf, version: model.shelfVersion).filter(section.contains).sorted(using: sortOrder)
        } filter: { rows, query in
            let parsed = LibraryQuery(query)
            let keys = library.searchKeys()
            return rows.filter { parsed.matches($0.book, key: keys[$0.id] ?? LibraryQuery.searchKey($0.book)) }
        }
    }

    #if DEBUG
    private static func benchSort(_ base: [MacBookRow], count: Int) {
        guard !base.isEmpty else { return }
        let rows = (0..<count).map { base[$0 % base.count] }
        let spanish = Locale(identifier: "es")
        func ms(_ work: () -> Void) -> Double {
            let start = ContinuousClock.now; work()
            let d = ContinuousClock.now - start
            return Double(d.components.seconds) * 1000 + Double(d.components.attoseconds) / 1e15
        }
        let now = ms { _ = rows.sorted(using: [KeyPathComparator(\MacBookRow.titleKey)]) }
        let before = ms { _ = rows.sorted { a, b in
            a.book.sortTitle.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "es"))
                < b.book.sortTitle.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "es")) } }
        _ = spanish
        NSLog("%@", String(format: "BENCH ordenar %d renglones por título en la app: antes %.0f ms, ahora %.0f ms", count, before, now))
    }

    /// Las filas en cuanto hay (hasta 10 s): para elegir libros en las capturas.
    private func loadedRows() async -> [MacBookRow] {
        // Primero, que la ventana se acomode (una hoja abierta antes no salía).
        try? await Task.sleep(for: .seconds(1))
        for _ in 0..<20 {
            let rows = currentRows()
            if !rows.isEmpty { return rows }
            try? await Task.sleep(for: .milliseconds(500))
        }
        return currentRows()
    }
    #endif

    /// Como está armada ahora; hasta que el ancho se quede quieto la primera vez, la de ahora.
    private var tableLayout: TableLayoutKey {
        layout ?? TableLayoutKey(inspector: showsInspector, widthStep: widthStep)
    }

    @ViewBuilder
    private func table(_ rows: [MacBookRow], selected: Set<UUID>) -> some View {
        ScrollViewReader { scroller in
            Group {
                if tableLayout.inspector {
                    Table(rows, selection: $selection, sortOrder: $sortOrder, columnCustomization: $narrowColumns) {
                        leadColumns(narrow: true)
                        stateColumns(narrow: true)
                        extraColumns
                    }
                } else {
                    Table(rows, selection: $selection, sortOrder: $sortOrder, columnCustomization: $columns) {
                        leadColumns(narrow: false)
                        Group {
                            lowColumns
                            stateColumns(narrow: false)
                            addedColumn
                        }
                        extraColumns
                    }
                }
            }
            .id(tableLayout)
            // Con qué ancho pidieron su ancho Etiquetas, Avance y Agregado la última vez que se armó.
            .onAppear { if !tableLayout.inspector { visible.builtRoomy = roomy } }
            // Al volver a armarse (abrir o cerrar la ficha, cambiar el ancho), vuelve a donde ibas:
            // la primera fila que veías, o lo elegido (auditorías 4 y 5: antes regresaba arriba).
            // La primera visible se anota antes de rearmar: al rearmarse, las celdas se van y vacían
            // la lista antes de llegar aquí (auditoría 6).
            .onChange(of: tableLayout) {
                let firstVisible = visible.anchor
                let chosen = rows.first { selection.contains($0.id) }?.id
                guard let id = firstVisible ?? chosen else { return }
                // Solo de arriba abajo (auditoría 6): `.top` y `.center` tienen x = 0.5 y, con la tabla
                // más ancha que la vista, la corrían de lado y no se veía el título.
                Task { @MainActor in scroller.scrollTo(id, anchor: firstVisible == nil ? Self.middleLeading : .topLeading) }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
            visible.width = width
            widthStep = Int(width / Theme.Mac.column)
        }
        // Se rearma cuando el ancho (y la ficha) se quedan quietos, una sola vez, no a cada paso.
        .task(id: TableLayoutKey(inspector: showsInspector, widthStep: widthStep)) {
            try? await Task.sleep(for: Theme.Mac.relayoutPause)
            guard !Task.isCancelled else { return }
            let next = TableLayoutKey(inspector: showsInspector, widthStep: widthStep)
            guard next != layout else { return }
            visible.anchor = currentRows().first { visible.ids.contains($0.id) }?.id
            // Solo si los anchos que guardaste ya no caben (suman más que la tabla, auditoría 7): la
            // dejaban más ancha que la vista, corrida de lado y sin título (auditoría 6, U1). Entonces
            // se vuelven a repartir; lo que escondiste y el orden de las columnas se quedan. Solo la
            // tabla que se arma: abrir la ficha no toca los anchos de la ancha.
            if next.inspector {
                if Self.overflows(narrowColumns, in: visible.width) { narrowColumns = Self.withoutWidths(narrowColumns) }
            } else {
                if Self.overflows(columns, in: visible.width) { columns = Self.withoutWidths(columns) }
                // Pasó de angosta a ancha (o al revés): Etiquetas, Avance y Agregado cambian de ancho y
                // el título, que toma lo que sobra, se queda con el que SwiftUI ya había guardado
                // (guarda el de cada columna al armarla, no solo el que cambias tú). Se reparte de
                // nuevo solo el del título (auditoría 7).
                if let built = visible.builtRoomy, built != Self.isRoomy(next.widthStep) {
                    columns = Self.withoutWidths(of: Self.roomyColumns, in: columns)
                }
            }
            layout = next
        }
        // De papel (MX-B): la tabla sobre el papel de Gabinete, sin franjas.
        .macPaper()
        .contextMenu(forSelectionType: UUID.self) { proposed in
            let ids = Self.visibleSelection(proposed, in: rows.lazy.map(\.id))
            Button("Abrir el libro") { open(ids) }
                .disabled(ids.count != 1)
            Button(LibraryAction.findData(count: ids.count)) { lookUp(ids) }
            Divider()
            Menu("Poner en estante") {
                ForEach(library.shelves) { shelf in
                    Button(shelf.name) { shelving { try library.put(Array(ids), in: shelf) } }
                }
                if !library.shelves.isEmpty { Divider() }
                Button("Estante nuevo…") { newShelfFor = Array(ids) }
            }
            .disabled(ids.isEmpty)
            Button("Mostrar en el Finder") { reveal(ids) }
            Divider()
            Button(ids.count > 1 ? "Borrar \(ids.count.counted("libro", "libros"))…" : "Borrar el libro…", role: .destructive) {
                deleting = Array(ids)
            }
        } primaryAction: { ids in
            open(Self.visibleSelection(ids, in: rows.lazy.map(\.id)))
        }
        // La tecla Borrar (y Edición › Eliminar) pregunta antes de borrar los libros elegidos, como en el Finder.
        .onDeleteCommand { if !selected.isEmpty { deleting = Array(selected) } }
        .deleteBooksQuestion($deleting, in: library) { selection = [] }
        .newShelfAlert(Binding(get: { newShelfFor != nil }, set: { if !$0 { newShelfFor = nil } })) { name in
            let ids = newShelfFor ?? []
            shelving { try library.newShelf(named: name, with: ids) }
        }
        .errorAlert("No pude cambiar el estante", message: $shelfMessage, back: "Volver a la biblioteca")
    }

    private func shelving(_ work: () throws -> Void) {
        do { try work() } catch { shelfMessage = error.localizedDescription }
    }

    @TableColumnBuilder<MacBookRow, KeyPathComparator<MacBookRow>>
    private func leadColumns(narrow: Bool) -> some TableColumnContent<MacBookRow, KeyPathComparator<MacBookRow>> {
        TableColumn(Text(Image(systemName: "photo")), value: \MacBookRow.coverKey) { (row: MacBookRow) in
            CoverView(title: row.title, author: row.author, style: row.shelf.cover, image: row.shelf.coverImage)
                .frame(width: Theme.Mac.rowCover.width, height: Theme.Mac.rowCover.height)
        }
        .width(Theme.Mac.coverColumn)
        .customizationID("portada")
        TableColumn("Título", value: \MacBookRow.titleKey) { (row: MacBookRow) in
            MacCell(text: row.title, role: .title)
                .onAppear { visible.ids.insert(row.id) }
                .onDisappear { visible.ids.remove(row.id) }
        }
            .width(min: Theme.Mac.column, ideal: Theme.Mac.titleColumn)
            .customizationID("titulo")
        TableColumn("Autor", value: \MacBookRow.authorKey) { (row: MacBookRow) in MacCell(text: row.author) }
            .width(min: Theme.Mac.authorColumn, ideal: Theme.Mac.authorColumn, max: Theme.Mac.nameColumnMax)
            .customizationID("autor")
        TableColumn("Serie", value: \MacBookRow.seriesKey) { (row: MacBookRow) in MacCell(text: row.seriesLabel, role: .secondary) }
            .width(min: Theme.Mac.nameColumn, ideal: Theme.Mac.column, max: Theme.Mac.nameColumnMax)
            .customizationID("serie")
            // Con la ficha abierta, Serie y Formato empiezan escondidas: casi siempre iban vacías o iguales
            // y cortaban el título en «Una breve estan…» (revisión 10 dic). Se vuelven a poner desde el encabezado.
            .defaultVisibility(narrow ? .hidden : .automatic)
    }

    /// Las columnas de a lado tienen ancho fijo, más en una tabla ancha: lo que sobra va al título,
    /// el único sin tope; autor y serie crecen hasta `nameColumnMax` (auditoría 7: a 1800, Avance
    /// quedaba con 180 puntos vacíos y «Agregado» se cortaba).
    @TableColumnBuilder<MacBookRow, KeyPathComparator<MacBookRow>>
    private var lowColumns: some TableColumnContent<MacBookRow, KeyPathComparator<MacBookRow>> {
        TableColumn("Etiquetas", value: \MacBookRow.tagsKey) { (row: MacBookRow) in MacCell(text: row.tagsLabel, role: .secondary) }
            .width(roomy ? Theme.Mac.column : Theme.Mac.shortColumn)
            .customizationID("etiquetas")
        TableColumn("Avance", value: \MacBookRow.progress) { (row: MacBookRow) in MacCell(text: row.progressLabel, role: .secondary) }
            .width(roomy ? Theme.Mac.shortColumn : Theme.Mac.narrowColumn)
            .customizationID("avance")
    }

    @TableColumnBuilder<MacBookRow, KeyPathComparator<MacBookRow>>
    private func stateColumns(narrow: Bool) -> some TableColumnContent<MacBookRow, KeyPathComparator<MacBookRow>> {
        TableColumn("Estado", value: \MacBookRow.stateLabel) { (row: MacBookRow) in MacCell(text: row.stateLabel, role: row.state == .toRead ? .quiet : .secondary) }
            .width(Theme.Mac.shortColumn)
            .customizationID("estado")
        TableColumn("Formato", value: \MacBookRow.format) { (row: MacBookRow) in MacCell(text: row.format, role: .secondary) }
            .width(Theme.Mac.shortColumn)
            .customizationID("formato")
            .defaultVisibility(narrow ? .hidden : .automatic)
    }

    @TableColumnBuilder<MacBookRow, KeyPathComparator<MacBookRow>>
    private var addedColumn: some TableColumnContent<MacBookRow, KeyPathComparator<MacBookRow>> {
        // Angosta, la fecha en cifras («26/11/26»): «26 nov 2026» se cortaba en «26 nov…» (auditoría 7).
        TableColumn("Agregado", value: \MacBookRow.added) { (row: MacBookRow) in
            MacCell(text: roomy ? row.addedLabel : row.addedShortLabel, role: .secondary)
        }
            .width(roomy ? Theme.Mac.column : Theme.Mac.shortColumn)
            .customizationID("agregado")
    }

    @TableColumnBuilder<MacBookRow, KeyPathComparator<MacBookRow>>
    private var extraColumns: some TableColumnContent<MacBookRow, KeyPathComparator<MacBookRow>> {
        TableColumn("Idioma", value: \MacBookRow.language) { (row: MacBookRow) in MacCell(text: row.language, role: .secondary) }
            .width(min: Theme.Mac.narrowColumn, ideal: Theme.Mac.shortColumn, max: Theme.Mac.shortColumn)
            .customizationID("idioma")
            .defaultVisibility(.hidden)
        TableColumn("Valoración", value: \MacBookRow.rating) { (row: MacBookRow) in
            MacCell(text: row.stars, role: .secondary).accessibilityLabel(row.starCount.counted("estrella", "estrellas"))
        }
            .width(min: Theme.Mac.narrowColumn, ideal: Theme.Mac.column, max: Theme.Mac.column)
            .customizationID("valoracion")
            .defaultVisibility(.hidden)
        TableColumn("Editorial", value: \MacBookRow.publisherKey) { (row: MacBookRow) in MacCell(text: row.publisher, role: .secondary) }
            .width(min: Theme.Mac.narrowColumn, ideal: Theme.Mac.column, max: Theme.Mac.column)
            .customizationID("editorial")
            .defaultVisibility(.hidden)
        TableColumn("Publicado", value: \MacBookRow.published) { (row: MacBookRow) in MacCell(text: row.published, role: .secondary) }
            .width(min: Theme.Mac.narrowColumn, ideal: Theme.Mac.column, max: Theme.Mac.column)
            .customizationID("publicado")
            .defaultVisibility(.hidden)
        TableColumn("ISBN", value: \MacBookRow.isbn) { (row: MacBookRow) in MacCell(text: row.isbn, role: .secondary) }
            .width(min: Theme.Mac.narrowColumn, ideal: Theme.Mac.column, max: Theme.Mac.column)
            .customizationID("isbn")
            .defaultVisibility(.hidden)
    }

    /// Las mismas columnas a la vista y en el mismo orden, sin los anchos guardados.
    static func withoutWidths(_ old: TableColumnCustomization<MacBookRow>) -> TableColumnCustomization<MacBookRow> {
        var fresh = TableColumnCustomization<MacBookRow>()
        for column in sortColumns { fresh[visibility: column.id] = old[visibility: column.id] }
        guard let saved = try? JSONEncoder().encode(old), let clean = try? JSONEncoder().encode(fresh) else { return fresh }
        let ordered = ColumnLayout.keepingOrder(of: saved, in: clean)
        return (try? JSONDecoder().decode(TableColumnCustomization<MacBookRow>.self, from: ordered)) ?? fresh
    }

    /// Los anchos guardados de una tabla suman más que `width`.
    static func overflows(_ customization: TableColumnCustomization<MacBookRow>, in width: CGFloat) -> Bool {
        guard width > 0, let saved = try? JSONEncoder().encode(customization) else { return false }
        return ColumnLayout.overflows(saved, in: Double(width))
    }

    /// Una tabla angosta: las columnas de a lado piden poco y el título se queda con el espacio.
    private var roomy: Bool { Self.isRoomy(tableLayout.widthStep) }

    static func isRoomy(_ widthStep: Int) -> Bool { CGFloat(widthStep) * Theme.Mac.column >= Theme.Mac.roomyTable }

    /// El título, que se queda con lo que sobra: al pasar de angosta a ancha, su ancho guardado es
    /// el de antes. Etiquetas, Avance y Agregado tienen ancho fijo (cambia con `roomy`): no se
    /// encogen hasta cortarse ni crecen de más.
    static let roomyColumns: Set<String> = ["titulo"]

    /// Sin el ancho guardado de esas columnas.
    static func withoutWidths(of ids: Set<String>, in old: TableColumnCustomization<MacBookRow>) -> TableColumnCustomization<MacBookRow> {
        guard let saved = try? JSONEncoder().encode(old) else { return old }
        return (try? JSONDecoder().decode(TableColumnCustomization<MacBookRow>.self, from: ColumnLayout.withoutWidths(of: ids, in: saved))) ?? old
    }

    /// El renglón a media altura, pegado a la orilla de inicio (sin correr de lado).
    static let middleLeading = UnitPoint(x: 0, y: 0.5)

    /// La clave con que se vuelve a armar la tabla.
    private struct TableLayoutKey: Hashable {
        let inspector: Bool
        let widthStep: Int
    }

    /// Las filas a la vista y la primera de ellas al rearmar. Una clase: cambiarla no vuelve a
    /// armar la vista.
    final class VisibleRows {
        var ids = Set<UUID>()
        var anchor: UUID?
        /// El ancho exacto de la tabla, para saber si caben los anchos guardados.
        var width: CGFloat = 0
        /// Si la tabla ancha se armó la última vez como ancha (`roomy`).
        var builtRoomy: Bool?
    }

    /// Las filas de la sección ya ordenadas, y aparte las que deja la búsqueda: escribir solo
    /// vuelve a filtrar (con el texto ya plegado de cada libro), no a armar ni ordenar mil filas. Lo
    /// que las armó se compara por versión, no libro por libro (revisión de rendimiento, 7 dic 2026).
    final class RowCache {
        struct BaseKey: Equatable {
            let books: Int
            let shelf: Int
            let reviews: [UUID: [MetadataCandidate]]
            let section: MacSection
            let sortOrder: [KeyPathComparator<MacBookRow>]
        }

        private var base: BaseKey?
        private var all: [MacBookRow] = []
        private var query: String?
        private var rows: [MacBookRow] = []

        func rows(base key: BaseKey, query: String, make: () -> [MacBookRow],
                  filter: ([MacBookRow], String) -> [MacBookRow]) -> [MacBookRow] {
            if key != base {
                all = make()
                base = key
                self.query = nil
            }
            if query != self.query {
                rows = LibraryQuery(query).isEmpty ? all : filter(all, query)
                self.query = query
            }
            return rows
        }
    }

    /// Las columnas por las que se puede ordenar, con su nombre y su id de la tabla.
    private static let sortColumns: [(key: PartialKeyPath<MacBookRow>, id: String, name: String)] = [
        (\MacBookRow.coverKey, "portada", "Portada"), (\MacBookRow.titleKey, "titulo", "Título"),
        (\MacBookRow.authorKey, "autor", "Autor"), (\MacBookRow.seriesKey, "serie", "Serie"),
        (\MacBookRow.tagsKey, "etiquetas", "Etiquetas"), (\MacBookRow.progress, "avance", "Avance"),
        (\MacBookRow.stateLabel, "estado", "Estado"), (\MacBookRow.format, "formato", "Formato"),
        (\MacBookRow.added, "agregado", "Agregado"), (\MacBookRow.language, "idioma", "Idioma"),
        (\MacBookRow.rating, "valoracion", "Valoración"), (\MacBookRow.publisherKey, "editorial", "Editorial"),
        (\MacBookRow.published, "publicado", "Publicado"), (\MacBookRow.isbn, "isbn", "ISBN"),
    ]
    /// Las que no tiene la tabla con la ficha abierta.
    private static let wideOnly: Set<String> = ["etiquetas", "avance", "agregado"]
    /// Las que empiezan escondidas solo con la ficha abierta.
    private static let narrowStartHidden: Set<String> = ["serie", "formato"]
    /// Las que empiezan escondidas (`defaultVisibility(.hidden)`).
    private static let startHidden: Set<String> = ["idioma", "valoracion", "editorial", "publicado", "isbn"]

    /// «por Agregado» si la tabla está ordenada por una columna que no se ve.
    private var hiddenSortLine: String? {
        guard let order = sortOrder.first,
              let column = Self.sortColumns.first(where: { $0.key == order.keyPath as PartialKeyPath<MacBookRow> }) else { return nil }
        let customization = tableLayout.inspector ? narrowColumns : columns
        let visibility = customization[visibility: column.id]
        let hidden = (tableLayout.inspector && Self.wideOnly.contains(column.id)) || visibility == .hidden
            || (Self.startHidden.contains(column.id) && visibility != .visible)
            || (tableLayout.inspector && Self.narrowStartHidden.contains(column.id) && visibility != .visible)
        guard hidden else { return nil }
        return "por \(column.name)" + (order.order == .reverse ? " (al revés)" : "")
    }

    /// Todos los libros como renglones, con su avance y si les falta portada o esperan revisión
    /// (también los que no encontré en internet: la misma cuenta que «Por revisar» en el iPhone).
    /// Los renglones de toda la biblioteca, armados una vez por cambio y compartidos: la barra lateral, su clic
    /// derecho y la tabla los volvían a armar (y a quitarles acentos) unas diez veces por dibujo; con 5000
    /// libros eran ~1,8 s del hilo principal al abrir (perfil del 10 dic 2026).
    @MainActor
    static func rows(library: LibraryStore, shelf: [ShelfBook], version: Int) -> [MacBookRow] {
        let key = SharedRows.Key(books: library.booksVersion, shelf: version, reviews: Set(library.reviews.keys))
        if let rows = SharedRows.last, SharedRows.key == key { return rows }
        let rows = rows(library: library, shelf: shelf)
        SharedRows.key = key
        SharedRows.last = rows
        return rows
    }

    @MainActor
    private enum SharedRows {
        struct Key: Equatable { let books: Int; let shelf: Int; let reviews: Set<UUID> }
        static var key: Key?
        static var last: [MacBookRow]?
    }

    static func rows(library: LibraryStore, shelf: [ShelfBook]) -> [MacBookRow] {
        let byID = Dictionary(shelf.compactMap { item in item.bookID.map { ($0, item) } }, uniquingKeysWith: { first, _ in first })
        return library.books.compactMap { book in
            byID[book.id].map {
                MacBookRow(book: book, shelf: $0, hasCover: $0.coverImage != nil,
                           inReview: library.reviews[book.id] != nil)
            }
        }
    }

    /// Los filtros que entiende la búsqueda, dichos en palabras para el menú de la barra.
    enum LibraryFilterHelp {
        struct Filter { let title: String; let token: String }
        static let all = [
            Filter(title: "Por autor", token: "autor:"), Filter(title: "Por serie", token: "serie:"),
            Filter(title: "Por género", token: "género:"), Filter(title: "Por idioma", token: "idioma:"),
            Filter(title: "Por editorial", token: "editorial:"), Filter(title: "Por estado", token: "estado:"),
            Filter(title: "Por ISBN", token: "isbn:"), Filter(title: "Por título", token: "título:"),
        ]

        /// El filtro al final de lo escrito, separado por un espacio.
        static func adding(_ token: String, to query: String) -> String {
            let base = query.trimmingCharacters(in: .whitespaces)
            return base.isEmpty ? token : "\(base) \(token)"
        }
    }

    private func open(_ ids: Set<UUID>) {
        guard ids.count == 1, let id = ids.first, let book = model.shelfBook(id: id.uuidString) else { return }
        model.open(book)
    }

    private func lookUp(_ ids: Set<UUID>) {
        library.lookUpMany(Array(ids))
    }

    private func reveal(_ ids: Set<UUID>) {
        let files = ids.compactMap { library.book(id: $0) }.compactMap(library.fileURL(for:))
        NSWorkspace.shared.activateFileViewerSelecting(files)
    }
}
#endif
