import LectoraCore
import WebKit
import XCTest
@testable import Gabinete

@MainActor
final class LectorGuardadoTests: XCTestCase {
    /// Simula que la carpeta deja de aceptar escrituras cuando el pasaje ya está abierto.
    private func withBlockedFolder(_ check: (ReaderController, Annotation, () throws -> Void) throws -> Void) throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? files.removeItem(at: root) }
        let folder = root.appendingPathComponent("subrayados")
        let backup = root.appendingPathComponent("respaldo")
        let controller = ReaderController()
        controller.annotations = AnnotationStore(directory: folder)
        let mark = Annotation(bookID: UUID(), cfi: nil, quote: "En un lugar")
        try controller.annotations.save(mark)
        try files.moveItem(at: folder, to: backup)
        try Data().write(to: folder)
        try check(controller, mark) {
            try files.removeItem(at: folder)
            try files.moveItem(at: backup, to: folder)
        }
    }

    func testSeleccionYMarcadorSoloEnLaAperturaVigente() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let reader = ReaderController()
        reader.annotations = AnnotationStore(directory: root.appendingPathComponent("A"))
        let web = reader.makeWebView()
        defer { web.stopLoading() }
        web.loadHTMLString("""
        <script>
        window.lectora = {
            open() {}, addHighlight() {},
            takeSelection() { return {cfi:'cita',text:'Sol'} },
            selectionLine() { return {cfi:'selección'} },
            readingLine() { return {cfi:'lectura'} }
        }
        </script>
        """, baseURL: nil)
        for _ in 0..<150 where web.isLoading { try await Task.sleep(for: .milliseconds(20)) }
        let book = UUID()
        let url = root.appendingPathComponent("libro.epub")
        reader.open(bookFile: url, bookID: book)
        var lines: [String] = []
        func request() {
            reader.highlightSelection()
            reader.lookUpSelection()
            reader.selectionLine { cfi, _ in lines.append(cfi) }
            reader.readingLine { cfi, _ in lines.append(cfi) }
        }
        request()
        reader.open(bookFile: url, bookID: book)
        _ = try await web.callAsyncJavaScript("return true", contentWorld: .page)
        XCTAssertTrue(reader.annotations.allAnnotations().isEmpty)
        XCTAssertTrue(lines.isEmpty)
        XCTAssertNil(reader.lookup)
        request()
        reader.annotations = AnnotationStore(directory: root.appendingPathComponent("B"))
        _ = try await web.callAsyncJavaScript("return true", contentWorld: .page)
        XCTAssertTrue(reader.annotations.allAnnotations().isEmpty)
        XCTAssertTrue(lines.isEmpty)
        XCTAssertNil(reader.lookup)
        reader.open(bookFile: url, bookID: book)
        request()
        for _ in 0..<100 where lines.count < 2 || reader.annotations.allAnnotations().isEmpty {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertEqual(reader.lookup, "Sol")
        XCTAssertEqual(lines.sorted(), ["lectura", "selección"])
        XCTAssertEqual(reader.annotations.allAnnotations().map(\.quote), ["Sol"])
    }

    func testAnclajeSeReintentaAlReabrirEIgnoraResultadosAnteriores() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let reader = ReaderController()
        reader.annotations = AnnotationStore(directory: root)
        let book = UUID()
        let mark = Annotation(bookID: book, cfi: nil, quote: "Un cielo lleno de estrellas")
        try reader.annotations.save(mark)
        let web = reader.makeWebView()
        defer { web.stopLoading() }
        // Se retienen los resultados en el otro extremo del puente real de WebKit.
        web.loadHTMLString("""
        <script>
        window.batches = []
        window.lectora = {
            open() { webkit.messageHandlers.lectora.postMessage({type:'opened'}) },
            anchor(items, batch) { batches.push({id:items[0].id, batch}) },
            addHighlight() {}
        }
        webkit.messageHandlers.lectora.postMessage({type:'ready'})
        </script>
        """, baseURL: nil)
        for _ in 0..<150 where web.isLoading { try await Task.sleep(for: .milliseconds(20)) }
        func openAndWait(_ expected: Int) async throws {
            reader.open(bookFile: root.appendingPathComponent("libro.epub"), bookID: book)
            for _ in 0..<100 {
                let count = try await web.callAsyncJavaScript("return window.batches?.length ?? 0", contentWorld: .page)
                if count as? Int == expected { return }
                try await Task.sleep(for: .milliseconds(20))
            }
            XCTFail("No se recibió la solicitud de anclaje")
        }
        try await openAndWait(1)
        try await openAndWait(2)
        _ = try await web.callAsyncJavaScript("""
        for (const [index, item] of batches.entries()) {
            webkit.messageHandlers.lectora.postMessage({type:'anchored', ...item, cfi:index ? 'vigente' : 'anterior'})
        }
        return true
        """, contentWorld: .page)
        for _ in 0..<100 where reader.annotations.annotation(id: mark.id)?.cfi == nil {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertEqual(AnnotationStore(directory: root).annotation(id: mark.id)?.cfi, "vigente")
    }

    func testSelectingHighlightedPassageReopensItsNote() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let reader = ReaderController()
        reader.annotations = AnnotationStore(directory: root)
        let book = UUID()
        let passage = ["cfi": "epubcfi(/6/4!/4/2,/1:0,/1:10)", "text": "En un lugar"]
        reader.applySelection(passage, bookID: book, withNote: true, toNote: false)
        let mark = try XCTUnwrap(reader.noteTarget)
        reader.noteDraft = "El narrador"
        reader.noteTarget = nil // El aviso se cierra antes de ejecutar su acción.
        reader.saveNote(for: mark)
        reader.applySelection(passage, bookID: book, withNote: true, toNote: false)
        XCTAssertEqual(reader.noteTarget?.id, mark.id)
        XCTAssertEqual(reader.noteDraft, "El narrador")
        reader.applySelection(passage, bookID: book, withNote: false, toNote: true)
        XCTAssertEqual(reader.noteLinkTarget?.id, mark.id)
        XCTAssertEqual(reader.annotations.annotations(forBook: book).count, 1)
    }

    func testDosVentanasConservanLaNotaDelPasajeYElBorrador() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = AnnotationStore(directory: root)
        let mark = Annotation(bookID: UUID(), cfi: "p1", quote: "La lámpara", note: "Inicio")
        try store.save(mark)
        let first = ReaderController()
        let second = ReaderController()
        first.annotations = store
        second.annotations = store
        first.noteDraft = "Desde la primera ventana"
        first.saveNote(for: mark)
        let revision = store.revision
        second.noteDraft = "  Inicio "
        second.saveNote(for: mark)
        XCTAssertEqual(store.revision, revision, "Guardar sin editar no revierte la otra ventana")
        second.noteDraft = "Mi interpretación"
        second.saveNote(for: mark)
        XCTAssertNotNil(second.noteError)
        XCTAssertEqual(second.noteDraft, "Mi interpretación")
        XCTAssertEqual(AnnotationStore(directory: root).annotation(id: mark.id)?.note, "Desde la primera ventana")
        second.resumeNote()
        let updated = try XCTUnwrap(second.noteTarget)
        XCTAssertEqual(updated.note, "Desde la primera ventana")
        second.noteDraft = "Desde la primera ventana y mi interpretación"
        second.saveNote(for: updated)
        XCTAssertTrue(second.noteDraft.isEmpty)
        XCTAssertEqual(AnnotationStore(directory: root).annotation(id: mark.id)?.note, "Desde la primera ventana y mi interpretación")
    }

    func testFailedPassageNoteKeepsDraftForRetry() throws {
        try withBlockedFolder { reader, mark, recover in
            reader.noteDraft = "  Mi idea "
            reader.saveNote(for: mark)
            XCTAssertNotNil(reader.noteError)
            XCTAssertNil(reader.annotations.annotation(id: mark.id)?.note)
            reader.resumeNote()
            XCTAssertEqual(reader.noteTarget?.id, mark.id)
            XCTAssertEqual(reader.noteDraft, "  Mi idea ")
            try recover()
            reader.saveNote(for: mark)
            XCTAssertNil(reader.noteError)
            XCTAssertTrue(reader.noteDraft.isEmpty)
            XCTAssertEqual(reader.annotations.annotation(id: mark.id)?.note, "Mi idea")
        }
    }

    func testFailedAnchorStaysLooseUntilSaved() throws {
        try withBlockedFolder { reader, mark, recover in
            let location = "epubcfi(/6/4!/4/2,/1:0,/1:10)"
            XCTAssertFalse(reader.saveAnchor(mark, cfi: location))
            XCTAssertNil(reader.annotations.annotation(id: mark.id)?.cfi)
            XCTAssertNotNil(reader.saveError)
            try recover()
            XCTAssertTrue(reader.saveAnchor(mark, cfi: location))
            XCTAssertEqual(reader.annotations.annotation(id: mark.id)?.cfi, location)
        }
    }

    func testLooseHighlightFailuresAreVisible() throws {
        try withBlockedFolder { reader, mark, recover in
            XCTAssertFalse(reader.changeLoose(mark, restoring: false))
            XCTAssertNotNil(reader.looseError)
            XCTAssertEqual(reader.annotations.annotations(forBook: mark.bookID).first?.id, mark.id)
            reader.looseError = nil
            XCTAssertFalse(reader.changeLoose(mark, restoring: true))
            XCTAssertNotNil(reader.looseError)
            try recover()
            XCTAssertTrue(reader.changeLoose(mark, restoring: false))
            XCTAssertTrue(reader.annotations.annotations(forBook: mark.bookID).isEmpty)
            XCTAssertTrue(reader.changeLoose(mark, restoring: true))
            XCTAssertEqual(reader.annotations.annotations(forBook: mark.bookID).first?.id, mark.id)
        }
    }
}
