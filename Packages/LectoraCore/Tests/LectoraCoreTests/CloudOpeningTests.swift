import XCTest

/// Mientras iCloud dice qué libros hay, la biblioteca dice «Bajando tu biblioteca», nunca sale vacía
/// (en el iPhone no salía nada unos segundos, 3 dic 2026).
final class CloudOpeningTests: XCTestCase {
    func testEmptyCloudLibrarySaysItIsDownloadingWhileListing() throws {
        let store = try XCTUnwrap(DesignRulesTests.sources("App").first { $0.path == "App/Shared/Library/LibraryStore.swift" })
        let text = store.lines.joined(separator: "\n")
        let refresh = try XCTUnwrap(text.range(of: "func refreshFromCloud() {"))
        let body = text[refresh.upperBound...].prefix(600)
        XCTAssertTrue(body.contains("if !isLocal, books.isEmpty { waitingForCloud = true }"))
    }
}
