import Combine
import CryptoKit
import Foundation
import LectoraCore
import PDFKit
import UniformTypeIdentifiers

// Importar libros a la biblioteca. Parte de `LibraryStore`: las propiedades viven en LibraryStore.swift.

extension LibraryStore {
    // MARK: Importar

    @discardableResult
    func importFiles(_ urls: [URL], offers: [URL: BookOffer] = [:]) async -> [Result<ImportOutcome, Error>] {
        // Mientras bajo tu biblioteca de iCloud no añado nada, por ningún lado (auditoría 6).
        guard !waitingForCloud else { return urls.map { _ in .failure(LibraryError.downloadingFromCloud) } }
        let previous = lastImport
        let task = Task { @MainActor in
            _ = await previous?.value
            // Mientras ordeno, muevo el Gabinete o traigo de Calibre, lo que añades espera su turno
            // (auditoría 4): con una lista vieja, los duplicados y el número de Calibre salían mal.
            guard await self.waitForLock(.importing) else {
                return urls.map { _ -> Result<ImportOutcome, Error> in .failure(CancellationError()) }
            }
            // Pudo empezar a bajar mientras esperaba su turno (cambiaste de Gabinete).
            if self.waitingForCloud {
                self.releaseLock(.importing)
                return urls.map { _ -> Result<ImportOutcome, Error> in .failure(LibraryError.downloadingFromCloud) }
            }
            let results = await self.runImport(urls, offers: offers)
            self.releaseLock(.importing)
            return results
        }
        lastImport = task
        return await task.value
    }

    /// «Dejar de añadir» (P3): lo que ya entró se queda; lo que faltaba no se añade y se cuenta
    /// como cancelado. Se ve mientras hay una importación (`progressLine`).
    func cancelImport() {
        guard progress != nil else { return }
        importCancelled = true
    }

    /// Un libro que otra app abrió en Gabinete. AirDrop y Mail lo dejan en «Documents/Inbox» (que se
    /// ve en Archivos): ya copiado a la biblioteca, esa copia sobra. Lo de los archivos vive aquí y
    /// no en `AppModel` (P3).
    func importOpened(_ url: URL) async -> [Result<ImportOutcome, Error>] {
        let results = await importFiles([url])
        if url.deletingLastPathComponent().lastPathComponent == "Inbox" {
            do { try FileManager.default.removeItem(at: url) } catch {
                Bitacora.archivos.error("No pude quitar la copia de Inbox: \(error.localizedDescription, privacy: .public)")
            }
        }
        return results
    }

