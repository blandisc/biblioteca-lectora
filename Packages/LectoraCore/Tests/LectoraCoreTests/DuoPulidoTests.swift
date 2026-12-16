import Foundation
import XCTest
@testable import LectoraCore

/// El pulido de la Mesa y el lector en el iPhone Duo usándolo a mano (1 dic 2026): lo que Fernando vio al
/// abrir la app y las capturas fijas no mostraban. Cada prueba falla si la decisión se deshace.
final class DuoPulidoTests: XCTestCase {
    private func source(_ name: String) -> String {
        DesignRulesTests.sources("App/Shared").first { $0.path.hasSuffix("/" + name) }?.text ?? ""
    }

    private func flat(_ text: String) -> String { text.filter { !$0.isWhitespace } }

    /// M-1: abierta, la Mesa es solo Mesa en las dos páginas; el Diario se abre desde «Esta semana».
    func testDeskIsOnlyDeskWhenOpen() {
        let desk = source("MesaScreen.swift")
        XCTAssertFalse(desk.contains("FoldSplit("), "La Mesa ya no reparte el pliego con el Diario")
        XCTAssertTrue(desk.contains("NavigationStack(path: $path)"))
    }

    /// M-3: arriba, bajo la hora, el papel se desvanece en lugar de cortar lo que pasa por debajo.
    func testClockFadesIntoPaper() {
        XCTAssertTrue(source("Components.swift").contains(".modifier(ClockFade(shown: !inFoldList))"))
        XCTAssertTrue(DesignRulesTests.piece("PaperFade").contains("toward"), "Un solo fundido de papel para la app y el lector")
    }

    /// L-1: abierto y acostado el libro va en dos páginas; Continuo vuelve al doblarlo o girarlo, sin perder
    /// lo que elegiste. L-2: en continuo, el pie y su fundido salen solo con los controles.
    func testOpenBookIsAlwaysTwoPages() {
        let appearance = flat(source("ReaderAppearance.swift"))
        XCTAssertTrue(appearance.contains(flat("static func spreadOnly(in window: WindowLayout) -> Bool { window.fold?.axis == .vertical }")))
        let reader = source("ReaderView.swift")
        XCTAssertTrue(reader.contains("ReaderFlow.shown(chosenFlow, in: window)"), "Lo elegido se guarda; lo que se ve depende de la ventana")
        XCTAssertTrue(reader.contains("flow != .scrolled"), "L-2: en continuo, sin pie fijo")
    }

    /// A-1: «Aa» es una sola columna; ancha, se extiende (las letras en un renglón, la muestra sobre el
    /// nombre) en vez de partirse en dos. La ✕ va en el renglón de «Letra», sin barra vacía arriba.
    func testAppearanceOpensWhole() {
        let appearance = source("ReaderAppearance.swift")
        XCTAssertTrue(appearance.contains("panelWidth >= Theme.Size.appearanceWide"))
        XCTAssertFalse(appearance.contains("HStack(alignment: .top, spacing: Theme.Space.xl)"), "Dos columnas otra vez")
        XCTAssertFalse(appearance.contains("NavigationStack"), "Una barra vacía sobre «Letra»")
        // 8 dic 2026: en el iPhone «Más ajustes» quedaba bajo la orilla. La página principal mide unos 760 pt
        // (con el modo tinta prendido y su nota); con el tope de la ventana abre entera en un iPhone de 874.
        let theme = source("Theme.swift")
        func share(_ name: String) -> CGFloat {
            let line = theme.components(separatedBy: "\n").first { $0.contains("static let \(name): CGFloat = ") } ?? ""
            return CGFloat(Double(line.components(separatedBy: "= ").last?.trimmingCharacters(in: .whitespaces) ?? "") ?? 0)
        }
        for opener: CGFloat in [874, 956] {
            XCTAssertFalse(WindowLayout.peekSheet(content: 760, opener: opener, share: share("peekSheetShare")).tall,
                           "«Aa» no abre entera en una ventana de \(opener)")
        }
        XCTAssertFalse(WindowLayout.peekSheet(content: 560, opener: 678, share: share("peekSheetShareSmall")).tall)
        // El modo tinta se encuentra en la página principal, bajo los fondos, y en la hoja del PDF y el cómic.
        XCTAssertTrue(appearance.contains("InkModeControls(note: InkMode.keepsYourChoice"))
        XCTAssertTrue(source("ReadLookSheet.swift").contains("InkModeControls("))
        // La página principal: secciones con aire de una fila, no de una pantalla.
        XCTAssertTrue(appearance.contains("VStack(alignment: .leading, spacing: Theme.Space.l) {"))
    }

