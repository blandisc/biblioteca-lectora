import XCTest
@testable import LectoraCore

/// Cuadro por cuadro con casi cualquier cómic (v2, 11 dic 2026): calles negras, papel viejo con ruido, viñetas
/// inclinadas, dibujo a sangre, insertos y páginas de puro texto. Páginas dibujadas aquí, como las reales en chico.
final class ComicPanelsHardTests: XCTestCase {
    struct Canvas {
        let width: Int, height: Int
        var pixels: [UInt8]
        init(_ width: Int, _ height: Int, paper: UInt8) {
            self.width = width; self.height = height
            pixels = [UInt8](repeating: paper, count: width * height)
        }
        /// Un cuadro: borde de tinta y dentro un dibujo con claros (como uno de verdad, no un bloque liso).
        mutating func panel(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, ink: UInt8 = 20, fill: UInt8 = 120) {
            for y in y0..<y1 { for x in x0..<x1 {
                let border = x < x0 + 2 || x >= x1 - 2 || y < y0 + 2 || y >= y1 - 2
                let art: UInt8 = (x * 7 + y * 13) % 11 < 4 ? 250 : fill
                pixels[y * width + x] = border ? ink : art
            } }
        }
        mutating func set(_ x: Int, _ y: Int, _ v: UInt8) { if x >= 0, y >= 0, x < width, y < height { pixels[y * width + x] = v } }
        /// Ruido de escaneo: cada punto se mueve unos tonos, de forma fija.
        mutating func noise(_ amount: Int) {
            var seed: UInt32 = 7
            for i in pixels.indices {
                seed = seed &* 1_103_515_245 &+ 12_345
                let shift = Int(seed >> 16) % (2 * amount + 1) - amount
                pixels[i] = UInt8(max(0, min(255, Int(pixels[i]) + shift)))
            }
        }
        var page: GrayPage { GrayPage(width: width, height: height, pixels: pixels) }
    }

    /// Persépolis: el blanco bajo el diálogo deja intactos los bordes laterales del dibujo.
    func testCaptionStaysInsideFrame() {
        var c = Canvas(600, 900, paper: 255)
        for row in 0..<3 { for column in 0..<3 {
            let x = 20 + 190 * column, y = 20 + 290 * row
            c.panel(x, y, x + 175, y + 270)
            for line in (y + 68)..<(y + 80) { for i in (x + 2)..<(x + 173) { c.set(i, line, 255) } }
        } }
        let panels = ComicPanelFinder.panels(in: c.page)
        XCTAssertEqual(panels.count, 9)
        XCTAssertTrue(panels.allSatisfy { $0.height > 0.29 })
    }

    /// Un cartucho claro sobre fondo negro sigue siendo un paso aunque el texto tenga mucho aire.
    func testDarkPageKeepsLastCaption() {
        var c = Canvas(600, 900, paper: 0)
        for row in 0..<3 {
            let y = 20 + 290 * row
            c.panel(20, y, 360, y + 270, ink: 255)
            for j in y..<(y + 270) { for i in 390..<570 {
                let edge = i == 390 || i == 569 || j == y || j == y + 269
                let text = (410..<540).contains(i) && (j - y) % 32 < 6
                if edge || text { c.set(i, j, 255) }
            } }
        }
        let panels = ComicPanelFinder.panels(in: c.page)
        XCTAssertEqual(panels.count, 6)
        XCTAssertTrue(panels.last?.contains(ComicPanel(x: 0.66, y: 0.68, width: 0.28, height: 0.27)) == true)
    }

    /// Una calle angosta conserva ambos bordes aun si la cruza un globo.
    func testNarrowCrossedGutter() {
        var c = Canvas(600, 900, paper: 255)
        c.panel(20, 20, 299, 880)
        c.panel(301, 20, 580, 880)
        for y in 100..<210 { for x in 299..<301 { c.set(x, y, 10) } }
        XCTAssertEqual(ComicPanelFinder.panels(in: c.page).count, 2)
    }

