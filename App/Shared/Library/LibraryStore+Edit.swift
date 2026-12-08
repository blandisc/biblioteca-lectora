import Combine
import CryptoKit
import Foundation
import LectoraCore
import PDFKit
import UniformTypeIdentifiers

// Editar a mano, ordenar las carpetas y las reglas de los datos. Parte de `LibraryStore`: las propiedades viven en LibraryStore.swift.

extension LibraryStore {
    // MARK: Formato con el que lees

    /// Vuelve `fileName` (uno de sus otros formatos) el que se abre: se anota en el registro como
    /// cualquier cambio del libro y así viaja a tus otros aparatos. Dónde ibas se queda por altura
    /// (la fracción), sin el lugar exacto del otro formato: un EPUB abre a la misma altura y un PDF o
    /// un cómic desde su principio, nunca en un lugar que no existe.
    func chooseFormat(_ fileName: String, of bookID: UUID) throws {
        try ensureCanEdit()
        guard let book = current(bookID) else { throw LibraryError.bookNotFound }
        guard let chosen = book.choosingFormat(fileName) else { return }
        try record(chosen)
        if var position = position(for: bookID), position.cfi != nil {
            position.cfi = nil
            savePosition(position, for: bookID)
        }
    }

    // MARK: Editar

    /// Guarda la edición manual. Si cambian el título o el primer autor, la
    /// carpeta y el archivo se renombran como lo haría Calibre.
    @discardableResult
    func update(_ edited: Book, cover newCover: Data? = nil, spelling index: SpellingIndex? = nil) throws -> Book {
        // Mientras muevo el Gabinete, una carpeta que cambia de nombre se quedaría en la copia vieja.
        try ensureCanEdit()
        // Mientras «Ordenar» o traer de Calibre corre, lo que cambias pasa por su índice del disco
        // (auditoría 5): si no, el trabajo no sabía de la carpeta de autor que tu cambio creó y en el
        // iPhone hacía otra igual con otras mayúsculas.
        let index = index ?? activeSpelling
        // Lo más reciente del registro (auditoría 4): mientras «Ordenar» corre, `books` espera a
        // armarse y una copia vieja revertía lo que cambió después.
        guard let original = current(edited.id) else { throw LibraryError.bookNotFound }
        var book = MetadataCleaner.clean(edited, manual: true)
        // Dónde está el archivo lo sabe el catálogo, no la copia que editaste: si «Ordenar» lo movió
        // mientras tanto, la edición no lo regresa a su carpeta vieja.
        book.filePath = original.filePath
        // Los otros formatos se buscan con el nombre que tienen hoy en el disco, no con el de
        // una copia vieja (deshacer un cambio de autor los dejaba huérfanos, RB-5).
        let onDisk = Dictionary(original.extraFiles.map { (($0 as NSString).pathExtension.lowercased(), $0) },
                                uniquingKeysWith: { first, _ in first })
        book.extraFiles = book.extraFiles.map { onDisk[($0 as NSString).pathExtension.lowercased()] ?? $0 }

        // Si el título o el autor cambiaron, o la carpeta no tiene la forma de Calibre, se recoloca.
        // La ruta vieja, con el nombre que tiene en el disco: si el catálogo la guardó con otras
        // mayúsculas (en la Mac se abría igual), aquí se corrige; «Ordenar» la arregla (auditoría 2).
        if let oldPath = original.filePath.map({ FolderMove.diskSpelling(of: $0, in: root, index: index) }), let calibreID = book.calibreID,
           oldPath != expectedPath(for: book, calibreID: calibreID, fileExtension: (oldPath as NSString).pathExtension) {
            let oldFolder = root.appendingPathComponent((oldPath as NSString).deletingLastPathComponent, isDirectory: true)
            var newFolderPath = CalibreLayout.folder(title: book.title, authors: book.authors, calibreID: calibreID)
            var newFolder = root.appendingPathComponent(newFolderPath, isDirectory: true)
            var newName = CalibreLayout.fileName(title: book.title, authors: book.authors,
                                                 fileExtension: (oldPath as NSString).pathExtension)
            let movesFolder = newFolder.standardizedFileURL != oldFolder.standardizedFileURL
            // Se mueve solo la carpeta de este libro; los demás del autor no se tocan (auditoría 1).
            // Si ya hay una carpeta del autor con otras mayúsculas, el libro entra a ella y el
            // catálogo guarda el nombre que tiene en el disco (auditoría 2).
            if movesFolder {
                do {
                    newFolder = try FolderMove.moveBookFolder(oldFolder, to: newFolder, index: index)
                } catch FolderMove.MoveError.occupied {
                    throw LibraryError.folderTaken
                }
                newFolderPath = newFolder.deletingLastPathComponent().lastPathComponent + "/" + newFolder.lastPathComponent
            }
            let oldFile = newFolder.appendingPathComponent((oldPath as NSString).lastPathComponent)
            // Un libro que sigue en iCloud sin bajar no se renombra: se queda con su nombre y «Ordenar» lo arregla luego.
            if CloudFiles.isPlaceholder(oldFile) { newName = oldFile.lastPathComponent }
            let newFile = newFolder.appendingPathComponent(newName)
            do {
                try FolderMove.move(oldFile, to: newFile)
            } catch {
                // Deshacer el cambio de carpeta: el libro sigue donde estaba.
                if movesFolder, newFolder.standardizedFileURL != oldFolder.standardizedFileURL {
                    // De regreso, sin hacer una gemela del autor (auditoría de medios): si su carpeta
                    // ya no está y hay otra que solo cambia en mayúsculas, vuelve a esa.
                    let oldAuthor = ((oldPath as NSString).deletingLastPathComponent as NSString).deletingLastPathComponent
                    let author = (try? FolderMove.createFolder(oldAuthor, in: root, index: index)) ?? oldAuthor
                    let back = root.appendingPathComponent(author, isDirectory: true).appendingPathComponent(oldFolder.lastPathComponent)
                    try? FolderMove.move(newFolder, to: back)
                    index?.forget(path: author)
                    index?.forget(newFolder.deletingLastPathComponent())
                    if !FolderMove.sameItem(newFolder.deletingLastPathComponent(), back.deletingLastPathComponent()) {
                        // Con el índice (auditoría 6, M6): si no, seguía viendo la carpeta quitada.
                        FolderMove.removeIfEmpty(newFolder.deletingLastPathComponent(), index: index)
                    }
                    repairPathCase(of: original)
                }
                throw error
            }
            if movesFolder {
                CoverImaging.forget(oldFolder.appendingPathComponent(CalibreLayout.coverFileName))
            }
            index?.forget(newFolder)
            book.filePath = "\(newFolderPath)/\(newName)"
            // Los otros formatos (CB-3) se llaman igual que el principal, con su extensión.
            book.extraFiles = book.extraFiles.map { extra in
                let wanted = CalibreLayout.fileName(title: book.title, authors: book.authors,
                                                    fileExtension: (extra as NSString).pathExtension)
                let from = newFolder.appendingPathComponent(extra), to = newFolder.appendingPathComponent(wanted)
                guard wanted != extra, FolderMove.sameIgnoringCase(from, to) || !FileManager.default.fileExists(atPath: to.path),
                      !CloudFiles.isPlaceholder(from), (try? FolderMove.move(from, to: to)) != nil
                else { return extra }
                return wanted
            }
        }

        if let newCover, let jpeg = CoverImaging.jpeg(from: newCover), let folder = book.folderPath {
            let url = root.appendingPathComponent(folder).appendingPathComponent(CalibreLayout.coverFileName)
            try jpeg.write(to: url, options: .atomic)
            CoverImaging.forget(url)
            coverWrites[book.id, default: 0] += 1
            // Ya tiene portada: «le faltan datos» se vuelve a calcular (no cambian los libros).
            incompleteCache = nil
        }
        try writeOPF(book, hasCover: hasCover(book))
        try record(book)
        return book
    }

