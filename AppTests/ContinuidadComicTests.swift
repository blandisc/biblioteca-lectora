import CoreGraphics
import LectoraCore
import SwiftUI
import XCTest
@testable import Gabinete

@MainActor
final class ContinuidadComicTests: XCTestCase {
    func testAvanceAlineaElDedoConLaPerillaInclusoEnLosExtremos() {
        for width: CGFloat in [120, 284, 375, 648, 912] {
            for value in [0.0, 0.01, 0.26, 0.5, 0.99, 1.0] {
                let x = ScrubberBar.center(value, width: width)
                XCTAssertEqual(ScrubberBar.fraction(at: x, width: width), value, accuracy: 1e-10)
            }
            XCTAssertEqual(ScrubberBar.fraction(at: -10, width: width), 0)
            XCTAssertEqual(ScrubberBar.fraction(at: width + 10, width: width), 1)
        }
        XCTAssertTrue(ScrubberBar.fraction(at: 0, width: 0).isFinite)
    }

    func testGuiaDeComicRespetaElSentidoYSeLeeSobreElFondoOscuro() throws {
        let manga = ComicCoach(document: false, wholePage: false, forwardIsLeft: true) {}
        XCTAssertEqual(manga.leftTitle, "Cuadro siguiente")
        XCTAssertEqual(manga.rightTitle, "Cuadro anterior")
        XCTAssertTrue(manga.coachHint.contains("izquierda avanzas"))
        let page = ComicCoach(document: true, wholePage: false, forwardIsLeft: false) {}
        XCTAssertEqual(page.rightTitle, "Página siguiente")
        XCTAssertFalse(page.coachHint.contains("trackpad"))
        for scheme in [ColorScheme.light, .dark] {
            let image = ImageRenderer(content: manga.frame(width: 520, height: 600)
                .background(Color.black).environment(\.colorScheme, scheme))
            let bitmap = NSBitmapImageRep(cgImage: try XCTUnwrap(image.cgImage))
            // Las tres instrucciones tienen trazos claros dentro del borde, incluso en modo oscuro.
            for zone in [30..<130, 160..<360, 390..<490] {
                var visible = 0
                for x in zone {
                    for y in 160..<360 {
                        if let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB),
                           color.redComponent > 0.8, color.greenComponent > 0.8, color.blueComponent > 0.8 {
                            visible += 1
                        }
                    }
                }
                XCTAssertGreaterThan(visible, 100, "La zona \(zone) se pierde en \(scheme)")
            }
        }
    }

    private func reader(blocked: Bool = false) throws -> (ComicReader, LibraryStore, UUID, ComicPlanStore) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let folder = root.appendingPathComponent("Biblioteca")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }
        let library = LibraryStore(root: folder)
        let id = UUID()
        let plans = ComicPlanStore(folder: root.appendingPathComponent("Cuadros"))
        if blocked { try Data().write(to: plans.folder) }
        let comic = ComicReader(file: root.appendingPathComponent("Prueba.cbz"), bookID: id, library: library, plans: plans)
        comic.pageCount = 100
        comic.scrolled(to: 36)
        return (comic, library, id, plans)
    }

    func testInspectingPageKeepsPanelAndSavedPosition() throws {
        let (comic, library, id, plans) = try reader()
        comic.loading = false
        comic.panels = (0..<3).map { ComicPanel(x: 0, y: Double($0) / 3, width: 1, height: 1.0 / 3) }
        comic.move(forward: true)
        comic.flushPosition()
        let original = plans.load(id.uuidString)
        for forward in [true, false] {
            comic.inspectPage()
            XCTAssertEqual(comic.focus, .wholePage)
            XCTAssertFalse(comic.canAdjust)
            comic.fit(width: 844, height: 390)
            comic.flushPosition()
            XCTAssertEqual(library.position(for: id)?.cfi, "comic:36:1")
            XCTAssertEqual(plans.load(id.uuidString), original)
            comic.move(forward: forward)
            XCTAssertFalse(comic.inspectingPage)
            XCTAssertEqual(comic.focus, comic.panels[1])
        }
        comic.move(forward: true)
        XCTAssertEqual(comic.panel, 2)
    }

    func testInspectRequiresAVisiblePanel() throws {
        let (comic, _, _, _) = try reader()
        comic.loading = false
        comic.panels = [.wholePage]
        comic.inspectPage()
        XCTAssertFalse(comic.inspectingPage)
        comic.panels = [ComicPanel(x: 0, y: 0, width: 1, height: 0.5)]
        comic.overview = true
        XCTAssertFalse(comic.canInspect)
        comic.overview = false
        comic.pageFailed = true
        XCTAssertFalse(comic.canInspect)
        comic.pageFailed = false
        comic.loading = true
        XCTAssertFalse(comic.canInspect)
    }

    func testPanelSavedBeforeSceneCanNotify() throws {
        let (comic, library, id, plans) = try reader()
        comic.panels = (0..<3).map { ComicPanel(x: 0, y: Double($0) / 3, width: 1, height: 1.0 / 3) }
        comic.move(forward: true)
        comic.move(forward: true)
        XCTAssertEqual(library.position(for: id)?.cfi, "comic:36:2")
        XCTAssertEqual(plans.load(id.uuidString).panel, 0)
        comic.move(forward: false)
        XCTAssertEqual(library.position(for: id)?.cfi, "comic:36:1")
    }

    func testLastPanelSurvivesBackgroundAndFailedPage() throws {
        let (comic, library, id, plans) = try reader()
        comic.panel = 2
        comic.flushPosition()
        XCTAssertEqual(library.position(for: id)?.cfi, "comic:36:2")
        XCTAssertEqual(plans.load(id.uuidString).panel, 2)
        comic.pageFailed = true
        comic.page = 37
        comic.panel = 0
        comic.stop()
        XCTAssertEqual(library.position(for: id)?.cfi, "comic:36:2")
        XCTAssertEqual(plans.load(id.uuidString).page, 36)
    }

    func testPageAnalysisReusesPanelsAndPaper() throws {
        let context = try XCTUnwrap(CGContext(data: nil, width: 240, height: 360, bitsPerComponent: 8,
                                              bytesPerRow: 240, space: CGColorSpaceCreateDeviceGray(),
                                              bitmapInfo: CGImageAlphaInfo.none.rawValue))
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 240, height: 360))
        context.setFillColor(gray: 0, alpha: 1)
        context.fill(CGRect(x: 16, y: 16, width: 208, height: 140))
        context.fill(CGRect(x: 16, y: 200, width: 208, height: 140))
        let image = try XCTUnwrap(context.makeImage())
        let (panels, look) = ComicPages.analyze(image, panels: nil, look: nil)
        XCTAssertEqual(panels, ComicPages.panels(in: image))
        XCTAssertEqual(panels.count, 2)
        XCTAssertNotNil(look.paper)
        let manual = [ComicPanel(x: 0, y: 0, width: 0.5, height: 1)]
        XCTAssertEqual(ComicPages.analyze(image, panels: manual, look: nil).0, manual)
        XCTAssertEqual(ComicPages.analyze(image, panels: nil, look: look).1, look)
    }

    func testPlanFailureWarnsAndKeepsProgress() throws {
        let (comic, library, id, plans) = try reader(blocked: true)
        XCTAssertNotNil(library.notice)
        XCTAssertEqual(library.position(for: id)?.cfi, "comic:36:0")
        try FileManager.default.removeItem(at: plans.folder)
        comic.panel = 2
        comic.stop()
        XCTAssertEqual(plans.load(id.uuidString).panel, 2)
        XCTAssertEqual(library.position(for: id)?.cfi, "comic:36:2")
    }
}
