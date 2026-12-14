import XCTest
import LectoraCore

/// Regla: un PDF se lee como un libro (se desliza, se selecciona, se subraya y se busca); el lector
/// de cuadros es solo para cómics, y se pide desde «Aa» (PD1, 3 dic 2026).
final class PDFReadsLikeABookTests: XCTestCase {
    private func text(_ path: String) -> String {
        DesignRulesTests.sources("App").first { $0.path == path }?.lines.joined(separator: "\n") ?? ""
    }

    func testPDFOpensInTheDocumentReader() {
        let router = text("App/Shared/Reader/BookReader.swift")
        XCTAssertTrue(router.contains("PDFDocumentScreen("), "Un PDF va primero al lector de documento")
        let screen = text("App/Shared/Reader/PDFDocumentScreen.swift")
        XCTAssertTrue(screen.contains("SelectionAction.highlight"), "En un PDF se subraya")
        XCTAssertTrue(screen.contains("FindString("), "Y se busca adentro")
        XCTAssertTrue(screen.contains("Leer como cómic"), "El cómic se pide desde «Aa»")
    }

    /// PM1 (4 dic 2026): el PDF tiene los mismos controles que un libro: marcador arriba y abajo el
    /// panel de vidrio con índice, lupa, «Aa», la barra y «Pág. x de y». Y su «Aa» elige vista y fondo.
    func testPDFControlsMatchTheBook() {
        let screen = text("App/Shared/Reader/PDFDocumentScreen.swift")
        for piece in ["BookmarkGlyph(", "PageScrubber(", "Theme.Size.readingPanel", "Theme.Reader.panelInset", "Pág. "] {
            XCTAssertTrue(screen.contains(piece), "Al PDF le falta lo del libro: \(piece)")
        }
        // Pone y quita con la pieza compartida con el cómic (`togglePageBookmark`), que añade y quita.
        let store = text("App/Shared/Library/LibraryStore.swift")  // con sus extensiones
        let toggle = store.components(separatedBy: "func togglePageBookmark(").dropFirst().first ?? ""
        XCTAssertTrue(screen.contains("togglePageBookmark(") && screen.contains("removeBookmark(")
                      && toggle.contains("addBookmark(") && toggle.contains("removeBookmark("), "En un PDF se ponen y quitan marcadores")
        XCTAssertTrue(screen.contains(".twoUp") && screen.contains(".singlePageContinuous"), "Hoja por hoja, dos hojas y seguido")
        XCTAssertTrue(screen.contains("PDFKind.panelSamplePages("), "El cómic se comprueba una vez, en unas cuantas hojas")
    }

    /// 4 dic 2026: el cómic se cerraba sin memoria al pasar a página completa. Una página nunca se
    /// dibuja más grande que `comicLongestSide` y las miniaturas tienen tope.
    func testComicPagesHaveAMemoryCap() {
        let pages = text("App/Shared/Reader/ComicPages.swift")
        XCTAssertTrue(pages.contains("Theme.Reader.comicLongestSide"), "Página de cómic sin tope de tamaño")
        let screen = text("App/Shared/Reader/ComicScreen.swift")
        XCTAssertTrue(screen.contains("Theme.Reader.comicThumbsKept"), "Miniaturas sin tope")
        XCTAssertTrue(screen.contains("ReadLookSheet("), "Las opciones del cómic van en la hoja «Cómo se lee», como en un libro")
        let pdf = text("App/Shared/Reader/PDFDocumentScreen.swift")
        XCTAssertTrue(pdf.contains("ReadLookSheet("), "El PDF usa la misma hoja: pestañas Página y Cómic (TB2)")
        let sheet = text("App/Shared/Reader/ReadLookSheet.swift")
        XCTAssertTrue(sheet.contains("ReadTabs("), "La hoja empieza en «Leer como», con sus dos tarjetas")
    }

