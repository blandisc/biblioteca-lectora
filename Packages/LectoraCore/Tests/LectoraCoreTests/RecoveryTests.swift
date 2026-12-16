import Foundation
import XCTest
@testable import LectoraCore

final class RecoveryTests: XCTestCase {
    func testCompactionOnlyWhenHalfTheLogCanBeRemoved() throws {
        let item = Change(hlc: HLC(wallMillis: 1, counter: 0, node: "mac"), entity: .book,
                          entityID: UUID(), field: "title", value: .string("Uno"))
        var other = item
        other.entityID = UUID()
        XCTAssertFalse(ChangeLog.mayCompact([item, other], skipped: 0, threshold: 2))
        XCTAssertTrue(ChangeLog.mayCompact([item, item], skipped: 0, threshold: 2))
        XCTAssertFalse(ChangeLog.mayCompact([item, item], skipped: 1, threshold: 2))
        XCTAssertFalse(ChangeLog.mayCompact([item, item], skipped: 0, threshold: 3))
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let log = ChangeLog(directory: root, deviceID: "mac", cacheDirectory: root.appendingPathComponent("local"))
        try log.append(Array(repeating: item, count: ChangeLog.compactionThreshold))
        XCTAssertEqual(try log.readAll().changes, [item])
        XCTAssertEqual(log.readCachedCopies().changes, [item])
    }

    func testOfflineChangesConvergeAfterInterruptedAndRepeatedDelivery() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let id = UUID()
        let mac = ChangeLog(directory: root.appendingPathComponent("a"), deviceID: "mac")
        let phone = ChangeLog(directory: root.appendingPathComponent("b"), deviceID: "phone")
        let first = Change(hlc: HLC(wallMillis: 1, counter: 0, node: "mac"), entity: .book,
                           entityID: id, field: "title", value: .string("Antes"))
        let last = Change(hlc: HLC(wallMillis: 2, counter: 0, node: "phone"), entity: .book,
                          entityID: id, field: "title", value: .string("Después"))
        try mac.append([first])
        try phone.append([last])
        let incoming = mac.directory.appendingPathComponent(phone.ownFile.lastPathComponent)
        let outgoing = phone.directory.appendingPathComponent(mac.ownFile.lastPathComponent)
        let payload = try Data(contentsOf: phone.ownFile)
        try payload.prefix(payload.count / 2).write(to: incoming)
        XCTAssertFalse(try mac.readAll().isComplete)
        try Data(contentsOf: mac.ownFile).write(to: outgoing, options: .atomic)
        try payload.write(to: incoming, options: .atomic)
        var a = LibraryState(), b = LibraryState()
        let left = try mac.readAll(), right = try phone.readAll()
        XCTAssertTrue(left.isComplete && right.isComplete)
        a.apply(left.changes)
        a.apply(left.changes)
        b.apply(right.changes.reversed())
        XCTAssertEqual(a.entities, b.entities)
        XCTAssertEqual(a.fields(of: .book, id: id)?["title"], .string("Después"))
    }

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