    /// El modo tinta del PDF y el cómic: hoja pura, cambio al instante y controles planos (ET1).
    func testInkReachesPDFAndComic() {
        let pdf = source("PDFDocumentScreen.swift")
        XCTAssertTrue(pdf.contains("instant: inkOn"), "La hoja del PDF cambia sin deslizarse")
        XCTAssertTrue(pdf.contains("usePageViewController(carousel)"))
        XCTAssertTrue(pdf.contains(".environment(\\.plainSurfaces, ink.plainSurfaces)"))
        let comic = source("ComicScreen.swift")
        XCTAssertTrue(comic.contains(".animation(Theme.Motion.unlessReduced(Theme.Motion.comic(fades), inkOn), value: reader.page)"))
        XCTAssertTrue(comic.contains("plainSurfaces"))
    }

    /// Abierto, nada reserva el ancho de la columna de iOS en la página de la izquierda, y la lista llega
    /// hasta el pliegue (iOS le daba 84 pt de margen de su columna).
    func testOpenPagesReachTheFold() {
        let layout = source("Layout.swift")
        XCTAssertFalse(layout.contains("evenInset"))
        XCTAssertTrue(layout.contains(".navigationSplitViewColumnWidth(Self.listWidth(window))"))
    }

    /// Regla: el nombre de un mosaico nunca termina en «…» (va en dos renglones) y los mosaicos de una fila
    /// miden lo mismo, con el ícono a la misma altura («Sin anim…», A-1).
    func testTileNamesNeverTruncate() {
        let tile = DesignRulesTests.piece("IconTile")
        XCTAssertTrue(tile.contains(".lineLimit(Theme.Size.labelLines)"))
        XCTAssertFalse(tile.contains(": 1)"), "Un renglón con «…» otra vez")
        XCTAssertTrue(tile.contains("maxHeight: .infinity"), "Llena el alto de su fila")
        XCTAssertTrue(DesignRulesTests.piece("AdaptiveStack").contains(".fixedSize(horizontal: false, vertical: true)"),
                      "La fila mide lo que su mosaico más alto")
        // El nombre de un libro bajo su portada, también: «Don Quijote de la…» con el Duo cerrado (1 dic 2026).
        let theme = source("Theme.swift")
        XCTAssertTrue(theme.contains("static let coverCaptionLines = 2"), "LB-A (10 dic 2026): dos renglones, con la letra un paso más chica")
        XCTAssertTrue(DesignRulesTests.piece("CoverCell").contains("Theme.Size.coverCaptionLines"))
    }

    /// Regla: mientras un panel tapa una página, la barra de pestañas se hace a un lado, como con una hoja
    /// de iOS. Media barra quedaba en la página atenuada, cortada por el pliegue (#6).
    func testTabBarStepsAsideForPanels() {
        let components = flat(source("Components.swift"))
        XCTAssertTrue(components.contains(flat(".toolbar(covered || host?.shown != nil ? .hidden : .automatic, for: .tabBar)")))
        XCTAssertTrue(source("Layout.swift").contains(".transformPreference(PanelCoversKey.self)"))
    }