    /// PM-A (Fer, 9 dic 2026): el «Aa» del PDF y del cómic se siente del mismo libro: las mismas barras con
    /// íconos, el mismo «Más ajustes ›» al pie y nada de mosaicos propios.
    func testPDFLookSheetSpeaksTheBooksLanguage() {
        let sheet = text("App/Shared/Reader/ReadLookSheet.swift")
        let book = text("App/Shared/Reader/ReaderAppearance.swift")
        for piece in ["SegmentedChoice(", "MoreSettingsRow(", "MoreSettingsHeader", "InkModeControls("] {
            XCTAssertTrue(sheet.contains(piece), "El «Aa» del PDF no usa \(piece) como el del libro")
            XCTAssertTrue(book.contains(piece), "El «Aa» del libro no usa \(piece)")
        }
        XCTAssertFalse(sheet.contains("IconTile("), "El «Aa» del PDF volvió a los mosaicos propios")
    }

    /// 4 dic 2026: con un PDF de varios GB la app se cerraba al abrir la hoja: el PDF estaba abierto dos
    /// veces. Un PDF se abre una sola vez y la app pide el espacio grande de memoria.
    /// 5 dic 2026: el PDF no se aleja más que la página entera (se veía diminuta y rebotaba); en «Seguido» la
    /// barra de abajo sí mueve la página; lo que baja de iCloud llena su anillo, sin girar ni renglón de velocidad.
    func testPDFZoomScrubAndDownloadRing() {
        let pdf = text("App/Shared/Reader/PDFDocumentScreen.swift")
        XCTAssertTrue(pdf.contains("view.minScaleFactor = fit"), "Nunca más chico que la página entera")
        XCTAssertTrue(pdf.contains("PDFDestination(page: target"), "En Seguido, la barra lleva a la página")
        let bar = text("App/Shared/Design/Components.swift")
        XCTAssertTrue(bar.contains(".updating($touching)") && bar.contains("guard !now, dragging else { return }"),
                      "Si iOS cancela el arrastre de la barra, igual va a la hoja donde quedó el dedo")
        XCTAssertTrue(pdf.contains("view.autoScales = true\n        }"), "En Seguido la hoja cabe a lo ancho")
        let ring = text("App/Shared/Library/DownloadCenter.swift")
        XCTAssertFalse(ring.contains("repeatForever") || ring.contains("DownloadStatusText"), "El anillo se llena; no gira")
    }

    /// 6 dic 2026 (revisión de Fable): la tarjeta «Aa» del PDF y del cómic es tarjeta en hoja y en panel,
    /// con el papel del fondo elegido; desplazar adentro no la sube a pantalla completa; «Aa» siempre abre;
    /// Noche no vuelve negativas las fotos; los nombres son los del libro.
    func testReadSheetIsOneFamily() {
        let card = text("App/Shared/Reader/ReadSheet.swift")
        XCTAssertTrue(card.contains(".presentationContentInteraction(.scrolls)"))
        XCTAssertTrue(card.contains("presentationBackground { Theme.paper"), "Un solo papel para libro, cómic y PDF (Fernando, 6 dic 2026)")
        let pdf = text("App/Shared/Reader/PDFDocumentScreen.swift"), comic = text("App/Shared/Reader/ComicScreen.swift")
        XCTAssertTrue(pdf.contains("Button(action: openLook)") && comic.contains("Button(action: openLook)"), "«Aa» siempre abre")
        XCTAssertFalse(pdf.contains("colorInvert()"), "Noche sin negativos")
        XCTAssertFalse(pdf.contains("\"Seguido\"") || comic.contains("\"Seguido\"") || pdf.contains("\"Hoja por hoja\""))
        XCTAssertTrue(comic.contains("if !coachSeen, reader.image != nil, reader.view != .scroll"))
    }

