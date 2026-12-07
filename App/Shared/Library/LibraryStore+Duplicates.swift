import Combine
import CryptoKit
import Foundation
import LectoraCore
import PDFKit
import UniformTypeIdentifiers

// Encontrar y juntar libros duplicados. Parte de `LibraryStore`: las propiedades viven en LibraryStore.swift.

extension LibraryStore {
    // MARK: Duplicados (CB-3)

    /// Los posibles duplicados de la biblioteca, sin los que ya descartaste.
    func duplicateGroups() -> [[Book]] {
        if let duplicatesCache { return duplicatesCache }
        let groups = DuplicateFinder.groups(books, dismissed: notDuplicates)
        duplicatesCache = groups
        return groups
    }

    /// «No son el mismo»: no se vuelve a proponer ninguna pareja de este grupo.
    func dismissDuplicates(_ group: [Book]) {
        var added = Set<DuplicateFinder.Pair>()
        for (i, a) in group.enumerated() {
            for b in group[(i + 1)...] { added.insert(DuplicateFinder.Pair(a.id, b.id)) }
        }
        notDuplicates.formUnion(added)
        persistNotDuplicates(added)
    }

    func persistNotDuplicates(_ added: Set<DuplicateFinder.Pair>) {
        let table = Dictionary(uniqueKeysWithValues: notDuplicates.map { ($0, true) })
        notDuplicates = Set(persist(table, keys: added, to: notDuplicatesURL,
                                    read: { (try? JSONDecoder().decode([DuplicateFinder.Pair].self, from: $0)).map { Dictionary($0.map { ($0, true) }, uniquingKeysWith: { a, _ in a }) } },
                                    write: { try? JSONEncoder().encode(Array($0.keys)) }).keys)
    }

    struct MergeReport {
        /// Formatos que el libro no tenía y ahora tiene («PDF»).
        var addedFormats: [String] = []
        /// Archivos repetidos (mismo formato) que se fueron a la Papelera.
        var trashed = 0
        var movedHighlights = 0
    }

