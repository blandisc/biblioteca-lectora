import XCTest

/// Regla: las portadas se descifran fuera de la pantalla; al dibujar solo se usa lo ya descifrado.
/// Al bajar por la biblioteca, cada portada nueva se descifraba al dibujarse y el scroll se trababa
/// (4 dic 2026).
final class CoversLoadOffScreenTests: XCTestCase {
    func testCoverViewDecodesOffTheMainThread() {
        let view = DesignRulesTests.sources("App").first { $0.path == "App/Shared/Design/CoverView.swift" }?
            .lines.joined(separator: "\n") ?? ""
        let calls = view.components(separatedBy: "CoverImaging.image(at:").count - 1
        XCTAssertEqual(calls, 1, "Solo una llamada que descifra")
        XCTAssertTrue(view.contains("Task.detached(priority: .utility) { CoverImaging.image(at: image, pixels: pixels) }"), "Y va fuera de la pantalla")
    }
}
