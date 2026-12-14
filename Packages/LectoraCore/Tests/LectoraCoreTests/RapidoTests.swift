import XCTest
@testable import LectoraCore

/// Revisión de rendimiento (7 dic 2026), con una biblioteca de ~1000 libros. Tres reglas:
/// 1. Lo que cambia seguido (pasar de página, «buscando datos», un aviso) no rehace la biblioteca.
/// 2. Buscar no vuelve a plegar mil libros con cada tecla, y corre fuera de la pantalla.
/// 3. Nada se anima para siempre ni se enseña tras una espera fija; toda caché tiene tope y suelta lo
///    más lejano, no todo de golpe.
final class RapidoTests: XCTestCase {
    private func source(_ path: String) -> String {
        DesignRulesTests.sources("App").first { $0.path == path }?.lines.joined(separator: "\n") ?? ""
    }

    // MARK: Regla 1

    /// La Mac de ventana ancha (10 dic 2026): las páginas de lista se centran a una medida, Buscar lleva el campo
    /// arriba y un botón apagado no anuncia «0 libros».
    /// La portada sin autor no dibuja «AUTOR…», la cita no lleva
    /// comillas dobles, Buscar no sugiere «Autor desconocido» y «Leer más» no se parte.
    func testMissingAuthorAndQuotesNeverAddNoise() {
        XCTAssertTrue((try? String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Shared/Design/CoverView.swift"), encoding: .utf8))?.contains("knownAuthor") == true)
        XCTAssertTrue((try? String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Shared/Design/Components/TextPieces.swift"), encoding: .utf8))?.contains("static func unquoted") == true)
        XCTAssertTrue((try? String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Shared/AppModel.swift"), encoding: .utf8))?.contains("book.author != ShelfBook.unknownAuthor") == true)
        XCTAssertTrue((try? String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Shared/Design/Components/SecondaryActions.swift"), encoding: .utf8))?.contains("Leer\\u{00A0}más") == true)
    }

    /// Abrir la app no rehace trabajo con lo que no cambió: el registro se lee por bytes, Spotlight recibe solo lo
    /// nuevo y pedir los archivos chicos a iCloud usa lo que ya trajo el recorrido (iPhone, 10 dic 2026).
    func testLaunchDoesNotRedoWorkForUnchangedBooks() {
        func read(_ path: String) -> String { (try? String(contentsOf: DesignRulesTests.root.appendingPathComponent(path), encoding: .utf8)) ?? "" }
        XCTAssertTrue(read("Packages/LectoraCore/Sources/LectoraCore/Sync/ChangeLog.swift").contains("FastChange.decode(line)"))
        XCTAssertTrue(read("App/Shared/Intents/GabineteIntents.swift").contains("IndexDiff.plan("))
        let cabinet = read("App/Shared/Library/CabinetLocation.swift")
        let walk = cabinet.components(separatedBy: "static func requestSmallFiles").last?.components(separatedBy: "private static func isSmall").first ?? ""
        XCTAssertFalse(walk.contains("isDownloaded("), "Pedir los archivos chicos vuelve a preguntar al disco por cada uno")
    }

    func testMacPagesReadLikeAWindow() {
        XCTAssertTrue((try? String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Shared/Design/Components/Screen.swift"), encoding: .utf8))?.contains("Theme.Mac.pageColumn") == true)
        XCTAssertTrue(source("App/Shared/Screens/SearchScreen.swift").contains("private var fieldBelow: Bool {"))
        XCTAssertEqual(LibraryAction.findData(count: 0), LibraryAction.findData.title)
        XCTAssertTrue(source("App/Shared/Mac/MacBookInspector.swift").contains("if !draft.series.trimmingCharacters(in: .whitespaces).isEmpty || !draft.seriesIndex.isEmpty {"),
                      "La ficha no muestra «Número en la serie» sin serie")
        XCTAssertTrue(source("App/Shared/Mac/MacBookTable.swift").contains("min: Theme.Mac.authorColumn"), "El autor no se corta con la ficha abierta")
        XCTAssertFalse(source("App/Shared/Design/Components/SecondaryActions.swift").contains("\" Más\""), "Un «Más» suelto no dice qué abre: «Leer más»")
        XCTAssertTrue(source("App/Shared/Mac/MacBookTable.swift").contains("row.state == .toRead ? .quiet"), "Lo que casi todas las filas repiten va tenue")
        XCTAssertTrue(source("App/Shared/Mac/MacBookInspector.swift").contains("Menu(\"Cambiar portada\")"), "El botón dice qué hace")
        XCTAssertTrue((try? String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Shared/Design/Components/ReadingJournal.swift"), encoding: .utf8))?.contains("Theme.Mac.weekChartWidth") == true, "La semana de la Mac no se reparte a todo lo ancho")
        XCTAssertTrue(source("App/Shared/Screens/NotebookScreen.swift").contains("SegmentedChoice(options: Part.allCases"), "El Cuaderno de la Mac usa el selector de Buscar")
        XCTAssertTrue(source("App/Shared/Screens/MesaScreen.swift").contains("if !macCard { progressAndActions(book) }"), "En la Mac el libro que lees es una tarjeta: portada a un lado y lo demás al otro")
        XCTAssertTrue(source("App/Shared/Mac/MacDuplicatesView.swift").contains(".frame(maxWidth: Theme.Mac.pageColumn)"))
        XCTAssertTrue(source("App/Shared/Screens/MesaScreen.swift").contains("Theme.Mac.deskHero"), "En la Mac la portada del libro que lees manda")
    }

    /// Perfil del 10 dic 2026 con 5000 libros en la Mac: el código de Gabinete en el hilo principal pasó de
    /// ~4,2 s a ~1,6 s al abrir. Estas son las piezas que lo lograron.
    func testMacBuildsRowsOncePerChange() {
        let sidebar = source("App/Shared/Mac/MacLibraryWindow.swift")
        XCTAssertFalse(sidebar.contains("MacBookTable.rows(library: library, shelf: shelf)."),
                       "La barra lateral no vuelve a armar los renglones: usa los compartidos")
        XCTAssertTrue(sidebar.contains("MacBookTable.rows(library: library, shelf: shelf, version: shelfVersion)"))
        XCTAssertTrue(source("App/Shared/Mac/MacBookTable.swift").contains("if let rows = SharedRows.last, SharedRows.key == key { return rows }"))
        XCTAssertTrue(source("App/Shared/Mac/MacBookRow.swift").contains("final class MacBookRow"),
                      "Ordenar mueve referencias, no copias del libro entero")
    }

    func testSidebarMenuNeverAsksTheDisk() {
        let sidebar = source("App/Shared/Mac/MacLibraryWindow.swift")
        XCTAssertFalse(sidebar.contains("if section == .all { return library.incompleteBooks() }"),
                       "El menú se arma al dibujar: contar incompletos no pregunta al disco por cada portada")
        XCTAssertTrue(sidebar.contains("let matcher = shelf.matcher"), "Contar un estante lee su búsqueda una vez")
    }

    func testAnnotationsLoadOffTheMainThreadAtLaunch() {
        XCTAssertTrue(source("App/Shared/Reader/AnnotationStore.swift").contains("static let shared = AnnotationStore(readInBackground: true)"))
    }

    func testShelfDiskKeyIsPlainText() {
        XCTAssertFalse(source("App/Shared/AppModel.swift").contains("$0.file?.path"),
                       "La llave de «¿cambió el disco?» no pide URL.path de cada libro")
    }

    /// Elegir otra portada no cambia los datos del libro: sin este aviso la ficha seguía con la de antes
    /// (10 dic 2026, la portada de internet elegida en la Mac no aparecía).
    func testNewCoverRebuildsShelf() {
        XCTAssertTrue(source("App/Shared/Library/LibraryStore.swift").contains("@Published var coverWrites"))
        XCTAssertTrue(source("App/Shared/AppModel.swift").contains("self.library.$coverWrites.dropFirst()"),
                      "Una portada nueva también rehace el estante")
    }

    func testShelfRebuildsOnlyWhenBooksChange() {
        let model = source("App/Shared/AppModel.swift")
        XCTAssertFalse(model.contains("objectWillChange.sink { [weak self] _ in self?.scheduleShelfRebuild() }"),
                       "Un aviso cualquiera de la biblioteca no rehace el estante")
        XCTAssertTrue(model.contains("self.library.$books.dropFirst().sink"), "Lo rehacen los libros")
        // Pasar de página con el libro abierto no toca el estante; al cerrarlo se pone al día.
        XCTAssertTrue(model.contains("guard openBook == nil else { return }"))
        XCTAssertTrue(model.contains("shelfIndex[id.uuidString]"), "Un libro se busca por id, no recorriendo el estante")
        // La Mesa se calcula al armar el estante, no en cada dibujo.
        XCTAssertTrue(model.contains("private(set) var currentBook: ShelfBook?"))
        XCTAssertTrue(model.contains("private(set) var desk: [ShelfBook]"))
        // Los duplicados se buscan fuera de la pantalla.
        XCTAssertTrue(model.contains("DuplicateFinder.groups(books, dismissed: dismissed)"))
        XCTAssertFalse(model.contains("library.duplicateGroups()"))
        // Las portadas no se vuelven a dibujar con un aviso: aparte, comparables y sin observar al modelo.
        XCTAssertTrue(source("App/Shared/Screens/LibraryScreen.swift").contains("struct LibraryCovers: View, Equatable"))
        XCTAssertTrue(source("App/Shared/Screens/LibraryScreen.swift").contains(".equatable()"))
        XCTAssertFalse(source("App/Shared/Library/DeviceCopyMenu.swift").contains("@EnvironmentObject"),
                       "Lo que va en cada portada no observa al modelo")
        // Ninguna pantalla lee el disco para armar un libro del estante.
        XCTAssertFalse(source("App/Shared/Model/ShelfBook.swift").contains("facts: FileFacts? = nil"))
    }

    func testDismissedDuplicatesStayApartQuickly() {
        // Con muchas parejas descartadas cada una sigue aparte (ya no se recorren todas en cada unión).
        var books: [Book] = []
        for index in 0..<600 {
            books.append(Book(title: "Rayuela \(index / 2)", authors: ["Julio Cortázar"]))
        }
        let dismissed = Set(stride(from: 0, to: books.count, by: 2).map { DuplicateFinder.Pair(books[$0].id, books[$0 + 1].id) })
        XCTAssertTrue(DuplicateFinder.groups(books, dismissed: dismissed).isEmpty)
        XCTAssertEqual(DuplicateFinder.groups(books).count, 300)
    }

    // MARK: Regla 2

    func testSearchUsesFoldedKeysOffTheScreen() {
        let book = Book(title: "Rayuela", authors: ["Julio Cortázar"], tags: ["Novela"])
        let key = LibraryQuery.searchKey(book)
        for text in ["cortazar", "autor:julio cortázar", "rayuela novela", "serie:x", "otro"] {
            let query = LibraryQuery(text)
            XCTAssertEqual(query.matches(book, key: key), query.matches(book), text)
        }
        let search = source("App/Shared/Screens/SearchScreen.swift")
        XCTAssertTrue(search.contains("model.library.searchKeys()") && search.contains("Task.detached(priority: .userInitiated) { Self.search(term, in: corpus) }"))
        let table = source("App/Shared/Mac/MacBookTable.swift")
        XCTAssertTrue(table.contains("library.searchKeys()"), "La tabla de la Mac también usa lo ya plegado")
        XCTAssertTrue(table.contains("cache.rows(base: base, query: searchTerm)"), "Y filtra cuando dejas de teclear")
        XCTAssertFalse(LibraryQuery.fold("Á").isEmpty)
        let core = try? String(contentsOf: DesignRulesTests.root
            .appendingPathComponent("Packages/LectoraCore/Sources/LectoraCore/Catalog/LibraryQuery.swift"), encoding: .utf8)
        XCTAssertFalse(core?.contains("locale: Locale(identifier:") ?? true, "Un solo Locale para plegar")
    }

    /// La primera búsqueda responde como las demás (Fer, 13 dic 2026: «lo primero que buscas se tarda muchísimo»):
    /// con 5000 libros se filtra sobre las llaves ya plegadas; las llaves se pliegan fuera de la pantalla al abrir Buscar;
    /// los libros encontrados se dibujan por tandas (no mil filas de golpe con la primera letra) y el Intro no
    /// vuelve a buscar en el hilo de la pantalla.
    func testFirstSearchIsAsFastAsTheRest() {
        let books = (0..<5000).map { Book(title: "Título \($0) de la Ciudad", authors: ["Autora Ñandú \($0 % 300)"], tags: ["Novela"]) }
        let keys = Dictionary(books.map { ($0.id, LibraryQuery.searchKey($0)) }, uniquingKeysWith: { first, _ in first })
        for text in ["c", "ci", "ciudad", "ciudad 42", "nandu"] {
            let query = LibraryQuery(text)
            _ = books.filter { query.matches($0, key: keys[$0.id] ?? "") }
        }
        XCTAssertEqual(books.filter { LibraryQuery("ciudad 42").matches($0, key: keys[$0.id] ?? "") }.count, books.filter(LibraryQuery("ciudad 42").matches).count,
                       "Con las llaves ya plegadas encuentra lo mismo")
        let search = source("App/Shared/Screens/SearchScreen.swift")
        XCTAssertTrue(search.contains("await model.library.warmSearchKeys()"), "Las llaves se pliegan fuera de la pantalla al abrir Buscar")
        XCTAssertTrue(search.contains("found.books.prefix(Theme.Reader.foundBooks)") && search.contains("LazyVStack"),
                      "La primera letra no dibuja toda la biblioteca de golpe")
        XCTAssertFalse(search.contains("found ?? Self.search("), "El Intro no busca otra vez en el hilo de la pantalla")
        XCTAssertTrue(source("App/Shared/Library/LibraryStore.swift").contains("func warmSearchKeys() async"))
    }

    // MARK: Regla 3

    func testNothingAnimatesForeverOrWaitsToShow() {
        for file in DesignRulesTests.sources("App") {
            XCTAssertFalse(file.lines.contains { $0.contains("repeatForever") }, "\(file.path): nada se anima para siempre")
            let text = file.lines.joined(separator: "\n")
            let caches = text.components(separatedBy: "= NSCache<").count - 1
            let limits = text.components(separatedBy: "totalCostLimit").count - 1
            XCTAssertGreaterThanOrEqual(limits, caches, "\(file.path): toda caché con tope")
        }
        XCTAssertFalse(source("App/Shared/Reader/ReaderController.swift").contains("openSettle"),
                       "El libro se enseña con su primera página, sin espera fija")
        XCTAssertFalse(source("App/Shared/Reader/PDFDocumentScreen.swift").contains("thumbnails = [:]"),
                       "Las miniaturas sueltan las más lejanas, no todas")
        XCTAssertTrue(source("App/Shared/Reader/PDFDocumentScreen.swift").contains("keepNearest("))
        XCTAssertTrue(source("App/Shared/Design/CoverView.swift").contains("CoverImaging.pixels(forHeight:"),
                      "Las portadas se descifran al tamaño en que se dibujan")
    }
}
