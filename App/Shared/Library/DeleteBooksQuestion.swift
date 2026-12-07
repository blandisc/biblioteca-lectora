import SwiftUI
import LectoraCore

/// «¿Borrar «Rayuela»?»: borrar libros se confirma y dice lo que pasa de verdad (sale de todos tus
/// aparatos; en la Mac va a la Papelera). Una sola pieza para la ficha del iPhone y la tabla de la Mac.
extension View {
    func deleteBooksQuestion(_ ids: Binding<[UUID]?>, done: @escaping () -> Void = {}) -> some View {
        modifier(DeleteBooksQuestion(ids: ids, done: done))
    }
}

private struct DeleteBooksQuestion: ViewModifier {
    @Binding var ids: [UUID]?
    let done: () -> Void
    @ObservedObject private var library = LibraryStore.shared
    @State private var failure: String?

    func body(content: Content) -> some View {
        content
            .question(title, item: $ids) { ids in
                Button(ids.count == 1 ? "Borrar el libro" : "Borrar \(ids.count.counted("libro", "libros"))", role: .destructive) {
                    do {
                        for id in ids { try library.delete(id) }
                        done()
                    } catch { failure = error.localizedDescription }
                }
                Button(ids.count == 1 ? "Conservar el libro" : "Conservar los libros", role: .cancel) {}
            } message: { _ in
                #if os(macOS)
                Text("Lo quito de tu Gabinete en todos tus aparatos, con sus formatos, y mando su carpeta a la Papelera.")
                #else
                Text("Lo quito de tu Gabinete en todos tus aparatos, con sus formatos y sus archivos. Ya no lo podrás recuperar.")
                #endif
            }
            .errorAlert("No pude borrar el libro", message: $failure, back: "Volver")
    }

    private var title: String {
        guard let ids else { return "" }
        if ids.count == 1, let book = library.book(id: ids[0]) { return "¿Borrar «\(book.title.isolated)»?" }
        return "¿Borrar \(ids.count.counted("libro", "libros"))?"
    }
}
