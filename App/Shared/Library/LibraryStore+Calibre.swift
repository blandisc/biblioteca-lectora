import Combine
import CryptoKit
import Foundation
import LectoraCore
import PDFKit
import UniformTypeIdentifiers

// Traer una biblioteca de Calibre. Parte de `LibraryStore`: las propiedades viven en LibraryStore.swift.

// MARK: - Migración de Calibre (arquitectura D3)

/// Cómo fue traer una biblioteca de Calibre.
struct CalibreMigrationReport {
    var imported = 0
    var alreadyHere = 0
    var annotations = 0
    /// Formatos que se sumaron a libros que ya estaban (un PDF para tu EPUB).
    var formatsAdded = 0
    /// Libros sin ningún archivo en Calibre.
    var withoutFiles: [String] = []
    /// Libros que no se pudieron copiar, con el porqué.
    var failed: [(title: String, reason: String)] = []
    /// La detuviste: lo que ya llegó se queda; estos no se trajeron (vuelve a traerlos cuando quieras).
    var stopped = false
    var notBrought = 0
}

extension LibraryStore {
    /// Cuántos números de Calibre pruebo si la carpeta de un libro se ocupa mientras lo copio.
    static let placeAttempts = 3
    /// Lo que dice el resumen de un libro que no traje porque su carpeta se ocupó una y otra vez.
    static let calibreFolderTaken = "Mientras lo copiaba llegó de iCloud otra carpeta con ese nombre. No la toqué: vuelve a traerlo."

