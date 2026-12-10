import CoreGraphics
import Foundation
@testable import LectoraCore
import XCTest

/// Lo que dejó pendiente la ronda 3 del iPhone Duo (30 nov 2026), corregido en la ronda 4. Lo que se
/// puede calcular se prueba por su conducta (en LectoraCore); lo que solo vive en cómo se arma una
/// vista, por el código. Cada prueba falla si el defecto vuelve.
final class RondaCuatroDuoTests: XCTestCase {
    private var ui: [DesignRulesTests.Source] { DesignRulesTests.ui }

    private func source(_ name: String) -> String {
        DesignRulesTests.sources("App/Shared").first { $0.path.hasSuffix("/" + name) }?.text ?? ""
    }

    /// Renglones de código (sin comentarios) de todo lo que arma la app en el iPhone.
    private func codeLines() -> [(path: String, line: Int, code: String)] {
        ui.filter { !$0.path.contains("/Mac/") }
            .flatMap { file in
                file.lines.enumerated().compactMap { index, line in
                    let code = line.trimmingCharacters(in: .whitespaces)
                    return code.hasPrefix("//") ? nil : (file.path, index + 1, code)
                }
            }
    }

    // MARK: A13, A14, B24 · El pasaje de una nota: entre palabras y sin repetir el título

    func testExcerptCutsBetweenWords() {
        let text = "Comala no se describe: se oye. Los murmullos hacen el trabajo que en otra novela haría el narrador."
        let excerpt = text.excerpt(around: ["trabajo"], reach: 20)
        XCTAssertNotNil(excerpt)
        let inner = excerpt!.trimmingCharacters(in: CharacterSet(charactersIn: "…"))
        // Cada palabra del pasaje es una palabra entera del texto.
        let words = Set(text.split(separator: " ").map(String.init))
        for word in inner.split(separator: " ") {
            XCTAssertTrue(words.contains(String(word)), "«\(word)» quedó a media palabra en «\(excerpt!)»")
        }
        XCTAssertTrue(excerpt!.hasPrefix("…") && excerpt!.hasSuffix("…"))
        XCTAssertTrue(excerpt!.contains("trabajo"))
        XCTAssertEqual("Corto y ya".excerpt(around: ["corto"], reach: 60), "Corto y ya", "Lo que cabe, sin «…»")
        XCTAssertNil("Nada aquí".excerpt(around: ["Borges"], reach: 60))
        XCTAssertEqual("Él leyó a Borgés".excerpt(around: ["borges"], reach: 60), "Él leyó a Borgés", "Sin acentos ni mayúsculas")
    }

    func testSearchExcerptLeavesTheTitleOut() {
        let note = Note(fileName: "Ideas sueltas.md", text: "# Ideas sueltas\n\nEl cuento como máquina: **Cortázar** y Borges.")
        XCTAssertFalse(note.plainBody.contains("Ideas sueltas"), "El título ya va arriba del pasaje")
        XCTAssertTrue(note.plainBody.contains("El cuento como máquina: Cortázar y Borges."), "Sin marcado")
        XCTAssertEqual(note.plainBody.excerpt(around: ["ideas"], reach: 60), nil,
                       "Lo buscado en el título no se enseña otra vez en el pasaje")
    }

    /// Regla 9: un texto de varios renglones que no cabe termina tras una palabra entera
    /// (`WordTailText`), nunca «nar…».
    func testPreviewsEndAfterAWholeWord() {
        let cut = codeLines().filter { item in
            item.code.hasPrefix("Text(") && ["summaryLines", "resultLines"].contains { item.code.contains(".lineLimit(Theme.Size.\($0))") }
        }
        XCTAssertEqual(cut.map { "\($0.path):\($0.line)" }, [], "Un pasaje que se corta va en WordTailText")
        let row = source("Components.swift").components(separatedBy: "struct NoteRow").dropFirst().first ?? ""
        XCTAssertTrue(row.contains("WordTailText(Found.marked(preview"), "La vista previa de una nota se corta entre palabras")
    }

    // MARK: C32 · El pliegue es el que da iOS, no la mitad de la ventana

