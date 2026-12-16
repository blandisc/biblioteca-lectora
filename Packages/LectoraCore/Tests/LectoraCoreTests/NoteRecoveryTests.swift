import Foundation
import XCTest
@testable import LectoraCore

final class NoteRecoveryTests: XCTestCase {
    private func folder() throws -> NoteFolder {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return NoteFolder(url: url)
    }

    func testRepeatedVersionsAfterRestartKeepBothEditsInEitherOrder() throws {
        for current in ["Mac", "iPhone"] {
            let notes = try folder()
            let live = try notes.save(text: "# Viaje\n" + current)
            let file = notes.file(for: live.fileName)
            let other = Data(("# Viaje\n" + (current == "Mac" ? "iPhone" : "Mac")).utf8)
            let copy = try notes.preserveConflict(of: file, bytes: other)
            let reopened = NoteFolder(url: notes.url)
            XCTAssertEqual(try reopened.preserveConflict(of: file, bytes: other), copy)
            XCTAssertEqual(try Data(contentsOf: copy), other)
            XCTAssertEqual(reopened.all().map(\.text), [live.text])
            let storage = copy.deletingLastPathComponent().deletingLastPathComponent()
            XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: storage.path).count, 1)
            let third = try reopened.preserveConflict(of: file, bytes: Data("# Viaje\nOtra".utf8))
            XCTAssertNotEqual(third, copy)
            XCTAssertEqual(try Data(contentsOf: copy), other)
        }
    }

    func testEditedRecoveryAndRemotePlaceholderAreNotOverwritten() throws {
        let notes = try folder()
        let file = notes.file(for: "Texto")
        let bytes = Data("otra edición".utf8)
        let copy = try notes.preserveConflict(of: file, bytes: bytes)
        let changed = Data("edición posterior".utf8)
        try changed.write(to: copy)
        XCTAssertThrowsError(try notes.preserveConflict(of: file, bytes: bytes))
        XCTAssertEqual(try Data(contentsOf: copy), changed)
        let placeholder = CloudFile.placeholder(for: copy)
        try FileManager.default.moveItem(at: copy, to: placeholder)
        XCTAssertThrowsError(try notes.preserveConflict(of: file, bytes: bytes))
        XCTAssertEqual(try Data(contentsOf: placeholder), changed)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    func testRecoveryOnlyAcceptsDirectMarkdownFilesAndSeparatesNames() throws {
        let notes = try folder()
        let other = try folder()
        let bytes = Data("igual".utf8)
        XCTAssertThrowsError(try notes.preserveConflict(of: other.file(for: "Otra"), bytes: bytes))
        XCTAssertThrowsError(try notes.preserveConflict(of: notes.url.appendingPathComponent("Otra.txt"), bytes: bytes))
        let first = try notes.preserveConflict(of: notes.url.appendingPathComponent("Texto.MD"), bytes: bytes)
        let second = try notes.preserveConflict(of: notes.file(for: "Otra"), bytes: bytes)
        XCTAssertNotEqual(first.deletingLastPathComponent(), second.deletingLastPathComponent())
        XCTAssertThrowsError(try notes.preserveConflict(of: first, bytes: bytes))
        XCTAssertEqual(try Data(contentsOf: second), bytes)
    }

    func testRecoveryCannotWriteThroughLinkToAnotherFolder() throws {
        let notes = try folder()
        let other = try folder()
        let recovery = notes.url.appendingPathComponent("Recuperación")
        try FileManager.default.createSymbolicLink(at: recovery, withDestinationURL: other.url)
        XCTAssertThrowsError(try notes.preserveConflict(of: notes.file(for: "Texto"), bytes: Data()))
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: other.url.path).isEmpty)
    }
}