    /// Regla: una fila con portada deja aire para la portada y su sombra; con el de una fila de texto la
    /// portada de «Don Quijote» casi pisaba la raya en Buscar (1 dic 2026).
    func testCoverRowsBreathe() {
        let row = DesignRulesTests.piece("BookRow")
        XCTAssertTrue(source("LibraryScreen.swift").contains("libraryList: true"))
        XCTAssertTrue(row.contains("Text(book.author)") && row.contains("ViewThatFits(in: .horizontal)"))
        XCTAssertTrue(flat(row).contains("ifbook.isReading{ThinProgress(value:book.progress)"))
        XCTAssertTrue(row.contains("Text(book.progress.percentText)") && row.contains(".accessibilityHidden(true)"))
        let components = source("Components.swift")
        for row in components.components(separatedBy: "\nstruct ").dropFirst()
        where (row.contains("CoverView(") || row.contains("CandidateCover(")) && row.contains("Hairline()") {
            XCTAssertFalse(row.contains("Space.rowY)"), "\(row.prefix(30)): una fila con portada usa coverRowY")
            XCTAssertTrue(row.contains("Space.coverRowY"), "\(row.prefix(30))")
        }
    }

    /// Regla (guía de Apple para el Duo): salir de algo desde una barra es la ✕ o la flecha con su nombre,
    /// nunca solo texto; un botón de solo texto no pasa a la columna de iOS.
    func testBarExitsCarryASymbol() {
        XCTAssertTrue(DesignRulesTests.piece("CloseButton").contains("Label(label, systemImage: symbol)"))
        for file in DesignRulesTests.sources("App/Shared") {
            for exit in ["BarButton(\"Cerrar", "BarButton(\"Volver", "BarButton(\"Dejar"] {
                XCTAssertFalse(file.text.contains(exit), "\(file.path): \(exit)…» va como CloseButton(style: .bar)")
            }
        }
    }

