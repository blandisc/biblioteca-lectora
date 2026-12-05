import XCTest

/// Regla: un PDF que es documento se lee como página completa; nunca le busco cuadros ni le enseño
/// botones de cómic (con «cuadros» un libro de 400 páginas se trababa y tronaba, 3 dic 2026).
final class DocumentHasNoPanelsTests: XCTestCase {
    func testDocumentsSkipPanelSearch() {
        let screen = DesignRulesTests.sources("App").first { $0.path == "App/Shared/Reader/ComicScreen.swift" }?
            .lines.joined(separator: "\n") ?? ""
        XCTAssertTrue(screen.contains("document ? [ComicPanel.wholePage]"), "Al enseñar una página de documento no busco cuadros")
        XCTAssertTrue(screen.contains("if !document, plan.pages[index] == nil"), "Ni busco los de la página que sigue")
        XCTAssertTrue(screen.contains("guard !document else { return }; wholePage.toggle()"), "Ni dejo cambiar a cuadro por cuadro")
        XCTAssertTrue(screen.contains("if !reader.document {"), "Ni enseño los botones de cómic")
    }
}