    func testNarrationBetweenRowsGetsAReadingStep() {
        var c = Canvas(600, 900, paper: 255)
        c.panel(20, 20, 580, 405)
        c.panel(20, 470, 580, 880)
        for y in 422..<434 { for x in 30..<550 where x % 10 < 4 { c.set(x, y, 10) } }
        let found = ComicPanelFinder.panels(in: c.page)
        XCTAssertEqual(found.count, 3)
        XCTAssertTrue(found.contains { $0.contains(ComicPanel(x: 0.05, y: 0.47, width: 0.85, height: 0.01)) })
    }

    /// Variar la escala, las proporciones, el papel y el número de filas sin depender de un libro.
    func testFramedGridsAcrossSizesAndPaperTones() {
        for width in [240, 360, 600] {
            for paper in [UInt8(12), 230, 255] {
                let ink: UInt8 = paper < 128 ? 240 : 10
                for (rows, columns) in [(2, 3), (3, 2), (3, 3)] {
                    let height = width * 3 / 2
                    let w = width / columns, h = height / rows
                    var c = Canvas(width, height, paper: paper)
                    for row in 0..<rows { for column in 0..<columns {
                        let x = column * w, y = row * h
                        c.panel(x + 5, y + 5, x + w - 5, y + h - 5, ink: ink)
                        for line in (y + h / 4)..<(y + h / 4 + h / 16) {
                            for i in (x + 7)..<(x + w - 7) { c.set(i, line, paper) }
                        }
                    } }
                    c.noise(4)
                    let panels = ComicPanelFinder.panels(in: c.page)
                    XCTAssertEqual(panels.count, rows * columns, "ancho \(width), papel \(paper)")
                    for (index, panel) in panels.enumerated() {
                        let x = index % columns * w, y = index / columns * h
                        XCTAssertTrue(panel.contains(ComicPanel(x: Double(x + 7) / Double(width), y: Double(y + 7) / Double(height),
                                                                width: Double(w - 14) / Double(width), height: Double(h - 14) / Double(height))))
                    }
                }
            }
        }
    }

    /// Con el margen blanco y el interior en sombra, las calles quedan por debajo
    /// del umbral del primer análisis. La ilustración llega hasta el borde sin marco negro.
    func testShadowAcrossGuttersKeepsFrames() {
        for width in [360, 600] {
            let h = width * 3 / 2
            var c = Canvas(width, h, paper: 255)
            for y in 10..<(h - 10) { for x in 10..<(width - 10) { c.set(x, y, 195) } }
            for row in 0..<3 { for col in 0..<2 {
                let x = col * width / 2, y = row * h / 3
                c.panel(x + 12, y + 12, x + width / 2 - 12, y + h / 3 - 12, ink: 120)
            } }
            let panels = ComicPanelFinder.panels(in: c.page)
            XCTAssertEqual(ComicPanelFinder.panelsAtOneSize(c.page), [.wholePage])
            XCTAssertEqual(panels.count, 6)
            for (index, panel) in panels.enumerated() {
                let x = Double(index % 2) / 2, y = Double(index / 2) / 3
                XCTAssertTrue(panel.contains(ComicPanel(x: x + 0.05, y: y + 0.05, width: 0.4, height: 0.23)))
            }
        }
    }

    private func shadowPage(_ width: Int, rectangles: [(Int, Int, Int, Int, UInt8)]) -> GrayPage {
        var c = Canvas(width, width * 3 / 2, paper: 255)
        func scaled(_ n: Int) -> Int { n * width / 360 }
        for (x, y, w, h, color) in [(10, 10, 340, 520, UInt8(195))] + rectangles {
            for j in scaled(y)..<scaled(y + h) {
                for i in scaled(x)..<scaled(x + w) { c.set(i, j, color) }
            }
        }
        return c.page
    }

    func testShortNarrationSurvivesShadowRefinement() {
        for width in [360, 600] {
            let frames = [15, 195, 375].map { (15, $0, 330, 150, UInt8(110)) }
            var rectangles = frames
            for y in [172, 352] {
                for i in 0..<10 { rectangles.append((35 + i * 13, y, 6, 13, 15)) }
            }
            let steps = ComicPanelFinder.panels(in: shadowPage(width, rectangles: rectangles))
            XCTAssertEqual(steps.count, 5)
            guard steps.count == 5 else { continue }
            for (index, y) in [172, 352].enumerated() {
                let text = ComicPanel(x: 35.0 / 360, y: Double(y) / 540, width: 123.0 / 360, height: 13.0 / 540)
                XCTAssertTrue(steps[2 * index + 1].contains(text))
            }
            // Una raya continua entre cuadros no es una línea de letras.
            let line = frames + [(35, 172, 123, 13, UInt8(15))]
            XCTAssertEqual(ComicPanelFinder.panels(in: shadowPage(width, rectangles: line)).count, 3)
        }
    }

