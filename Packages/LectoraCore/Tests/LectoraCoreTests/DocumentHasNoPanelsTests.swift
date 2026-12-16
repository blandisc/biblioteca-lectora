import XCTest

/// Regla: un PDF que es documento se lee como página completa; nunca le busco cuadros ni le enseño
/// botones de cómic (con «cuadros» un libro de 400 páginas se trababa y tronaba, 3 dic 2026).
final class DocumentHasNoPanelsTests: XCTestCase {
    func testDocumentsSkipPanelSearch() {
        let screen = DesignRulesTests.sources("App").first { $0.path == "App/Shared/Reader/ComicScreen.swift" }?
            .lines.joined(separator: "\n") ?? ""
        XCTAssertTrue(screen.contains("document ? [ComicPanel.wholePage] : plan.unorderedPanels(on: target)"), "Al enseñar una página de documento no busco cuadros")
        XCTAssertTrue(screen.contains("document ? [ComicPanel.wholePage] : plan.unorderedPanels(on: index)"), "La preparación anticipada usa la página completa en documentos")
        XCTAssertTrue(screen.contains("ComicPages.analyze(drawn, panels: known, look: appearance)"), "Se respetan los cuadros conocidos al preparar la página siguiente")
        XCTAssertTrue(screen.contains("guard !document else { return }; wholePage.toggle()"), "Ni dejo cambiar a cuadro por cuadro")
        XCTAssertTrue(screen.contains("if !reader.document {"), "Ni enseño los botones de cómic")
    }
}
