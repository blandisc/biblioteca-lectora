import CoreGraphics
import Foundation
@testable import LectoraCore
import XCTest

/// El rediseño del iPhone Duo que Fernando eligió (R2-D1-B … R2-D6-B, 30 nov 2026), construido en la
/// ronda 5. Lo que se calcula se prueba por su conducta; lo que solo vive en cómo se arma una vista,
/// por el código. Cada prueba falla si el rediseño se deshace.
final class RondaCincoDuoTests: XCTestCase {
    private func source(_ name: String) -> String {
        DesignRulesTests.sources("App/Shared").first { $0.path.hasSuffix("/" + name) }?.text ?? ""
    }

    /// El código sin espacios ni saltos: lo que se busca no depende de la sangría (ronda 9, C8).
    private func flat(_ text: String) -> String { text.filter { !$0.isWhitespace } }

    private func window(_ width: CGFloat, _ height: CGFloat, leading: CGFloat = 0, trailing: CGFloat = 0,
                        rail: CGFloat = 84, halfOpen: Bool = false) -> WindowLayout {
        WindowLayout.make(size: CGSize(width: width, height: height), leading: leading, trailing: trailing,
                          foldMinSide: 600, shortHeight: 500, foldWidth: 48, stripMin: 24,
                          rail: rail, halfOpen: halfOpen)
    }

    // MARK: R2-D2-B · Abierto y acostado, la columna de pestañas a la izquierda

    func testRailOnlyWhenOpenLyingDown() {
        let open = window(951, 669)
        XCTAssertEqual(open.rail, 84, "Abierto y acostado, las pestañas van en la columna de la app")
        XCTAssertEqual(open.leading, 84, "La página izquierda empieza después de la columna")
        XCTAssertEqual(open.page(.leading), 476 - 84)
        XCTAssertEqual(open.page(.trailing), 951 - 476, "La derecha llega a la orilla: crece lo que antes era franja vacía")
        XCTAssertEqual(open.evenInset(.leading), 0, "Ya no se reserva una franja vacía para emparejar las páginas")
        XCTAssertEqual(window(669, 951).rail, 0, "Abierto de pie, las pestañas van abajo (R2-D3-C)")
        XCTAssertEqual(window(466, 678).rail, 0, "Cerrado, las pestañas van abajo (R2-D1-B)")
        XCTAssertEqual(window(678, 466).rail, 0)
    }

    // MARK: R2-D4-B · A medio abrir sobre la mesa

    func testTabletopIsHalfOpenWithTheFoldAcross() {
        XCTAssertTrue(window(669, 951, halfOpen: true).tabletop, "A medio abrir y de pie: arriba se ve, abajo se toca")
        XCTAssertFalse(window(951, 669, halfOpen: true).tabletop, "A medio abrir como libro: dos páginas, no mesa")
        XCTAssertFalse(window(669, 951).tabletop, "Plano no es mesa")
        XCTAssertFalse(window(466, 678, halfOpen: true).halfOpen, "Sin pliegue no hay bisagra a medias que importe")
        let reader = source("ReaderView.swift")
        XCTAssertTrue(reader.contains("showsChrome && !window.tabletop") && reader.contains("showsChrome && window.tabletop"),
                      "A medio abrir, cerrar y el marcador van abajo, donde se toca (ronda 4, C4)")
        XCTAssertTrue(reader.contains("window.tabletop ||"), "A medio abrir, el libro solo arriba del pliegue")
    }

    // MARK: R2-D3-C · Lista | detalle: lado a lado acostado, en dos mitades de pie (ronda 4, C5–C7)

    func testPairFollowsTheFold() {
        let lying = window(951, 669)
        let fold = try! XCTUnwrap(lying.fold)
        // La pestaña empieza después de la columna: la lista llega justo al pliegue.
        let tab = CGRect(x: 84, y: 0, width: 951 - 84, height: 669)
        XCTAssertEqual(lying.pair(in: tab, minPage: 280), .sideBySide(listWidth: fold.position - 84))
        XCTAssertEqual(lying.pair(in: tab, minPage: 280, sideBySide: false), .alone,
                       "Acostado no hay dos mitades: el pliegue va de arriba abajo")

        let standing = window(669, 951)
        let across = try! XCTUnwrap(standing.fold)
        let whole = CGRect(origin: .zero, size: standing.size)
        guard case .stacked(let top, let gap, let bottom) = standing.pair(in: whole, minPage: 280) else {
            return XCTFail("De pie, lo que abres arriba y la lista abajo (R2-D3-C)")
        }
        XCTAssertEqual(top, across.position - standing.spineHalf, "La mitad de arriba llega al lomo, no lo cruza")
        XCTAssertEqual(gap, across.width)
        XCTAssertEqual(top + gap + bottom, 951, "Las dos mitades y el lomo llenan la ventana")
        XCTAssertEqual(standing.pair(in: whole, minPage: 280, halves: false), .alone, "La Mesa de pie no se parte")
        // Una vista que empieza más abajo (bajo una barra) cuenta desde donde empieza.
        let lower = CGRect(x: 0, y: 100, width: 669, height: 851)
        XCTAssertEqual(standing.pair(in: lower, minPage: 280), .stacked(detailHeight: across.position - 100 - standing.spineHalf,
                                                                        gap: across.width, listHeight: bottom))
        // Una mitad que no llega a una página: sola.
        XCTAssertEqual(standing.pair(in: lower, minPage: across.position), .alone)
        XCTAssertEqual(window(466, 678).pair(in: CGRect(x: 0, y: 0, width: 466, height: 678), minPage: 280), .alone,
                       "Cerrado, una sola pila como en cualquier iPhone")
    }

    func testHalvesSeeTheirOwnHeight() {
        let standing = window(669, 951)
        let half = standing.pane(height: 400, shortHeight: 500)
        XCTAssertTrue(half.isShort, "Una mitad de 400 es una ventana baja: encabezado de un renglón")
        XCTAssertEqual(half.usableHeight, 400, "Las portadas se cuentan por el alto de su mitad (C2)")
        XCTAssertEqual(standing.usableHeight, 951)
        XCTAssertNotNil(half.fold, "La mitad sabe del pliegue: sus paneles se abren en su página")
    }

    func testSheetsAreTheirOwnWindow() {
        let sheet = window(669, 951).pane(height: 400, shortHeight: 500).ownWindow(size: CGSize(width: 669, height: 900), shortHeight: 500)
        XCTAssertNil(sheet.fold, "Una hoja no hereda el pliegue: Ajustes de pie se partía en dos dentro de su hoja (C1)")
        XCTAssertFalse(sheet.isShort, "Ni lo bajo de la mitad que la abrió (C3)")
        XCTAssertEqual(sheet.rail, 0)
        XCTAssertEqual(sheet.usableHeight, 900)
        let layout = source("Layout.swift")
        XCTAssertTrue(layout.contains("inside.duoBars().sheetWindow()"), "La hoja de `.sidePanel` mide su propia ventana")
    }

    // MARK: Ronda 4, C8 · C9 · C11 · C12

    func testRailBehavesLikeTheTabBar() {
        let rail = source("Components.swift").components(separatedBy: "struct FoldRail").dropFirst().first ?? ""
        XCTAssertTrue(rail.contains("accessibilityShowsLargeContentViewer"), "Con la letra tope, se ve en grande al dejar el dedo")
        XCTAssertTrue(rail.contains(".isTabBar") && rail.contains("de \\(items.count)"), "VoiceOver la anuncia como pestañas, «1 de 4»")
        XCTAssertTrue(rail.contains("if chosen { reselect(item.value) }"), "Tocar la elegida vuelve al principio")
        XCTAssertTrue(source("Layout.swift").contains(".onChange(of: tabReturn)"), "Su FoldSplit vuelve al principio")
        let root = source("RootView.swift")
        XCTAssertEqual(root.components(separatedBy: "\"Biblioteca\"").count - 1, 1, "Cada pestaña se nombra una vez (C12)")
    }

    func testSearchKeepsTypingAcrossTheFold() {
        XCTAssertTrue(source("SearchScreen.swift").contains(".onChange(of: fieldBelow)"), "Al doblar con el teclado arriba, sigues escribiendo")
    }

    func testClosedNotesAreForgotten() {
        for file in ["SessionSheet.swift", "DiaryScreen.swift", "MacBookInspector.swift"] {
            XCTAssertTrue(source(file).contains("NotesStore.shared.closeNote(old)"), "\(file): la nota cerrada se queda guardada para siempre")
        }
        XCTAssertTrue(source("SessionSheet.swift").contains(".environment(\\.foldKeep, nil)"), "La nota en hoja no es de la pila de atrás")
    }

    // MARK: Ronda 4, A29 · A34