    func testContinuousProseFillsGapsInReadingDirection() {
        for count in [2, 3] {
            let width = 600, height = 900
            var c = Canvas(width, height, paper: 255)
            let stride = width / count
            var frames: [ComicPanel] = []
            for y in [45, 495] {
                for col in 0..<count {
                    frames.append(ComicPanel(x: Double(col * stride + 10) / Double(width),
                                             y: Double(y) / Double(height),
                                             width: Double(stride - 20) / Double(width), height: 0.4))
                }
            }
            // La misma geometría con ilustraciones o con calles vacías conserva sus filas.
            for col in 0..<count {
                for y in [45, 495] { c.panel(col * stride + 10, y, (col + 1) * stride - 10, y + 360) }
            }
            XCTAssertEqual(ComicPanelFinder.readingColumns(frames, in: c.page), frames)
            c = Canvas(width, height, paper: 255)
            for y in Swift.stride(from: 50, to: 850, by: 20) where y < 400 || y >= 495 {
                for line in y..<(y + 9) {
                    for x in 0..<width where x % stride >= 12 && x % stride < stride - 12 && x % 10 < 4 {
                        c.set(x, line, 15)
                    }
                }
            }
            XCTAssertEqual(ComicPanelFinder.readingColumns(frames, in: c.page), frames)
            for y in 430..<440 {
                for x in 15..<(stride - 15) where x % 10 < 4 { c.set(x, y, 15) }
            }
            let found = ComicPanelFinder.readingColumns(frames, in: c.page)
            XCTAssertEqual(found.count, frames.count)
            guard found.count == frames.count else { continue }
            XCTAssertTrue(found[0].contains(ComicPanel(x: 0.04, y: 0.48, width: 0.2, height: 0.008)))
            for direction in ComicReadingDirection.allCases {
                let ordered = ComicPlan.ordered(found, direction: direction)
                for i in 0..<count {
                    let index = direction == .rightToLeft ? count - 1 - i : i
                    let upper = ordered[2 * i], lower = ordered[2 * i + 1]
                    XCTAssertTrue(upper.contains(frames[index]))
                    XCTAssertTrue(lower.contains(frames[count + index]))
                    XCTAssertEqual(upper.y + upper.height, lower.y, accuracy: 1e-6)
                }
            }
        }
    }

    func testParallelColumnIncludesOnlyRepeatedLinesAboveIt() {
        let left = ComicPanel(x: 0.05, y: 0.1, width: 0.4, height: 0.6)
        let right = ComicPanel(x: 0.55, y: 0.4, width: 0.4, height: 0.3)
        let boxes = [left, right]
        var c = Canvas(360, 540, paper: 255)
        for y in [60, 90, 120, 150, 180] {
            for line in y..<(y + 10) {
                for x in 205..<335 where x % 10 < 4 { c.set(x, line, 20) }
            }
            if y == 60 {
                XCTAssertEqual(ComicPanelFinder.includingColumnStarts(boxes, in: c.page), boxes)
            }
        }
        let result = ComicPanelFinder.includingColumnStarts(boxes, in: c.page)
        XCTAssertEqual(result.count, 2)
        XCTAssertEqual(result.first, left)
        XCTAssertEqual(result.last?.y, left.y)
        XCTAssertTrue(result.last?.contains(right) == true)
        let occupied = [left, ComicPanel(x: 0.55, y: 0.1, width: 0.4, height: 0.28), right]
        XCTAssertEqual(ComicPanelFinder.includingColumnStarts(occupied, in: c.page), occupied)
    }

