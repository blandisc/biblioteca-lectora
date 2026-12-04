import XCTest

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
        XCTAssertTrue(screen.contains("findString("), "Y se busca adentro")
        XCTAssertTrue(screen.contains("Leer como cómic"), "El cómic se pide desde «Aa»")
    }

    /// PM1 (4 dic 2026): el PDF tiene los mismos controles que un libro: marcador arriba y abajo el
    /// panel de vidrio con índice, lupa, «Aa», la barra y «Pág. x de y». Y su «Aa» elige vista y fondo.
    func testPDFControlsMatchTheBook() {
        let screen = text("App/Shared/Reader/PDFDocumentScreen.swift")
        for piece in ["BookmarkGlyph(", "ScrubberBar(", "Theme.Size.readingPanel", "Theme.Reader.panelInset", "Pág. "] {
            XCTAssertTrue(screen.contains(piece), "Al PDF le falta lo del libro: \(piece)")
        }
        XCTAssertTrue(screen.contains("addBookmark(") && screen.contains("removeBookmark("), "En un PDF se ponen y quitan marcadores")
        XCTAssertTrue(screen.contains(".twoUp") && screen.contains(".singlePageContinuous"), "Hoja por hoja, dos hojas y seguido")
        XCTAssertTrue(screen.contains("PDFKind.panelSamplePages("), "El cómic se comprueba una vez, en unas cuantas hojas")
    }
}