    /// Todo lo de una carpeta, por nombre (capturas y pruebas: `Documents/Semilla`); con `removing`,
    /// la carpeta se quita después.
    @discardableResult
    func importFolder(_ folder: URL, removing: Bool) async -> [Result<ImportOutcome, Error>] {
        let files = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        let results = await importFiles(files)
        if removing {
            do { try FileManager.default.removeItem(at: folder) } catch {
                Bitacora.archivos.error("No pude quitar \(folder.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
            }
        }
        return results
    }

    private func runImport(_ urls: [URL], offers: [URL: BookOffer]) async -> [Result<ImportOutcome, Error>] {
        progress = (0, urls.count)
        importCancelled = false
        defer { progress = nil; importCancelled = false }
        var results: [Result<ImportOutcome, Error>] = []
        var added: [Book] = []
        for (index, url) in urls.enumerated() {
            // «Dejar de añadir»: lo que faltaba no entra, y se dice.
            if importCancelled {
                results.append(.failure(CancellationError()))
                continue
            }
            do {
                let outcome = try await importFile(url, offer: offers[url])
                if case .added(let book) = outcome { added.append(book) }
                results.append(.success(outcome))
            } catch {
                results.append(.failure(error))
            }
            progress = (index + 1, urls.count)
        }
        // Después de importar, se buscan en internet sin detener la fila (las pruebas no salen a internet).
        guard identifiesAfterImport else { return results }
        Task { [added] in
            for book in added where await self.identify(book.id) == .apply && self.filled[book.id] != nil {
                self.justFilled = book.id
            }
        }
        return results
    }

    /// Lee el archivo, evita duplicados, limpia los datos y lo guarda ordenado.
    /// `offer`: lo que la fuente de internet dijo del libro; rellena solo lo que el archivo no trae.
    func importFile(_ source: URL, offer: BookOffer? = nil) async throws -> ImportOutcome {
        // Copia y huella fuera del hilo de la interfaz: un PDF de 300 MB no congela la app.
        let library = root
        let (staging, hash) = try await Task.detached(priority: .userInitiated) {
            let accessing = source.startAccessingSecurityScopedResource()
            defer { if accessing { source.stopAccessingSecurityScopedResource() } }
            // ¿Cabe? La copia de trabajo y la del Gabinete ocupan el doble del archivo (AU-3): con el
            // aparato lleno, antes fallaba a medias con un error del sistema.
            if let missing = StorageCheck.shortfall(needed: 2 * StorageCheck.size(of: source),
                                                    available: StorageCheck.available(at: library)) {
                throw LibraryError.notEnoughSpace(missing: missing)
            }
            let staging = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(source.pathExtension.lowercased())
            try FileManager.default.copyItem(at: source, to: staging)
            return (staging, try LibraryStore.sha256(of: staging))
        }.value
        defer { try? FileManager.default.removeItem(at: staging) }

        if let problem = Self.problem(with: staging) {
            throw LibraryError.unreadable(name: source.lastPathComponent, reason: problem)
        }
        // También los formatos que juntaste en otro libro (M4): ese archivo ya está aquí.
        if let existing = books.first(where: { $0.hasFile(hash: hash) }) { return .duplicate(existing) }

        var extracted = (try? await extractor.extract(from: staging)) ?? ExtractedMetadata()
        if let offer { extracted = extracted.filled(from: offer) }
        var book = MetadataCleaner.clean(Book(
            title: extracted.title ?? "",
            authors: extracted.authors,
            series: extracted.series,
            seriesIndex: extracted.seriesIndex,
            tags: extracted.tags,
            language: extracted.language,
            identifiers: extracted.isbn.map { ["isbn": $0] } ?? [:],
            publisher: extracted.publisher,
            published: extracted.published,
            summary: extracted.summary
        ), fileName: source.lastPathComponent)
        book = rules.apply(to: book)
        // Mismo ISBN y mismo formato: es el mismo libro. (Un PDF y un EPUB de la
        // misma edición sí entran; luego se podrán unir como formatos de un libro.)
        let format = source.pathExtension.lowercased()
        if let isbn = book.identifiers["isbn"].flatMap(ISBN.normalized), let existing = books.first(where: {
            $0.identifiers["isbn"].flatMap(ISBN.normalized) == isbn && $0.formats.contains(format.uppercased())
        }) {
            return .duplicate(existing)
        }

        // Número de Calibre libre, también en disco (otro dispositivo pudo usarlo).
        var calibreID = (books.compactMap(\.calibreID).max() ?? 0) + 1
        // Con el nombre del disco: en el iPhone «julio cortázar/» y «Julio Cortázar/» son dos.
        while FileManager.default.fileExists(atPath: root.appendingPathComponent(FolderMove.diskSpelling(
            of: CalibreLayout.folder(title: book.title, authors: book.authors, calibreID: calibreID), in: root)).path) {
            calibreID += 1
        }
        book.calibreID = calibreID
        book.fileHash = hash
        book.addedAt = Date()

        let fileName = CalibreLayout.fileName(title: book.title, authors: book.authors, fileExtension: format)
        // Si ya hay una carpeta del autor con otras mayúsculas, entra a ella y el catálogo guarda
        // el nombre que tiene en el disco (auditoría 2).
        let folder = FolderMove.diskSpelling(of: CalibreLayout.folder(title: book.title, authors: book.authors,
                                                                      calibreID: calibreID), in: root)
        let folderURL = root.appendingPathComponent(folder, isDirectory: true)
        // Solo quito lo que puse yo (auditoría 9, M1): si iCloud baja otra carpeta con ese nombre
        // mientras copio, `placeNew` no la pisa y aquí no se borra.
        var placed = false
        do {
            try FolderMove.createFolder((folder as NSString).deletingLastPathComponent, in: root)
            let cover = extracted.cover.flatMap { CoverImaging.jpeg(from: $0) }
            try FolderMove.placeNew(folderURL, empty: true) { work in
                try FileManager.default.copyItem(at: staging, to: work.appendingPathComponent(fileName))
                if let cover { try cover.write(to: work.appendingPathComponent(CalibreLayout.coverFileName), options: .atomic) }
            }
            placed = true
            book.filePath = "\(folder)/\(fileName)"
            try writeOPF(book, hasCover: cover != nil)
            try record(book)
            return .added(book)
        } catch FolderMove.MoveError.occupied {
            removeIfEmpty(folderURL.deletingLastPathComponent())
            throw LibraryError.folderTaken
        } catch {
            // Nada a medias: si algo falla después de ponerla, la carpeta del libro (la mía) no se queda.
            if placed { try? FileManager.default.removeItem(at: folderURL) }
            removeIfEmpty(folderURL.deletingLastPathComponent())
            throw error
        }
    }

    /// RB-4: solo entran archivos que se pueden abrir. Revisa la firma del archivo y, en
    /// un PDF, que tenga páginas.
    nonisolated static func problem(with file: URL) -> String? {
        let size = (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        let header = (try? FileHandle(forReadingFrom: file)).flatMap { handle in
            defer { try? handle.close() }
            return try? handle.read(upToCount: 4096)
        } ?? Data()
        if let problem = BookFileCheck.problem(fileExtension: file.pathExtension, header: header, size: size) {
            return problem
        }
        if file.pathExtension.lowercased() == "pdf", autoreleasepool(invoking: { PDFDocument(url: file)?.pageCount ?? 0 }) == 0 {
            return "No es un PDF que pueda abrir."
        }
        return nil
    }
}
