import LectoraCore
import SwiftUI

/// Buscar dentro del libro en una media tarjeta que sube en lugar del pie (BU-A, Fernando, 9 dic 2026): arriba
/// sigues viendo el libro; al tocar un resultado el libro salta ahí y la tarjeta se queda, marcando cuál estás
/// viendo. El campo va abajo, al pulgar. Se baja con el dedo (`FloatingCard`) y el pie regresa.
struct BookSearchCard: View {
    @ObservedObject var controller: ReaderController
    let bookID: UUID?
    let height: CGFloat
    /// Al escribir, la tarjeta se encoge sobre el teclado: así queda libro a la vista arriba.
    let typingHeight: CGFloat
    let close: () -> Void
    /// Avisa cuándo está el teclado: el lector pega la tarjeta a él para que no asome un renglón del libro.
    var onTyping: (Bool) -> Void = { _ in }
    @State private var query = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { reader in
                ScrollView {
                    BookSearchResults(controller: controller, bookID: bookID, query: $query, marksCurrent: true) {
                        focused = false
                    }
                    .padding(.horizontal, Theme.Space.xl)
                    .padding(.top, Theme.Space.s)
                }
                .scrollDismissesKeyboard(.immediately)
                .onChange(of: controller.searchIndex) { _, index in
                    guard let index, controller.searchResults.indices.contains(index) else { return }
                    withAnimation(Theme.Motion.standard) { reader.scrollTo(controller.searchResults[index].id, anchor: .center) }
                }
            }
            HStack(spacing: Theme.Space.s) {
                SearchField(prompt: SearchWording.inBook, shortPrompt: SearchWording.title, text: $query, focused: $focused,
                            onSubmit: { controller.search(query); focused = false },
                            onClear: { controller.clearSearch() })
                // Cerrar a la vista, no solo deslizando: la misma ✕ que las demás herramientas del libro.
                CloseButton(label: "Volver al libro", style: .plain, action: close)
            }
                .padding(.horizontal, Theme.Space.xl)
                .padding(.top, Theme.Space.s)
        }
        .frame(height: focused ? typingHeight : height)
        .animation(Theme.Motion.standard, value: focused)
        .onChange(of: focused) { _, now in onTyping(now) }
        .onAppear {
            query = controller.searchedQuery
            if query.isEmpty { focused = true }
        }
    }
}
