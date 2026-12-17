import XCTest
@testable import LectoraCore

/// Dos archivos del mismo libro (EPUB y PDF): eliges con cuál lees, viaja a tus otros aparatos y
/// Calibre le suma el formato que le falta sin hacer otro libro (7 dic 2026).
final class FormatosTests: XCTestCase {
    private let folder = "Julio Cortázar/Rayuela (3)"
    private var rayuela: Book {
        var book = Book(title: "Rayuela", authors: ["Julio Cortázar"], filePath: "\(folder)/Rayuela - Julio Cortázar.epub")
        book.extraFiles = ["Rayuela - Julio Cortázar.azw3", "Rayuela - Julio Cortázar.pdf", "Rayuela - Julio Cortázar.djvu"]
        return book
    }

    /// Elegir el PDF lo vuelve el que se abre, en este aparato y en el otro (por el registro).
    func testChoosingAFormatTravelsToOtherDevices() {
        let book = rayuela
        guard let chosen = book.choosingFormat("Rayuela - Julio Cortázar.pdf") else { return XCTFail("El PDF se puede elegir") }
        XCTAssertEqual(chosen.filePath, "\(folder)/Rayuela - Julio Cortázar.pdf")
        XCTAssertTrue(chosen.extraFiles.contains("Rayuela - Julio Cortázar.epub"))
        XCTAssertEqual(chosen.formatOptions.map(\.id), book.formatOptions.map(\.id))
        // El otro aparato tenía el libro como estaba; recibe solo lo que cambió.
        let clock = HybridLogicalClock(node: "iphone")
        var other = LibraryState()
        other.apply(book.changes(clock: clock))
        let changed = chosen.changes(from: book, clock: clock)
        XCTAssertEqual(Set(changed.map(\.field)), ["file_path", "extra_files"])
        other.apply(changed)
        XCTAssertEqual(other.books().first?.readingPath, "\(folder)/Rayuela - Julio Cortázar.pdf")
    }

    /// Lo que Gabinete no abre se enseña pero no se elige; si el principal no se abre, se lee el que sí.
    func testFormatsGabineteCannotOpenAreShownButNotChosen() {
        let book = rayuela
        XCTAssertNil(book.choosingFormat("Rayuela - Julio Cortázar.djvu"))
        XCTAssertEqual(book.formatOptions.first { $0.name == "DJVU" }?.canOpen, false)
        XCTAssertNil(book.choosingFormat("Rayuela - Julio Cortázar.epub"), "Ya es el que se abre")
        var djvu = book
        djvu.filePath = "\(folder)/Rayuela - Julio Cortázar.djvu"
        djvu.extraFiles = ["Rayuela - Julio Cortázar.pdf"]
        XCTAssertEqual(djvu.readingPath, "\(folder)/Rayuela - Julio Cortázar.pdf")
        XCTAssertEqual(djvu.formatOptions.filter(\.opensWhenReading).map(\.name), ["PDF"])
        XCTAssertTrue(Book(title: "Solo uno", filePath: "a/b.epub").formatOptions.isEmpty)
    }

    /// Calibre trae el PDF de un libro que ya tenías en EPUB: se suma a ese libro, una sola vez.
    func testCalibreAddsTheMissingFormatToTheBookYouHave() {
        var existing = Book(title: "Fundación", authors: ["Isaac Asimov"], filePath: "Isaac Asimov/Fundacion (1)/Fundacion - Isaac Asimov.epub")
        let entry = CalibreEntry(book: Book(title: "Fundacion", authors: ["Isaac Asimov"]), folder: "Isaac Asimov/Fundacion (9)",
                                 formats: ["EPUB": "Isaac Asimov/Fundacion (9)/Fundacion.epub", "PDF": "Isaac Asimov/Fundacion (9)/Fundacion.pdf"],
                                 hasCover: false, annotations: [])
        let plan = CalibreMigrationPlan(entries: [entry], existing: [existing])
        XCTAssertTrue(plan.toImport.isEmpty)
        XCTAssertEqual(plan.newFormats.first?.bookID, existing.id)
        XCTAssertEqual(plan.newFormats.first?.files, ["Isaac Asimov/Fundacion (9)/Fundacion.pdf"])
        // Ya lo tiene: no se repite.
        existing.extraFiles = ["Fundacion - Isaac Asimov.pdf"]
        XCTAssertTrue(CalibreMigrationPlan(entries: [entry], existing: [existing]).newFormats.isEmpty)
    }
}
