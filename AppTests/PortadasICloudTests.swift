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
}
