import AppKit
import Foundation
import LectoraCore
import XCTest
@testable import Gabinete

@MainActor
final class PortadasICloudTests: XCTestCase {
    private func archivo() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return folder.appendingPathComponent("cover.jpg")
    }

    func testMiniaturaInicialIniciaLaCargaAlMedirse() {
        XCTAssertEqual(CoverImaging.pixels(forHeight: 0, scale: 3), 0)
        XCTAssertEqual(CoverImaging.pixels(forHeight: 36, scale: 3), 120)
    }

    func testPortadaQueLlegaDespuesDelCatalogo() async throws {
        let url = try archivo()
        let facts = FileFacts.read(file: nil, cover: url, inCloudFolder: true)
        XCTAssertFalse(facts.hasCover)
        XCTAssertEqual(facts.pendingCover, url)
        XCTAssertNil(FileFacts.read(file: nil, cover: url, inCloudFolder: false).pendingCover)
        let waiting = Task { await CoverImaging.waitForArrival(url) }
        try await Task.sleep(for: .milliseconds(100))
        try portada(60).write(to: url)
        let arrived = await waiting.value
        XCTAssertTrue(arrived)
        XCTAssertEqual(CoverImaging.image(at: url)?.width, 60)
        XCTAssertNil(FileFacts.read(file: nil, cover: url).pendingCover)
    }

    func testMarcadorTardioYCancelacion() async throws {
        let url = try archivo()
        let stopped = Task { await CoverImaging.waitForArrival(url) }
        stopped.cancel()
        let cancelled = await stopped.value
        XCTAssertFalse(cancelled)
        let waiting = Task { await CoverImaging.waitForArrival(url) }
        try await Task.sleep(for: .milliseconds(100))
        try Data().write(to: CloudFile.placeholder(for: url))
        let arrived = await waiting.value
        XCTAssertTrue(arrived)
        XCTAssertFalse(CloudFiles.isDownloaded(url))
    }

    func testDescartaEstadoAnteriorDeLaMismaRuta() throws {
        // El mismo caché de Foundation se puede reproducir sin una cuenta de iCloud.
        let url = try archivo()
        try Data([1]).write(to: url)
        XCTAssertEqual(try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, 1)
        try Data([1, 2]).write(to: url)
        XCTAssertEqual(CloudFiles.size(of: url), 2)
        XCTAssertTrue(CloudFiles.isDownloaded(url))
        XCTAssertFalse(CloudFiles.isInCloud(url))
    }

    func testCancelarPortadaNoConsumeTodoElPlazo() async throws {
        let url = try archivo()
        try Data().write(to: CloudFile.placeholder(for: url))
        let task = Task { await CloudFiles.ensureDownloaded(url, timeout: 3) }
        try await Task.sleep(for: .milliseconds(100))
        let start = ContinuousClock.now
        task.cancel()
        let result = await task.value
        XCTAssertFalse(result)
        XCTAssertLessThan(start.duration(to: .now), .seconds(1))
    }

    func testBotonDetectaMarcadorQueLlegaDespues() async throws {
        let file = try archivo().deletingLastPathComponent().appendingPathComponent("Lectura.epub")
        let center = DownloadCenter.shared
        let before = center.revision
        XCTAssertEqual(center.state(of: file), .local)
        let task = Task { await center.waitForMetadata(file) }
        try await Task.sleep(for: .milliseconds(100))
        try Data().write(to: CloudFile.placeholder(for: file))
        await task.value
        XCTAssertGreaterThan(center.revision, before)
        XCTAssertEqual(center.state(of: file), .inCloud)
    }

    func testMiniaturasDisponiblesSinOriginalYConReemplazo() async throws {
        let url = try archivo()
        defer { CoverImaging.forget(url) }
        try portada(60).write(to: url)
        await CoverImaging.populate([url])
        try FileManager.default.removeItem(at: url)
        XCTAssertNil(CoverImaging.cached(url))
        XCTAssertEqual(CoverImaging.localPreview(url)?.width, 60)
        try portada(130).write(to: url)
        await CoverImaging.populate([url])
        XCTAssertEqual(CoverImaging.localPreview(url)?.width, 130)
        CoverImaging.forget(url)
        XCTAssertNil(CoverImaging.localPreview(url))
    }

    func testProgresoSoloConDatosDeICloud() {
        XCTAssertEqual(DownloadCenter.fraction(nil), 0)
        XCTAssertEqual(DownloadCenter.fraction(.nan), 0)
        XCTAssertEqual(DownloadCenter.fraction(46), 0.46)
        XCTAssertEqual(DownloadCenter.fraction(115), 1)
    }

    private func portada(_ width: Int) throws -> Data {
        let bitmap = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: 90,
            bitsPerSample: 8, samplesPerPixel: 3, hasAlpha: false, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0))
        return try XCTUnwrap(bitmap.representation(using: .jpeg, properties: [:]))
    }

    func testPortadaReemplazadaEnLaMismaRuta() async throws {
        let url = try archivo()
        try portada(60).write(to: url)
        await CoverImaging.prepare(url)?.value
        XCTAssertEqual(CoverImaging.cached(url)?.width, 60)
        try portada(120).write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 20)], ofItemAtPath: url.path)
        await CoverImaging.prepare(url)?.value
        XCTAssertEqual(CoverImaging.cached(url)?.width, 120)
    }

    func testParaHoySePreparaSinAbrirBiblioteca() async throws {
        let url = try archivo()
        try portada(60).write(to: url)
        let books = (0..<12).map { i in
            ShelfBook(id: String(i), title: "Título \(i)", author: "Autor", progress: 0,
                      addedDaysAgo: 1, inCloudOnly: false, cover: .generated(for: "Libro"), coverImage: url)
        }
        let daily = DailyExplore()
        daily.prepare(books, version: 1, current: nil)
        for _ in 0..<200 where daily.state.pick == nil || CoverImaging.cached(url) == nil {
            try await Task.sleep(for: .milliseconds(10))
        }
        let day = Discovery.day(Date())
        let expected = Discovery.candidates(books.map(\.discoveryItem), day: day).first { !ExploreSkips.ids(day: day).contains($0.id) }
        XCTAssertNotNil(expected)
        XCTAssertEqual(daily.state.pick?.id, expected?.id)
        XCTAssertTrue(daily.canSkip)
        XCTAssertNotNil(CoverImaging.cached(url))
        daily.prepare([], version: 2, current: nil)
        XCTAssertTrue(daily.state.isEmpty)
        XCTAssertFalse(daily.canSkip)
    }
}