    func testBriefContinuationStaysInItsColumn() {
        typealias Box = ComicPanelFinder.Box
        var c = Canvas(360, 540, paper: 255)
        for y in 172..<185 {
            for x in 35..<158 where (x - 35) % 13 < 6 { c.set(x, y, 15) }
        }
        let mask = ComicPanelFinder.Mask(c.page, .init(low: 200, high: 255))
        let left = Box(x0: 35, y0: 15, x1: 158, y1: 165)
        let right = Box(x0: 180, y0: 15, x1: 345, y1: 165)
        let bottom = Box(x0: 15, y0: 195, x1: 345, y1: 525)
        let found = ComicPanelFinder.includingCaptions([left, right, bottom], mask: mask)
        XCTAssertEqual(found.count, 3)
        XCTAssertGreaterThanOrEqual(found.first?.y1 ?? 0, 185)
        XCTAssertEqual(Array(found.dropFirst()), [right, bottom])
    }

    func testTallNeighborKeepsVerticalOrder() {
        for width in [360, 600] {
            let page = shadowPage(width, rectangles: [
                (15, 15, 155, 510, 95), (190, 15, 155, 245, 95), (186, 280, 159, 245, 95)
            ])
            let detected = ComicPanelFinder.panels(in: page)
            XCTAssertEqual(detected.count, 3)
            if detected.count == 3 {
                XCTAssertGreaterThan(detected[0].height, 0.8)
                XCTAssertLessThan(detected[1].y, detected[2].y)
            }
        }
    }

    func testStackedPanelsStayTogetherOnEitherSide() {
        typealias Box = ComicPanelFinder.Box
        for offset in [-4, 0, 4] {
            for mirrored in [false, true] {
                func box(_ x: Int, _ y: Int, _ end: Int, _ bottom: Int) -> Box {
                    Box(x0: mirrored ? 360 - end : x, y0: y, x1: mirrored ? 360 - x : end, y1: bottom)
                }
                let tall = box(15, 15, 170, 525)
                let top = box(190, 15, 345, 260)
                let bottom = box(190 + offset, 280, 345, 525)
                let ordered = ComicPanelFinder.readingOrder([bottom, tall, top])
                XCTAssertEqual(ordered, mirrored ? [top, bottom, tall] : [tall, top, bottom])
                let detected = ComicPanelFinder.normalized(ordered, in: Canvas(360, 540, paper: 255).page)
                let manga = ComicPlan.ordered(detected, direction: .rightToLeft).filter { $0.height < 0.6 }
                XCTAssertEqual(manga.count, 2)
                if manga.count == 2 { XCTAssertLessThan(manga[0].y, manga[1].y) }
            }
        }
    }

    func testShadowKeepsTwoExistingFrames() {
        var c = Canvas(360, 540, paper: 255)
        for y in 10..<530 { for x in 10..<350 { c.set(x, y, 195) } }
        c.panel(15, 15, 345, 260)
        c.panel(15, 280, 345, 525)
        let first = ComicPanelFinder.panelsAtOneSize(c.page)
        XCTAssertEqual(first.count, 2)
        XCTAssertEqual(ComicPanelFinder.panels(in: c.page), first)
    }

    func testWhitePaperKeepsThreePastelPanels() {
        var canvas = Canvas(600, 900, paper: 255)
        for (row, gray) in [UInt8(208), 186, 209].enumerated() {
            let y0 = row * 300 + 15
            for y in y0..<(y0 + 270) {
                for x in 20..<580 {
                    let border = x < 24 || x >= 576 || y < y0 + 4 || y >= y0 + 266
                    canvas.set(x, y, border ? 0 : gray)
                }
            }
        }
        let white = ComicPanelFinder.papers(of: canvas.page)[0]
        XCTAssertGreaterThan(white.low, 209)
        XCTAssertEqual(ComicPanelFinder.panels(in: canvas.page).count, 3)
    }

    private func grid(paper: UInt8, ink: UInt8 = 20, fill: UInt8 = 120) -> Canvas {
        var c = Canvas(240, 360, paper: paper)
        for (x0, y0, x1, y1) in [(12, 12, 114, 170), (126, 12, 228, 170), (12, 182, 228, 348)] {
            c.panel(x0, y0, x1, y1, ink: ink, fill: fill)
        }
        return c
    }