    /// Las dos hojas «Aa» respiran igual: el mismo aire entre secciones y los mismos márgenes.
    func testReadSheetsShareTheirAir() {
        let book = text("App/Shared/Reader/ReaderAppearance.swift"), sheet = text("App/Shared/Reader/ReadLookSheet.swift")
        for rule in ["VStack(alignment: .leading, spacing: Theme.Space.l)", ".padding(.horizontal, Theme.Space.xl)", "AdaptiveStack(rowAlignment: .top)", "SectionHeader(", "SegmentedChoice("] {
            XCTAssertTrue(book.contains(rule) && sheet.contains(rule), "La hoja del PDF y del cómic se arma como la del libro: \(rule)")
        }
        // Las dos son tarjetas: se cierran con su asa, sin ✕, y con el mismo aire abajo (5 dic 2026).
        for hoja in [book, sheet] { XCTAssertFalse(hoja.contains("CloseButton("), "Las hojas «Aa» no llevan ✕") }
        // El mismo aire abajo que a los lados: con menos, el último renglón se pegaba a la esquina (9 dic 2026).
        XCTAssertTrue(sheet.contains(".padding(.bottom, Theme.Space.xl)"), "La hoja cierra con el aire de sus lados")
        // En Noche la hoja también es de noche, y cada círculo de fondo conserva su color.
        XCTAssertTrue(text("App/Shared/Reader/PDFDocumentScreen.swift").contains(".environment(\\.colorScheme, pageScheme)\n    }"))
    }

    /// Pasar de página no rehace el estante entero ni relee el disco de toda la biblioteca.
    func testTurningAPageTouchesOneBook() {
        let store = text("App/Shared/Library/LibraryStore.swift")
        let save = store.components(separatedBy: "func savePosition(").last?.components(separatedBy: "\n    }").first ?? ""
        XCTAssertFalse(save.contains("objectWillChange"), "Guardar dónde vas avisa solo de ese libro")
        XCTAssertTrue(text("App/Shared/AppModel.swift").contains("factsKey"), "El disco se relee solo si cambian los libros")
        XCTAssertTrue(text("App/Shared/Library/CoverImaging.swift").contains("totalCostLimit"), "Las portadas en memoria tienen tope")
        XCTAssertTrue(text("App/Shared/Screens/SearchScreen.swift").contains("searchSettle"), "Buscar espera a que dejes de teclear")
        XCTAssertFalse(text("App/Shared/Reader/ReaderSchemeHandler.swift").contains("Data(contentsOf:"), "El libro se entrega por partes, no entero")
        XCTAssertFalse(text("App/Shared/Model/ShelfBook.swift").contains("cachedSize"), "El tamaño en iCloud se lee fuera de la pantalla")
        let start = store.components(separatedBy: "func startFromThisDevice(").last?.components(separatedBy: "\n    }").first ?? ""
        XCTAssertTrue(start.contains("readCachedCopies"), "Al abrir, el estante sale de lo que ya está en este aparato; iCloud se lee después, sin congelar la ventana")
        XCTAssertTrue(store.contains("booksByID[id]"), "Buscar un libro no recorre toda la biblioteca")
        let settled = store.components(separatedBy: "func settled(").last?.components(separatedBy: "\n    }").first ?? ""
        XCTAssertTrue(settled.contains("isDownloaded"), "Lo que no ha bajado de iCloud no se espera con la ventana abierta")
    }

    /// Regla: los cuadros de un PDF se buscan una sola vez. Cada página se dibuja una vez (los cuadros
    /// salen de esa misma imagen), la que sigue queda lista antes de llegar, y lo que la hoja ya miró se
    /// recuerda para ese libro (4 dic 2026: «siempre está buscando los cuadros»).
    func testPanelsAreFoundOnce() {
        let comic = text("App/Shared/Reader/ComicScreen.swift")
        XCTAssertFalse(comic.contains("pages.panels(target)"), "Los cuadros salen de la página ya dibujada")
        XCTAssertTrue(comic.contains("ready[target]"), "La página que sigue ya está dibujada al llegar")
        let sheet = text("App/Shared/Reader/PDFDocumentScreen.swift")
        XCTAssertTrue(sheet.contains("plan.hasPanels"), "La hoja no vuelve a buscar si ya miró")
    }