    // MARK: Ordenar (B3)

    struct TidyReport {
        var relocated = 0
        var checked = 0
        /// Libros del catálogo cuyo archivo ya no está.
        var missing: [String] = []
        /// Carpetas con libros que no están en el catálogo (p. ej. copiadas a mano).
        var strays: [String] = []
        /// Por qué no ordené nada (auditoría 9, B5): bajaba tu biblioteca de iCloud u otro trabajo
        /// corría. Nunca un informe vacío que diga «Revisé 0 libros».
        var notDone: String?
    }

    /// «Ordenando tu biblioteca…»: mientras corre, la fila de Ajustes lo dice y no se repite.
    var tidying: Bool { lock.current == .tidying }
    /// Cada cuántos libros «Ordenar» suelta el hilo de la interfaz para que la app responda.
    static let tidyChunk = 40

    /// Ordena la carpeta como lo haría Calibre: cada libro en `Autor/Título (id)`
    /// con su archivo, portada y metadata.opf al día. Avisa de lo que falta y
    /// de lo que sobra, sin borrar nada. Con miles de libros no congela la app (auditoría 3):
    /// el disco se lee una vez por carpeta (`SpellingIndex`), los libros se vuelven a armar una
    /// sola vez al final y cada `tidyChunk` libros la interfaz vuelve a responder. Lo que cambias
    /// mientras corre (aquí o en otro dispositivo) no se revierte: cada libro se vuelve a leer del
    /// registro justo antes de ordenarlo (auditoría 4).
    @discardableResult
    func tidy() async -> TidyReport {
        var report = TidyReport()
        // Mientras bajo tu biblioteca de iCloud no ordeno (auditoría 8): movería carpetas que todavía
        // no llegan, igual que mover el Gabinete, cambiar de carpeta o traer de Calibre.
        guard !waitingForCloud else {
            report.notDone = EmptyCopy.tidyWhileDownloading
            tidyReport = report
            return report
        }
        guard lock.begin(.tidying) else {
            report.notDone = busyReason ?? EmptyCopy.tidyWhileDownloading
            tidyReport = report
            return report
        }
        deferBooks()
        defer {
            resumeBooks()
            tidyReport = report
            releaseLock(.tidying)
        }
        let manager = FileManager.default
        // Gemelas de una versión anterior (disco que distingue mayúsculas): se juntan primero y
        // el catálogo sigue a cada libro que cambió de carpeta.
        let joined = FolderMove.mergeTwinFolders(in: root)
        let ids = state.ids(of: .book)
        for id in ids {
            guard var book = current(id), let folder = book.folderPath, let now = joined[folder], let path = book.filePath else { continue }
            book.filePath = now + "/" + (path as NSString).lastPathComponent
            bulk { try? record(book) }
        }
        let index = SpellingIndex(root: root)
        activeSpelling = index
        defer { activeSpelling = nil }
        for (number, id) in ids.enumerated() {
            if number % Self.tidyChunk == Self.tidyChunk - 1 { await Task.yield() }
            // Lo de ahora, no lo de cuando empecé: lo que editaste o juntaste mientras tanto manda
            // (un libro que se juntó en otro ya no está y no sale como «sin archivo»).
            guard let book = current(id), let path = book.filePath, book.calibreID != nil else { continue }
            report.checked += 1
            guard CloudFile.isTaken(root.appendingPathComponent(path)) else {
                report.missing.append(book.title)
                continue
            }
            // Solo cuenta si de verdad cambió de lugar (un autor que solo cambia mayúsculas puede
            // quedarse en su carpeta si comparte disco con otros libros).
            if let updated = bulk({ try? update(book, spelling: index) }), updated.filePath != path { report.relocated += 1 }
        }
        let known = Set(state.ids(of: .book).compactMap { current($0)?.folderPath })
        let authors = (try? manager.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
        for author in authors where !author.lastPathComponent.hasPrefix(".") && author.hasDirectoryPath {
            let titles = (try? manager.contentsOfDirectory(at: author, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
            for title in titles where title.hasDirectoryPath {
                let relative = "\(author.lastPathComponent)/\(title.lastPathComponent)"
                if !known.contains(relative) { report.strays.append(relative) }
            }
        }
        return report
    }

    private func expectedPath(for book: Book, calibreID: Int, fileExtension: String) -> String {
        CalibreLayout.folder(title: book.title, authors: book.authors, calibreID: calibreID) + "/"
            + CalibreLayout.fileName(title: book.title, authors: book.authors, fileExtension: fileExtension)
    }

    // MARK: Reglas

    func saveRules(_ new: MetadataRules) {
        let before = rules.keyed, after = new.keyed
        let changed = Set(before.keys).union(after.keys).filter { before[$0] != after[$0] }
        rules = new
        persistRules(changed)
    }

    func persistRules(_ changed: some Sequence<String>) {
        rules = MetadataRules(keyed: persist(rules.keyed, keys: changed, to: rulesURL,
                                               read: { (try? JSONDecoder().decode(MetadataRules.self, from: $0)).map(\.keyed) },
                                               write: { try? JSONEncoder().encode(MetadataRules(keyed: $0)) }))
    }

    /// Aplica las reglas a toda la biblioteca. Devuelve cuántos libros cambiaron.
    @discardableResult
    func applyRulesToLibrary() -> Int {
        var changed = 0
        // Toda la biblioteca a la vez: no mientras corre otro trabajo así (auditoría 5).
        guard lock.current == nil else { return changed }
        for book in books {
            let mapped = rules.apply(to: book)
            if mapped != book, (try? update(mapped)) != nil { changed += 1 }
        }
        return changed
    }
}
