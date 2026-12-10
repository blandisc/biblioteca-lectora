import Combine
import CryptoKit
import Foundation
import LectoraCore
import PDFKit
import UniformTypeIdentifiers

// Estantes guardados y ordenar autores, series y etiquetas. Parte de `LibraryStore`: las propiedades viven en LibraryStore.swift.

extension LibraryStore {
    // MARK: Estantes (CB-1)

    /// Guarda un estante nuevo o los cambios de uno que ya existe.
    func saveShelf(_ shelf: SavedShelf) {
        // Renombrar mueve también los libros puestos a mano (su etiqueta lleva el nombre).
        if let old = self.shelf(id: shelf.id), old.name != shelf.name {
            for book in books where old.hasByHand(book) {
                var edited = book
                edited.tags = edited.tags.filter { LibraryQuery.fold($0) != LibraryQuery.fold(old.handTag) } + [shelf.handTag]
                _ = try? update(edited)
            }
        }
        var table = Self.shelfTable(shelves)
        table[shelf.id] = shelf
        shelves = Self.ordered(table)
        persistShelves([shelf.id])
    }

    /// Pone o quita un libro de un estante a mano (CO1): una etiqueta en el libro (CG1).
    func toggle(_ bookID: UUID, in shelf: SavedShelf) throws {
        guard var book = book(id: bookID) else { return }
        let tag = LibraryQuery.fold(shelf.handTag)
        if shelf.hasByHand(book) {
            book.tags.removeAll { LibraryQuery.fold($0) == tag }
        } else {
            book.tags.append(shelf.handTag)
        }
        _ = try update(book)
    }

    /// Un estante nuevo, sin búsqueda, con estos libros adentro.
    func newShelf(named name: String, with bookIDs: [UUID]) throws {
        let shelf = SavedShelf(name: name, query: "")
        guard !shelf.name.isEmpty else { return }
        saveShelf(shelf)
        try put(bookIDs, in: shelf)
    }

    /// Pone varios libros a la vez en un estante (los que ya estaban se quedan).
    func put(_ bookIDs: [UUID], in shelf: SavedShelf) throws {
        for id in bookIDs {
            guard let book = book(id: id), !shelf.hasByHand(book) else { continue }
            try toggle(id, in: shelf)
        }
    }

    func removeShelf(id: UUID) {
        // Sin estante no queda su etiqueta suelta en los libros que pusiste a mano.
        if let gone = shelf(id: id) {
            for book in books where gone.hasByHand(book) {
                var edited = book
                edited.tags.removeAll { LibraryQuery.fold($0) == LibraryQuery.fold(gone.handTag) }
                _ = try? update(edited)
            }
        }
        var table = Self.shelfTable(shelves)
        table[id] = nil
        shelves = Self.ordered(table)
        persistShelves([id])
    }

    func persistShelves(_ changed: [UUID]) {
        persist(Self.shelfTable(shelves), keys: changed, to: shelvesURL,
                read: { (try? JSONDecoder().decode([SavedShelf].self, from: $0)).map(Self.shelfTable) },
                write: { try? JSONEncoder().encode(Self.ordered($0)) },
                adopt: { [weak self] in self?.adopt(\.shelves, Self.ordered($0)) })
    }