    private func window(_ width: CGFloat, _ height: CGFloat, leading: CGFloat = 0, trailing: CGFloat = 0,
                        division: WindowLayout.Division?? = nil) -> WindowLayout {
        WindowLayout.make(size: CGSize(width: width, height: height), leading: leading, trailing: trailing,
                          shortHeight: 500, foldWidth: 48, stripMin: 24,
                          division: division ?? duoDivision(width, height))
    }

    func testFoldFollowsTheHingeInMultitasking() {
        // La ventana entera: el pliegue a la mitad, como siempre.
        XCTAssertEqual(window(951, 669, division: duoDivision(951, 669)).fold?.position, 476)
        // La ventana en dos tercios desde la izquierda: el pliegue en la bisagra que da iOS (476), no a la mitad (317).
        let hinge = WindowLayout.Division(frame: CGRect(x: 466, y: 0, width: 20, height: 669), isActive: false)
        let wide = window(634, 669, division: hinge)
        XCTAssertEqual(wide.fold?.axis, .vertical)
        XCTAssertEqual(wide.fold?.position, 476)
        // Una ventana a la derecha: iOS da la bisagra en sus puntos.
        let right = WindowLayout.Division(frame: CGRect(x: 149, y: 0, width: 20, height: 669), isActive: false)
        XCTAssertEqual(window(634, 669, division: right).fold?.position, 159)
        // Una bisagra que no cruza la ventana no es pliegue.
        let outside = WindowLayout.Division(frame: CGRect(x: -15, y: 0, width: 20, height: 669), isActive: false)
        XCTAssertNil(window(470, 669, division: outside).fold)
        // Sin bisagra (un iPhone), sin pliegue aunque la ventana sea grande.
        XCTAssertNil(window(700, 900, division: .some(nil)).fold)
    }

    // MARK: B7 · Abierto y de pie, el aviso entero en una mitad

    func testCardsOpenInAHalfWhenStanding() {
        let tall = window(669, 951)
        let whole = CGRect(x: 0, y: 0, width: 669, height: 951)
        let page = tall.page(holding: whole, minPage: 280)
        XCTAssertEqual(page, CGRect(x: 0, y: 476, width: 669, height: 475), "Quien ocupa las dos mitades pregunta en la de abajo")
        XCTAssertEqual(tall.page(holding: CGRect(x: 0, y: 0, width: 669, height: 400), minPage: 280)?.maxY, 476, "Desde arriba, arriba")
        for card in [page!] {
            XCTAssertFalse(card.minY < 476 && card.maxY > 476, "Nada cruza el pliegue")
        }
        XCTAssertNil(window(466, 678).page(holding: whole, minPage: 280), "Sin pliegue, al centro como siempre")
    }

    // MARK: C2 · Lo de cortesía se distingue de lo que eliges tú

    func testCourtesyIsRememberedNotCounted() {
        var courtesy = FoldCourtesy<[String]>()
        courtesy.opened(["Rayuela"])
        courtesy.changed(to: ["Rayuela"])
        XCTAssertTrue(courtesy.leave(["Rayuela"]), "Intacta: al salir del pliego se quita")

        courtesy.opened(["Rayuela"])
        courtesy.changed(to: ["Bestiario"])
        XCTAssertTrue(courtesy.leave(["Bestiario"]), "Una ficha que solo mirabas desde la lista: al doblar vuelves a la lista (9 dic 2026)")
        courtesy.opened(["Rayuela"])
        courtesy.changed(to: ["Rayuela", "Sesión"])
        XCTAssertFalse(courtesy.leave(["Rayuela", "Sesión"], depth: 2), "Fuiste más adentro: se queda")

        courtesy.opened(["Rayuela"])
        courtesy.adopt()
        XCTAssertFalse(courtesy.leave(["Rayuela"]), "Empezaste a editar ahí: es tuyo")

        courtesy.opened(["Rayuela"])
        courtesy.changed(to: ["Rayuela", "Sesión"])
        courtesy.changed(to: ["Rayuela"])
        XCTAssertTrue(courtesy.leave(["Rayuela"]), "De vuelta a una sola ficha: al doblar vuelves a la lista")

        var never = FoldCourtesy<[String]>()
        XCTAssertFalse(never.leave([], depth: 0), "Sin nada abierto, nada que quitar")
    }