    /// Regla: el lector abre el libro una vez y lo que ya no quieres ver no se dibuja. Revisión de tres
    /// revisores, 4 dic 2026.
    func testReaderWorksOnlyForWhatYouSee() {
        let comic = text("App/Shared/Reader/ComicScreen.swift")
        XCTAssertFalse(comic.contains("Task { await open(file) }"), "Abrir va en la vista, no en el init (SwiftUI crea lectores de más)")
        XCTAssertTrue(comic.contains("unless: flag"), "Lo que pasaste rápido no se dibuja en fila")
        XCTAssertTrue(comic.contains("ready[target] = drawn"), "Regresar una página no la vuelve a dibujar")
        XCTAssertFalse(comic.contains("SpatialTapGesture(count: 2)"), "Un toque avanza sin esperar un doble toque")
        XCTAssertTrue(text("App/Shared/Reader/ComicPages.swift").contains("kCGImageSourceThumbnailMaxPixelSize"), "Un CBZ se abre ya reducido")
        let pdf = text("App/Shared/Reader/PDFDocumentScreen.swift")
        XCTAssertFalse(pdf.contains("for index in 0..<document.pageCount"), "Los subrayados no recorren todo el PDF")
        XCTAssertTrue(pdf.contains("model.selection != nil, !searching"), "Buscar no se vuelve «Subrayar»")
        XCTAssertTrue(pdf.contains("beginFindString"), "Buscar no congela la pantalla")
        XCTAssertTrue(pdf.contains("No aparece «"), "Buscar dice cuando no hay resultados")
        XCTAssertTrue(comic.contains(".scrollPosition(id: $visible"), "«Seguido» guarda la página de arriba, no la última que asomó")
        XCTAssertTrue(comic.contains("library.addBookmark"), "Los marcadores del cómic son los de la biblioteca y viajan")
        // La barra de abajo: un solo componente con miniatura, que no rehace el lector al arrastrar.
        XCTAssertTrue(comic.contains("PageScrubber(") && pdf.contains("PageScrubber("), "Cambiar de hoja con la barra enseña la miniatura")
        XCTAssertFalse(comic.contains("ScrubberBar(") || pdf.contains("ScrubberBar("), "Nadie arma su propia barra de hojas")
        XCTAssertTrue(comic.contains(".scrubBubbleHost()") && pdf.contains(".scrubBubbleHost()"), "La miniatura se dibuja encima de todo, no recortada por el panel")
        XCTAssertTrue(comic.contains("isPresented: $reader.cloudFailed") && pdf.contains("isPresented: $model.cloudFailed"), "Si iCloud falla, se puede volver a intentar ahí")
        XCTAssertTrue(comic.contains(".task(id: reader.thumbs[index] == nil)"), "Una miniatura a la vista nunca se queda en blanco")
    }

    /// Un texto con palabras o datos repetidos («de la casa de la») se dibuja completo: cada pedazo
    /// tiene su lugar, nunca su texto como identidad.
    func testRepeatedWordsKeepTheirPlace() {
        for file in ["App/Shared/Design/Components.swift", "App/Shared/Reader/ReaderView.swift"] {
            let source = text(file)
            for pattern in ["ForEach(pairs, id: \\.self)", "ForEach(parts, id: \\.self)", "ForEach(Self.words(text), id: \\.self)", "ForEach(footerShorter, id: \\.self)"] {
                XCTAssertFalse(source.contains(pattern), "\(file): \(pattern)")
            }
        }
    }

    func testCardsReadWellAtRest() {
        let look = text("App/Shared/Reader/ReadLookSheet.swift")
        XCTAssertTrue(look.contains("\"arrow.right\" : \"arrow.left\""), "«Manga» e «Izquierda a derecha» se ven distintos")
        let sheet = text("App/Shared/Reader/ReadSheet.swift")
        XCTAssertTrue(sheet.contains("scrollEdgeEffectStyle(.soft"), "Lo que pasa bajo la orilla de la tarjeta se desvanece, no se corta")
        XCTAssertTrue(sheet.contains(".presentationBackground { Theme.paper.environment(\\.colorScheme, scheme) }"), "Libro, cómic y PDF: el mismo papel, en el modo de la tarjeta, nunca el vidrio claro del sistema")
        let aa = text("App/Shared/Reader/ReaderAppearance.swift")
        XCTAssertTrue(aa.contains(".padding(.bottom, Theme.Space.xl)"), "La tarjeta «Aa» cierra con el aire de sus lados: el último interruptor no se pega a la esquina")
    }