    /// Lo que se asoma en la hendidura es tinta a `Emphasis.aside` sobre el papel: tiene que pasar el
    /// contraste mínimo de un texto (4,5 : 1), en claro y en oscuro.
    func testAsideTextIsReadable() {
        let theme = source("Theme.swift")
        func hex(_ name: String) -> Int {
            let line = theme.components(separatedBy: "\n").first { $0.contains("static let \(name): UInt32 = 0x") } ?? ""
            return Int(line.components(separatedBy: "0x").last?.prefix(6) ?? "", radix: 16) ?? 0
        }
        let line = theme.components(separatedBy: "\n").first { $0.contains("static let aside = ") } ?? ""
        let alpha = Double(line.components(separatedBy: "= ").last?.trimmingCharacters(in: .whitespaces) ?? "") ?? 0
        func channel(_ value: Double) -> Double { let c = value / 255; return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        func luminance(_ rgb: [Double]) -> Double { 0.2126 * channel(rgb[0]) + 0.7152 * channel(rgb[1]) + 0.0722 * channel(rgb[2]) }
        func rgb(_ value: Int) -> [Double] { [Double((value >> 16) & 0xFF), Double((value >> 8) & 0xFF), Double(value & 0xFF)] }
        for (ink, paper) in [(hex("inkLight"), hex("light")), (hex("inkDark"), hex("dark"))] {
            let text = zip(rgb(ink), rgb(paper)).map { alpha * $0 + (1 - alpha) * $1 }
            let (a, b) = (luminance(text), luminance(rgb(paper)))
            XCTAssertGreaterThanOrEqual((max(a, b) + 0.05) / (min(a, b) + 0.05), 4.5, "La frase que viene en la hendidura no se lee")
        }
        XCTAssertTrue(source("ReaderController.swift").contains("pages?.spine = !isScrolled && (pageBox?.columns ?? 1) >= 2"),
                      "Sin pliegue no hay lomo: la sombra salía como mancha en la orilla (A34)")
    }

    // MARK: R2-D1-B · Cerrado, la barra abajo

    func testBarsAlwaysBelow() {
        let bars = source("Components.swift").components(separatedBy: "func duoBars()").dropFirst().first ?? ""
        let body = bars.components(separatedBy: "\n    }\n").first ?? ""
        XCTAssertTrue(body.contains("toolbarVerticalBehavior(.disabled)"), "La columna de iOS al costado se apaga")
        XCTAssertFalse(body.contains("Duo."), "Ya no depende de una bandera: Fernando eligió la barra abajo")
        XCTAssertTrue(source("LectoraApp.swift").contains("DuoBars.install()"),
                      "Los avisos y hojas del sistema traían de vuelta la franja al costado (ronda 4, A3)")
        let root = source("RootView.swift")
        XCTAssertTrue(window(678, 466).tabsAtFoot, "Cerrado y acostado, la barra pegada al pie y no la de iOS flotando (ronda 4, A4)")
        XCTAssertTrue(window(874, 402).tabsAtFoot, "Un iPhone acostado, igual")
        XCTAssertFalse(window(466, 678).tabsAtFoot, "Cerrado de pie, la de iOS abajo")
        XCTAssertFalse(window(951, 669).tabsAtFoot, "Abierto acostado, la columna (R2-D2-B)")
        XCTAssertFalse(window(669, 951).tabsAtFoot, "Abierto de pie, la de iOS abajo (R2-D3-C)")
        XCTAssertTrue(root.contains("window.tabsAtFoot") && root.contains("axis: .horizontal"))
        XCTAssertTrue(root.contains("if strip && !typing") && root.contains("keyboardWillShowNotification"),
                      "Con el teclado arriba, la barra del pie se esconde (ronda 5, C3)")
        XCTAssertTrue(source("DiaryScreen.swift").contains("func glued("), "Una fecha nunca se parte (ronda 4, A27)")
        XCTAssertTrue(source("BookDetailScreen.swift").contains("footer: { action }"), "De pie, «Empezar a leer» siempre a la vista (A5)")
    }

    /// Una pieza que esconde copias para medir (fuera de la ventana o en cero) dice los renglones del
    /// texto que se ve: si no, una fila alineada por renglón ponía el pasaje lejos (ronda 4, A26).
    func testHiddenCopiesNeverSetTheBaseline() {
        let all = DesignRulesTests.sources("App/Shared").map(\.text).joined(separator: "\n")
        for layout in all.components(separatedBy: ": Layout {").dropFirst() {
            let body = layout.components(separatedBy: "\n}\n").first ?? ""
            let hides = body.contains("Size.offstage") || body.contains("proposal: .zero)")
            XCTAssertTrue(!hides || body.contains("func explicitAlignment(of guide: VerticalAlignment"),
                          "Layout que esconde una copia sin decir su renglón: \(body.prefix(120))")
        }
    }

    /// En la lista de resultados, un capítulo no se llama como su primer resultado (ronda 4, A26).
    func testChapterAndResultNeverShareAName() {
        XCTAssertTrue(source("ReaderToolsSheet.swift").contains("var id: String { \"capítulo \\(results.first?.id ?? 0)\" }"))
    }

    /// Una hoja se mide como la ventana, con sus márgenes seguros (ronda 5, C6); y la franja de la hora se
    /// apaga sin recorrer todas las clases al arrancar (ronda 5, C5).
    func testSheetsMeasureLikeWindows() {
        let layout = source("Layout.swift")
        let sheet = layout.components(separatedBy: "private struct SheetWindow").dropFirst().first?.components(separatedBy: "\n}\n").first ?? ""
        XCTAssertTrue(sheet.contains("proxy.size.height + insets.top + insets.bottom"))
        XCTAssertFalse(source("Components.swift").contains("objc_getClassList"))
    }

    /// El pie del lector, si el capítulo no cabe, dice cuál es y no «Capítulo» (ronda 5, C8).
    func testChapterShortNameSaysWhichOne() {
        XCTAssertEqual("Capítulo primero".droppingFirstWord, "primero")
        XCTAssertEqual("Capítulo 12".droppingFirstWord, "12")
        XCTAssertEqual("Prólogo".droppingFirstWord, "Prólogo")
        XCTAssertTrue(source("ReaderView.swift").contains("Text(heading.title.droppingFirstWord)"))
    }

    /// Las etiquetas de orden y de salto de letra no tienen ancho fijo (ronda 5, C9); sin lugar medido,
    /// el pliego se cuenta después de la columna de pestañas (ronda 5, C10).
    func testMenusShrinkAndPairsCountTheRail() {
        for piece in ["SortMenu", "LetterJumpMenu"] {
            XCTAssertFalse(DesignRulesTests.piece(piece).contains(".fixedSize("), "\(piece) con ancho fijo se sale de la orilla")
        }
        XCTAssertTrue(source("Layout.swift").contains("CGRect(x: window.rail, y: 0, width: window.size.width - window.rail"))
    }

    /// La acción de una pantalla no queda pegada a la hora: en el Duo cerrado va junto al «atrás»
    /// (ronda 5, A7). Ninguna pantalla la pone a la derecha por su cuenta; y cada hoja y aviso piden la
    /// franja apagada en su propia clase (ronda 5, A2).
    func testScreenActionsStayClearOfTheClock() {
        XCTAssertTrue(DesignRulesTests.piece("ScreenAction").contains("window.clockInBar(phoneWidth: Theme.Window.phoneWidth) ? .topBarLeading : .primaryAction"))
        XCTAssertTrue(window(466, 678).clockInBar(phoneWidth: 450), "El Duo cerrado de pie: la hora en el renglón de la barra")
        XCTAssertFalse(window(440, 956).clockInBar(phoneWidth: 450), "El iPhone más ancho de pie conserva la acción a la derecha")
        XCTAssertFalse(window(678, 466).clockInBar(phoneWidth: 450), "Acostado no hay hora en la barra")
        XCTAssertFalse(window(669, 951).clockInBar(phoneWidth: 450), "Abierto, con pliegue, tampoco")
        for file in DesignRulesTests.sources("App/Shared/Screens") + DesignRulesTests.sources("App/Shared/Reader") {
            // Cualquier forma de pedir la derecha de la barra (`placement:` o sin nombre), no solo un texto (ronda 6, C22).
            XCTAssertFalse(file.text.contains(".primaryAction"), "\(file.path): la acción va en ScreenAction")
        }
        let components = source("Components.swift")
        let bars = components.components(separatedBy: "enum DuoBars").last ?? ""
        XCTAssertTrue(bars.contains("class_replaceMethod(kind, getter"), "Cada clase que aparece pide la franja apagada")
        XCTAssertTrue(bars.contains("setNeedsUpdateOfVerticalBarConfiguration"))
    }

    /// Con la letra más grande se ve un libro entero y la acción principal: los rótulos, filtros y menús
    /// de una lista crecen hasta `headerLargest`, el encabezado de la Mesa también (la marca nunca más
    /// chica que la fecha) y la Mesa pone el título y su botón antes que la portada (ronda 5, A5).
    func testLargestTextLeavesABookInSight() {
        for piece in ["CapsText", "SectionLabel", "SortMenu", "LetterJumpMenu", "DeskHeader"] {
            XCTAssertTrue(DesignRulesTests.piece(piece).contains(".dynamicTypeSize(...Theme.Letter.headerLargest)"), "\(piece) sin tope de letra")
        }
        XCTAssertEqual(DesignRulesTests.piece("FilterBar").components(separatedBy: ".dynamicTypeSize(...Theme.Letter.headerLargest)").count - 1, 2,
                       "El renglón de filtros y su menú, los dos con tope")
        XCTAssertTrue(source("MesaScreen.swift").contains("} else if typeSize.isAccessibilitySize {"))
    }

    /// «Aa» en una ventana baja sin pliegue va junto al libro, no como hoja casi a todo lo alto (ronda 5, A6).
    func testLetterPanelBesideTheBookWhenShort() {
        let frame = CGRect(x: 0, y: 0, width: 678, height: 466)
        let halves = window(678, 466).sideBySide(of: frame, minPage: 280)
        XCTAssertEqual(halves?.left.width, 339)
        XCTAssertEqual(halves?.right.maxX, 678)
        XCTAssertNil(window(466, 678).sideBySide(of: CGRect(x: 0, y: 0, width: 466, height: 678), minPage: 280), "De pie, como hoja")
        XCTAssertNil(window(956, 669).sideBySide(of: CGRect(x: 0, y: 0, width: 956, height: 669), minPage: 280), "Con pliegue, su página")
        XCTAssertNil(window(500, 400).sideBySide(of: CGRect(x: 0, y: 0, width: 500, height: 400), minPage: 280), "Sin lugar para dos mitades, hoja")
        let layout = source("Layout.swift")
        XCTAssertTrue(layout.contains("sideBySide: window.sideBySide(of: frame, minPage: Theme.Window.minPage) != nil,"),
                      "Junto al libro en una ventana baja: `PanelPlacement` (su prueba, testOtherShapes)")
        XCTAssertTrue(source("RootView.swift").contains(".sidePanel(item: $sessions.justFinished, beside: true)"),
                      "El resumen de la sesión, junto a la Mesa: como hoja quedaba con 40 % vacío (A15)")
        XCTAssertTrue(layout.contains("?? window.sideBySide(of: frame, minPage: Theme.Window.minPage)"))
    }

    /// La bienvenida: volver y el paso en un renglón si caben (ronda 5, A8), y la raya del pie de una
    /// página junto a otra empieza en su columna (ronda 5, A9).
    func testWelcomeFooterAndStepFit() {
        XCTAssertTrue(source("WelcomeScreen.swift").contains("HStack(alignment: .firstTextBaseline, spacing: Theme.Space.l) { stepBack; Spacer(minLength: 0); stepCount }"))
        XCTAssertTrue(DesignRulesTests.piece("BottomBar").contains("if inPage { Hairline().padding(.horizontal, Theme.Space.gutter) } else { Hairline() }"))
        XCTAssertEqual(source("Layout.swift").components(separatedBy: "SpreadFooter(footer: footer, inPage: true)").count - 1, 2,
                       "Las páginas lado a lado y las del pliegue")
    }

    /// Una semana sin lectura lo dice en un renglón, sin barras vacías (ronda 5, A10).
    func testEmptyWeekHasNoEmptyBars() {
        let mesa = source("MesaScreen.swift")
        XCTAssertTrue(mesa.contains("if week.period.sessions.isEmpty {"))
        XCTAssertTrue(source("DiaryScreen.swift").contains("if !period.sessions.isEmpty {\n                WeekBars("))
    }

    /// El título de una pantalla va siempre en su renglón, en el margen de la lista: iOS no lo ponía junto
    /// al «atrás» sino en un renglón grande propio, unos puntos antes (ronda 7, A24); sin título, la barra
    /// no guarda su lugar (ronda 7, A7 y A13). Buscar con el campo al pie no repite «Buscar» arriba
    /// (ronda 5, A11).
    func testShortScreensSpendNoRowOnTheTitle() {
        XCTAssertTrue(DesignRulesTests.piece("ScreenHeading").contains("            heading\n        }"),
                      "Fuera de lo empujado en una ventana baja, en su renglón (A24)")
        XCTAssertTrue(source("Components.swift").contains(".toolbarTitleDisplayMode(title.isEmpty ? .inline : .inlineLarge)"),
                      "Una pantalla sin título no deja el hueco del título grande")
        XCTAssertFalse(source("Layout.swift").contains("headingInBar"))
        XCTAssertTrue(source("SearchScreen.swift").contains("if !((inner.isShort || typeSize.isAccessibilitySize) && fieldBelow) {"))
    }

    /// En continuo, el texto no corre detrás del pie: el papel sólido empieza antes del pie, que va
    /// centrado en su margen (ronda 5, A13).
    func testContinuousTextStopsAboveTheFooter() {
        let drop = themeValue("folioFadeDrop") ?? .infinity, margin = themeValue("pageMarginBottom") ?? 0
        // El pie centrado en el margen: lo más alto que mide es su botón, del área de toque (`Size.tapTarget`,
        // su `minHeight`); con eso la cota sale del código y no de un alto inventado (ronda 7, C12).
        XCTAssertTrue(source("ReaderView.swift").contains(".frame(minHeight: Theme.Size.tapTarget)"))
        let footer = themeValue("tapTarget") ?? .infinity
        XCTAssertLessThanOrEqual(drop, (margin - footer) / 2, "El sólido empieza arriba del botón del pie")
    }

    /// Un número de `Theme` por su nombre, para que las pruebas usen el de verdad.
    private func themeValue(_ name: String) -> Double? {
        let theme = DesignRulesTests.sources("App/Shared/Design").first { $0.path.hasSuffix("Theme.swift") }?.text ?? ""
        guard let range = theme.range(of: "static let \(name): CGFloat = ") else { return nil }
        return Double(theme[range.upperBound...].prefix { "0123456789.".contains($0) })
    }

    /// La raya bajo una acción de formulario empieza donde las de las otras filas (ronda 5, A19).
    func testFormButtonSeparatorStartsWithTheRows() {
        XCTAssertTrue(DesignRulesTests.piece("FormButton").contains(".alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }"))
    }

    /// Un formulario tiene dos márgenes, no tres: el rótulo y la nota de cada sección van a la orilla de
    /// su tarjeta, con el título (ronda 5, A16). Toda sección con rótulo o nota en una pantalla del iPhone
    /// con `.formScreen()` lleva `.formEdge()`.
    func testFormLabelsLineUpWithTheTitle() {
        let forms = DesignRulesTests.sources("App/Shared/Screens").filter { $0.text.contains(".formScreen()") }
        XCTAssertFalse(forms.isEmpty)
        // Cada rótulo o nota por su cuenta, no un conteo de todo el archivo: uno de más en una sección no
        // tapa uno de menos en otra (ronda 6, C20).
        for form in forms {
            for (index, part) in form.text.components(separatedBy: "\n").enumerated()
            where part.hasSuffix("header: {") || part.hasSuffix("footer: {") {
                let block = form.text.components(separatedBy: "\n").dropFirst(index + 1)
                let indent = part.prefix { $0 == " " }.count
                let body = block.prefix { line in !(line.prefix { $0 == " " }.count <= indent && line.trimmingCharacters(in: .whitespaces).hasPrefix("}")) }
                let texts = body.filter { line in
                    let text = line.trimmingCharacters(in: .whitespaces)
                    return ["Text(", "CapsText(", "SectionHeader(", "ReasonLine("].contains { text.hasPrefix($0) }
                }.count
                let edges = body.filter { $0.contains(".formEdge()") }.count
                XCTAssertTrue(texts > 0 && edges >= texts,
                              "\(form.path):\(index + 1): cada texto del rótulo o la nota lleva .formEdge()")
            }
        }
    }

    /// La tarjeta de la portada no queda con media fila vacía: sus dos acciones son renglones que llegan
    /// a la orilla, con su raya (ronda 5, A23).
    func testCoverCardRowsReachTheEdge() {
        let editor = source("MetadataEditorView.swift")
        XCTAssertEqual(editor.components(separatedBy: ".frame(maxWidth: .infinity, alignment: .leading)").count - 1, 2)
        XCTAssertTrue(editor.contains("}\n                            Hairline()\n                            Button {"))
    }

    /// Escribir no deshace el pliego: el teclado no cuenta para saber si caben las dos mitades
    /// (ronda 5, B1 y B2).
    func testKeyboardDoesNotUndoTheFold() {
        XCTAssertTrue(source("Layout.swift").contains(".ignoresSafeArea(.keyboard)\n                .onGeometryChange(for: CGRect.self) { $0.windowFrame } action: { frame = $0 }"))
    }


    /// Con la letra más grande un estante no parte su nombre: su dibujo se quita (ronda 5, B7).
    func testShelfNameNeverSplitsAtLargestText() {
        XCTAssertTrue(DesignRulesTests.piece("LinkRow").contains("if let symbol, !typeSize.isAccessibilitySize {"))
    }

    /// La columna de pestañas no se mueve con el teclado y sus nombres no tocan la orilla (ronda 5, B20 y B21).
    func testRailStaysPutAndKeepsItsAir() {
        let rail = DesignRulesTests.piece("FoldRail")
        XCTAssertTrue(rail.contains(".ignoresSafeArea(.keyboard, edges: axis == .vertical ? .bottom : [])"))
        XCTAssertTrue(rail.contains(".padding(.horizontal, Theme.Space.xs)"))
    }

    /// Con el Duo abierto de pie, el libro que lees va en su forma corta y cabe arriba del pliegue
    /// (ronda 5, B8, B18).
    func testDeskBookFitsAboveTheFold() {
        let mesa = source("MesaScreen.swift")
        XCTAssertTrue(mesa.contains("private var compact: Bool { window.isShort || window.fold?.axis == .horizontal }"))
        XCTAssertTrue(mesa.contains("if compact {\n                HStack(alignment: .top, spacing: Theme.Space.l) {"))
    }

    /// «Aa» en una página o en la mitad de abajo deja aire bajo su última fila (ronda 5, B28).
    func testAppearancePanelEndsWithAir() {
        XCTAssertTrue(source("ReaderAppearance.swift").contains("ScrollView { content }\n                    .contentMargins(.bottom, Theme.Space.xl, for: .scrollContent)"))
    }

    /// A medio abrir, lo de arriba baja sus botones a una franja bajo el pliegue y la lista empieza
    /// después (R2-D7-B); lado a lado o sola, nada cambia.
    func testHalfOpenBridgeSitsBelowTheFold() {
        // Con la franja de verdad (`Size.bridgeBar`), no con un número de la prueba (ronda 7, C13).
        let bar = CGFloat(themeValue("bridgeBar") ?? 0)
        XCTAssertGreaterThan(bar, 0)
        XCTAssertEqual(FoldPair.stacked(detailHeight: 451, gap: 48, listHeight: 452).bridged(bar),
                       .stacked(detailHeight: 451 + 48 + bar, gap: 0, listHeight: 452 - bar))
        XCTAssertEqual(FoldPair.sideBySide(listWidth: 400).bridged(bar), .sideBySide(listWidth: 400))
        XCTAssertEqual(FoldPair.alone.bridged(bar), .alone)
        let layout = source("Layout.swift")
        XCTAssertTrue(layout.contains("let bridge = window.tabletop && pair.isStacked"))
        XCTAssertTrue(layout.contains(".environment(\\.bridgeBelow, bridge ? window.fold?.width : nil)"))
        let components = source("Components.swift")
        XCTAssertTrue(components.contains("private var below: Bool { !typing && bridgeBelow != nil }"))
        XCTAssertTrue(layout.contains("ToolbarItem(placement: below ? .bottomBar : .topBarLeading)"))
    }

    /// Las herramientas del libro: su título siempre a la izquierda y sin los círculos del lector
    /// asomando tras la hoja (ronda 5, A18).
    func testReaderToolsKeepOneTitleAndNoPeekingButtons() {
        XCTAssertTrue(source("ReaderToolsSheet.swift").contains(".inlineTitle(controller.title ?? \"Libro\")"))
        XCTAssertTrue(source("ReaderView.swift").contains(".onChange(of: showsAppearance || tools != nil)"))
    }

    /// La tarjetita del dibujo de Lectura cabe entera, con su raya de abajo (ronda 5, A20).
    func testReadingArtCardSitsInside() {
        XCTAssertTrue(DesignRulesTests.piece("ReadingArt").contains(".padding(.bottom, Theme.Space.s)\n                .offset(x: Theme.Size.artSummaryShift"))
    }

    /// En una ventana baja, el título de la ficha tiene tope y «Empezar a leer» se ve (ronda 5, A3).
    func testShortDetailTitleHasACap() {
        XCTAssertTrue(source("BookDetailScreen.swift").contains(".lineLimit(window.isShort || typeSize.isAccessibilitySize ? Theme.Size.titleLinesShort : nil)"))
    }

    /// El teclado no tapa los resultados de buscar en el libro (ronda 5, A4).
    func testKeyboardLeavesBookResultsInSight() {
        let tools = source("ReaderToolsSheet.swift")
        XCTAssertTrue(tools.contains("if part == .search, query.isEmpty { searchFocused = true }"))
        XCTAssertTrue(tools.contains("window.size.height < Theme.Window.roomyHeight"))
    }

    /// «Aa» deja ver el libro: abre a lo más `peekSheetShare` de la ventana que la abrió (ronda 4, A15).
    func testLetterSheetLeavesTheBookInSight() {
        XCTAssertTrue(source("Layout.swift").contains(".environment(\\.openerHeight, window.size.height)"))
        let closed = WindowLayout.peekSheet(content: 620, opener: 678, share: 0.6)
        XCTAssertEqual(closed.height, 678 * 0.6, accuracy: 0.5, "Con el Duo cerrado, a lo más 0,6 de la pantalla")
        XCTAssertTrue(closed.tall, "Y se desplaza")
        let roomy = WindowLayout.peekSheet(content: 480, opener: 951, share: 0.6)
        XCTAssertEqual(roomy.height, 480, "Si cabe, mide su contenido")
        XCTAssertFalse(roomy.tall)
        XCTAssertEqual(WindowLayout.peekSheet(content: 500, opener: 0, share: 0.6).height, 500, "Sin ventana conocida, su contenido")
        let sheet = source("ReaderAppearance.swift")
        XCTAssertTrue(sheet.contains("WindowLayout.peekSheet(content: height, opener: openerHeight, share: Theme.Window.peekSheetShare)"))
        XCTAssertTrue(sheet.contains("tall ? [target, .large] : [target]"), "Más alta que su tope se puede subir")
    }

    /// Una pantalla de texto: el renglón cómodo; en una ventana baja sin pliegue, hasta `shortMeasure`
    /// (ronda 4, A18; ronda 5, C2).
    func testTextColumnHasACap() {
        XCTAssertEqual(window(678, 466).columnCap(measure: 552, shortMeasure: 680), 680, "El Duo cerrado acostado, de orilla a orilla")
        XCTAssertEqual(window(956, 440).columnCap(measure: 552, shortMeasure: 680), 680, "Un iPhone grande acostado no corre 800 pt")
        XCTAssertEqual(window(669, 951).columnCap(measure: 552, shortMeasure: 680), 680, "Abierto de pie, cada mitad de orilla a orilla, como Biblioteca (ronda 5, B14)")
        XCTAssertEqual(window(951, 669).columnCap(measure: 552, shortMeasure: 680), 552, "Abierto acostado, el renglón cómodo en su página")
        XCTAssertEqual(window(678, 466).columnCap(measure: 720, shortMeasure: 680), 720, "Con letra grande crece el renglón")
        XCTAssertEqual(window(678, 466).ownWindow(size: CGSize(width: 669, height: 900), shortHeight: 500)
                        .columnCap(measure: 552, shortMeasure: 680), 680,
                       "Una hoja con el Duo abierto de pie, de orilla a orilla (ronda 6, B8)")
        XCTAssertTrue(source("Layout.swift").contains("window.columnCap(measure: measure, shortMeasure: Theme.Window.shortMeasure)"))
    }

    /// El libro usa el aire de los lados de ahora, no el más grande que vio: con el Duo cerrado se quedaba
    /// con la franja de la hora que ya no estaba y la columna medía 250 de 466 pt (ronda 4, A10).
    func testBookUsesTodaysSides() {
        let reader = source("ReaderView.swift")
        XCTAssertTrue(reader.contains("safeLeading: window.leading, safeTrailing: window.trailing"))
        XCTAssertFalse(reader.contains("SideReserve"), "Sin memoria del aire que ya no está")
        let layout = source("Layout.swift")
        XCTAssertEqual(layout.components(separatedBy: ".trimsDeadBottom()\n").count - 1, 2,
                       "La raíz de cada ventana y cada hoja recuperan el pie que el sistema deja vacío (ronda 4, A4 y A8)")
        XCTAssertTrue(layout.contains("window.safeAreaInsets.bottom - Theme.Window.homeBar"),
                      "Solo lo que pasa de la raya de inicio: un iPhone de pie conserva sus 34")
        let closed = ReaderSpread.make(window: window(466, 678), safeLeading: 0, safeTrailing: 0,
                                       textMargin: 24, minColumn: 16 * 17, twoPages: true)
        XCTAssertEqual(ReaderSpread.textColumn(width: 466, leading: closed.leading, trailing: closed.trailing,
                                               pages: closed.pages, spine: closed.spine, textMargin: 24), 418,
                       "Cerrado de pie, el renglón llega a su margen de cada lado")
    }

    /// Ronda 6: lo que se abre desde Ajustes a la derecha del pliego conserva la ✕ de Ajustes (B6); el
    /// título de las herramientas del libro no va dentro de un botón (A5); cerrar el resumen no es el
    /// botón oscuro (A8); «Nº 11» sin espaciar (A10); con letra grande, el botón de la Mesa antes del avance (A2).
    func testRoundSixKeepsExitsAndNames() {
        let settings = source("SettingsScreen.swift")
        XCTAssertTrue(settings.contains(".settingsPages(closing: { dismiss() })"))
        XCTAssertTrue(settings.contains("CloseButton(label: \"Cerrar Ajustes\", style: .bar) { closing() }"))
        let components = source("Components.swift")
        XCTAssertTrue(components.contains(".toolbarTitleDisplayMode(title.isEmpty ? .inline : .inlineLarge)"))
        XCTAssertTrue(source("ReaderView.swift").contains("min(Self.systemTextScale, Theme.Reader.shortTextScale)") && !source("ReaderView.swift").contains("scale * Self.systemTextScale"),
                      "En una página baja, la letra del libro deja renglones que leer (B3)")
        XCTAssertTrue(source("WelcomeScreen.swift").contains("if part == .whole || (part == .question) == textWithTitle {"),
                      "Abierto de pie, la bienvenida no deja un título solo arriba (B17)")
        XCTAssertTrue(DesignRulesTests.readerScript.contains("body > :is(h1, h2, h3, h4, h5, h6):first-child:not([data-gabinete-chapter])"),
                      "Las dos páginas empiezan a la misma altura (B16)")
        XCTAssertTrue(source("ReaderView.swift").contains(".sidePanel(item: $tools, lowerHalf: true, beside: true, typing: tools == .search || (tools == nil && toolsTyping))"),
                      "Las tres herramientas del libro se abren igual junto al libro (A6)")
        XCTAssertTrue(DesignRulesTests.piece("BottomBar").contains(".padding(.bottom, Theme.Space.l)"),
                      "Lo fijo al pie no queda pegado a las pestañas (A18)")
        XCTAssertTrue(DesignRulesTests.piece("FieldRow").contains(".background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.control"),
                      "Un campo se ve campo, no valor (A49)")
        XCTAssertTrue(DesignRulesTests.piece("SheetActions").contains(".strongWeight(true)"),
                      "Lo que confirma una hoja pesa más que salir (A42)")
        // La cápsula llena es lo que confirma, no la salida (ronda 10, C12).
        XCTAssertTrue(flat(DesignRulesTests.piece("SheetActions")).contains(flat("Text(confirm.title).foregroundStyle(confirm.disabled ? Theme.secondaryInk : Theme.onAction)\n}\n.strongWeight(true)\n.buttonStyle(.glassProminent)")),
                      "A20: lo que confirma, en la cápsula llena")
        // Todo editor de texto del iPhone empieza en la orilla de lo de arriba (A28).
        for file in DesignRulesTests.sources("App/Shared/Screens") where file.text.contains("TextEditor(") {
            XCTAssertEqual(file.text.components(separatedBy: "TextEditor(").count,
                           file.text.components(separatedBy: ".padding(.horizontal, -Theme.Size.editorInset)").count,
                           "\(file.path): cada TextEditor devuelve su margen de más")
        }
        XCTAssertFalse(components.contains(".navigationBarTitleDisplayMode(.large)"),
                       "El título grande de una hoja es el de la app, en su margen: el de iOS iba en otra orilla (A25, A27)")
        // Ningún título en la barra centrado: unos iban al centro y otros a la izquierda (A21, B13).
        for file in DesignRulesTests.sources("App/Shared") where !file.path.hasSuffix("Components.swift") {
            XCTAssertFalse(file.text.contains("navigationBarTitleDisplayMode(.inline)"), "\(file.path): el título va con .inlineTitle")
        }
        XCTAssertFalse(components.contains("ToolbarItem(placement: .topBarLeading) {\n                    Text(title)"))
        XCTAssertTrue(source("SessionSheet.swift").contains("SecondaryButton(title: \"Cerrar resumen\")"))
        XCTAssertTrue(source("SessionSheet.swift").contains("DotLine(parts: progressParts)"), "El avance del resumen no se corta (A9)")
        XCTAssertTrue(components.contains("part.tracking = Theme.Tracking.none"))
        XCTAssertTrue(source("MesaScreen.swift").contains("actions(book).padding(.top, Theme.Space.l)"))
        XCTAssertTrue(source("Layout.swift").contains(".transaction(value: paired) { $0.disablesAnimations = true }"),
                      "Al armarse el pliego, la lista no se queda a medio regresar (B1)")
        XCTAssertTrue(source("SlitScreen.swift").contains(".frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)"),
                      "La hendidura en el pliego tapa el libro de orilla a orilla y no cruza el pliegue (B2)")
        XCTAssertTrue(source("BookDetailScreen.swift").contains("\"Libro \\($0) de la serie\""),
                      "Una serie con el nombre del libro no se lee dos veces (A40)")
        XCTAssertTrue(source("MesaScreen.swift").contains("if !sessions.sessions.isEmpty && diaryBeside {\n            // Con tu Diario en la página derecha, la semana no se repite aquí; su «Diario ›» sí se queda,\n            // para volver a él después de abrir un libro de la mesa (ronda 7, C2).\n            SectionHeader(title: \"Esta semana\") { diaryLink }"),
                      "Con el Diario al lado, la Mesa no repite tu semana pero conserva su «Diario ›» (B11, ronda 7 C2)")
        XCTAssertTrue(DesignRulesTests.piece("SheetActions").contains("room -= Theme.Window.barClock"),
                      "Con la hora en el renglón de la barra, «Guardar cambios» baja al pie en vez de esconderse (B9)")
        let library = source("LibraryScreen.swift")
        let count = library.range(of: "CountLine(text: summary(books))")!.lowerBound
        let indexStack = library.range(of: "// Bajo el conteo, todo deja libre la columna del índice A–Z")!.lowerBound
        XCTAssertLessThan(count, indexStack, "El orden va a la orilla de las acciones, fuera del margen del índice (A14)")
        let appearance = source("ReaderAppearance.swift")
        XCTAssertTrue(appearance.contains("fontGrid(stacked: false)\n                    fontGrid(stacked: true)"),
                      "En el panel angosto, los nombres de las letras enteros, la muestra arriba (A39)")
        let detail = source("BookDetailScreen.swift")
        XCTAssertTrue(detail.contains("window.fold == nil && (!window.isShort || typeSize.isAccessibilitySize)"),
                      "Con la letra más grande en una ventana baja, «Empezar a leer» fijo al pie (A1)")
        XCTAssertTrue(detail.contains("if window.isShort || typeSize.isAccessibilitySize {"),
                      "Con la letra más grande, la portada chica junto al título (A3)")
    }
    /// A medio abrir sobre la mesa, lo de arriba sigue siendo ventana baja y sus botones bajan todos a la
    /// franja: el de la ficha, la ✕ de Ajustes; sin botones abajo, la franja tampoco se llena; un panel no
    /// hereda la franja ni el título en la barra; la hora solo se resta arriba (ronda 7, C1 y C3 a C7, C14).
    func testRoundSevenKeepsTheBridgeWhole() {
        let layout = source("Layout.swift")
        XCTAssertTrue(layout.contains("if case .stacked(let top, _, _) = pair, case .stacked(_, _, let bottom) = placed {"),
                      "Lo de arriba se mide con su mitad visible, sin la franja (C1)")
        XCTAssertTrue(layout.contains(".padding(.bottom, bridgeBelow + max(0, Theme.Size.bridgeBar - barInset))"),
                      "Sin botones abajo, la franja no se llena de contenido (C4)")
        XCTAssertTrue(layout.contains("inside.environment(\\.bridgeBelow, nil)\n"),
                      "El panel en su página no hereda la franja (C6)")
        XCTAssertTrue(layout.contains(".environment(\\.bridgeBelow, nil)\n            .environment(\\.panelHost, nil)"),
                      "El panel subido a la raíz tampoco (C6)")
        XCTAssertTrue(layout.contains("sheet.environment(\\.panelBelowClock, false)"))
        XCTAssertTrue(DesignRulesTests.piece("SheetActions").contains("(panel != nil && panelBelowClock)"),
                      "El panel de la mitad de abajo no resta la hora (C7)")
        XCTAssertTrue(source("BookDetailScreen.swift").contains("bridgeBelow != nil || (window.fold == nil"),
                      "«Empezar a leer» baja a la franja (C3)")
        let settings = source("SettingsScreen.swift")
        XCTAssertTrue(settings.contains("ToolbarItem(placement: .bottomBar) { CloseButton(label: \"Cerrar Ajustes\", style: .bar, action: close) }"))
        XCTAssertTrue(settings.contains("ToolbarItem(placement: bridgeBelow != nil ? .bottomBar : .topBarTrailing)"),
                      "La ✕ de Ajustes baja con el «atrás» (C5)")
        XCTAssertFalse(source("MesaScreen.swift").contains("20 * 60"))
        XCTAssertFalse(source("Components.swift").contains("20 * 60"), "La sesión larga es `Reader.longSession` (C14)")
    }
    /// Abierto de pie, nada cae en el pliegue: el panel de abajo empieza después del lomo y un pliego va
    /// siempre una parte por mitad, aunque lo de arriba no quepa o la letra sea la más grande; y el libro no
    /// se mueve al mostrar sus controles (ronda 7, B1, B3, B6, B7, B9).
    func testRoundSevenNothingOnTheFold() {
        let layout = source("Layout.swift")
        XCTAssertTrue(layout.contains("shade.frame(height: halves.top.height + window.spineHalf)"), "B1")
        let spread = layout.components(separatedBy: "struct Spread<").dropFirst().first?
            .components(separatedBy: "\nextension Spread").first ?? ""
        XCTAssertTrue(spread.contains("if let halves = window.halves(of: frame, minHalf: Theme.Window.minPage) {\n            return .halves(top: halves.top.height)"),
                      "Con el pliegue de lado a lado, siempre una por mitad (B6, B7, B9)")
        XCTAssertFalse(spread.contains("leadingHeight"), "La mitad no depende de que lo de arriba quepa")
        XCTAssertTrue(layout.contains("PanelPlacement.choose(fold: window.fold?.axis,"),
                      "Dónde se abre un panel lo decide `PanelPlacement` (B4, B8; su prueba: PanelPlacementTests)")
        let reader = source("ReaderView.swift")
        XCTAssertTrue(reader.contains("pageTops[$0.shape] = max($0.top, kin ?? $0.top)")
                      && reader.contains(".onGeometryChange(for: TopInset.self)")
                      && reader.contains(".padding(.top, flow == .scrolled ? Theme.Space.joined : pageTop)"),
                      "Al mostrar u ocultar los controles la página no se mueve ni se vuelve a paginar (R2-D9-A, B3)")
    }
    /// Una pantalla que esconde el «atrás» del sistema lo hace antes de su receta: después le ganaba al de
    /// `FoldBack` y lo que llega solo a la página de lo que abres traía un «‹» que no lleva a nada (ronda 7, B16).
    func testBackHidingGoesBeforeTheRecipe() {
        let recipes = [".pushedScreen(", ".formScreen()", ".screen("]
        for file in DesignRulesTests.sources("App/Shared") where !file.path.hasSuffix("Design/Layout.swift") {
            let lines = file.text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            for (index, line) in lines.enumerated() where line.hasPrefix(".navigationBarBackButtonHidden(") {
                let next = lines[(index + 1)...].first { !$0.isEmpty && !$0.hasPrefix("//") } ?? ""
                XCTAssertTrue(recipes.contains { next.hasPrefix($0) },
                              "\(file.path):\(index + 1): el «atrás» se esconde justo antes de la receta")
            }
        }
    }
    /// Buscar en el libro, cerrado, con el campo abajo como Buscar; «Aquí vas» nunca entre dos resultados
    /// de la misma página (ronda 7, A18, A19).
    func testBookSearchReadsLikeSearch() {
        let tools = source("ReaderToolsSheet.swift")
        XCTAssertTrue(tools.contains("if part == .search && fieldBelow { BottomBar { searchField } }"), "A18")
        XCTAssertTrue(tools.contains("private var fieldBelow: Bool { window.fold == nil && !window.isShort }"), "A18")
        XCTAssertTrue(tools.contains("SearchHere.markBefore("), "A19: su prueba en PanelPlacementTests")
    }
    /// Ronda 8 del Duo cerrado: en una ventana baja, lo empujado lleva su nombre junto al «atrás» (A4).
    func testRoundEightShortPushedScreensKeepTheirRows() {
        let heading = DesignRulesTests.piece("ScreenHeading")
        XCTAssertTrue(heading.contains("if besideBack && !title.isEmpty && window.isShort && !typeSize.isAccessibilitySize {"), "A4")
        XCTAssertTrue(heading.contains("ToolbarItem(placement: .topBarLeading) { barName }\n                    .sharedBackgroundVisibility(.hidden)"),
                      "Como texto junto al «atrás», sin cápsula")
        XCTAssertTrue(source("Components.swift").contains("if bar { screen.environment(\\.headingBesideBack, title.isEmpty) }"))
    }
    /// Lo que solo cierra va a la derecha; a la izquierda, lo que descarta (ronda 7, A22; ronda 8, A16).
    func testOnlyClosingGoesRight() {
        for file in DesignRulesTests.sources("App/Shared") where !file.path.contains("/Mac/") {
            let lines = file.text.components(separatedBy: "\n")
            for (index, line) in lines.enumerated() where line.contains("placement: .cancellationAction") {
                let next = lines[index...].prefix(3).joined()
                // La única excepción es la nota: su derecha es «Editar» y «Guardar la nota».
                if next.contains("BarButton(\"Cerrar") {
                    XCTAssertTrue(next.contains("BarButton(\"Cerrar la nota\")"),
                                  "\(file.path):\(index + 1): lo que solo cierra va a la derecha")
                }
            }
            // Una salida sola, sin «guardar» a su lado, también cierra: a la derecha (ronda 9, C9).
            for (index, line) in lines.enumerated() where line.contains(".sheetActions(leave: SheetAction(title: \"Cerrar") {
                let call = lines[index...].prefix(2).joined()
                XCTAssertFalse(call.contains("confirm: nil"), "\(file.path):\(index + 1): sin confirmar, cerrar va a la derecha")
            }
        }
    }

    /// Todo panel en el que se escribe dice `typing:`: así va arriba del pliegue con el teclado abajo y no
    /// en la mitad que el teclado tapa (ronda 9, C1, C2, C6). Se revisa cada `.sidePanel` de la app: si lo que
    /// abre tiene un campo, la llamada lo dice.
    func testEveryPanelWithAFieldSaysTyping() {
        let files = DesignRulesTests.sources("App/Shared")
        let fields = ["TextField(", "TextEditor(", "SecureField(", ".searchable(", "SearchField(", "FieldRow(", "LabeledField("]
        func body(of name: String) -> String? {
            for file in files {
                // El nombre entero: «Label» no es «LabeledField».
                guard let start = [":", "<", " "].lazy.compactMap({ file.text.range(of: "struct \(name)\($0)") }).first else { continue }
                let rest = file.text[start.upperBound...]
                // Solo vistas: un `Target` del lector no es lo que se ve en el panel.
                guard rest.prefix(while: { $0 != "\n" }).contains("View") else { continue }
                let ends = ["\nstruct ", "\nprivate struct ", "\nfileprivate struct ", "\nextension ", "\nenum ",
                            "\nprivate enum ", "\nfinal class ", "\nclass ", "\n@Observable", "\n}\n"]
                let end = ends.compactMap { rest.range(of: $0)?.lowerBound }.min() ?? rest.endIndex
                return String(rest[..<end])
            }
            return nil
        }
        var checked = 0
        for file in files {
            let lines = file.text.components(separatedBy: "\n")
            for (index, line) in lines.enumerated() where line.contains("sidePanel(") && !line.contains("func sidePanel") {
                // Hasta el siguiente panel: dos seguidos no se mezclan.
                let call = lines[index...].prefix(4).enumerated()
                    .prefix { $0.offset == 0 || !$0.element.contains("sidePanel(") }
                    .map(\.element).joined(separator: "\n")
                let header = call.prefix(while: { $0 != "{" })
                let names = call.matches(of: #/([A-Z][A-Za-z]+)\(/#).map { String($0.output.1) }
                // También las vistas que lleva adentro, un nivel; lo que abre en otro panel tiene su propia llamada (ronda 9, C4).
                func typing(_ name: String, depth: Int) -> Bool {
                    guard let text = body(of: name) else { return false }
                    if fields.contains(where: { text.contains($0) }) { return true }
                    guard depth > 0 else { return false }
                    let inner = Set(text.matches(of: #/([A-Z][A-Za-z]+)\(/#).map { String($0.output.1) }).subtracting([name])
                    return inner.contains { typing($0, depth: depth - 1) }
                }
                let typed = names.contains { typing($0, depth: 1) }
                if typed {
                    checked += 1
                    XCTAssertTrue(header.contains("typing:") && !header.contains("typing: false"),
                                  "\(file.path):\(index + 1): el panel tiene un campo y no dice `typing:`")
                }
            }
        }
        XCTAssertGreaterThanOrEqual(checked, 6, "La prueba encuentra los paneles en los que se escribe")
    }

    /// Ronda 8 del Duo cerrado: el título de la nota no queda a medio renglón al escribir (A1); con la
    /// letra más grande, «Empezar a leer» antes del avance también acostado (A2); un posible duplicado
    /// nunca se afirma (A11).
    func testRoundEightClosedReadsWhole() {
        XCTAssertTrue(source("NoteScreen.swift").contains(".fadesUnderTop()"), "A1")
        let mesa = source("MesaScreen.swift")
        XCTAssertTrue(mesa.contains("if typeSize.isAccessibilitySize && !window.tabletop { actions(book).padding(.top, Theme.Space.l) }"), "A2")
        XCTAssertEqual(flat(mesa).components(separatedBy: "actions(book)").count - 1, 4,
                       "A2, B9: el botón una sola vez en cada forma (letra grande corta o alta, de siempre, a medio abrir)")
        XCTAssertTrue(Duplicates.short.hasPrefix("¿") && Duplicates.short.hasSuffix("?"), "A11")
        XCTAssertNotEqual(Duplicates.symbol, "equal.square", "A11: no es la hoja del Cuaderno")
    }
    /// Duo abierto de pie, ronda 8: el calendario del mes va entero en la mitad de abajo, como en una
    /// ventana baja (B5); el libro abre con sus controles y solo se esconden cuando ya se acomodó (B4).
    func testRoundEightOpenKeepsHalvesWhole() {
        XCTAssertTrue(source("DiaryScreen.swift").contains("window.isShort || window.fold?.axis == .horizontal"), "B5")
        let reader = source("ReaderView.swift")
        XCTAssertTrue(reader.contains("@State private var showsChrome = true"), "B4")
        XCTAssertTrue(reader.contains("if settled, LaunchOptions.hidesReaderChrome { showsChrome = false }"), "B4")
        XCTAssertTrue(source("MesaScreen.swift").contains("if window.tabletop { actions(book) }"), "B9: a medio abrir, «Empezar a leer» abajo")
        let parts = source("Components.swift")
        // En `formScreen` mismo, no en cualquier parte del archivo (ronda 10, C12).
        let form = parts.range(of: "func formScreen()").map { String(parts[$0.lowerBound...].prefix(1200)) } ?? ""
        XCTAssertTrue(flat(form).contains(flat(".contentMargins(.horizontal, Theme.Space.gutter, for: .scrollContent)")),
                      "A18, A19: un formulario en el margen de toda la app")
        XCTAssertTrue(flat(parts).contains(flat(".buttonStyle(.glassProminent)\n.tint(Theme.action)")),
                      "A20: lo que confirma, en la cápsula llena")
        for name in ["BookDetailScreen.swift", "MesaScreen.swift"] {
            XCTAssertTrue(flat(source(name)).contains(flat(".font(window.isShort ? .bookTitleShort : .bookTitle)")), "\(name): A13")
        }
        XCTAssertTrue(flat(source("SessionSheet.swift")).contains(flat("if closePanel != nil { BottomBar { buttons } }")),
                      "A10: en su página, los botones del resumen al pie")
        XCTAssertTrue(source("WelcomeScreen.swift").contains("private var textWithTitle: Bool { window.fold?.axis == .horizontal || window.isShort }"),
                      "Ronda 9, A3: la bienvenida acostada se lee en orden")
        XCTAssertTrue(source("Layout.swift").contains(".modifier(KeepsOffWindowEdges())"), "Ronda 9, A2: la cámara no cae sobre un panel")
    }
    /// Duo cerrado, ronda 7: la pestaña elegida en verde en las dos barras; los avisos con sus botones en
    /// tinta; el conteo de Buscar como los demás; la ficha dice que su número es de ficha; ningún rótulo
    /// de cifra se parte en dos (A3, A12, A28, A32, A40).
    func testRoundSevenClosedReadsTheSame() {
        XCTAssertTrue(DesignRulesTests.piece("FoldRail").contains(".foregroundStyle(chosen ? Theme.accent : Theme.secondaryInk)"), "A3")
        XCTAssertTrue(flat(source("Layout.swift")).contains(flat("message: { message() }\n.tint(Theme.ink)")) || flat(source("Layout.swift")).contains("}.tint(Theme.ink)"), "A12, A7 de la ronda 8: quien presenta el aviso va en tinta")
        XCTAssertTrue(source("SearchScreen.swift").contains("CountLine(text: summary(found))"), "A40")
        XCTAssertTrue(source("BookDetailScreen.swift").contains("SectionLabel(text: \"Ficha Nº \\(number)\")"), "A32")
        for name in ["SessionSheet.swift", "BookDetailScreen.swift"] {
            XCTAssertFalse(source(name).contains("label: \"palabras por minuto\""), "\(name): A28")
        }
    }
    /// La nota corre en el renglón cómodo también acostada; el conteo de Biblioteca sin hueco debajo; las
    /// flechas del Diario en el margen (ronda 7, A16, A34, A37).
    func testRoundSevenKeepsMarginsAndMeasure() {
        let note = source("NoteScreen.swift")
        XCTAssertTrue(note.contains(".readingColumn(prose: true)") && note.contains(".screenContent(prose: true)"), "A16")
        XCTAssertTrue(source("Layout.swift").contains("let cap = prose ? measure : window.columnCap("), "A16")
        XCTAssertFalse(source("LibraryScreen.swift").contains(".padding(.top, window.isShort ? Theme.Space.xs : Theme.Space.l)"), "A34")
        let diary = source("DiaryScreen.swift")
        XCTAssertTrue(diary.contains("height: Theme.Size.tapTarget, alignment: .leading)") && diary.contains("height: Theme.Size.tapTarget, alignment: .trailing)"), "A37")
    }
    /// La barra de avance del lector nunca se encoge a menos de lo que se arrastra, y la guía no usa un
    /// dibujo de lista como el índice (ronda 7, A9 y A10).
    func testReaderBarStaysUsable() {
        let reader = source("ReaderView.swift")
        XCTAssertTrue(reader.contains("scrubber.frame(minWidth: Theme.Size.scrubberMin)"), "A9")
        XCTAssertTrue(reader.contains("Text(positionShort)"), "A9")
        XCTAssertTrue(reader.contains("Image(systemName: \"eyeglasses\").roundInGlass()"), "A10")
    }

    /// Ronda 9, B2 a B5: a medio abrir, lo que se toca va abajo y nada ofrece botones de lo que no se ve.
    func testTabletopTouchesBelow() {
        let layout = flat(source("Layout.swift"))
        // Bajo un panel, nada de la franja se ofrece: el «atrás», la acción, el pie y la ✕ de Ajustes
        // (ronda 10, B3 y B9; con `.toolbar(.hidden)` seguían asomando).
        XCTAssertTrue(layout.contains(flat(".transformEnvironment(\\.panelCovers) { if isPresented && inPage { $0 = true } }")), "B2, B9")
        XCTAssertTrue(layout.contains(flat("if showsBack && !(covered && below) {")), "B3")
        XCTAssertTrue(layout.contains(flat("if shown && !covered {")), "B3")
        XCTAssertTrue(flat(source("Components.swift")).contains(flat("if !(below && covered) {")), "B3")
        XCTAssertTrue(flat(source("SettingsScreen.swift")).contains(flat("if let closing, !(covered && bridgeBelow != nil) {")), "B9")
        // Una pantalla de toda la ventana (el Diario) deja el «atrás» de iOS arriba: abajo no se veía (ronda 10, B4).
        XCTAssertTrue(layout.contains(flat("if bar, inFoldDetail, !Duo.systemBack {")), "B4")
        XCTAssertTrue(flat(source("NoteScreen.swift")).contains(flat("ScreenAction(typing: editing)")), "C3 de la ronda 10")
        XCTAssertTrue(flat(source("ReviewScreen.swift")).contains(flat(".pinnedFooter(shown: !pending.isEmpty && (choosing || bridgeBelow != nil))")), "B5")
        // Un botón fijo que confirma va con `.pinnedFooter`: puesto a mano en `BottomBar` no baja a la franja.
        // (La búsqueda y «Sesión terminada» ponen ahí un campo o los botones de su panel, que no van a la franja.)
        for file in DesignRulesTests.sources("App/Shared/Screens") {
            // Ninguna pantalla junta `BottomBar` con un `PrimaryButton`, con cualquier botón o salto de línea en medio.
            let text = flat(file.text)
            var rest = Substring(text)
            while let range = rest.range(of: "BottomBar{") {
                let body = rest[range.upperBound...].prefix(300)
                XCTAssertFalse(body.prefix(while: { $0 != "}" }).contains("PrimaryButton"), "\(file.path): B5")
                rest = rest[range.upperBound...]
            }
        }
        // Todo `navigationDestination(isPresented:)` o `(item:)` dice su lugar en la pila (ronda 10, C4).
        for file in DesignRulesTests.sources("App/Shared") {
            var rest = Substring(file.text)
            while let range = rest.firstRange(of: #/\.navigationDestination\((isPresented|item):/#) {
                let call = rest[range.lowerBound...].prefix(500)
                XCTAssertTrue(call.contains(".environment(\\.foldDepth, depth + 1)"), "\(file.path): B4")
                rest = rest[range.upperBound...]
            }
        }
    }

    /// Ronda 9, A9 y B19: «Aa» y las herramientas del libro se cierran con la misma ✕.
    func testReaderToolsCloseLikeAppearance() {
        XCTAssertTrue(flat(source("ReaderToolsSheet.swift")).contains(flat("CloseButton(label: \"Volver al libro\", style: .bar)")))
        XCTAssertFalse(source("ReaderToolsSheet.swift").contains("BarButton(\"Volver al libro\")"))
        // En su página, «Aa» lleva la misma ✕ en su barra, no la del panel (ronda 12, A4).
        XCTAssertFalse(source("ReaderView.swift").contains("closeLabel: \"Volver al libro\""))
        XCTAssertEqual(source("ReaderAppearance.swift").components(separatedBy: "CloseButton(label: \"Volver al libro\", style: .bar)").count, 2)
    }

    /// Ronda 9, A10 y B14; ronda 10, C1: la nota se guarda sola, con una sola salida mientras escribes.
    func testNoteHasOneWayOutWhileWriting() {
        let note = source("NoteScreen.swift")
        XCTAssertFalse(note.contains("Dejar como está"))
        XCTAssertTrue(note.contains(".onDisappear { if editing { save() } }"))
    }

    /// Ronda 10, A3, A4, A6, A7: Ajustes en un solo margen y un solo papel; «Aa» con su ✕; lo apagado se lee.
    func testRoundTenClosedDuo() {
        let card = DesignRulesTests.piece("SettingsCard")
        // Sin espacios: con otra sangría también falla (ronda 11, C16).
        let header = flat(card).components(separatedBy: "CapsText(text:title)").dropFirst().first?.prefix(80) ?? ""
        XCTAssertFalse(header.contains(".padding(.horizontal"), "A6")
        XCTAssertFalse(flat(card).contains(flat("HelpText(text: help, more: more).padding(.horizontal")), "A6")
        XCTAssertTrue(flat(source("SettingsScreen.swift")).contains(flat(".environment(\\.formPaper, Theme.sunken)")), "A7")
        XCTAssertTrue(flat(source("Components.swift")).contains(flat(".modifier(FormPaper())")), "A7")
        XCTAssertFalse(flat(source("Components.swift")).contains(flat(".readingColumn().background(Theme.paper.ignoresSafeArea())")), "A7")
        XCTAssertTrue(flat(source("ReaderAppearance.swift")).contains(flat("if inPanel == nil { CloseButton(label: \"Volver al libro\", style: .glass) { dismiss() } }")), "A4")
        XCTAssertTrue(source("Components.swift").contains("foregroundStyle(confirm.disabled ? Theme.secondaryInk : Theme.onAction)"), "A3")
        // Ronda 11, B2 y B8: el lomo del pliego y los paneles abiertos en él llevan el papel de quien los arma.
        let layout = flat(source("Layout.swift"))
        XCTAssertTrue(layout.contains(flat(".background(formPaper.ignoresSafeArea())\n        .onPreferenceChange(WritingAbove.self) { writingAbove = $0 }")), "B2")
        XCTAssertFalse(layout.contains(flat("paper: paper, close: close")), "B8: el panel en una página usa pagePaper")
        // Ronda 12, C3: el papel hondo va sobre todo Ajustes, también afuera del panel de Calibre, así su marco lo hereda.
        let settings = flat(source("SettingsScreen.swift"))
        let calibre = settings.components(separatedBy: "$migratingCalibre){").dropFirst().first?.components(separatedBy: ".fileImporter").first ?? ""
        XCTAssertTrue(calibre.contains(flat(".environment(\\.formPaper, Theme.sunken)")), "B2, C3")
    }

    /// Ronda 10, B5: abierto de pie, escribir en la nota de arriba no mueve el pliego.
    func testStackedPairIgnoresTheKeyboard() {
        XCTAssertTrue(source("Layout.swift").contains(".ignoresSafeArea(pair.isStacked && !typesInList ? .keyboard : [], edges: .bottom)"))
        // Buscar se escribe en la lista: ahí la lista sí se encoge con el teclado (ronda 11, C1).
        XCTAssertTrue(source("SearchScreen.swift").contains("FoldSplit(path: $path, typesInList: true)"))
        // La Biblioteca lee la ventana de su lista adentro del pliego (ronda 11, C2): ningún `window.isShort`
        // antes del primer `InsideFold`.
        let library = source("LibraryScreen.swift")
        if let inside = library.range(of: "InsideFold {") {
            XCTAssertFalse(library[..<inside.lowerBound].contains("window.isShort"), "C2")
        } else {
            XCTFail("C2: la Biblioteca no usa InsideFold")
        }
    }

    /// Ronda 10, B20: la marca de duplicado nunca se corta; si ni el nombre corto cabe, va solo su ícono.
    func testDuplicateMarkNeverTruncates() {
        let mark = DesignRulesTests.piece("DuplicateMark")
        let short = mark.range(of: "Label(Duplicates.short")
        let icon = mark.range(of: "Image(systemName: Duplicates.symbol)")
        XCTAssertNotNil(short); XCTAssertNotNil(icon)
        if let short, let icon { XCTAssertLessThan(short.lowerBound, icon.lowerBound, "El ícono solo es lo último que prueba") }
    }

    /// Ronda 10, B11: quien arma un pliego (`FoldSplit`) no lee lo del pliego desde afuera: ahí siempre
    /// valía lo de afuera y la Mesa repetía tu semana junto al Diario.
    func testFoldBuildersDoNotReadFoldEnvironmentFromOutside() {
        for file in DesignRulesTests.sources("App/Shared/Screens") {
            for part in file.text.components(separatedBy: "\nstruct ").dropFirst() where part.contains("FoldSplit(") {
                let body = part.components(separatedBy: "\n}\n").first ?? part
                for key in ["inFoldList", "inFoldDetail", "bridgeBelow", "foldListPlace"] {
                    XCTAssertFalse(body.contains("@Environment(\\.\(key))"), "\(file.path): \(key) leído afuera del pliego")
                }
                // En dos mitades cada pila tiene su ventana: su alto se lee adentro (`InsideFold { inner, … }`),
                // nunca con la `window` de quien arma el pliego (ronda 11, C2; ronda 12, C7 y C8).
                if !body.contains("halves: false") {
                    for read in ["window.isShort", "window.usableHeight", "window.pane"] {
                        XCTAssertFalse(body.contains(read), "\(file.path): \(read) leído afuera del pliego")
                    }
                }
            }
        }
    }

    /// Ronda 10, A21: en una ventana baja las cifras de una sesión van en la letra de la ventana baja.
    func testStatTrioShrinksInShortWindows() {
        XCTAssertTrue(DesignRulesTests.piece("StatTrio").contains(".font(window.isShort ? .bookTitleShort : .bookTitle)"))
    }

    /// Ronda 10, A25: las acciones sobre la lista de Por revisar llevan su dibujo.
    func testReviewBulkActionsLookLikeActions() {
        let review = flat(source("ReviewScreen.swift"))
        XCTAssertTrue(review.contains(flat("systemImage: \"text.badge.checkmark\")")))
        XCTAssertTrue(review.contains(flat("systemImage: choosing ? \"checklist.unchecked\" : \"checklist\")")))
        // Toda la fila lleva dibujo (ronda 11, C15).
        let bulk = review.components(separatedBy: "privatevarbulkActions").dropFirst().first?.components(separatedBy: "@ViewBuilder").first ?? ""
        XCTAssertEqual(bulk.components(separatedBy: "TextAction(").count, bulk.components(separatedBy: "systemImage:").count)
        // Los dibujos de un estado del libro tienen un solo significado (ronda 11, C3).
        // Cualquier aparición, no solo `systemImage:` (también en un `? :` o en un `var symbol`): los estados
        // viven en LectoraCore (Wording.swift), y en la app no se escriben (ronda 12, C2).
        for file in DesignRulesTests.sources("App/Shared") {
            for symbol in ["\"checkmark.circle\"", "\"xmark.circle\"", "\"book.pages\"", "\"text.book.closed\""] {
                XCTAssertFalse(file.text.contains(symbol), "\(file.path): \(symbol) es un estado del libro")
            }
        }
        // Ni el de otra acción: la varita es «Buscar datos» (ronda 12, C1).
        XCTAssertFalse(review.contains("wand.and.stars"))
    }

    /// Ronda 12: Duo cerrado (A) y a medio abrir o abierto (B).
    func testRoundTwelve() {
        let layout = flat(source("Layout.swift"))
        // B1: mientras escribes arriba, la lista de abajo queda en papel (la nota lo avisa).
        XCTAssertTrue(layout.contains(flat(".opacity(pair.isStacked && writingAbove ? 0 : Theme.Emphasis.rest)")), "B1")
        XCTAssertTrue(flat(source("NoteScreen.swift")).contains(flat(".preference(key: WritingAbove.self, value: editing)")), "B1")
        // B7: el «atrás» en la franja va a la izquierda, no solo al centro.
        XCTAssertTrue(layout.contains(flat("if below, #available(iOS 26.0, *) { ToolbarSpacer(.flexible, placement: .bottomBar) }")), "B7")
        // B6: a medio abrir, las acciones de Por revisar van en la franja.
        let review = flat(source("ReviewScreen.swift"))
        XCTAssertTrue(review.contains(flat("if bridgeBelow == nil { bulkActions")), "B6")
        XCTAssertTrue(review.contains(flat(".pinnedFooter(shown: !pending.isEmpty && (choosing || bridgeBelow != nil))")), "B6")
        // A6, B2: toda receta de pantalla pinta el papel de quien la abre (hondo en Ajustes), también bajo su barra.
        let components = source("Components.swift")
        XCTAssertEqual(components.components(separatedBy: ".modifier(FormPaper())").count - 1, 3, "A6")
        XCTAssertFalse(flat(components).contains(flat("let screen = self\n            .background(Theme.paper.ignoresSafeArea())")), "A6")
        // El título grande de una hoja y la barra fija de abajo tampoco pintan el papel claro fijo.
        XCTAssertTrue(flat(components).contains(flat(".padding(.bottom, Theme.Space.s)\n                    .background(paper)")), "A6")
        XCTAssertTrue(components.contains(".background(paper.ignoresSafeArea(edges: .bottom))"), "A6")
        // B3: en la página derecha, el título grande a la altura del de la lista.
        XCTAssertTrue(components.contains("guard inFoldDetail, listPlace == .beside else { return 0 }"), "B3")
        // B4: lo de arriba, cortado por el pliego, dice que sigue.
        XCTAssertTrue(source("Layout.swift").contains(".scrollIndicatorsFlash(onAppear: pair.isStacked)"), "B4")
        // A2: la hoja que mide su contenido no suma la raya de inicio.
        XCTAssertTrue(components.contains("{ $0.safeAreaInsets.top } action: { chrome = $0 }"), "A2")
        // A9: el punto y el dibujo de una fila ocupan el mismo lugar.
        XCTAssertEqual(DesignRulesTests.piece("LinkRow").components(separatedBy: "markSlot").count - 1, 3, "A9")
    }
}
