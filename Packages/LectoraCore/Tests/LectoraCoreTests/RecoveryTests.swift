import Foundation
import XCTest
@testable import LectoraCore

final class RecoveryTests: XCTestCase {
    func testEqualSizeChangeAndBrokenRecordKeepLastGoodCopy() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let log = ChangeLog(directory: root.appendingPathComponent("registro"), deviceID: "mac",
                            cacheDirectory: root.appendingPathComponent("copia"))
        let ch = Change(hlc: HLC(wallMillis: 1, counter: 0, node: "mac"), entity: .book,
                        entityID: UUID(), field: "title", value: .string("Uno"))
        try log.append([ch])
        _ = try log.readAll()
        let raw = try String(contentsOf: log.ownFile, encoding: .utf8)
        try Data(raw.replacingOccurrences(of: "Uno", with: "Dos").utf8).write(to: log.ownFile)
        XCTAssertEqual(try log.readAll().changes.first?.value, .string("Dos"))
        XCTAssertEqual(log.readCachedCopies().changes.first?.value, .string("Dos"))
        try Data("{".utf8).write(to: log.ownFile)
        let partial = try log.readAll()
        XCTAssertFalse(partial.isComplete)
        XCTAssertEqual(partial.changes.first?.value, .string("Dos"))
        XCTAssertEqual(log.readCachedCopies().changes.first?.value, .string("Dos"))
    }
}
