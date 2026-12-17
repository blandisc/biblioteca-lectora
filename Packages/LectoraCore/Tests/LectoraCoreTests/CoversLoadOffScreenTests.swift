import XCTest

/// Regla: las portadas se descifran fuera de la pantalla; al dibujar solo se usa lo ya descifrado.
/// Al bajar por la biblioteca, cada portada nueva se descifraba al dibujarse y el scroll se trababa
/// (4 dic 2026).
final class CoversLoadOffScreenTests: XCTestCase {
    private var coverView: String {
        DesignRulesTests.sources("App").first { $0.path == "App/Shared/Design/CoverView.swift" }?
            .lines.joined(separator: "\n") ?? ""
    }

    func testCoverViewDecodesOffTheMainThread() {
        let calls = coverView.components(separatedBy: "CoverImaging.image(at:").count - 1
        XCTAssertEqual(calls, 1, "Solo una llamada que descifra")
        XCTAssertTrue(coverView.contains("Task.detached(priority: .userInitiated) { CoverImaging.image(at: image, pixels: pixels) }"),
                      "Y va fuera de la pantalla")
    }

    /// Lo que tienes en pantalla llega primero (14 dic 2026: con la biblioteca en iCloud las portadas
    /// tardaban mucho en aparecer). La portada que se ve pregunta a iCloud y se descifra con prioridad,
    /// fuera de la pantalla; al abrir, las mil portadas de la biblioteca se piden después, no antes.
    func testCoversOnScreenComeBeforeTheRest() {
        XCTAssertFalse(coverView.contains("priority: .utility"), "La portada que se ve no va con la prioridad de lo de fondo")
        XCTAssertTrue(coverView.contains("Task.detached(priority: .userInitiated) { CloudFiles.isDownloaded(image) }"),
                      "Preguntar a iCloud si ya bajó va fuera de la pantalla")
        let cloud = DesignRulesTests.sources("App").first { $0.path == "App/Shared/Library/CabinetLocation.swift" }?
            .lines.joined(separator: "\n") ?? ""
        let start = cloud.range(of: "static func requestSmallFiles")
        let end = cloud.range(of: "private static func requestCoversLater")
        XCTAssertNotNil(start)
        XCTAssertNotNil(end)
        guard let start, let end else { return }
        let walk = String(cloud[start.upperBound..<end.lowerBound])
        XCTAssertTrue(walk.contains("if CloudFile.isCover(wanted) { covers.append(wanted) }"),
                      "Al abrir, las portadas no se piden con lo demás")
        XCTAssertTrue(walk.contains("requestCoversLater(covers)"), "Se piden después")
    }

    /// Una portada que todavía baja de iCloud se ve dibujada, con su título y la nube, no como un bloque
    /// de color mudo: así se sabe qué libro es y que su portada viene en camino (14 dic 2026).
    func testCoverComingFromICloudShowsItsTitle() {
        XCTAssertTrue(coverView.contains("} else if let image, image != unreadable, !fromCloud {"),
                      "El bloque de color es solo para la portada que ya está aquí")
        XCTAssertTrue(coverView.contains("fromCloud = true"), "Esperar a iCloud lo dice")
        XCTAssertTrue(coverView.contains("cloudMark(width)"), "Y lleva la nube")
        XCTAssertTrue(coverView.contains("La portada viene de iCloud"), "También para VoiceOver")
    }
}

extension CoversLoadOffScreenTests {
    func testFichaYMesaCompartenElPuntoDeLectura() {
        let files = DesignRulesTests.sources("App/Shared")
        func code(_ name: String) -> String {
            files.first { $0.path.hasSuffix("/" + name + ".swift") }?.lines.joined(separator: "\n") ?? ""
        }
        for screen in ["MesaScreen", "BookDetailScreen"] {
            XCTAssertTrue(code(screen).contains("ReadingPlace(book:"), screen)
            XCTAssertFalse(code(screen).contains(".lastSentence"), screen)
        }
        let component = DesignRulesTests.piece("ReadingPlace")
        for token in ["SectionHeader(", ".font(.prose)", ".font(.subheadlineMedium)", "ThinProgress(", "Theme.Space."] {
            XCTAssertTrue(component.contains(token), token)
        }
        XCTAssertFalse(component.contains("Font.custom"))
        XCTAssertFalse(component.contains(".font(.system"))
        XCTAssertTrue(code("BookDetailScreen").contains("SectionHeader(title: \"Resumen\")"))
        XCTAssertFalse(code("DownloadCenter").contains("creep"))
    }
}
