@testable import LectoraCore
import XCTest

/// La hoja «Aa» y «Más ajustes» (8 dic 2026): interlineado, justificar, ancho, diseño del libro y modo tinta.
final class ReaderLookTests: XCTestCase {
    /// Junto, Normal y Amplio se notan distintos y en orden; Normal es el aire de siempre.
    func testLineSpacingGrowsInOrder() {
        let heights = ReaderLineSpacing.allCases.map(\.lineHeight)
        XCTAssertEqual(heights, heights.sorted())
        XCTAssertEqual(Set(heights).count, 3)
        XCTAssertEqual(ReaderLineSpacing.normal.lineHeight, 1.45)
        XCTAssertFalse(ReaderLineSpacing.allCases.contains { $0.name.contains(where: \.isNumber) },
                       "Gabinete dice palabras, nunca cifras")
        // El dibujito abre en el mismo orden y VoiceOver dice de qué es cada palabra.
        XCTAssertEqual(ReaderLineSpacing.allCases.map(\.glyphSteps), [1, 2, 3])
        XCTAssertTrue(ReaderLineSpacing.allCases.allSatisfy { $0.spokenName.hasPrefix("Renglones") })
    }

    /// «Automático» justifica solo columnas anchas; «A la izquierda» nunca; ninguna opción justifica
    /// una columna angosta ni la letra de accesibilidad.
    func testJustifyNeverForcesNarrowColumns() {
        XCTAssertTrue(ReaderJustify.automatic.justifies(wideColumn: true, largeText: false))
        XCTAssertFalse(ReaderJustify.automatic.justifies(wideColumn: false, largeText: false))
        XCTAssertFalse(ReaderJustify.automatic.justifies(wideColumn: true, largeText: true))
        for mode in ReaderJustify.allCases {
            XCTAssertFalse(mode.justifies(wideColumn: false, largeText: false))
        }
        XCTAssertFalse(ReaderJustify.left.justifies(wideColumn: true, largeText: false))
    }

    /// El ancho solo se elige donde sobra ancho, y «Angosto» de verdad acorta el renglón.
    func testTextWidthOnlyOnWideLayouts() {
        XCTAssertFalse(ReaderTextWidth.isShown(wideLayout: false))
        XCTAssertTrue(ReaderTextWidth.isShown(wideLayout: true))
        XCTAssertLessThan(ReaderTextWidth.narrow.share, ReaderTextWidth.normal.share)
        XCTAssertEqual(ReaderTextWidth.normal.share, 1)
    }

    /// Respetar el libro guarda su letra y su aire, pero los colores siguen siendo los de Gabinete.
    func testRespectingTheBookKeepsOurColors() {
        let respect = ReaderBookDesign.rules(respectBook: true)
        XCTAssertTrue(respect.keepsFont && respect.keepsSpacing)
        XCTAssertFalse(respect.keepsColors)
        let ours = ReaderBookDesign.rules(respectBook: false)
        XCTAssertFalse(ours.keepsFont || ours.keepsSpacing || ours.keepsColors)
    }

    /// Tinta: blanco y negro puros, invertido solo de noche y si lo pides; apagado no toca nada.
    func testInkModeIsAnOverlay() {
        XCTAssertNil(InkMode(enabled: false, invertAtNight: true).colors(isNight: true))
        let day = InkMode(enabled: true).colors(isNight: true)
        XCTAssertEqual(day?.background, 0xFFFFFF)
        XCTAssertEqual(day?.text, 0x000000)
        let inverted = InkMode(enabled: true, invertAtNight: true)
        XCTAssertEqual(inverted.colors(isNight: true)?.background, 0x000000)
        XCTAssertEqual(inverted.colors(isNight: true)?.text, 0xFFFFFF)
        XCTAssertEqual(inverted.colors(isNight: false)?.background, 0xFFFFFF)
        let on = InkMode(enabled: true)
        XCTAssertTrue(on.turnIsInstant(chosenIsInstant: false))
        XCTAssertTrue(on.plainSurfaces && on.grayCovers && on.heavierText && on.instantSlit)
        let off = InkMode(enabled: false)
        XCTAssertFalse(off.turnIsInstant(chosenIsInstant: false))
        XCTAssertFalse(off.plainSurfaces || off.grayCovers || off.heavierText || off.instantSlit)
        XCTAssertFalse(InkMode.caption.contains(where: \.isNumber))
        // El PDF solo se voltea con «De noche, invertir», de noche y con tinta.
        XCTAssertTrue(inverted.invertsPage(isNight: true))
        XCTAssertFalse(inverted.invertsPage(isNight: false))
        XCTAssertFalse(InkMode(enabled: false, invertAtNight: true).invertsPage(isNight: true))
        XCTAssertFalse(InkMode(enabled: true).invertsPage(isNight: true))
    }

    /// Aumentar contraste pone la letra en negro o blanco puro; sin él, la del tema.
    func testIncreasedContrastPurifiesText() {
        XCTAssertEqual(ReaderContrast.text(original: "#DAD6CE", increased: false, darkBackground: true), "#DAD6CE")
        XCTAssertEqual(ReaderContrast.text(original: "#DAD6CE", increased: true, darkBackground: true), "#FFFFFF")
        XCTAssertEqual(ReaderContrast.text(original: "#333333", increased: true, darkBackground: false), "#000000")
    }
}
