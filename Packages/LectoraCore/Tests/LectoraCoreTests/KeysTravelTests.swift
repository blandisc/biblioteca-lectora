import XCTest

/// Toda llave de un servicio vive en el Llavero de iCloud: la pones en la Mac y llega al iPhone.
/// La de Google Books vivía en las preferencias de un solo aparato (3 dic 2026).
final class KeysTravelTests: XCTestCase {
    func testNoKeyLivesInOneDevicePreferences() {
        let offenders = DesignRulesTests.sources("App").filter { source in
            source.lines.contains { $0.contains("@AppStorage(MetadataKeys.googleKey)") || $0.contains("string(forKey: MetadataKeys.googleKey)") && !$0.contains("let old") }
        }.map(\.path)
        XCTAssertEqual(offenders, [])
    }
}