    /// Un cuadro nunca se parte en pedazos que el autor no dibujó (13 dic 2026, La Liga): si la lectura grande ya
    /// encontró los cuadros, la chica (que partía cuadros por una fila de globos) no la reemplaza aunque dé más.
    func testFoundPanelsAreNeverSplitFurther() {
        var c = Canvas(600, 900, paper: 255)
        for (x0, y0, x1, y1) in [(30, 30, 290, 440), (310, 30, 570, 440), (30, 460, 290, 870), (310, 460, 570, 870)] {
            c.panel(x0, y0, x1, y1)
        }
        let page = c.page
        XCTAssertEqual(ComicPanelFinder.panels(in: page), ComicPanelFinder.panelsAtOneSize(page))
        XCTAssertEqual(ComicPanelFinder.panels(in: page).count, 4)
    }

    func testBlackGuttersAsInMangaAndDarkComics() {
        let found = ComicPanelFinder.panels(in: grid(paper: 8, ink: 230, fill: 160).page)
        XCTAssertEqual(found.count, 3)
        XCTAssertLessThan(found[0].x, found[1].x)
    }

    func testYellowedNoisyScan() {
        var c = grid(paper: 196, fill: 110)
        c.noise(14)
        XCTAssertEqual(ComicPanelFinder.panels(in: c.page).count, 3)
    }

    func testColoredBackgroundGutters() {
        // Calle gris media (un fondo de color en grises), cuadros más oscuros y más claros que ella.
        XCTAssertEqual(ComicPanelFinder.panels(in: grid(paper: 150, ink: 10, fill: 60).page).count, 3)
    }

    /// Dos cuadros separados por una calle inclinada: ninguna franja recta cruza la página.
    func testSlantedGutter() {
        var c = Canvas(240, 360, paper: 255)
        for y in 12..<348 {
            let cut = 100 + (y - 12) * 40 / 336   // la calle baja de x=100 a x=140
            for x in 12..<228 where x < cut - 6 || x > cut + 6 {
                let border = y < 14 || y >= 346 || x < 14 || x >= 226 || abs(x - (cut - 6)) <= 1 || abs(x - (cut + 6)) <= 1
                c.set(x, y, border ? 20 : ((x * 7 + y * 13) % 11 < 4 ? 250 : 120))
            }
        }
        let found = ComicPanelFinder.panels(in: c.page)
        XCTAssertEqual(found.count, 2)
        XCTAssertLessThan(found[0].x, found[1].x)
    }

    /// Un cuadro a sangre arriba (toca tres orillas) y dos abajo con calle blanca.
    func testBleedPanelWithOthers() {
        var c = Canvas(240, 360, paper: 255)
        c.panel(0, 0, 240, 170, fill: 90)
        c.panel(12, 182, 114, 348); c.panel(126, 182, 228, 348)
        let found = ComicPanelFinder.panels(in: c.page)
        XCTAssertEqual(found.count, 3)
        XCTAssertEqual(found[0].width, 1, accuracy: 0.02)
    }

    /// Un recuadro de texto dentro de un cuadro no es un cuadro aparte.
    func testInsetInsidePanelIsNotAPanel() {
        var c = grid(paper: 255)
        c.panel(30, 30, 90, 70, ink: 20, fill: 255)
        XCTAssertEqual(ComicPanelFinder.panels(in: c.page).count, 3)
    }

    /// Una página de puro texto (letras sueltas) no se vuelve decenas de cuadros: es la página.
    func testTextPageIsWholePage() {
        var c = Canvas(240, 360, paper: 250)
        for line in 0..<30 { for letter in 0..<40 where (line * 3 + letter) % 5 != 0 {
            for dy in 0..<5 { for dx in 0..<3 { c.set(14 + letter * 5 + dx, 14 + line * 11 + dy, 30) } }
        } }
        XCTAssertEqual(ComicPanelFinder.panels(in: c.page), [.wholePage])
    }