    /// D-9B y D-10C: Biblioteca, Cuaderno, Buscar y Ajustes usan la lista | detalle de Apple (`NavigationSplitView`),
    /// no nuestras dos pilas (`FoldSplit`, que ya no existe). La lista llega a su página (al pliegue), sin el botón de
    /// esconderla, y en una columna (un iPhone, el Duo cerrado) es la pila de siempre: al volver se ve la lista.
    /// 2 dic 2026: Ajustes se abre con `settingsSheet` (hoja de iOS, o una página del Duo) y es una sola columna.
    /// A lo ancho de las dos páginas, con dos columnas adentro, no dejaba entrar a nada y daba el destello gris.
    func testSettingsIsOneColumnInAppleSheet() {
        let settings = source("SettingsScreen.swift")
        XCTAssertFalse(settings.contains("NativeSplit("), "Ajustes volvió a tener dos columnas")
        // AJ1: el mismo engrane en las cuatro pestañas (la Mesa lo lleva en su encabezado).
        for screen in ["LibraryScreen.swift", "NotebookScreen.swift", "SearchScreen.swift", "Components.swift"] {
            XCTAssertTrue(source(screen).contains("SettingsButton("), "\(screen) no lleva el engrane de Ajustes")
        }
        XCTAssertTrue(settings.contains("content.sidePanel(isPresented: $isPresented) {"), "Ajustes se abre en una página, no a lo ancho")
        for file in DesignRulesTests.sources("App/Shared") where file.text.contains("SettingsScreen()") && !file.path.hasSuffix("SettingsScreen.swift") {
            XCTAssertFalse(file.text.contains("wholeWindow: true) { SettingsScreen()"), "\(file.path) abre Ajustes a lo ancho de las dos páginas")
            XCTAssertFalse(file.text.range(of: #"sidePanel\([^)]*\)\s*\{\s*SettingsScreen\(\)"#, options: .regularExpression) != nil,
                           "\(file.path) abre Ajustes por su cuenta: usa settingsSheet")
        }
    }

    /// DU1 (2 dic 2026): dos columnas solo acostado (cada una en su página); de pie, una a todo lo largo, porque
    /// el pliegue las partía por la mitad. Buscar siempre en una: lo que abre cambia de forma en cada toque.
    func testTwoColumnsOnlyLyingDown() {
        XCTAssertTrue(source("Layout.swift").contains("sizeClass == .regular && window.size.width > window.size.height"),
                      "De pie, dos columnas quedan partidas por el pliegue")
        XCTAssertTrue(source("SearchScreen.swift").contains("NativeSplit(path: $path, columns: false)"), "Buscar va en una columna")
    }

    func testListsUseAppleSplit() {
        for screen in ["LibraryScreen.swift", "NotebookScreen.swift", "SearchScreen.swift"] {
            XCTAssertTrue(source(screen).contains("NativeSplit("), "\(screen) va con la pieza de Apple")
        }
        for file in DesignRulesTests.sources("App/Shared") {
            XCTAssertFalse(file.text.contains("FoldSplit("), "\(file.path) volvió a nuestras dos pilas")
        }
        let layout = source("Layout.swift")
        let split = layout.components(separatedBy: "struct NativeSplit").dropFirst().first?
            .components(separatedBy: "\nstruct ").first ?? ""
        XCTAssertTrue(split.contains("NavigationSplitView("))
        XCTAssertTrue(split.contains(".navigationSplitViewColumnWidth(Self.listWidth(window))"), "La lista mide su página")
        XCTAssertTrue(split.contains(".toolbar(removing: .sidebarToggle)"), "Sin el botón de esconder la lista")
        XCTAssertTrue(split.contains("if split {"), "En una columna, la pila de siempre")
        // Tocar en la lista lo que ya está abierto a la derecha no lo deja también en la lista (la nota en las dos
        // páginas, D-10C): la lista se vuelve a leer.
        XCTAssertTrue(split.contains("if picked == path { path = NavigationPath() }"), "Lo tocado se queda en la lista")
    }

    /// Regla (D-10C): lo que se abre a la derecha cambia de verdad al tocar otra cosa en la lista y no trae el botón
    /// de iOS para esconder la lista. Cada pantalla que se abre lleva su identidad (`.id`: si no, iOS reusaba la
    /// nota de antes y la derecha no cambiaba) y `.openedPage()` (si no, el botón reaparecía en la barra de la lista).
    func testOpenedPagesChangeAndHideTheListButton() {
        let lines = source("Components.swift").components(separatedBy: "\n").filter { $0.contains(".navigationDestination(for:") }
        XCTAssertFalse(lines.isEmpty, "No encontré lo que se abre en .screen()")
        for line in lines {
            XCTAssertTrue(line.contains(".openedPage()"), "Se abre sin .openedPage(): \(line)")
            XCTAssertTrue(line.contains(".id(") || line.contains("{ _ in"), "Se abre sin su identidad (.id): \(line)")
        }
        let settings = source("SettingsScreen.swift").components(separatedBy: "func settingsPages").dropFirst().first?
            .components(separatedBy: "\n}\n").first ?? ""
        XCTAssertTrue(settings.contains(".openedPage()"), "Ajustes: sus páginas se abren sin .openedPage()")
        XCTAssertTrue(settings.contains(".id(page)"), "Ajustes: la página de la derecha no cambia al tocar otra")
    }

    /// Regla (D-10C): un formulario deja libre lo que ocupa el sistema a cada lado. En la página derecha del Duo
    /// abierto, la tarjeta de Readwise llegaba bajo la ✕ y la de Reglas se metía bajo la lista.
    func testFormsStayClearOfTheSystemStrips() {
        let components = flat(source("Components.swift"))
        XCTAssertTrue(components.contains(flat(".modifier(FormMargins())")))
        XCTAssertTrue(components.contains(flat(".contentMargins(.leading, Theme.Space.gutter + insets.leading, for: .scrollContent)")))
        XCTAssertTrue(components.contains(flat(".contentMargins(.trailing, Theme.Space.gutter + insets.trailing, for: .scrollContent)")))
        XCTAssertFalse(components.contains(flat(".contentMargins(.horizontal, Theme.Space.gutter, for: .scrollContent)")),
                       "El margen de un formulario sin las franjas del sistema")
    }

    /// Abierto de pie, ninguna pantalla se parte en dos mitades pegadas: la ficha junto a la lista tapaba su
    /// título y su autor en el pliegue (1 dic 2026), como la Mesa antes de M-2. Solo a medio abrir.
    func testOpenStandingIsOneScroll() {
        let spread = source("Layout.swift")
        XCTAssertTrue(spread.contains("var halves: Bool? = nil"), "Por omisión, Spread sigue la regla")
        XCTAssertTrue(spread.contains("if halves == true,"), "Nunca dos pantallas arriba/abajo por sí solo, ni a medio abrir (3 dic 2026)")
        XCTAssertFalse(spread.contains("halves: Bool = true"), "Ninguna entrada a Spread fuerza las dos mitades")
        XCTAssertTrue(source("BookDetailScreen.swift").contains("if window.isShort || window.tabletop || typeSize.isAccessibilitySize {"),
                      "A medio abrir, la ficha pone la portada chica junto al título, que cabe arriba del pliegue")
        for screen in ["MesaScreen.swift", "BookDetailScreen.swift", "DiaryScreen.swift", "WelcomeScreen.swift"] {
            XCTAssertFalse(source(screen).contains("halves: true"), "\(screen) no fuerza las dos mitades")
        }
    }

    /// E-1B, pieza 1 (1 dic 2026): dónde está la bisagra y si está doblada lo dice iOS
    /// (`ReservedRegion` de tipo `.division`); nada lo deduce del tamaño ni escucha la bisagra aparte.
    func testHingeComesFromApple() {
        let layout = source("Layout.swift")
        XCTAssertTrue(flat(layout).contains("reservedRegions(kind:.division"), "El pliegue sale de la división de iOS")
        for guess in ["UIHingeInteraction", "ScreenProbe", "foldMinSide"] {
            for file in DesignRulesTests.sources("App/Shared") where file.text.contains(guess) {
                XCTFail("\(file.path) vuelve a adivinar la bisagra con \(guess)")
            }
        }
        let core = try? String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../Sources/LectoraCore/Layout/WindowLayout.swift").standardized, encoding: .utf8)
        XCTAssertFalse(core?.contains("foldMinSide") ?? true, "WindowLayout no deduce el pliegue del tamaño")
    }

    /// Pieza de Apple (1 dic 2026): con la barra apretada (Duo cerrado, nombre largo), iOS manda al «…»
    /// lo que sobra; la acción de la pantalla («Editar», «Guardar la nota») se queda a la vista.
    func testScreenActionStaysInBar() {
        let components = flat(source("Components.swift"))
        let action = components.components(separatedBy: "structScreenAction").dropFirst().first?
            .components(separatedBy: "extensionToolbarContent").first ?? ""
        XCTAssertEqual(action.components(separatedBy: ".staysInBar()").count - 1, 2,
                       "La acción de la pantalla se queda en la barra en el iPhone y en la Mac")
        XCTAssertTrue(components.contains("visibilityPriority(.high)"), "Se queda con la prioridad de Apple")
    }

    /// Pieza de Apple (1 dic 2026): «En la mesa» se acomoda manteniendo apretada una portada y
    /// arrastrándola (`reorderable()` de iOS 27); el orden lo guarda `DeskOrder`.
    func testDeskCanBeArrangedByDragging() {
        let mesa = flat(source("MesaScreen.swift"))
        XCTAssertTrue(mesa.contains(".reorderableItems()"), "Las portadas de la Mesa se arrastran")
        XCTAssertTrue(mesa.contains("model.moveOnDesk("), "Al soltar, la Mesa guarda tu orden")
    }

    /// Deslizar la fila (iOS 27): sin el contenedor, `swipeActions` fuera de `List` no hace nada. Toda pantalla
    /// con filas que se deslizan marca su lista; y borrar una nota deslizándola se pregunta antes.
    func testSwipedRowsLiveInASwipeContainer() {
        let notebook = flat(source("NotebookScreen.swift"))
        XCTAssertTrue(notebook.contains(".swipeActions("), "Las notas y los subrayados se deslizan")
        XCTAssertEqual(notebook.components(separatedBy: ".swipeActions(").count,
                       notebook.components(separatedBy: ".swipeableRows()").count,
                       "Cada lista con filas que se deslizan lleva .swipeableRows()")
        XCTAssertTrue(notebook.contains("item:$deleting"), "Borrar una nota deslizándola se pregunta antes")
        XCTAssertEqual(notebook.components(separatedBy: ".swipeActions(").count,
                       notebook.components(separatedBy: "SwipeRowAction(").count,
                       "Lo que sale al deslizar es la pieza SwipeRowAction (con su color), nunca un Button suelto")
    }

    /// Con el Duo abierto, tocar algo en la lista de un pliego lo abre a la derecha sin que la lista se mueva:
    /// con `NavigationLink` la lista empujaba lo tocado un instante y se veía gris (1 dic 2026). Las pantallas
    /// que son lista de un pliego usan `FoldLink`.
    func testFoldListsNeverPushThemselves() {
        for screen in ["LibraryScreen.swift", "SearchScreen.swift", "NotebookScreen.swift"] {
            XCTAssertFalse(source(screen).contains("NavigationLink(value:"), screen)
        }
    }

    /// Las dos comillas de «Donde lo dejaste» son del mismo color.
    func testHangingQuoteClosesInTheSameColor() {
        let components = source("Components.swift")
        XCTAssertTrue(components.contains("Text(Found.marked(Self.unquoted(text), match) + Self.closingQuote)"))
        XCTAssertTrue(components.contains("quote.foregroundColor = Theme.highlight"))
    }

    /// Una ✕ junto a un rótulo nunca roza lo de abajo: el renglón mide lo que el botón (el de «Letra» colgaba
    /// 18 pt y casi tocaba los mosaicos con el Duo abierto, 1 dic 2026). Los botones de arriba del lector
    /// dejan arriba el mismo aire que a los lados.
    func testCloseButtonsKeepTheirAir() {
        XCTAssertTrue(source("Theme.swift").contains("static let chromeEdge: CGFloat = 16"))
    }

    /// «Aa» nunca se desplaza si todo cabe: con el Duo abierto de pie sube sobre el pliegue lo que mide
    /// (en vez de partirse en dos columnas) y acostado no rebota (Fernando, 1 dic 2026).
    func testAppearanceGrowsInsteadOfScrolling() {
        // El libro usa la tarjeta de PDF y cómic (`readSheet`, 6 dic 2026).
        let panel = source("ReadSheet.swift")
        XCTAssertTrue(panel.contains(".scrollBounceBehavior(.basedOnSize)"))
        XCTAssertTrue(panel.contains("WindowLayout.peekSheet(content: height, opener: openerHeight, share: share)"),
                      "Como hoja abre a lo que mide; solo si no cabe se desplaza")
    }

    /// Abierto de pie, «Aa» del libro, del PDF y del cómic es la hoja de iOS, como en el iPhone: de su alto,
    /// con asa, y el libro a la vista arriba. La tarjeta en la mitad de abajo (`HalfCard`) se sentía «una
    /// tarjeta en una partición rara» (Fernando, 7 dic 2026).
    func testOpenStandingAaIsTheNativeSheet() {
        XCTAssertEqual(PanelPlacement.choose(fold: .horizontal, sideBySide: false, lowerHalf: true, beside: false,
                                             typing: false, toolsTallSheet: false, toolsAsSheets: false), .sheet)
        let layout = source("Layout.swift")
        XCTAssertFalse(layout.contains("HalfCard") || layout.contains("livePreview"), "Sin tarjeta propia en la mitad de abajo")
        for screen in ["ReaderView.swift", "PDFDocumentScreen.swift", "ComicScreen.swift"] {
            XCTAssertFalse(source(screen).contains("livePreview"), screen)
        }
        let card = source("ReadSheet.swift")
        XCTAssertTrue(card.contains(".presentationDetents(detents, selection: $detent)"), "De su alto")
        XCTAssertTrue(card.contains(".presentationDragIndicator(.visible)"), "Con su asa")
    }
}
