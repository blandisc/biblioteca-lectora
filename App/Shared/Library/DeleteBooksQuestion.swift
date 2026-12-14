import SwiftUI
import LectoraCore
import os

/// «¿Borrar «Rayuela»?»: borrar libros se confirma y dice lo que pasa de verdad (sale de todos tus
/// aparatos y queda 30 días en «Borrados recientemente», B2). Una sola pieza para la ficha del
/// iPhone y la tabla de la Mac. Si uno falla, los demás se borran igual y te digo cuál no (P1).
extension View {
    func deleteBooksQuestion(_ ids: Binding<[UUID]?>, in library: LibraryStore, done: @escaping () -> Void = {}) -> some View {
        modifier(DeleteBooksQuestion(ids: ids, library: library, done: done))
    }
}

private struct DeleteBooksQuestion: ViewModifier {
    @Binding var ids: [UUID]?
    @ObservedObject var library: LibraryStore
    let done: () -> Void
    @State private var failure: String?

    func body(content: Content) -> some View {
        content
            .question(title, item: $ids) { ids in
                Button(ids.count == 1 ? "Borrar el libro" : "Borrar \(ids.count.counted("libro", "libros"))", role: .destructive) {
                    let outcome = library.deleteOfferingUndo(ids)
                    failure = outcome.failureText(verb: "Borré")
                    if outcome.done > 0 { done() }
                }
                Button(StayWords.keep(ids.count == 1 ? "el libro" : "los libros"), role: .cancel) {}
            } message: { _ in
                Text(RecentlyDeletedCopy.question)
            }
            .errorAlert("No pude borrar todos los libros", message: $failure, back: StayWords.back(to: "la ficha"))
    }

    private var title: String {
        guard let ids else { return "" }
        if ids.count == 1, let book = library.book(id: ids[0]) { return "¿Borrar «\(book.title.isolated)»?" }
        return "¿Borrar \(ids.count.counted("libro", "libros"))?"
    }
}

/// Lo que dice «Borrados recientemente» en el iPhone y la Mac (regla 8: lo mismo, igual).
enum RecentlyDeletedCopy {
    static let title = "Borrados recientemente"
    static let question = "Lo quito de tu Gabinete en todos tus aparatos. Lo guardo \(RecentlyDeleted.keepDays.counted("día", "días")) en «\(title.isolated)», en Ajustes, por si lo quieres de vuelta."
    static func undoText(_ count: Int) -> String {
        count == 1 ? "Borré el libro." : "Borré \(count.counted("libro", "libros"))."
    }
    static func daysLeft(_ days: Int) -> String { "Lo borro para siempre en \(days.counted("día", "días"))" }
}

extension View {
    /// «Borré el libro. Deshacer» unos segundos tras borrar (B2): lo recupera en todos tus aparatos.
    func undoDeletedBooks(_ library: LibraryStore) -> some View {
        undoNotice(Binding(get: { library.justDeleted.isEmpty ? nil : library.justDeleted },
                           set: { library.justDeleted = $0 ?? [] }),
                   symbol: "trash",
                   text: { RecentlyDeletedCopy.undoText($0.count) }) { ids in
            library.restoreOrSay(ids)
        }
    }
}

extension View {
    /// «Agregué «X» con portada y datos. Deshacer» al agregar un libro que se completó solo (AG2).
    func undoFilledOnAdd(_ library: LibraryStore) -> some View {
        undoNotice(Binding(get: { library.justFilled }, set: { library.justFilled = $0 }),
                   symbol: "checkmark",
                   text: { id in "Agregué «\(library.book(id: id)?.title ?? "el libro")» con portada y datos." }) { id in
            try? library.undoAllFilled(for: id)
        }
    }
}

extension LibraryStore {
    /// Borra y deja a la vista «Deshacer» con los que sí se fueron (B2).
    func deleteOfferingUndo(_ ids: [UUID]) -> BatchOutcome {
        let outcome = delete(ids)
        if outcome.done > 0 { justDeleted = ids.filter { book(id: $0) == nil } }
        return outcome
    }

    /// Recupera estos libros; si alguno no vuelve, te lo digo (sigue en «Borrados recientemente»).
    func restoreOrSay(_ ids: [UUID]) {
        var failed: [String] = []
        for id in ids {
            do { try restore(id) } catch {
                Bitacora.archivos.error("No pude recuperar un libro: \(error.localizedDescription, privacy: .public)")
                failed.append(recentlyDeleted.first { $0.id == id }?.book.title ?? MetadataCleaner.untitled)
            }
        }
        guard !failed.isEmpty else { return }
        noticeTitle = "No pude recuperar un libro"
        notice = BatchOutcome(done: ids.count - failed.count, failed: failed).failureText(verb: "Recuperé").map {
            $0 + " Sigue en «\(RecentlyDeletedCopy.title.isolated)», en Ajustes."
        }
    }
}