    /// Cuatro renglones de dos cuadros sobre página negra con ruido: se leen por renglones.
    func testDenseDarkPageReadsByRows() {
        var c = Canvas(240, 360, paper: 15)
        for row in 0..<4 { for col in 0..<2 {
            c.panel(10 + col * 115, 10 + row * 87, 115 + col * 115, 90 + row * 87, ink: 240, fill: 170)
        } }
        c.noise(8)
        let found = ComicPanelFinder.panels(in: c.page)
        XCTAssertEqual(found.count, 8)
        for i in stride(from: 0, to: 8, by: 2) { XCTAssertLessThan(found[i].x, found[i + 1].x) }
        XCTAssertLessThan(found[1].y, found[2].y)
    }

    /// Una página de 360 × 540 se busca rápido (en el iPhone se buscan varias al abrir).
    func testFinderIsFast() {
        var c = Canvas(360, 540, paper: 255)
        for row in 0..<3 { for col in 0..<3 { c.panel(10 + col * 117, 10 + row * 175, 120 + col * 117, 178 + row * 175) } }
        let page = c.page
        let start = Date()
        for _ in 0..<10 { _ = ComicPanelFinder.panels(in: page) }
        // En Release (la app) ~1 ms; las pruebas sin optimizar son unas diez veces más lentas y, con la
        // Mac compilando a la vez, rozaban 0.5 s sin que la app fuera más lenta: el tope de Debug es 1 s.
        #if DEBUG
        XCTAssertLessThan(Date().timeIntervalSince(start) / 10, 1.0)
        #else
        XCTAssertLessThan(Date().timeIntervalSince(start) / 10, 0.02)
        #endif
    }

