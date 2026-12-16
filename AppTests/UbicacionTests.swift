import LectoraCore
import XCTest
@testable import Gabinete

@MainActor
final class UbicacionTests: XCTestCase {
    private let folder = URL(fileURLWithPath: "/ejemplo/externa", isDirectory: true)

    func testChoosingDeviceAgainLeavesCurrentBooksInPlace() {
        let local = CabinetLocation.local
        var choice = WelcomeScreen.Place.folder(folder)
        XCTAssertEqual(choice.target(current: local), folder)
        choice = .device
        XCTAssertEqual(choice.target(current: local), local)
        XCTAssertNil(choice.change(from: local) { _ in XCTFail("No se consulta otra biblioteca"); return false })
    }

    func testReturningToLocalDoesNotMoveExternalBooks() {
        let choice = WelcomeScreen.Place.device
        XCTAssertEqual(choice.change(from: folder) { _ in false }, .local)
        XCTAssertNil(WelcomeScreen.Place.current.change(from: folder) { _ in false })
    }

    func testExistingLibraryOpensInsteadOfMovingBooksIntoIt() {
        let choice = WelcomeScreen.Place.folder(folder)
        XCTAssertEqual(choice.change(from: CabinetLocation.local) { $0 == self.folder }, .open(folder))
        XCTAssertEqual(choice.change(from: CabinetLocation.local) { _ in false }, .move(folder))
        let move = WelcomeScreen.Change.move(folder)
        XCTAssertTrue(move.explanation(fromLocal: true).contains("borro"))
        XCTAssertFalse(move.explanation(fromLocal: false).contains("borro"))
    }

    func testFreeSpaceOnlyRetriesFailedCopy() {
        let files = ["A", "B", "C"].map { folder.appendingPathComponent($0) }
        var calls: [URL] = []
        let failures = LocalCopies.failures(in: files) { url in
            calls.append(url)
            if url == files[1] { throw CocoaError(.fileWriteUnknown) }
        }
        XCTAssertEqual(calls, files)
        XCTAssertEqual(failures, [files[1]])
        let message = LocalCopies.message(total: files.count, failed: failures.count, title: "B")
        XCTAssertTrue(message.contains("2 copias"))
        XCTAssertTrue(message.contains("«\("B".isolated)»"))
        calls = []
        XCTAssertTrue(LocalCopies.failures(in: failures) { calls.append($0) }.isEmpty)
        XCTAssertEqual(calls, [files[1]])
    }
}
