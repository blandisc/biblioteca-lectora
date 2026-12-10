import Foundation

/// Qué libros cambiaron entre una lista y la siguiente (AU-2, 9 dic 2026): editar un libro
/// rehacía el estante entero (cinco mil `ShelfBook`). Si la lista es la misma, en el mismo orden,
/// y solo cambiaron unos pocos, se ponen al día esos; si no, se rehace todo.
public enum BookChanges<ID: Hashable>: Equatable {
    case all
    case some(Set<ID>)

    /// Los que cambiaron, o `nil` si cambió la forma de la lista (entró, salió o se movió alguno) o
    /// cambiaron más de `limit` (entonces rehacer todo cuesta lo mismo).
    public static func changed<T: Identifiable & Equatable>(from old: [T], to new: [T], limit: Int) -> Set<ID>?
    where T.ID == ID {
        guard old.count == new.count else { return nil }
        var ids = Set<ID>()
        for index in new.indices {
            let before = old[index], after = new[index]
            guard before.id == after.id else { return nil }
            if before != after {
                ids.insert(after.id)
                if ids.count > limit { return nil }
            }
        }
        return ids
    }

    /// Junta lo que ya esperaba con un cambio nuevo.
    public func adding(_ other: BookChanges) -> BookChanges {
        switch (self, other) {
        case let (.some(a), .some(b)): .some(a.union(b))
        default: .all
        }
    }
}