    /// La ficha del CBZ (ComicInfo.xml) dice si es manga; sin ficha, o con un «Yes» a secas, no se adivina.
    func testComicInfoSaysWhenItIsManga() throws {
        func cbz(_ info: String?) throws -> ComicArchive {
            let work = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: work) }
            try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
            try Data("x".utf8).write(to: work.appendingPathComponent("1.jpg"))
            var names = ["1.jpg"]
            if let info { try Data(info.utf8).write(to: work.appendingPathComponent("ComicInfo.xml")); names.append("ComicInfo.xml") }
            let zip = Process()
            zip.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
            zip.currentDirectoryURL = work
            zip.arguments = ["-q", "c.cbz"] + names
            try zip.run(); zip.waitUntilExit()
            return try ComicArchive(data: Data(contentsOf: work.appendingPathComponent("c.cbz")))
        }
        let manga = try cbz("<?xml version=\"1.0\"?><ComicInfo><Title>x</Title><Manga> YesAndRightToLeft </Manga></ComicInfo>")
        XCTAssertEqual(manga.declaredDirection, .rightToLeft)
        XCTAssertEqual(manga.pages.map(\.name), ["1.jpg"])
        XCTAssertEqual(try cbz("<ComicInfo><Manga>No</Manga></ComicInfo>").declaredDirection, .leftToRight)
        XCTAssertNil(try cbz("<ComicInfo><Manga>Yes</Manga></ComicInfo>").declaredDirection)
        XCTAssertNil(try cbz(nil).declaredDirection)
    }

    /// La página completa recorta sus márgenes de papel (con un poco de aire); sin margen, o casi en blanco, se ve entera.
    func testWholePageTrimsItsMargins() {
        var c = Canvas(240, 360, paper: 235)
        c.panel(40, 60, 200, 300)
        let content = ComicPanelFinder.content(in: c.page)
        XCTAssertEqual(content.x, 40.0 / 240, accuracy: 0.02)
        XCTAssertEqual(content.y + content.height, 300.0 / 360, accuracy: 0.02)
        var full = Canvas(240, 360, paper: 255)
        full.panel(2, 2, 238, 358)
        XCTAssertEqual(ComicPanelFinder.content(in: full.page), .wholePage)
        XCTAssertEqual(ComicPanelFinder.content(in: Canvas(240, 360, paper: 250).page), .wholePage)
    }

    /// Una doble página en el iPhone parado se lee en dos mitades que se enciman, en el sentido de lectura;
    /// acostado, o con una página normal, de una vez.
    func testSpreadIsReadInHalvesWhenUpright() {
        let halves = ComicPlan.wholePageSteps(content: .wholePage, pageAspect: 1.4, screenAspect: 0.46, direction: .leftToRight)
        XCTAssertEqual(halves.count, 2)
        XCTAssertEqual(halves[0].x, 0, accuracy: 0.001)
        XCTAssertLessThan(halves[1].x, halves[0].x + halves[0].width)
        XCTAssertGreaterThan(ComicPlan.wholePageSteps(content: .wholePage, pageAspect: 1.4, screenAspect: 0.46, direction: .rightToLeft)[0].x, 0.4)
        XCTAssertEqual(ComicPlan.wholePageSteps(content: .wholePage, pageAspect: 1.4, screenAspect: 2.1, direction: .leftToRight).count, 1)
        XCTAssertEqual(ComicPlan.wholePageSteps(content: .wholePage, pageAspect: 0.66, screenAspect: 0.46, direction: .leftToRight).count, 1)
    }

    /// Un escaneo con margen blanco y calles negras adentro (La Liga Extraordinaria): las rayas negras de la orilla
    /// no son cuadros y los cuadros separados por calle negra van aparte.
    func testBlackGuttersInsideAWhiteMargin() {
        var c = Canvas(240, 360, paper: 255)
        for y in 10..<350 { for x in 20..<220 { c.set(x, y, 12) } }
        for (x0, y0, x1, y1) in [(26, 16, 214, 170), (26, 178, 118, 344), (124, 178, 214, 344)] {
            c.panel(x0, y0, x1, y1, ink: 90, fill: 150)
        }
        let found = ComicPanelFinder.panels(in: c.page)
        XCTAssertEqual(found.count, 3)
        XCTAssertTrue(found.allSatisfy { $0.width > 0.3 }, "ninguna raya de la orilla cuenta como cuadro")
    }

    /// Una página de texto con un grabado chico: los cuadros dejarían fuera casi todo el texto, así que se lee entera.
    func testTextPageWithSmallPicturesIsReadWhole() {
        var c = Canvas(240, 360, paper: 255)
        for line in 0..<40 where !(14..<22).contains(line) { for x in 20..<220 where x % 9 != 0 { c.set(x, 20 + line * 8, 30); c.set(x, 21 + line * 8, 30) } }
        c.panel(20, 128, 110, 186); c.panel(130, 128, 220, 186)
        XCTAssertEqual(ComicPanelFinder.panels(in: c.page), [.wholePage])
    }

    /// Un cielo sin borde cruza el cuadro de orilla a orilla: dos franjas de papel con una cerca en medio. El cuadro
    /// va entero, no en tres pedazos (14 dic 2026, La Liga p2: la fila de arriba y el último cuadro se partían).
    func testOpenSkyDoesNotSplitAPanel() {
        var c = Canvas(600, 900, paper: 255)
        c.panel(30, 30, 570, 430)
        c.panel(30, 450, 570, 870)
        for y in 600..<608 { for x in 32..<568 { c.set(x, y, 255) } }
        for y in 628..<636 { for x in 32..<568 { c.set(x, y, 255) } }
        let found = ComicPanelFinder.panels(in: c.page)
        XCTAssertEqual(found.count, 2)
        XCTAssertGreaterThan(found.last?.height ?? 0, 0.4)
    }

    /// Calle negra con dos cuadros metidos en la parte baja de uno grande, sin calle: solo los separa la raya negra
    /// de su borde. Salen el grande y los dos de adentro, no uno solo (14 dic 2026, La Liga p20).
    func testInsetPanelsSharingADarkRule() {
        var c = Canvas(600, 900, paper: 8)
        c.panel(30, 30, 570, 560, ink: 160, fill: 160)
        c.panel(45, 330, 296, 560, ink: 8, fill: 160)
        c.panel(308, 330, 555, 560, ink: 8, fill: 160)
        for y in 332..<560 { for x in 296..<308 { c.set(x, y, 100) } }
        c.panel(30, 580, 290, 870, ink: 230, fill: 160)
        c.panel(310, 580, 570, 870, ink: 230, fill: 160)
        let found = ComicPanelFinder.panels(in: c.page)
        XCTAssertEqual(found.count, 5)
        XCTAssertLessThan(found.first?.height ?? 1, 0.4)
    }
}