    static func shelfTable(_ list: [SavedShelf]) -> [UUID: SavedShelf] {
        Dictionary(list.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
    }

    static func ordered(_ table: [UUID: SavedShelf]) -> [SavedShelf] {
        table.values.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func shelf(id: UUID) -> SavedShelf? { shelves.first { $0.id == id } }

    // MARK: Ordenar autores, series y etiquetas (CB-2)

    /// Lo que cambió una operación de la biblioteca entera, para deshacerla.
    struct CatalogChange {
        var originals: [Book] = []
        /// Cómo dejó este cambio cada libro de `originals` (mismo orden): deshacer regresa solo lo
        /// que cambió, sobre el libro de ahora (auditoría 6).
        var changed: [Book] = []
        var rulesBefore: MetadataRules
        /// Cómo dejó las reglas (auditoría 7, M5): deshacer quita o regresa solo las que tocó.
        var rulesAfter: MetadataRules
        var failed: [String] = []
        /// Por qué no cambié nada: otro trabajo de toda la biblioteca corre (auditoría 5).
        var refused: String?
    }

    /// Renombra o fusiona un autor, una serie o una etiqueta en todos sus libros. Con autores y
    /// etiquetas, también deja la regla para lo que llegue después (los libros que importes).
    @discardableResult
    func rename(_ rename: CatalogRename) -> CatalogChange {
        var change = CatalogChange(rulesBefore: rules, rulesAfter: rules)
        // Cambia muchos libros a la vez: no mientras ordeno, muevo o traigo de Calibre (auditoría 5).
        if let current = lock.current {
            change.refused = current.reason
            return change
        }
        for book in books where rename.touches(book) {
            do {
                change.changed.append(try update(rename.apply(to: book)))
                change.originals.append(book)
            } catch {
                change.failed.append(book.title)
            }
        }
        let fresh = rename.from.filter { CatalogRename.key($0) != CatalogRename.key(rename.to) }
        var learned = rules
        switch rename.field {
        case .author:
            for value in fresh where !learned.authors.contains(where: { CatalogRename.key($0.from) == CatalogRename.key(value) }) {
                learned.authors.append(.init(from: value, to: rename.to))
            }
        case .tag:
            for value in fresh where !learned.tags.contains(where: { CatalogRename.key($0.from) == CatalogRename.key(value) }) {
                learned.tags.append(.init(from: value, to: rename.to))
            }
        case .series: break
        }
        if learned != rules { saveRules(learned) }
        change.rulesAfter = learned
        return change
    }

    /// Los tomos de una serie como 1, 2, 3… en el orden que ya tenían.
    @discardableResult
    func renumber(series: String) -> CatalogChange {
        var change = CatalogChange(rulesBefore: rules, rulesAfter: rules)
        if let current = lock.current {
            change.refused = current.reason
            return change
        }
        let tomes = books.filter { $0.series == series }
        for renumbered in CatalogRename.renumber(tomes) {
            guard let original = book(id: renumbered.id) else { continue }
            do {
                change.changed.append(try update(renumbered))
                change.originals.append(original)
            } catch {
                change.failed.append(original.title)
            }
        }
        return change
    }

    /// Deshace un `rename` o `renumber`: los libros como estaban y las reglas de antes. Nunca a
    /// medias (auditoría 6, M3): si otro trabajo de toda la biblioteca corre, no toco nada y
    /// devuelvo por qué (`refused`). Solo regresan los datos que ese cambio tocó, sobre el libro de
    /// ahora: lo que cambiaste después se queda. Y de las reglas, solo las que ese cambio añadió o
    /// cambió y siguen como las dejó (auditoría 7, M5). Devuelve lo que hizo, como otro cambio:
    /// deshacerlo es rehacer (⌘⇧Z, auditoría 7, B3).
    @discardableResult
    func restore(_ change: CatalogChange) -> CatalogChange {
        var undone = CatalogChange(rulesBefore: rules, rulesAfter: rules)
        if let current = lock.current {
            undone.refused = current.reason
            return undone
        }
        for (original, changed) in zip(change.originals, change.changed) {
            guard let current = current(original.id) else { continue }
            let reverted = Book.revertingEdits(to: original, from: changed, onto: current)
            guard reverted != current, let saved = try? update(reverted) else { continue }
            undone.originals.append(current)
            undone.changed.append(saved)
        }
        let rulesNow = rules.undoing(from: change.rulesBefore, after: change.rulesAfter)
        if rulesNow != rules { saveRules(rulesNow) }
        undone.rulesAfter = rulesNow
        return undone
    }

    /// Deshace (o rehace) `change` en cuanto la biblioteca esté libre, de una vez: si ahora corre
    /// otro trabajo, te digo que lo haré al terminar y espero su turno (auditoría 7, B3). Así ⌘Z
    /// no se vuelve a anotar como algo nuevo, que borraba lo que podías rehacer.
    func restoreWhenFree(_ change: CatalogChange, named name: String) -> PendingRestore {
        let job = PendingRestore()
        let first = restore(change)
        guard let refused = first.refused else {
            job.done = first
            return job
        }
        explain("Todavía no deshice «\(name.isolated)»", refused + " Lo deshago yo en cuanto termine.")
        Task { [weak self] in
            while let self, !job.cancelled {
                guard self.lock.current != nil else {
                    job.done = self.restore(change)
                    return
                }
                await withCheckedContinuation { self.lockWaiters.append($0) }
            }
        }
        return job
    }

    /// Un deshacer que espera a que termine otro trabajo: rehacer antes de que corra lo cancela.
    final class PendingRestore {
        var done: CatalogChange?
        var cancelled = false

        /// Lo cancela si todavía no corrió. Devuelve true si lo canceló.
        func cancel() -> Bool {
            guard done == nil else { return false }
            cancelled = true
            return true
        }
    }
}