    /// Junta varios libros en uno: el que se queda recibe los formatos que no tenía (en su
    /// carpeta, con el nombre de Calibre), los datos que le faltaban, los subrayados y los
    /// marcadores. Un archivo de un formato que ya tenía va a la Papelera (se puede recuperar).
    @discardableResult
    func merge(keep keepID: UUID, others otherIDs: [UUID]) throws -> MergeReport {
        // Mientras ordeno, muevo o traigo de Calibre, no junto: lo haría sobre una lista vieja (auditoría 4).
        try ensureIdle()
        guard var keep = book(id: keepID), let keepFolderPath = keep.folderPath else { throw LibraryError.bookNotFound }
        let keepFolder = root.appendingPathComponent(keepFolderPath, isDirectory: true)
        let others = otherIDs.compactMap { book(id: $0) }.filter { $0.id != keepID }
        var report = MergeReport()

        // 1. El plan, sin tocar nada: qué archivo se mueve a dónde y cuál sobra.
        var formats = Set(keep.formats)
        var moves: [(from: URL, to: URL)] = []
        var leftovers: [URL] = []
        for other in others {
            guard let folder = other.folderPath.map({ root.appendingPathComponent($0, isDirectory: true) }) else { continue }
            for name in [other.filePath.map { ($0 as NSString).lastPathComponent }].compactMap({ $0 }) + other.extraFiles {
                let source = folder.appendingPathComponent(name)
                guard FileManager.default.fileExists(atPath: source.path) else {
                    // En iCloud sin bajar no es «no está»: se pide y se espera, porque luego su
                    // carpeta se tira y el archivo se perdería (auditoría 1).
                    if CloudFile.isPlaceholder(source) {
                        CloudFile.requestDownload(source)
                        throw LibraryError.stillDownloading(title: other.title)
                    }
                    continue
                }
                let format = (name as NSString).pathExtension.uppercased()
                if formats.contains(format) {
                    leftovers.append(source)
                } else {
                    let target = CalibreLayout.fileName(title: keep.title, authors: keep.authors,
                                                        fileExtension: (name as NSString).pathExtension)
                    guard !CloudFile.isTaken(keepFolder.appendingPathComponent(target)) else {
                        throw LibraryError.folderTaken
                    }
                    moves.append((source, keepFolder.appendingPathComponent(target)))
                    keep.extraFiles.append(target)
                    formats.insert(format)
                    report.addedFormats.append(format)
                }
            }
        }

        // 2. Mover y guardar al que se queda. Si algo falla, todo regresa a su lugar (RB-5).
        var done: [(from: URL, to: URL)] = []
        do {
            for move in moves {
                try FileManager.default.moveItem(at: move.from, to: move.to)
                done.append(move)
            }
            if coverURL(for: keep) == nil, let cover = others.lazy.compactMap({ self.coverURL(for: $0) }).first {
                try? FileManager.default.copyItem(at: cover, to: keepFolder.appendingPathComponent(CalibreLayout.coverFileName))
            }
            keep = try update(DuplicateFinder.merged(keep: keep, with: others))
        } catch {
            let folder = book(id: keepID)?.folderPath.map { root.appendingPathComponent($0, isDirectory: true) } ?? keepFolder
            for move in done.reversed() {
                try? FileManager.default.moveItem(at: folder.appendingPathComponent(move.to.lastPathComponent), to: move.from)
            }
            throw error
        }

        // 3. Ya juntos: las lápidas de todos primero, de una vez. Dicen en quién se juntó cada uno
        // (tus otros dispositivos le pasan sus subrayados). Si tu registro no se puede escribir
        // (sigue en iCloud sin bajar), no se movió nada más: ni posición, ni subrayados, ni
        // marcadores, nada va a la Papelera y los libros siguen en el catálogo (auditorías 2 y 3).
        let positions = [keepID] + others.map(\.id)
        let spots = positions.map { id in position(for: id).map { DuplicateFinder.Spot(fraction: $0.fraction, updatedAt: $0.updatedAt) } }
        let furthest = DuplicateFinder.furthest(spots).flatMap { $0 > 0 ? position(for: positions[$0]) : nil }
        do {
            try recordNow(others.flatMap { other in
                [Book.deletion(id: other.id, clock: clock),
                 Change(hlc: clock.tick(), entity: .book, entityID: other.id, field: Self.mergedIntoField,
                        value: .string(keepID.uuidString))]
            })
        } catch {
            books = state.books()
            throw error
        }
        // Lo de los otros pasa al que se queda y lo que sobra va a la Papelera.
        // Donde ibas: la más avanzada de todos (si era la de otro, solo su avance: su CFI es de
        // otro archivo).
        if let spot = furthest {
            savePosition(ReadingPosition(cfi: nil, fraction: spot.fraction, excerpt: spot.excerpt), for: keepID)
        }
        for other in others {
            // Subrayados: pasan al que se queda y se vuelven a anclar por su cita (el archivo es otro).
            for var annotation in AnnotationStore.shared.annotations(forBook: other.id) where annotation.bookID == other.id {
                annotation.bookID = keepID
                annotation.cfi = nil
                try? AnnotationStore.shared.save(annotation)
                report.movedHighlights += 1
            }
            // Marcadores: su CFI es de otro archivo; pasan con su avance y el lector abre a esa altura.
            for bookmark in bookmarks(for: other.id) {
                removeBookmark(id: bookmark.id)
                addBookmark(bookmark.moved(to: keepID))
            }
            setReview(other.id, candidates: nil)
        }
        for file in leftovers where (try? Self.discard(file)) != nil { report.trashed += 1 }
        // Lo que queda de sus carpetas (portada y metadata.opf) también va a la Papelera. Si queda
        // algo más (un archivo que no se movió), la carpeta se queda y «Ordenar» la enseña.
        for folder in others.compactMap({ $0.folderPath.map { root.appendingPathComponent($0, isDirectory: true) } })
        where FileManager.default.fileExists(atPath: folder.path) && !FolderMove.sameIgnoringCase(folder, keepFolder)
            && DuplicateFinder.canDiscardFolder(containing: (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? ["?"]) {
            try? Self.discard(folder)
            removeIfEmpty(folder.deletingLastPathComponent())
        }
        books = state.books()
        return report
    }

    static let mergedIntoField = "merged_into"

    /// Los libros que se juntaron en este, aquí o en otro dispositivo, también en cadena
    /// (X en Y y luego Y en este).
    func booksMerged(into id: UUID) -> [UUID] {
        DuplicateFinder.absorbed(into: id, table: mergedInto)
    }

    /// Borrar un libro: sale del catálogo con su lápida (tus otros aparatos también lo quitan) y su
    /// carpeta, con todos sus formatos, se va a la Papelera en la Mac o se borra en el iPhone.
    func delete(_ bookID: UUID) throws {
        try ensureCanEdit()
        guard let book = current(bookID) else { throw LibraryError.bookNotFound }
        try recordNow([Book.deletion(id: book.id, clock: clock)])
        books = state.books()
        if let folder = book.folderPath, !folder.isEmpty {
            try Self.discard(root.appendingPathComponent(folder, isDirectory: true))
        }
    }

    /// Quita uno de sus otros formatos (nunca el que se abre): se borra el archivo y se anota.
    func removeFormat(_ fileName: String, of bookID: UUID) throws {
        try ensureCanEdit()
        guard var book = current(bookID), book.extraFiles.contains(fileName),
              let folder = book.folderPath else { return }
        try Self.discard(root.appendingPathComponent(folder, isDirectory: true).appendingPathComponent(fileName))
        book.extraFiles.removeAll { $0 == fileName }
        try record(book)
    }

    #if os(macOS) && DEBUG
    /// Mantenimiento (scripts/calibre-lotes): quita del catálogo el libro de esa carpeta con su lápida,
    /// para que tus otros aparatos también lo quiten, y manda su carpeta a la Papelera. Solo en Debug.
    func trashForMaintenance(folderPath: String) throws -> String? {
        guard let book = books.first(where: { $0.folderPath == folderPath }) else { return nil }
        try recordNow([Book.deletion(id: book.id, clock: clock)])
        books = state.books()
        try Self.discard(root.appendingPathComponent(folderPath, isDirectory: true))
        return book.title
    }
    #endif

    /// A la Papelera en la Mac (se puede recuperar); en el iPhone no hay Papelera.
    private static func discard(_ url: URL) throws {
        #if os(macOS)
        try FileManager.default.trashItem(at: url, resultingItemURL: nil)
        #else
        try FileManager.default.removeItem(at: url)
        #endif
    }
}
