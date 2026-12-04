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
}
