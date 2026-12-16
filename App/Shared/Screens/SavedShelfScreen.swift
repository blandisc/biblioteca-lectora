import LectoraCore
import SwiftUI

/// Un estante (CB-1): los libros que cumplen su búsqueda guardada, que se llena sola.
/// Desde Editar se renombra o se borra (borrar el estante no borra ningún libro).
struct SavedShelfScreen: View {
    let ref: ShelfRef
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var renaming: SavedShelf?
    @State private var deleting: SavedShelf?
    @State private var adding = false

    private var shelf: SavedShelf? { model.library.shelf(id: ref.id) }

    private var books: [ShelfBook] {
        guard let shelf else { return [] }
        let found = Set(model.library.books.filter(shelf.contains).map(\.id.uuidString))
        return model.shelf.filter { found.contains($0.id) }
            .sorted { $0.sortTitle.localizedStandardCompare($1.sortTitle) == .orderedAscending }
    }

    var body: some View {
        let books = self.books
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ScreenHeading(title: shelf?.name ?? "Estante")
                // Lo que reúne, en palabras («de Asimov · serie Fundación»), no la búsqueda cruda.
                // Ni «0 libros» junto a «Este estante está vacío» (auditoría 8): lo dice el vacío.
                if !books.isEmpty {
                    CountLine(text: [books.count.counted("libro", "libros"), SavedShelf.describe(shelf?.query ?? "")]
                        .filter { !$0.isEmpty }.joined(separator: " · "))
                }
                if books.isEmpty {
                    EmptyState(title: "Este estante está vacío",
                               message: shelf?.emptyHint ?? "",
                               actionTitle: "Agregar libros", systemImage: "plus") { adding = true }
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(books) { book in
                            NavigationLink(value: book) { BookRow(book: book) }
                                .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, Theme.Space.l)
                }
            }
            .screenContent()
        }
        .pushedScreen(name: shelf?.name)
        .toolbar {
            ScreenAction {
                BarMenu(title: "Editar") {
                    Button { adding = true } label: { Label("Agregar libros…", systemImage: "plus") }
                    Button { renaming = shelf } label: { Label("Renombrar estante", systemImage: "character.cursor.ibeam") }
                    Button(role: .destructive) { deleting = shelf } label: {
                        Label("Borrar estante", systemImage: "trash")
                    }
                }
            }
        }
        .sidePanel(isPresented: $adding, closeLabel: "Listo", typing: true) { ShelfPickerScreen(shelfID: ref.id) }
        .renameShelfAlert($renaming) { model.library.saveShelf($0) }
        .deleteShelfConfirmation($deleting) { _ in
            guard model.library.removeShelf(id: ref.id) else { return }
            dismiss()
        }
    }
}
