import LectoraCore
import SwiftUI

/// Agregar libros a un estante (VL1): tu biblioteca con buscador; tocar un libro lo pone o lo quita
/// con su palomita, al instante. «Listo» cierra.
struct ShelfPickerScreen: View {
    let shelfID: UUID
    @EnvironmentObject private var model: AppModel
    /// Hoja o, en el Duo, panel a un lado: se cierra igual (`SheetDismiss`).
    private let dismiss = SheetDismiss()
    @FocusState private var searching: Bool
    @State private var query = ""
    @State private var errorMessage: String?

    private var shelf: SavedShelf? { model.library.shelf(id: shelfID) }

    private var books: [ShelfBook] {
        let folded = LibraryQuery.fold(query.trimmingCharacters(in: .whitespaces))
        return model.shelf
            .filter { folded.isEmpty || LibraryQuery.fold($0.title + " " + $0.author).contains(folded) }
            .sorted { $0.sortTitle.localizedStandardCompare($1.sortTitle) == .orderedAscending }
    }

    private func inShelf(_ book: ShelfBook) -> Bool {
        guard let shelf, let id = UUID(uuidString: book.id), let record = model.library.book(id: id) else { return false }
        return shelf.contains(record)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SearchField(prompt: "Título o autor", shortPrompt: "Buscar", text: $query, focused: $searching, onSubmit: {})
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
                Section {
                    ForEach(books) { book in
                        let chosen = inShelf(book)
                        Button { toggle(book) } label: {
                            BookRow(book: book) {
                                Image(systemName: chosen ? "checkmark.circle.fill" : "circle")
                                    .font(.icon)
                                    .foregroundStyle(chosen ? Theme.highlight : Theme.tertiaryInk)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(chosen ? .isSelected : [])
                        // Como la lista del estante: sin tarjeta ni rayas de iOS, solo la raya de cada libro.
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                }
            }
            .formScreen()
            .sheetTitle("Agregar a \(shelf?.name ?? "el estante")")
            .sheetActions(leave: nil, confirm: SheetAction(title: "Listo") { dismiss() })
            .errorAlert("No pude cambiar el estante", message: $errorMessage, back: "Volver a la lista")
        }
    }

    private func toggle(_ book: ShelfBook) {
        guard let shelf, let id = UUID(uuidString: book.id) else { return }
        // Un libro que entra por la búsqueda del estante no se puede sacar a mano: se queda.
        if let record = model.library.book(id: id), shelf.contains(record), !shelf.hasByHand(record) { return }
        do { try model.library.toggle(id, in: shelf) } catch { errorMessage = error.localizedDescription }
    }
}
