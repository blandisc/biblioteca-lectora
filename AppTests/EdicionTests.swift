import XCTest

/// El interruptor de la edición (docs/buscar-libros.md § «Apagarla para la tienda»): lo que es de la edición personal
/// vive en `App/Shared/Personal/` y cada archivo de ahí queda fuera del programa cuando la edición no lo pide. Estas
/// pruebas leen el código fuente, así que valen igual con la edición personal o con la de la tienda.
final class EdicionTests: XCTestCase {
    private var root: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    }

    private func swiftFiles(in folder: URL) -> [URL] {
        let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
        return files.filter { $0.pathExtension == "swift" }
    }

    /// Un archivo de «Personal» que no empiece con `#if GABINETE_PERSONAL` entra al programa de la tienda.
    func testEveryPersonalFileIsFencedOffForTheStore() throws {
        let files = swiftFiles(in: root.appendingPathComponent("App/Shared/Personal"))
            + swiftFiles(in: root.appendingPathComponent("AppTests/Personal"))
        XCTAssertFalse(files.isEmpty)
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            XCTAssertTrue(text.hasPrefix("#if GABINETE_PERSONAL\n"), "\(file.lastPathComponent) debe empezar con #if GABINETE_PERSONAL")
            XCTAssertTrue(text.hasSuffix("#endif\n"), "\(file.lastPathComponent) debe terminar con #endif")
        }
    }

    /// Lo de afuera no nombra Z-Library: la edición de la tienda no lleva ni el nombre en sus textos ni en su código.
    func testNothingOutsidePersonalMentionsZLibrary() throws {
        let allowed = ["Personal/", "BuscarLibrosEnVivo"]
        var problems: [String] = []
        let folders = ["App", "Packages/LectoraCore/Sources"].map { root.appendingPathComponent($0) }
        for file in folders.flatMap(swiftFiles(in:)) where !allowed.contains(where: { file.path.contains($0) }) {
            let text = try String(contentsOf: file, encoding: .utf8)
            var fenced = false  // dentro de `#if GABINETE_PERSONAL … #endif` (el único enganche vive en Edition.swift)
            for (number, line) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                let code = line.trimmingCharacters(in: .whitespaces)
                if code.hasPrefix("#if GABINETE_PERSONAL") { fenced = true }
                if code.hasPrefix("#else") || code.hasPrefix("#endif") { fenced = false }
                // Un comentario que explica la separación no cuenta; el código y los textos sí.
                guard !fenced, !code.hasPrefix("//") else { continue }
                let lower = code.lowercased()
                if lower.contains("z-lib") || lower.contains("zlibrary") || lower.contains("remix_user") {
                    problems.append("\(file.lastPathComponent):\(number + 1)")
                }
            }
        }
        XCTAssertEqual(problems, [], "Z-Library solo vive en App/Shared/Personal")
    }

    /// El interruptor son las configuraciones «Tienda»: vacían la variable que arma la bandera.
    func testTheStoreConfigurationsEmptyTheEditionFlag() throws {
        let project = try String(contentsOf: root.appendingPathComponent("project.yml"), encoding: .utf8)
        XCTAssertTrue(project.contains("GABINETE_EDICION: GABINETE_PERSONAL"))
        XCTAssertTrue(project.contains("Debug Tienda:\n          GABINETE_EDICION: \"\""))
        XCTAssertTrue(project.contains("Release Tienda:\n          GABINETE_EDICION: \"\""))
    }
}