    // MARK: A38, B13 · Un botón de solo dibujo apagado se ve apagado

    func testIconButtonsLookOff() {
        let components = source("Components.swift")
        for name in ["IconButton", "AccentIconButton", "RoundIconButton"] {
            let body = components.components(separatedBy: "struct \(name): View {").dropFirst().first?
                .components(separatedBy: "\n}\n").first ?? ""
            XCTAssertTrue(body.contains("@Environment(\\.isEnabled)") && body.contains("isEnabled ?"),
                          "\(name): apagado sigue en su color de siempre")
        }
    }

    // MARK: A37 · Un filtro sin libros dice qué falta

    func testEmptyFiltersSayWhatIsMissing() {
        for state in ReadingState.allCases {
            let copy = state.emptyShelf
            XCTAssertFalse(copy.title.contains("coincide") || copy.message.contains("coincide"), "\(state): «Ningún libro coincide…» no ayuda")
            XCTAssertFalse(copy.title.isEmpty || copy.message.isEmpty)
        }
        let library = source("LibraryScreen.swift")
        XCTAssertTrue(library.contains("EmptyCopy.noMatch(filter)"), "El vacío de un estado usa su propio texto")
    }

    // MARK: A9, A10 · Los títulos de pantalla a la misma altura y en el mismo margen

    func testScreenTitlesShareTheirPlace() {
        let layout = source("Layout.swift")
        let column = layout.components(separatedBy: "struct ReadingColumn").dropFirst().first ?? ""
        XCTAssertFalse(column.contains("alignment: beforeFold == nil ? .center"), "El renglón cómodo va desde el margen, no centrado")
        let heading = source("Components.swift").components(separatedBy: "struct ScreenHeading").dropFirst().first ?? ""
        XCTAssertTrue(heading.contains("minHeight: Theme.Size.tapTarget"), "El título mide lo que una acción, la tenga o no")
    }

    // MARK: C1, B1, B3, B4 · Doblar no cierra ni rehace nada; lo de Ajustes se abre en su página

    func testFoldingKeepsWhatIsOpen() {
        let layout = source("Layout.swift")
        // D-9B y D-10C: las cuatro pestañas usan la pieza de Apple (`NativeSplit`, `testListsUseAppleSplit`); la lista
        // lleva su pila, que nunca crece: lo tocado va a la derecha y al doblar no se rehace.
        XCTAssertTrue(layout.contains("NavigationStack(path: listPath)"), "La lista es la misma pila al doblar")
        for (file, keys) in [("BookDetailScreen.swift", ["editing", "choosingCover"]), ("ReviewScreen.swift", ["editing", "searchingOther"])] {
            let text = source(file)
            for key in keys {
                XCTAssertTrue(text.contains("@Kept private var \(key): Bool"), "\(file): «\(key)» se cierra al doblar")
                XCTAssertTrue(text.contains(".sidePanel(isPresented: $\(key), keep:") || text.contains(".sidePanel(isPresented: $\(key), typing: true, keep:"), "\(file): lo escrito en «\(key)» se pierde al doblar")
            }
        }
        let settings = source("SettingsScreen.swift")
        XCTAssertFalse(settings.contains("NavigationLink { RulesScreen() }") || settings.contains("NavigationLink { ConnectorScreen"),
                       "Un enlace a una vista se empuja en la lista y deja la derecha en blanco")
        XCTAssertTrue(settings.contains("NavigationLink(value: SettingsPage.rules)"))
    }

    // MARK: C5, C7, C8, C30 · El aviso de una página

    func testPageAlertsReadLikeTheApp() {
        let layout = source("Layout.swift")
        let card = layout.components(separatedBy: "private struct AlertCard").dropFirst().first ?? ""
        XCTAssertTrue(card.contains("ScrollView { words }"), "Con la letra más grande el texto se desplaza y los botones quedan")
        XCTAssertTrue(card.contains(".background(Theme.card") && card.contains("Theme.track"), "Tarjeta con su filo, no papel sobre papel")
        XCTAssertTrue(card.contains("cancel.run?()"), "Escapar hace lo del botón para quedarse")
        XCTAssertFalse(layout.contains(".roundedBorder"), "El campo de un aviso es el de la app")
    }
}
