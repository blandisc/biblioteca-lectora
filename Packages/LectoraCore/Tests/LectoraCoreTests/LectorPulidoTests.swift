import LectoraCore
import XCTest

/// Pulido del lector (6 dic 2026): la pista de continuo no brinca, una parte del libro no se presenta como
/// capítulo, la tarjeta «Aa» se porta igual en libro, PDF y cómic, Buscar no deja franja vacía, las
/// pestañas de las herramientas se tocan bien y «Cómic» en un PDF abre cuadro por cuadro.
final class LectorPulidoTests: XCTestCase {
    private func text(_ path: String) -> String {
        DesignRulesTests.sources("App").first { $0.path == path }?.lines.joined(separator: "\n") ?? ""
    }

    /// «Maneras de amar»: «PRIMERA PARTE Equipo de herramientas…» es una parte; sus capítulos se ven como capítulos.
    func testPartsAreNotChapters() {
        let part = "PRIMERA PARTE Equipo de herramientas para las relaciones amorosas"
        XCTAssertTrue(ChapterHeading.isPart(part))
        XCTAssertTrue(ChapterHeading.isPart("Parte II. El regreso"))
        XCTAssertFalse(ChapterHeading.isPart("3 Primer paso: ¿a qué estilo pertenezco yo?"))
        XCTAssertFalse(ChapterHeading.isPart("La parte que falta"))
        XCTAssertEqual(ChapterHeading.split(part)?.kicker, "Primera parte")
        XCTAssertEqual(ChapterHeading.split(part)?.title, "Equipo de herramientas para las relaciones amorosas")
        XCTAssertEqual(ChapterHeading.split("3 Primer paso")?.kicker, "Capítulo 3")
        XCTAssertNil(ChapterHeading.split("Epílogo"))
        let depths = ChapterHeading.contentsDepths(
            labels: ["Introducción", "1 Uno", part, "3 Tres", "4 Cuatro", "Epílogo"],
            depths: [0, 1, 0, 1, 1, 0])
        XCTAssertEqual(depths, [0, 1, 0, 0, 0, 0], "Los capítulos de una parte suben a capítulo")
        let row = text("App/Shared/Design/Components.swift")
        XCTAssertTrue(row.contains("ChapterHeading.isPart(label)"), "En el índice una parte es encabezado")
        let reader = text("App/Shared/Reader/ReaderView.swift")
        XCTAssertTrue(reader.contains("ChapterHeading.split(chapter)"), "El lector dice «Primera parte», no la vuelve capítulo")
        let pull = text("App/Shared/Reader/ChapterPull.swift")
        XCTAssertTrue(pull.contains("ChapterHeading.isPart"), "El aviso de continuo dice «Siguiente parte»")
    }

    /// Con el Duo cerrado el aviso de continuo brincaba: mide siempre lo mismo y aparta su letrero más largo.
    func testPullHintKeepsItsPlace() {
        let pull = text("App/Shared/Reader/ChapterPull.swift")
        XCTAssertTrue(pull.contains(".frame(maxWidth: Theme.Size.readingPanel)"), "Ancho fijo")
        XCTAssertTrue(pull.contains(".hidden()"), "El lugar del letrero más largo")
        XCTAssertTrue(pull.contains("lastDown"), "Al soltar se va desde su orilla")
        // CB-1: tinta sobre el papel, sin caja; la raya crece y, llena, avisa con un toque.
        XCTAssertFalse(pull.contains("glassPanel"), "Sin caja de vidrio")
        XCTAssertTrue(pull.contains("Theme.Size.chapterLine * min(Theme.Emphasis.full, pull.progress)"), "La raya crece con lo que jalas")
        XCTAssertTrue(text("App/Shared/Reader/ReaderView.swift").contains("controller.pull.$dir.removeDuplicates()"), "Al jalar se esconden los controles: el aviso nunca queda sobre la barra")
        XCTAssertFalse(pull.contains(".scaleEffect("), "Nada cambia de tamaño")
    }

    /// Una sola tarjeta «Aa» para libro, PDF y cómic, en hoja y en panel; en panel, fija si cabe.
    func testLookCardIsOneForEveryReader() {
        let book = text("App/Shared/Reader/ReaderAppearance.swift")
        XCTAssertTrue(book.contains("private var sized: some View { content.readSheet(panelPaper: palette.background) }"), "El libro usa la misma tarjeta")
        XCTAssertFalse(book.contains("ScrollView {\n                content.onGeometryChange"), "Sin panel propio del libro")
        let card = text("App/Shared/Reader/ReadSheet.swift")
        XCTAssertTrue(card.contains("ViewThatFits(in: .vertical)"), "En panel, pantalla fija si cabe")
        XCTAssertTrue(text("App/Shared/Design/Theme.swift").contains("peekSheetShareSmall: CGFloat = 0.9"),
                      "Con el Duo cerrado la tarjeta cabe sin desplazarse")
    }

    /// Buscar en el libro: sin teclado, el campo baja a la raya de inicio.
    func testSearchFieldRestsOnHomeBar() {
        let tools = text("App/Shared/Screens/ReaderToolsSheet.swift")
        XCTAssertTrue(tools.contains("BottomBar(overHomeBar: !searchFocused)"))
        XCTAssertTrue(text("App/Shared/Design/Components.swift").contains("overHomeBar ? Theme.Space.xs : Theme.Space.l"))
    }

    /// Índice, Buscar y Marcas: pestañas grandes.
    func testToolTabsAreLarge() {
        let tools = text("App/Shared/Screens/ReaderToolsSheet.swift")
        XCTAssertTrue(tools.contains("large: true"))
        let bar = text("App/Shared/Design/Components.swift")
        XCTAssertTrue(bar.contains("Theme.Size.toolTab") && bar.contains(".bodyMedium"))
    }

    /// «Cómic» en un PDF abre cuadro por cuadro.
    func testPDFComicStartsInPanels() {
        let pdf = text("App/Shared/Reader/PDFDocumentScreen.swift")
        let open = pdf.components(separatedBy: "private func openAsComic()").dropFirst().first ?? ""
        XCTAssertTrue(open.contains("ComicView.startInPanels("))
    }

    /// Cuadro por cuadro, acercarse se siente como uno: la página y su penumbra viajan juntas (se anima el cuadro y
    /// se dibujan las dos en el mismo lienzo), el pellizco acerca hacia los dedos y arrastrar no saca la página.
    /// Antes la penumbra brincaba de golpe al cuadro nuevo mientras la página aún viajaba (La Liga, 11 dic 2026).
    func testComicZoomMovesAsOne() {
        let comic = text("App/Shared/Reader/ComicScreen.swift")
        let stage = comic.components(separatedBy: "struct ComicStage").dropFirst().first ?? ""
        XCTAssertTrue(stage.contains("Animatable") && stage.contains("animatableData"), "El cuadro que se ve es lo que se anima")
        XCTAssertTrue(stage.contains("Canvas {"), "Página y penumbra en el mismo lienzo")
        XCTAssertFalse(stage.contains(".offset("), "La página no viaja por su lado")
        XCTAssertTrue(comic.contains("value.startAnchor"), "El pellizco acerca hacia los dedos")
        XCTAssertTrue(comic.contains("anchor: zoomAnchor"))
        XCTAssertTrue(comic.contains("pan = held("), "Arrastrar con zoom no saca la página")
    }
}

