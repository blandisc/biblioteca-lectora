import LectoraCore
import PDFKit
import XCTest
@testable import Gabinete

/// Pruebas de la app (P3, 7 dic 2026): lo que vive en App/Shared, de verdad y sobre carpetas
/// temporales. Corren en la Mac alojadas en la app, que con ellas arranca vacía (`GabineteMain`):
/// nunca abren tu Gabinete. `scripts/app-tests.sh`.
@MainActor
final class GabineteAppTests: XCTestCase {
    /// Un Gabinete nuevo en una carpeta temporal: `Gabinete/Biblioteca`.
    private func cabinet() throws -> URL {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("gabinete-pruebas-\(UUID().uuidString)", isDirectory: true)
        let library = folder.appendingPathComponent("Biblioteca", isDirectory: true)
        try FileManager.default.createDirectory(at: library, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return library
    }

    func testFailedCoverReplacementLeavesAllVersionsUnresolved() throws {
        let now = Date()
        let versions = [now.addingTimeInterval(-2), now.addingTimeInterval(3)]
        var resolved: [Date] = []
        XCTAssertThrowsError(try CloudFiles.resolveCover(current: now, versions: versions, date: { $0 },
            replace: { _ in throw CocoaError(.fileWriteUnknown) }, resolve: { resolved.append($0) }))
        XCTAssertTrue(resolved.isEmpty)
        CloudFiles.resolveCover(current: now, versions: versions, date: { _ in nil },
            replace: { _ in XCTFail("Falta la fecha") }, resolve: { resolved.append($0) })
        XCTAssertTrue(resolved.isEmpty)
        var selected: Date?
        CloudFiles.resolveCover(current: now, versions: versions, date: { $0 },
            replace: { selected = $0 }, resolve: { resolved.append($0) })
        XCTAssertEqual(selected, versions.last)
        XCTAssertEqual(resolved, versions)
    }

    func testTwoEditorsKeepBothVersionsAndBlankDoesNotDelete() throws {
        let root = try cabinet()
        let first = NotesStore(folder: root)
        let base = try XCTUnwrap(first.save(text: "# Sol\nInicio", fileName: nil))
        let second = NotesStore(folder: root)
        try first.save(text: "# Sol\nMac", fileName: base.fileName)
        try second.save(text: "# Sol\niPhone", fileName: base.fileName)
        XCTAssertNotNil(second.conflictCopy)
        XCTAssertEqual(Set(second.folder.all().map(\.text)), ["# Sol\nMac", "# Sol\niPhone"])
        XCTAssertThrowsError(try first.save(text: "", fileName: base.fileName))
        XCTAssertThrowsError(try first.delete(fileName: base.fileName, original: base.text))
        try first.delete(fileName: base.fileName)
        let recovery = root.appendingPathComponent("Recuperación")
        let copies = try FileManager.default.contentsOfDirectory(at: recovery, includingPropertiesForKeys: nil)
        XCTAssertEqual(copies.count, 1)
        XCTAssertEqual(NoteFolder(url: try XCTUnwrap(copies.first)).all().first?.text, "# Sol\nMac")
    }

    func testComicUsesOriginalFileNameInsteadOfWebViewPath() async throws {
        let root = try cabinet()
        let library = store(root)
        let file = root.deletingLastPathComponent().appendingPathComponent("Las_islas.cbz")
        // ZIP de una página PNG de un píxel, sin ficha bibliográfica.
        let bytes = try XCTUnwrap(Data(base64Encoded: "UEsDBBQAAAAAAOexj10zMwpxRAAAAEQAAAAGAAAAMDEucG5niVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYIJQSwECFAMUAAAAAADnsY9dMzMKcUQAAABEAAAABgAAAAAAAAAAAAAAgAEAAAAAMDEucG5nUEsFBgAAAAABAAEANAAAAGgAAAAAAA=="))
        try bytes.write(to: file)
        _ = try await library.importFile(file)
        XCTAssertEqual(library.books.first?.title, "Las islas")
        let other = try cabinet()
        let single = other.deletingLastPathComponent().appendingPathComponent("Paneles.cbz")
        try bytes.write(to: single)
        let second = store(other)
        _ = try await second.importFile(single)
        XCTAssertEqual(second.books.first?.title, "Paneles")
        for name in ["a03.cbz", "deadbeef.cbz", "a03.epub"] {
            XCTAssertEqual(MetadataCleaner.clean(Book(title: ""), fileName: name).title, MetadataCleaner.untitled)
        }
    }

    func testPageSurvivesChangingFromPDFToComic() {
        XCTAssertEqual(ComicReader.place(from: "pdf:36")?.page, 36)
        XCTAssertEqual(ComicReader.place(from: "pdf:36")?.panel, 0)
        XCTAssertEqual(ComicReader.place(from: "comic:36:2")?.panel, 2)
        XCTAssertNil(ComicReader.place(from: "pdf:-1"))
    }

    func testShelfRenameAndRemovalStopOnSecondFailedFile() async throws {
        let root = try cabinet()
        let library = store(root)
        _ = try await library.importFile(pdf("Rayuela"))
        _ = try await library.importFile(pdf("Viaje"))
        let ids = library.books.map(\.id)
        XCTAssertEqual(ids.count, 2)
        try library.newShelf(named: "Mar", with: ids)
        let old = try XCTUnwrap(library.shelves.first)
        let new = SavedShelf(id: old.id, name: "Arena", query: "")
        let files = try library.books.map { book in
            root.appendingPathComponent(try XCTUnwrap(book.folderPath)).appendingPathComponent(CalibreLayout.opfFileName)
        }
        let second = try XCTUnwrap(files.last)
        var original = try Data(contentsOf: files[0])
        original.append(Data("<!-- dato externo -->".utf8))
        try original.write(to: files[0])
        let fm = FileManager.default
        try fm.removeItem(at: second)
        try fm.createDirectory(at: second, withIntermediateDirectories: false)
        XCTAssertFalse(library.saveShelf(new))
        XCTAssertFalse(library.removeShelf(id: old.id))
        XCTAssertEqual(library.shelves, [old])
        XCTAssertTrue(library.books.allSatisfy(old.hasByHand))
        XCTAssertEqual(try Data(contentsOf: files[0]), original)
        try fm.removeItem(at: second)
        XCTAssertTrue(library.saveShelf(new))
        XCTAssertTrue(library.books.allSatisfy(new.hasByHand))
        XCTAssertTrue(library.removeShelf(id: new.id))
        XCTAssertFalse(library.books.contains(where: new.hasByHand))
    }

    func testNewShelfCanBeCreatedWithoutBooks() throws {
        let library = store(try cabinet())
        try library.newShelf(named: "Estante de prueba", with: [])
        XCTAssertTrue(library.shelves.contains { $0.name == "Estante de prueba" })
    }

    func testPendingProgressSurvivesFailureOfBothDestinations() throws {
        let root = try cabinet()
        let library = store(root)
        let directory = root.appendingPathComponent(".lectora/registro")
        let blocked = root.appendingPathComponent("respaldo")
        try FileManager.default.createDirectory(at: directory.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data().write(to: directory)
        try Data().write(to: blocked)
        library.pendingWrites = PendingWrites(directory: blocked)
        let book = UUID()
        library.savePosition(.init(cfi: "pdf:17", fraction: 0.5), for: book)
        XCTAssertEqual(library.noticeTitle, "Cambios sin guardar")
        XCTAssertThrowsError(try library.use(cabinet: root))
        try FileManager.default.removeItem(at: blocked)
        library.writePendingChanges()
        XCTAssertTrue(library.pendingWrites.has(LibraryStore.pendingChangesName))
        try FileManager.default.removeItem(at: directory)
        library.writePendingChanges()
        XCTAssertTrue(library.pendingWrites.isEmpty)
        let log = ChangeLog(directory: directory, deviceID: "otro")
        let written = try log.readAll().changes.filter { $0.entityID == book && $0.field == "cfi" }
        XCTAssertEqual(written.map(\.value), [.string("pdf:17")])
    }

    func testShelfSurvivesWhenNeitherFolderCanBeWritten() async throws {
        let root = try cabinet()
        let library = store(root)
        let blocked = root.appendingPathComponent("sin-respaldo")
        try Data().write(to: blocked)
        library.pendingWrites = PendingWrites(directory: blocked)
        let file = library.shelvesURL
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: true)
        try library.newShelf(named: "Viajes", with: [])
        library.flushWrites()
        XCTAssertThrowsError(try library.use(cabinet: root))
        for _ in 0..<50 where library.notice == nil { await Task.yield() }
        XCTAssertEqual(library.noticeTitle, "Cambios sin guardar")
        try FileManager.default.removeItem(at: file)
        library.reload()
        library.flushWrites()
        let saved = try JSONDecoder().decode([SavedShelf].self, from: Data(contentsOf: file))
        XCTAssertEqual(saved.map(\.name), ["Viajes"])
    }

    private func store(_ root: URL) -> LibraryStore {
        let library = LibraryStore(root: root)
        library.identifiesAfterImport = false
        return library
    }

    /// Un PDF de una hoja con su título y autor: cada título da un archivo distinto.
    private func pdf(_ title: String, author: String = "Ana Prueba") throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("pdf-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("\(title).pdf")
        let page = PDFPage()
        let document = PDFDocument()
        document.insert(page, at: 0)
        document.documentAttributes = [PDFDocumentAttribute.titleAttribute: title,
                                       PDFDocumentAttribute.authorAttribute: author]
        XCTAssertTrue(document.write(to: url), "No pude escribir el PDF de prueba")
        return url
    }

    func testLaBibliotecaTieneSugerenciaAntesDeCrearSuPantalla() async throws {
        let root = try cabinet()
        let library = store(root)
        let files = try (0..<10).map { try pdf("Libro \($0)") }
        _ = await library.importFiles(files)
        let model = AppModel(library: library, annotations: AnnotationStore(directory: AnnotationStore.directory(inLibrary: root)),
                             notes: NotesStore(folder: root.deletingLastPathComponent().appendingPathComponent("Notas")))
        for _ in 0..<200 where model.daily.state.pick == nil {
            try await Task.sleep(for: .milliseconds(10))
        }
        let pick = try XCTUnwrap(model.daily.state.pick)
        XCTAssertTrue(model.daily.canSkip)
        XCTAssertFalse(model.daily.state.shelves.contains { strip in strip.items.contains { $0.id == pick.id } })
        model.rebuildShelf()
        XCTAssertEqual(model.daily.state.pick?.id, pick.id)
        let id = try XCTUnwrap(pick.bookID)
        library.savePosition(.init(cfi: "pdf:1", fraction: 0.5), for: id)
        model.rebuildShelf()
        for _ in 0..<200 where model.daily.state.pick?.id == pick.id {
            try await Task.sleep(for: .milliseconds(10))
        }
        let replacement = try XCTUnwrap(model.daily.state.pick)
        XCTAssertNotEqual(replacement.id, pick.id)
    }

    func testLateRefreshPreservesNewHighlightAndDeletion() throws {
        let folder = try cabinet()
        let store = AnnotationStore(directory: folder)
        let book = UUID()
        let old = Annotation(bookID: book, cfi: nil, quote: "Primero")
        let new = Annotation(bookID: book, cfi: nil, quote: "Segundo")
        try store.save(old)
        let log = ChangeLog(directory: folder, deviceID: AnnotationStore.deviceID)
        let delayed = try log.readAll()
        try store.delete(id: old.id)
        try store.save(new)
        store.adopt(log, delayed)
        XCTAssertEqual(store.allAnnotations().map(\.id), [new.id])
        XCTAssertEqual(AnnotationStore(directory: folder).allAnnotations().map(\.id), [new.id])
    }

    func testLateRefreshCannotReopenPreviousCabinet() async throws {
        let first = try cabinet()
        let second = try cabinet()
        let old = AnnotationStore.directory(inLibrary: first)
        let destination = AnnotationStore.directory(inLibrary: second)
        let store = AnnotationStore(directory: old)
        let book = UUID()
        try store.save(Annotation(bookID: book, cfi: nil, quote: "Anterior"))
        let log = ChangeLog(directory: old, deviceID: AnnotationStore.deviceID)
        let delayed = try log.readAll()
        let other = AnnotationStore(directory: destination)
        try other.save(Annotation(bookID: book, cfi: nil, quote: "Nueva"))
        store.use(library: second, legacyDirectory: first.appendingPathComponent("Sin migración"))
        XCTAssertTrue(store.allAnnotations().isEmpty)
        XCTAssertThrowsError(try store.save(Annotation(bookID: book, cfi: nil, quote: "Durante el traslado")))
        for _ in 0..<100 where store.allAnnotations().first?.quote != "Nueva" {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertEqual(store.allAnnotations().map(\.quote), ["Nueva"])
        store.adopt(log, delayed)
        try store.save(Annotation(bookID: book, cfi: nil, quote: "Guardada"))
        XCTAssertEqual(AnnotationStore(directory: old).allAnnotations().map(\.quote), ["Anterior"])
        XCTAssertEqual(Set(AnnotationStore(directory: destination).allAnnotations().map(\.quote)), ["Nueva", "Guardada"])
    }

    func testReadwiseDeshacerRecuperaElPrimerEnvioDescartado() async throws {
        let root = try cabinet()
        let library = store(root)
        let notes = AnnotationStore(directory: root.appendingPathComponent("RegistroPrueba"))
        notes.onChange = { before, after in
            ConnectorsStore.queueReadwiseChange(before: before, after: after, library: library)
        }
        let mark = Annotation(bookID: UUID(), cfi: nil, quote: "Sol", bookTitle: "Viaje")
        let pending = { library.pendingJobs(kinds: ConnectorsStore.Kind.readwise) }
        try notes.save(mark)
        library.enqueueJob(kind: ConnectorsStore.Kind.readwiseSend, target: mark.id.uuidString)
        let batch = pending()
        XCTAssertEqual(batch.count, 1)
        try notes.delete(id: mark.id)
        let cancelled = ReadwiseClient(token: "prueba", transport: ReadwiseSample {
            XCTFail("La cita borrada no se envía")
        })
        try await ConnectorsStore.runReadwiseJobs(cancelled, jobs: batch, library: library, annotations: notes)
        XCTAssertTrue(pending().isEmpty)
        try notes.restore(mark)
        library.enqueueJob(kind: ConnectorsStore.Kind.readwiseSend, target: mark.id.uuidString)
        XCTAssertEqual(pending().map(\.target), [mark.id.uuidString])
        let retry = ReadwiseClient(token: "prueba", transport: ReadwiseSample())
        try await ConnectorsStore.runReadwiseJobs(retry, jobs: pending(), library: library, annotations: notes)
        XCTAssertEqual(notes.annotation(id: mark.id)?.readwiseID, "7")
        XCTAssertTrue(pending().isEmpty)
    }

    func testReadwiseRespetaDeshacerAntesDeEnviarElBorrado() async throws {
        let root = try cabinet()
        let library = store(root)
        let notes = AnnotationStore(directory: root.appendingPathComponent("RegistroPrueba"))
        var mark = Annotation(bookID: UUID(), cfi: nil, quote: "Sol", note: "Inicial")
        mark.readwiseID = "7"
        try notes.save(mark)
        let kind = ConnectorsStore.Kind.readwiseDelete
        let pending = { library.pendingJobs(kinds: [kind]) }
        try notes.delete(id: mark.id)
        library.enqueueJob(kind: kind, target: "7")
        try notes.restore(mark)
        let client = ReadwiseClient(token: "prueba", transport: ReadwiseSample {
            XCTFail("El subrayado restaurado no debe borrarse en Readwise")
        })
        XCTAssertEqual(pending().count, 1)
        try await ConnectorsStore.runReadwiseJobs(client, jobs: pending(), library: library, annotations: notes)
        XCTAssertTrue(pending().isEmpty)
        try notes.delete(id: mark.id)
        library.enqueueJob(kind: kind, target: "7", reopen: true)
        let deleted = expectation(description: "El segundo borrado sí se envía")
        let retry = ReadwiseClient(token: "prueba", transport: ReadwiseSample { deleted.fulfill() })
        try await ConnectorsStore.runReadwiseJobs(retry, jobs: pending(), library: library, annotations: notes)
        await fulfillment(of: [deleted], timeout: 1)
        XCTAssertTrue(pending().isEmpty)
    }

    func testReadwiseReenviaElCambioHechoDuranteElPrimerEnvio() async throws {
        for delete in [true, false] {
            let root = try cabinet()
            let library = store(root)
            let path = root.appendingPathComponent("RegistroPrueba")
            let notes = AnnotationStore(directory: path)
            let mark = Annotation(bookID: UUID(), cfi: nil, quote: "Sol", note: "Inicial", bookTitle: "Viaje")
            try notes.save(mark)
            library.enqueueJob(kind: ConnectorsStore.Kind.readwiseSend, target: mark.id.uuidString)
            let sample = ReadwiseSample(beforeReply: {
                do {
                    if delete { try notes.delete(id: mark.id) }
                    else {
                        var changed = mark
                        changed.note = "Actualizada"
                        try notes.save(changed)
                    }
                } catch { XCTFail(error.localizedDescription) }
            })
            let client = ReadwiseClient(token: "prueba", transport: sample)
            let pending = { library.pendingJobs(kinds: ConnectorsStore.Kind.readwise) }
            try await ConnectorsStore.runReadwiseJobs(client, jobs: pending(), library: library, annotations: notes)
            XCTAssertEqual(pending().map(\.target), ["7"])
            let saved = AnnotationStore(directory: path).annotation(id: mark.id)
            if delete {
                XCTAssertNil(saved)
                XCTAssertEqual(pending().first?.kind, ConnectorsStore.Kind.readwiseDelete)
                let reopened = AnnotationStore(directory: path)
                try reopened.restore(mark)
                XCTAssertEqual(reopened.annotation(id: mark.id)?.readwiseID, "7")
                let undo = ReadwiseClient(token: "prueba", transport: ReadwiseSample {
                    XCTFail("Deshacer conserva el vínculo del primer envío")
                })
                try await ConnectorsStore.runReadwiseJobs(undo, jobs: pending(), library: library, annotations: reopened)
                XCTAssertTrue(pending().isEmpty)
            } else {
                XCTAssertEqual(saved?.note, "Actualizada")
                XCTAssertEqual(saved?.readwiseID, "7")
                XCTAssertEqual(pending().first?.kind, ConnectorsStore.Kind.readwiseNote)
                XCTAssertEqual(pending().first?.payload, .string("Actualizada"))
            }
        }
    }

    func testReadwiseRespetaNotasYBorradosDuranteLaDescarga() async throws {
        for delete in [false, true] {
            let root = try cabinet()
            let library = store(root)
            let path = root.appendingPathComponent("RegistroPrueba")
            let notes = AnnotationStore(directory: path)
            let suite = UUID().uuidString
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            defer { defaults.removePersistentDomain(forName: suite) }
            let mark = Annotation(bookID: UUID(), cfi: nil, quote: "Sol", readwiseID: "7", source: "readwise")
            try notes.save(mark)
            let sample = ReadwiseSample(beforeReply: {
                do {
                    if delete { try notes.delete(id: mark.id) }
                    else {
                        var changed = mark
                        changed.note = "Edición local"
                        try notes.save(changed)
                    }
                } catch { XCTFail(error.localizedDescription) }
            })
            let client = ReadwiseClient(token: "prueba", transport: sample)
            do { try await ConnectorsStore.importFromReadwise(client, defaults: defaults, library: library, annotations: notes) }
            catch is CancellationError { }
            let saved = AnnotationStore(directory: path).allAnnotations()
            if delete { XCTAssertTrue(saved.isEmpty) }
            else { XCTAssertEqual(saved.first?.note, "Edición local") }
            XCTAssertNil(defaults.object(forKey: ConnectorKeys.readwiseLastImport))
            // En el siguiente ciclo aún puede estar pendiente el envío del cambio local.
            let kind = delete ? ConnectorsStore.Kind.readwiseDelete : ConnectorsStore.Kind.readwiseNote
            library.enqueueJob(kind: kind, target: "7", payload: .string("Edición local"), reopen: true)
            let retry = ReadwiseClient(token: "prueba", transport: ReadwiseSample())
            try await ConnectorsStore.importFromReadwise(retry, defaults: defaults, library: library, annotations: notes)
            XCTAssertEqual(AnnotationStore(directory: path).allAnnotations(), saved)
            XCTAssertNil(defaults.object(forKey: ConnectorKeys.readwiseLastImport))
        }
    }

    func testConfirmarUnaNotaAnteriorNoCierraElNuevoEnvio() throws {
        let library = store(try cabinet())
        let kind = ConnectorsStore.Kind.readwiseNote
        library.enqueueJob(kind: kind, target: "7", payload: .string("Primera"), reopen: true)
        let first = try XCTUnwrap(library.pendingJobs(kinds: [kind]).first)
        library.enqueueJob(kind: kind, target: "7", payload: .string("Segunda"), reopen: true)
        library.failJob(first, error: URLError(.timedOut))
        library.completeJob(first)
        let waiting = try XCTUnwrap(library.pendingJobs(kinds: [kind]).first)
        XCTAssertEqual(waiting.payload, .string("Segunda"))
        XCTAssertEqual(waiting.attempts, 0)
        let newer = try XCTUnwrap(library.pendingJobs(kinds: [kind]).first)
        library.completeJob(newer)
        XCTAssertTrue(library.pendingJobs(kinds: [kind]).isEmpty)
    }

    func testReadwiseCannotDeliverToAnotherCabinet() async throws {
        let root = try cabinet()
        let other = try cabinet()
        let library = store(root)
        let notes = AnnotationStore(directory: AnnotationStore.directory(inLibrary: root))
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let sample = ReadwiseSample(beforeReply: {
            notes.use(library: other, legacyDirectory: root.appendingPathComponent("Sin migración"))
        })
        let client = ReadwiseClient(token: "prueba", transport: sample)
        do {
            try await ConnectorsStore.importFromReadwise(client, defaults: defaults, library: library, annotations: notes)
            XCTFail("La respuesta era para otra biblioteca")
        } catch is CancellationError { }
        XCTAssertNil(defaults.object(forKey: ConnectorKeys.readwiseLastImport))
        for _ in 0..<100 where notes.preparing { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertFalse(notes.preparing)
        for folder in [root, other] {
            XCTAssertTrue(AnnotationStore(directory: AnnotationStore.directory(inLibrary: folder)).allAnnotations().isEmpty)
        }
    }

    private struct ReadwiseSample: HTTPTransport {
        var beforeReply: (@MainActor @Sendable () -> Void)? = nil
        func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
            await beforeReply?()
            let body = request.httpMethod == "POST"
                ? #"[{"title":"Viaje","modified_highlights":[7]}]"#
                : #"{"results":[{"title":"Viaje","highlights":[{"id":7,"text":"Sol"}]}]}"#
            let response = try XCTUnwrap(HTTPURLResponse(url: try XCTUnwrap(request.url), statusCode: 200,
                                                         httpVersion: nil, headerFields: nil))
            return (Data(body.utf8), response)
        }
    }

    func testReadwiseRetriesAfterFailedWriteWithoutEchoOrDuplicate() async throws {
        let root = try cabinet()
        let library = store(root)
        let path = root.appendingPathComponent("RegistroPrueba")
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let key = ConnectorKeys.readwiseLastImport
        let before = Date(timeIntervalSince1970: 100)
        defaults.set(before, forKey: key)
        let client = ReadwiseClient(token: "prueba", transport: ReadwiseSample())
        let notes = AnnotationStore(directory: path)
        var sent = 0
        notes.onChange = { _, _ in sent += 1 }
        try Data().write(to: path)
        do {
            try await ConnectorsStore.importFromReadwise(client, defaults: defaults, library: library, annotations: notes)
            XCTFail("Sin registro no se puede completar la importación")
        } catch {
            XCTAssertNotNil(notes.onChange)
        }
        XCTAssertEqual(defaults.object(forKey: key) as? Date, before)
        XCTAssertTrue(notes.allAnnotations().isEmpty)
        try FileManager.default.removeItem(at: path)
        for _ in 0..<2 {
            try await ConnectorsStore.importFromReadwise(client, defaults: defaults, library: library, annotations: notes)
        }
        XCTAssertGreaterThan(try XCTUnwrap(defaults.object(forKey: key) as? Date), before)
        XCTAssertEqual(AnnotationStore(directory: path).allAnnotations().map(\.readwiseID), ["7"])
        XCTAssertEqual(sent, 0)
        XCTAssertNotNil(notes.onChange)
    }

    // MARK: Importar

    func testImportAddsOnceAndNamesTheDuplicate() async throws {
        let library = store(try cabinet())
        let file = try pdf("Rayuela")
        let first = await library.importFiles([file])
        guard case .success(.added(let book)) = first.first else { return XCTFail("No entró: \(first)") }
        XCTAssertEqual(library.books.map(\.id), [book.id])
        // Con la forma de Calibre: el archivo vive en Autor/Título (id)/.
        XCTAssertNotNil(library.fileURL(for: book).flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil })
        let again = await library.importFiles([file])
        guard case .success(.duplicate(let same)) = again.first else { return XCTFail("El mismo archivo entró dos veces") }
        XCTAssertEqual(same.id, book.id)
        XCTAssertEqual(library.books.count, 1)
    }

    func testStoppingAnImportKeepsWhatEnteredAndSaysTheRest() async throws {
        let library = store(try cabinet())
        let files = [try pdf("Uno"), try pdf("Dos"), try pdf("Tres")]
        let running = Task { await library.importFiles(files) }
        while library.progress == nil { await Task.yield() }
        library.cancelImport()
        let results = await running.value
        guard case .success(.added) = results[0] else { return XCTFail("El primero ya iba entrando: \(results)") }
        for result in results.dropFirst() {
            guard case .failure(is CancellationError) = result else { return XCTFail("Siguió después de «Dejar de añadir»: \(results)") }
        }
        XCTAssertEqual(library.books.count, 1)
        XCTAssertNil(library.progress, "La línea «Añadiendo…» se va al parar")
    }

    // MARK: Abrir un libro

    func testOpeningThatNeverArrivesSaysSoAndCanRetry() async throws {
        let controller = ReaderController()
        controller.openWait = .milliseconds(50)
        controller.open(bookFile: try pdf("Sin lector"))
        XCTAssertNil(controller.errorMessage)
        // Sin lector web nunca llega la primera página: el vigilante se rinde y lo dice.
        for _ in 0..<200 where controller.errorMessage == nil { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(controller.errorMessage, ReaderOpening.stuck)
        XCTAssertTrue(controller.canRetry, "«Intentar de nuevo» se ofrece")
        controller.retryOpen()
        XCTAssertNil(controller.errorMessage, "Intentar de nuevo quita el aviso y vuelve a esperar")
    }

    // MARK: Borrar, recuperar y vaciar

    func testDeletedBookComesBackAndOnlyEmptyingIsFinal() async throws {
        let library = store(try cabinet())
        let results = await library.importFiles([try pdf("Pedro Páramo"), try pdf("El llano en llamas")])
        let ids = results.compactMap { result -> UUID? in
            if case .success(.added(let book)) = result { return book.id }
            return nil
        }
        XCTAssertEqual(ids.count, 2)
        let outcome = library.deleteOfferingUndo([ids[0]])
        XCTAssertEqual(outcome.done, 1)
        XCTAssertEqual(library.justDeleted, [ids[0]], "«Deshacer» queda a la vista")
        XCTAssertNil(library.book(id: ids[0]))
        XCTAssertEqual(library.recentlyDeleted.map(\.id), [ids[0]])

        library.restoreOrSay([ids[0]])
        XCTAssertNotNil(library.book(id: ids[0]), "Recuperarlo lo trae de vuelta")
        XCTAssertTrue(library.recentlyDeleted.isEmpty)
        XCTAssertNotNil(library.book(id: ids[0]).flatMap { library.fileURL(for: $0) }
            .flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil }, "Su archivo volvió a su carpeta")

        _ = library.delete([ids[1]])
        try library.deleteForGood(ids[1])
        XCTAssertTrue(library.recentlyDeleted.isEmpty)
        XCTAssertThrowsError(try library.restore(ids[1]), "Vaciado ya no se recupera")
    }

    // MARK: Subrayados

    func testHighlightRemovedComesBackWithItsNote() throws {
        let folder = try cabinet().appendingPathComponent(".lectora/subrayados", isDirectory: true)
        let store = AnnotationStore(directory: folder)
        let book = UUID()
        let mark = Annotation(bookID: book, cfi: "epubcfi(/6/4!/4/2,/1:0,/1:10)", quote: "En un lugar", note: "La Mancha")
        try store.save(mark)
        XCTAssertEqual(store.annotations(forBook: book).map(\.id), [mark.id])
        try store.delete(id: mark.id)
        XCTAssertTrue(store.annotations(forBook: book).isEmpty)
        try store.restore(mark)
        XCTAssertEqual(store.annotations(forBook: book).first?.note, "La Mancha", "Deshacer trae el mismo subrayado, con su nota")
        // Lo guardado en el disco es lo que ve otro aparato (o la app al volver a abrir).
        XCTAssertEqual(AnnotationStore(directory: folder).annotations(forBook: book).map(\.id), [mark.id])
    }

    // MARK: Lo que llega de otro aparato

    func testWhatOneDeviceWritesTheOtherReads() async throws {
        let root = try cabinet()
        let iphone = store(root)
        let added = await iphone.importFiles([try pdf("Aura")])
        guard case .success(.added(let book)) = added.first else { return XCTFail("No entró") }
        iphone.savePosition(.init(cfi: "epubcfi(/6/8)", fraction: 0.4), for: book.id)
        iphone.writePendingChanges()
        // La Mac abre el mismo Gabinete (en iCloud, la misma carpeta) y ve el libro y dónde ibas.
        let mac = store(root)
        // Lo que llegó por iCloud se vuelve a leer (lo mismo que hace la app al bajar un registro).
        mac.reload()
        XCTAssertEqual(mac.book(id: book.id)?.title, "Aura")
        XCTAssertEqual(mac.position(for: book.id)?.fraction, 0.4, "Y dónde ibas")
        let model = AppModel(library: mac, annotations: AnnotationStore(directory: AnnotationStore.directory(inLibrary: root)),
                             notes: NotesStore(folder: root.deletingLastPathComponent().appendingPathComponent("Notas")))
        model.rebuildShelf()
        XCTAssertEqual(model.shelfBook(id: book.id.uuidString)?.title, "Aura", "El estante de la app lo enseña")
    }

    // MARK: Por revisar

    func testLastReviewBatchSurvivesLeavingTheScreen() {
        let library = store(FileManager.default.temporaryDirectory.appendingPathComponent("vacio-\(UUID().uuidString)/Biblioteca"))
        let undo = library.dismissReviews([])
        library.lastReviewBatch = .init(text: "Dejé 0 libros con sus datos de siempre.", undo: undo)
        // Salir de la pantalla no lo toca: vive en la biblioteca. Deshacerlo lo quita.
        XCTAssertNoThrow(try library.undo(undo))
        XCTAssertNil(library.lastReviewBatch)
    }

    func testLastReviewBatchSurvivesRelaunchAndExpires() throws {
        let root = try cabinet()
        let library = store(root)
        library.lastReviewBatch = .init(text: "Dejé 0 libros con sus datos de siempre.", undo: library.dismissReviews([]))
        // Cierras la app y la vuelves a abrir: «Deshacer» sigue ahí.
        let relaunched = store(root)
        XCTAssertEqual(relaunched.lastReviewBatch?.text, "Dejé 0 libros con sus datos de siempre.")
        // Pasados 30 días ya no se ofrece, y el archivo se va.
        let later = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: RecentlyDeleted.keepDays + 1, to: Date()))
        relaunched.loadReviewBatch(now: later)
        XCTAssertNil(relaunched.lastReviewBatch)
        XCTAssertNil(store(root).lastReviewBatch)
    }

    // MARK: Lectores con sus registros inyectados (sin `LibraryStore.shared` ni la carpeta de la app)

    func testComicReaderUsesTheInjectedStores() throws {
        let root = try cabinet()
        let library = store(root)
        let plans = ComicPlanStore(folder: root.deletingLastPathComponent().appendingPathComponent("Comics", isDirectory: true))
        let id = UUID()
        var plan = ComicPlan()
        plan.direction = .rightToLeft
        try plans.save(plan, for: id.uuidString)
        let reader = ComicReader(file: root.appendingPathComponent("manga.cbz"), bookID: id, library: library, plans: plans)
        XCTAssertEqual(reader.direction, .rightToLeft, "El plan sale de la carpeta que le pasé")
    }

    func testPDFLargoConservaLaUltimaBusquedaYElSubrayadoAlReintentar() async throws {
        let root = try cabinet()
        let library = store(root)
        let file = root.appendingPathComponent("Viaje.pdf")
        var frame = CGRect(x: 0, y: 0, width: 600, height: 800)
        let context = try XCTUnwrap(CGContext(file as CFURL, mediaBox: &frame, nil))
        for page in 1...500 {
            context.beginPDFPage(nil)
            let text = String(repeating: "El barco navega rumbo al sur. ", count: 4) + (page == 498 ? "Faro" : "Mar")
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: 8)]))
            context.textPosition = CGPoint(x: 20, y: 450)
            CTLineDraw(line, context)
            context.endPDFPage()
        }
        context.closePDF()
        let id = UUID()
        let reader = PDFDocumentModel(file: file, bookID: id, library: library)
        await reader.open()
        XCTAssertEqual(reader.pageCount, 500)
        defer { reader.endSearch() }
        reader.searchText = "barco"
        reader.search()
        reader.searchText = "Faro"
        reader.search()
        for _ in 0..<500 where reader.finding { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertFalse(reader.finding)
        XCTAssertEqual(reader.searched, "Faro")
        XCTAssertEqual(reader.matches.compactMap(\.string), ["Faro"])
        XCTAssertEqual(reader.page, 497)
        let found = try XCTUnwrap(reader.matches.first)
        reader.selection = found
        let directory = root.appendingPathComponent("Notas")
        let notes = AnnotationStore(directory: directory)
        let backup = root.appendingPathComponent("Reserva")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: directory, to: backup)
        try Data().write(to: directory)
        reader.underline(notes)
        XCTAssertEqual(reader.selection?.string, "Faro")
        XCTAssertTrue(notes.allAnnotations().isEmpty)
        try FileManager.default.removeItem(at: directory)
        try FileManager.default.moveItem(at: backup, to: directory)
        reader.underline(notes)
        XCTAssertNil(reader.selection)
        let saved = AnnotationStore(directory: directory).allAnnotations()
        XCTAssertEqual(saved.map(\.quote), ["Faro"])
        XCTAssertEqual(saved.first?.cfi.flatMap(PDFAnchor.decode)?.first?.page, 497)
        let reopened = PDFDocumentModel(file: file, bookID: id, library: library)
        await reopened.open()
        XCTAssertEqual(reopened.page, 497)
        let restored = AnnotationStore(directory: directory)
        reopened.drawHighlights(restored)
        reopened.drawHighlights(restored)
        let page = try XCTUnwrap(reopened.document?.page(at: 497))
        XCTAssertEqual(page.annotations.filter { $0.userName == PDFAnchor.owner }.count, 1)
        // La barra no debe dejar seleccionado el resultado anterior al vaciar la búsqueda.
        reader.selection = found
        reader.searchText = ""
        XCTAssertNil(reader.selection)
        XCTAssertTrue(reader.matches.isEmpty)
        XCTAssertNil(reader.searched)
        XCTAssertFalse(reader.finding)
        XCTAssertEqual(notes.allAnnotations().map(\.quote), ["Faro"])
        reader.searchText = "barco"
        reader.search()
        reader.searchText = ""
        await Task.yield()
        XCTAssertFalse(reader.finding)
        XCTAssertNil(reader.searched)
        XCTAssertTrue(reader.matches.isEmpty)
    }

    func testRightPageStaysSelectedAcrossSpreadChanges() throws {
        let library = store(try cabinet())
        let id = UUID()
        let model = PDFDocumentModel(file: try pdf("Viaje"), bookID: id, library: library)
        model.pageCount = 500
        model.pageChanged(to: 316)
        model.displayedPage(315, spread: true)
        XCTAssertEqual(model.page, 316)
        model.changingLayout = true
        model.displayedPage(0, spread: false)
        model.changingLayout = false
        XCTAssertEqual(library.position(for: id)?.cfi, "pdf:316")
        model.displayedPage(317, spread: true)
        XCTAssertEqual(model.page, 317)
        model.displayedPage(0, spread: true)
        XCTAssertEqual(model.page, 0)
        model.displayedPage(1, spread: true)
        XCTAssertEqual(model.page, 1)
        model.displayedPage(2, spread: false)
        XCTAssertEqual(model.page, 2)
    }

    func testComicPDFRespectsOffsetCropAndEveryQuarterTurn() throws {
        let directory = try cabinet()
        let source = directory.appendingPathComponent("Origen.pdf")
        var media = CGRect(x: 0, y: 0, width: 460, height: 650)
        let crop = CGRect(x: 25, y: 55, width: 400, height: 560)
        let output = try XCTUnwrap(CGContext(source as CFURL, mediaBox: &media, nil))
        for _ in 0..<4 {
            output.beginPDFPage(nil)
            output.setFillColor(CGColor(gray: 0, alpha: 1))
            output.fill(crop)
            output.endPDFPage()
        }
        output.closePDF()
        let document = try XCTUnwrap(PDFDocument(url: source))
        for i in 0..<4 {
            let sheet = try XCTUnwrap(document.page(at: i))
            sheet.setBounds(crop, for: .cropBox)
            sheet.rotation = i * 90
        }
        let file = directory.appendingPathComponent("Giros.pdf")
        XCTAssertTrue(document.write(to: file))
        let comic = try ComicPages(file: file)
        let sampler = try XCTUnwrap(PDFPageSampler(url: file))
        for i in 0..<4 {
            let width: CGFloat = i.isMultiple(of: 2) ? 400 : 560
            let height = i.isMultiple(of: 2) ? 560 : 400
            for image in [comic.image(i, width: width), sampler.image(i, width: width)] {
                let rendered = try XCTUnwrap(image)
                XCTAssertEqual(rendered.width, Int(width))
                XCTAssertEqual(rendered.height, height, "Giro de \(i * 90) grados")
                let data = try XCTUnwrap(rendered.dataProvider?.data)
                let pixels = try XCTUnwrap(CFDataGetBytePtr(data))
                for x in [3, rendered.width - 4] {
                    for y in [3, rendered.height - 4] {
                        XCTAssertLessThan(pixels[y * rendered.bytesPerRow + 4 * x], 10, "Borde blanco en \(i * 90) grados")
                    }
                }
            }
        }
    }

    func testPDFSamplerSkipsExpiredRequestsAndLimitsLongSheets() throws {
        let url = try pdf("Páginas")
        let document = try XCTUnwrap(PDFDocument(url: url))
        let page = try XCTUnwrap(document.page(at: 0))
        let sheet = CGRect(x: 0, y: 0, width: 100, height: 10_000)
        page.setBounds(sheet, for: .mediaBox)
        page.setBounds(sheet, for: .cropBox)
        let copy = url.deletingLastPathComponent().appendingPathComponent("Rollo.pdf")
        XCTAssertTrue(document.write(to: copy))
        let sampler = try XCTUnwrap(PDFPageSampler(url: copy))
        let flag = CancelFlag()
        flag.cancel()
        XCTAssertNil(sampler.image(0, width: 100, unless: flag))
        XCTAssertNil(sampler.image(0, width: .infinity))
        XCTAssertNil(sampler.image(Int.max, width: 100))
        let thumb = try XCTUnwrap(sampler.image(0, width: 100))
        XCTAssertEqual(thumb.height, Int(Theme.Reader.comicLongestSide))
        XCTAssertEqual(thumb.height, thumb.width * 100)
    }

    func testPDFPositionGoesToTheInjectedLibrary() throws {
        let root = try cabinet()
        let library = store(root)
        let id = UUID()
        let model = PDFDocumentModel(file: try pdf("Hojas"), bookID: id, library: library)
        model.pageCount = 10
        model.pageChanged(to: 3)
        XCTAssertEqual(library.position(for: id)?.cfi, "pdf:3")
    }
}
