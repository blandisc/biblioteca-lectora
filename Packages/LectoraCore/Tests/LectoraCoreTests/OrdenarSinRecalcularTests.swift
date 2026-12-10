import XCTest

/// Ordenar 5000 libros por título tardaba 159 ms porque cada comparación quitaba acentos otra vez (10 dic 2026);
/// con la llave guardada al armar el renglón, 6 ms. Que ninguna llave de orden vuelva a ser calculada.
final class OrdenarSinRecalcularTests: XCTestCase {
    func testSortKeysAreStoredNotComputed() throws {
        let url = DesignRulesTests.root.appendingPathComponent("App/Shared/Mac/MacBookRow.swift")
        let source = try String(contentsOf: url, encoding: .utf8)
        for key in ["titleKey", "authorKey", "seriesKey", "tagsKey", "publisherKey"] {
            XCTAssertTrue(source.contains("let \(key): String"), "\(key) debe guardarse al armar el renglón")
            XCTAssertFalse(source.contains("var \(key): String {"), "\(key) se recalcula en cada comparación")
        }
        XCTAssertFalse(source.contains("locale: Locale(identifier:"), "el idioma para quitar acentos se arma una sola vez")
    }
}