    /// Trae una biblioteca de Calibre: copia cada carpeta de libro tal cual
    /// (archivos, portada), conserva su número de Calibre si está libre, escribe
    /// su OPF al día y anota el libro y sus subrayados en tu Gabinete. La
    /// biblioteca de Calibre no se toca.
    func migrateFromCalibre(_ source: URL, plan: CalibreMigrationPlan,
                            annotations: AnnotationStore) async -> CalibreMigrationReport {
        var report = CalibreMigrationReport()
        // Con tu biblioteca a medio bajar de iCloud no traigo nada (auditoría 6): el plan saldría
        // de una lista incompleta y los números de Calibre chocarían con los que faltan.
        guard !waitingForCloud else {
            report.failed.append((title: "Tu biblioteca de Calibre", reason: EmptyCopy.addWhileDownloading))
            return report
        }
        // Un trabajo de toda la biblioteca a la vez (auditoría 4).
        guard lock.begin(.migrating) else {
            report.failed.append((title: "Tu biblioteca de Calibre", reason: busyReason ?? ""))
            return report
        }
        defer { releaseLock(.migrating) }
        let accessing = source.startAccessingSecurityScopedResource()
        defer { if accessing { source.stopAccessingSecurityScopedResource() } }
        report.alreadyHere = plan.alreadyHere.count
        report.withoutFiles = plan.withoutFiles.map(\.book.title)
        progress = (0, plan.toImport.count)
        defer { progress = nil }

        var lastID = books.compactMap(\.calibreID).max() ?? 0
        // Un índice del disco para toda la migración y los libros se arman cada `tidyChunk`, no
        // en cada uno: con miles de libros, la app no se congela (auditoría 3).
        let spelling = SpellingIndex(root: root)
        activeSpelling = spelling
        defer { activeSpelling = nil }
        var usedIDs = Set(books.compactMap(\.calibreID))
        deferBooks()
        defer { resumeBooks() }
        for (index, entry) in plan.toImport.enumerated() {
            // «Detener» corta entre un libro y otro: el que se estaba copiando termina entero y lo
            // traído se queda; volver a traer salta lo que ya está.
            if Task.isCancelled {
                report.stopped = true
                report.notBrought = plan.toImport.count - index
                break
            }
            if index % Self.tidyChunk == Self.tidyChunk - 1 { books = state.books() }
            var book = rules.apply(to: entry.book)
            var calibreID = entry.book.calibreID ?? lastID + 1
            guard let preferred = entry.preferredFile else { continue }
            let fileName = (preferred as NSString).lastPathComponent
            let from = source.appendingPathComponent(entry.folder, isDirectory: true)
            let library = root
            // Con el nombre del disco: si ya hay una carpeta del autor con otras mayúsculas, el
            // libro entra a ella y el catálogo guarda la ruta real (auditoría 2).
            var folder = FolderMove.diskSpelling(of: entry.folder, in: root, index: spelling)
            var to = root.appendingPathComponent(folder, isDirectory: true)
            // Solo quito lo que puse yo (auditoría 9, M1): la carpeta del libro, una vez en su lugar.
            var placed = false
            do {
                // Si mientras copio llega de iCloud una carpeta con ese nombre (de otro aparato), no se
                // pisa ni se borra: el libro toma el siguiente número libre, hasta `placeAttempts` veces.
                for attempt in 1...Self.placeAttempts {
                    // Número libre en el catálogo y en el disco: otro dispositivo pudo usar esa carpeta.
                    while usedIDs.contains(calibreID) || CloudFile.isTaken(root.appendingPathComponent(folder)) {
                        lastID = max(lastID, usedIDs.max() ?? 0) + 1
                        calibreID = lastID
                        folder = FolderMove.diskSpelling(of: CalibreLayout.folder(title: book.title, authors: book.authors,
                                                                                  calibreID: calibreID), in: root, index: spelling)
                    }
                    lastID = max(lastID, calibreID)
                    to = root.appendingPathComponent(folder, isDirectory: true)
                    let target = to, author = (folder as NSString).deletingLastPathComponent
                    do {
                        book.fileHash = try await Task.detached(priority: .userInitiated) {
                            try FolderMove.createFolder(author, in: library)
                            try FolderMove.placeNew(target) { try FileManager.default.copyItem(at: from, to: $0) }
                            return try LibraryStore.sha256(of: target.appendingPathComponent(fileName))
                        }.value
                        placed = true
                        break
                    } catch FolderMove.MoveError.occupied where attempt < Self.placeAttempts {
                        spelling.forget(path: folder)
                        usedIDs.insert(calibreID)
                    }
                }
                spelling.forget(path: folder)
                usedIDs.insert(calibreID)
                book.calibreID = calibreID
                book.filePath = "\(folder)/\(fileName)"
                // Los demás formatos de Calibre también quedan en la ficha (CB-3).
                book.extraFiles = entry.formats.values.map { ($0 as NSString).lastPathComponent }
                    .filter { $0 != fileName }.sorted()
                let hasCover = FileManager.default.fileExists(atPath: to.appendingPathComponent(CalibreLayout.coverFileName).path)
                try writeOPF(book, hasCover: hasCover)
                try bulk { try record(book) }
                for highlight in entry.annotations {
                    // Solo cuenta lo que sí se guardó (auditoría 9, B9).
                    let saved = (try? annotations.save(Annotation(bookID: book.id, cfi: nil, quote: highlight.text, color: "pencil",
                                                                  note: highlight.note, createdAt: highlight.createdAt ?? Date(),
                                                                  source: "calibre"))) != nil
                    if saved { report.annotations += 1 }
                }
                report.imported += 1
            } catch {
                // Solo la carpeta que puse yo en su lugar; la de trabajo ya la quitó `placeNew`. Una
                // que llegó de otro aparato con ese nombre no es de esta corrida y se queda.
                if placed { try? FileManager.default.removeItem(at: to) }
                FolderMove.removeIfEmpty(to.deletingLastPathComponent(), index: spelling)
                spelling.forget(path: folder)
                let reason = (error as? FolderMove.MoveError) == .occupied ? Self.calibreFolderTaken : error.localizedDescription
                report.failed.append((entry.book.title, reason))
            }
            progress = (index + 1, plan.toImport.count)
        }
        for addition in plan.newFormats where !report.stopped && !Task.isCancelled {
            do {
                report.formatsAdded += try await addFormats(addition, from: source)
            } catch {
                report.failed.append((addition.entry.book.title, error.localizedDescription))
            }
        }
        return report
    }

    /// Copia a la carpeta de un libro que ya estaba los formatos que Calibre trae y él no tiene, y los
    /// anota en sus otros formatos. Uno que ya está en la carpeta no se copia encima. Devuelve cuántos sumó.
    private func addFormats(_ addition: CalibreFormatAddition, from source: URL) async throws -> Int {
        guard var book = current(addition.bookID), let folder = book.folderPath else { return 0 }
        let to = root.appendingPathComponent(folder, isDirectory: true)
        var added = 0
        for file in addition.files where !book.hasFormat(file) {
            let name = CalibreLayout.fileName(title: book.title, authors: book.authors,
                                              fileExtension: (file as NSString).pathExtension)
            let from = source.appendingPathComponent(file), target = to.appendingPathComponent(name)
            let hash = try await Task.detached(priority: .userInitiated) { () -> String? in
                guard !FileManager.default.fileExists(atPath: target.path) else { return nil }
                try FileManager.default.copyItem(at: from, to: target)
                return try LibraryStore.sha256(of: target)
            }.value
            book.extraFiles = (book.extraFiles + [name]).sorted()
            if let hash, !book.hasFile(hash: hash) { book.extraHashes.append(hash) }
            added += 1
        }
        if added > 0 { try record(book) }
        return added
    }
}