    /// Un botón dice la acción en dos o tres palabras; el título de un libro lo volvía un párrafo
    /// de dos renglones («Seguir leyendo The League of…», Diario, 6 dic 2026).
    func testButtonsNeverCarryABookTitle() {
        var problems: [String] = []
        for file in DesignRulesTests.sources("App/Shared") {
            for (index, line) in file.lines.enumerated()
            where (line.contains("actionTitle:") || line.contains("PrimaryButton(title:")) && line.contains(".title)") {
                problems.append("\(file.path):\(index + 1)")
            }
        }
        XCTAssertTrue(problems.isEmpty, "Botón con el título de un libro:\n" + problems.joined(separator: "\n"))
    }

    /// BT2 (Fernando, 6 dic 2026): los botones son cápsulas, como la barra de pestañas y el vidrio.
    private func raw(_ path: String) -> String {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../../" + path)
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    /// BS-B: Buscar nunca abre en blanco si la biblioteca tiene autores con varios libros.
    func testSearchOpensWithShortcuts() {
        let screen = raw("App/Shared/Screens/SearchScreen.swift")
        XCTAssertTrue(screen.contains("authorShortcuts"), "Buscar ofrece atajos de autores")
        XCTAssertTrue(screen.contains("query = \"autor:"), "El atajo ya trae su filtro")
    }

    /// RM-B: con Reducir movimiento el lector se funde, no se desliza ni se queda brusco.
    func testReaderFadesWithReduceMotion() {
        XCTAssertTrue(raw("App/Shared/Reader/BookReader.swift").contains("readers.calmMotion()"), "Todo el lector pasa por el fundido")
        let reader = raw("App/Shared/Reader/ReaderView.swift")
        XCTAssertFalse(reader.contains(".transition(.move("), "Lo que se desliza pasa por Theme.Motion.slide")
        XCTAssertFalse(reader.contains(".transition(.asymmetric(insertion: .move"), "Lo que se desliza pasa por Theme.Motion.slide")
    }

    /// PC-2: «Aa» en panel junto al libro toma el tono del libro.
    func testBookPanelTakesTheBookTone() {
        XCTAssertTrue(raw("App/Shared/Reader/ReaderAppearance.swift").contains("readSheet(panelPaper: palette.background)"))
        XCTAssertTrue(raw("App/Shared/Reader/ReadSheet.swift").contains("(panelPaper ?? Theme.paper)"))
    }

    /// Todo menú de orden lleva un ícono por opción (7 dic 2026).
    func testSortMenusHaveIcons() {
        XCTAssertTrue(raw("App/Shared/Design/Components/Filters.swift").contains("Label(title($0), systemImage: icon($0))"))
        XCTAssertTrue(raw("App/Shared/Model/LibraryOptions.swift").contains("case lastRead"), "Se puede ordenar por leídos hace poco")
    }

    /// Lo que se completó solo enseña antes → después en la lista, no solo el nombre del dato.
    func testFilledShowsBeforeAndAfter() {
        let review = raw("App/Shared/Screens/ReviewScreen.swift")
        XCTAssertTrue(review.contains("FilledChangeLines(changes: record.changes)"))
        XCTAssertTrue(review.contains("AttributedString(\" → \")"))
    }

    /// Una portada que aún viene de iCloud cuenta como portada: se espera a que baje y nunca se baja
    /// otra de internet encima (7 dic 2026, portadas que no cargaban en el iPhone).
    func testCoverOnItsWayIsACover() {
        XCTAssertTrue(raw("App/Shared/Model/ShelfBook.swift").contains("|| CloudFile.isPlaceholder($0)"))
        XCTAssertTrue(raw("App/Shared/Design/CoverView.swift").contains("CloudFiles.ensureDownloaded(image"))
        let metadata = raw("App/Shared/Library/LibraryStore+Metadata.swift")
        XCTAssertFalse(metadata.contains("if coverURL(for: book) == nil { cover = await"), "Autocompletar respeta la portada que viene")
    }

    /// SY-1: una portada cambiada en dos aparatos a la vez se queda con la más nueva, sin copias.
    func testCoverConflictsSettle() {
        XCTAssertTrue(raw("App/Shared/Library/CabinetLocation.swift").contains("unresolvedConflictVersionsOfItem"))
        XCTAssertTrue(raw("App/Shared/Model/ShelfBook.swift").contains("CloudFiles.settleConflicts(cover)"))
    }

    func testButtonsAreCapsules() {
        for file in ["App/Shared/Design/Components/Buttons.swift", "App/Shared/Design/Components/SecondaryActions.swift"] {
            let source = raw(file)
            XCTAssertTrue(source.contains("in: Capsule()"), "\(file): botón en cápsula")
        }
        let primary = raw("App/Shared/Design/Components/Buttons.swift")
        guard let start = primary.range(of: "struct PrimaryButton") else { return XCTFail("Falta PrimaryButton") }
        let body = primary[start.lowerBound...]
        XCTAssertFalse(String(body.prefix(1500)).contains("Radius.control"), "El principal no vuelve a esquinas")
    }

    func testABigPDFIsOpenedOnce() {
        let screen = text("App/Shared/Reader/PDFDocumentScreen.swift")
        XCTAssertFalse(screen.contains("ComicPages(file:"), "El PDF ya abierto se reusa: ComicPages(document:)")
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../../App/Entitlements/Lectora-iOS.entitlements")
        let entitlements = (try? String(contentsOf: url.standardized, encoding: .utf8)) ?? ""
        XCTAssertTrue(entitlements.contains("extended-virtual-addressing"), "Sin espacio grande, un PDF enorme cierra la app")
        for file in ["App/Shared/Library/LibraryStore.swift", "App/Shared/Library/MetadataExtractor.swift"] {
            for line in text(file).components(separatedBy: "\n") where line.contains("PDFDocument(url:") {
                XCTAssertTrue(line.contains("autoreleasepool") || text(file).contains("autoreleasepool { readPDFMetadata"),
                              "\(file): un PDF abierto solo para mirarlo se suelta al instante")
            }
        }
    }

    /// Regla (6 dic 2026): el PDF nunca congela la pantalla: miniaturas y búsqueda de cuadros se
    /// dibujan aparte, con su propia copia del archivo, fuera del hilo principal.
    func testPDFDrawsOffTheMainThread() {
        let screen = text("App/Shared/Reader/PDFDocumentScreen.swift")
        XCTAssertTrue(screen.contains("PDFPageSampler(url:"), "Una copia ligera dibuja aparte")
        XCTAssertTrue(screen.contains("Task.detached"), "Y fuera del hilo principal")
        XCTAssertTrue(screen.contains("await model.thumbnail("), "La barra pide miniaturas sin esperar")
    }

    /// Regla (6 dic 2026): todo botón redondo de vidrio mide lo mismo que un dedo; un ícono suelto
    /// dentro del vidrio lo encoge (el «cerrar» del PDF se hizo chiquito).
    func testGlassButtonsHaveFingerSize() {
        for source in DesignRulesTests.sources("App") {
            let lines = source.lines
            for (i, line) in lines.enumerated() where line.contains("Image(systemName:") && line.contains(".glassCircle()") {
                XCTFail("\(source.path):\(i + 1) ícono en vidrio sin tamaño de dedo")
            }
            for (i, line) in lines.enumerated() where line.contains(".glassCircle()") && !line.contains("Image(") {
                // El tamaño de dedo cuenta también en el mismo renglón del vidrio (`.frame(…tapTarget…).glassCircle()`).
                let before = lines[max(0, i - 3)...i].joined()
                if before.contains("Image(systemName:") {
                    XCTAssertTrue(before.contains("tapTarget"), "\(source.path):\(i + 1) vidrio sin tamaño de dedo")
                }
            }
        }
    }

    /// Un libro nunca se queda en «Abriendo el libro…»: se abre el formato que Gabinete lee (no el
    /// principal si es un AZW3), y si la primera página no llega, lo dice.
    func testReflowReanchorNeverSwallowsTheFirstPage() {
        // En continuo, volver a lo que leías tras el reflujo salta el aviso «relocate»; si el rango no
        // tiene renglones foliate no se mueve y el libro nunca se asienta («No pude abrir el libro»).
        let js = raw("App/Resources/Reader/reader.js")
        XCTAssertTrue(js.contains("const hasLines = range"))
        XCTAssertTrue(js.contains("markScreens(contents.doc, index) && (restingCFI || back)"), "Solo se vuelve a un pasaje con renglones")
        XCTAssertFalse(js.contains("markScreens(contents.doc, index) && reading"))
        XCTAssertTrue(js.contains("scrollToAnchor?.(back)).catch"), "Un fallo al volver no deja una excepción sin atrapar")
    }

    func testOpeningNeverHangs() {
        let reader = raw("App/Shared/Reader/ReaderView.swift")
        XCTAssertTrue(reader.contains("library.readingURL(for: $0)"), "El lector sigue al formato que se lee")
        XCTAssertFalse(reader.contains("library.fileURL(for: $0)"), "El lector no debe abrir el archivo principal si no es el que se lee")
        XCTAssertTrue(raw("App/Shared/Mac/MacReaderWindow.swift").contains("readingURL(for: $0)"))
        // P1 (7 dic 2026): el vigilante vive en el controlador y ofrece «Intentar de nuevo».
        let controller = raw("App/Shared/Reader/ReaderController.swift")
        XCTAssertTrue(controller.contains("Theme.Reader.openWait") && controller.contains("ReaderOpening.stuck"))
        XCTAssertTrue(ReaderOpening.stuck.contains("no termina de abrir"))
        XCTAssertTrue(reader.contains("ReaderOpening.retry"), "El aviso deja intentarlo de nuevo")
        // Un inicio de Calibre fuera del orden del libro («Nuestra parte de noche») no deja la página en blanco.
        XCTAssertTrue(raw("App/Resources/Reader/reader.js").contains("if (!view.lastLocation) await view.next()"))
    }

    /// Bajar de iCloud dice cuánto lleva, en los tres lectores.
    func testDownloadSaysHowMuch() {
        for path in ["App/Shared/Reader/ReaderView+Download.swift", "App/Shared/Reader/ComicScreen.swift", "App/Shared/Reader/PDFDocumentScreen.swift"] {
            // El cómic aún dice el porcentaje; el libro y el PDF, los MB que llegaron (14 dic 2026).
            XCTAssertTrue(raw(path).contains("DownloadCenter.percentSuffix") || raw(path).contains("arrivedText("), path)
        }
    }

    /// Un libro se puede borrar desde la ficha y desde la tabla de la Mac, y se confirma.
    func testBooksCanBeDeleted() {
        XCTAssertTrue(raw("App/Shared/Library/LibraryStore+Duplicates.swift").contains("func delete(_ bookID: UUID"))
        XCTAssertTrue(raw("App/Shared/Screens/BookDetailScreen.swift").contains(".deleteBooksQuestion("))
        XCTAssertTrue(raw("App/Shared/Mac/MacBookTable.swift").contains(".deleteBooksQuestion("))
        XCTAssertTrue(raw("App/Shared/Mac/MacBookTable.swift").contains(".onDeleteCommand"), "En la Mac la tecla Borrar pregunta y borra")
    }
}
