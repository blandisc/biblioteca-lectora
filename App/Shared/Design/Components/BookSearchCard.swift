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
                            onClear: { controller.clearSearch() }, compact: stepping)
                // Sin teclado, anterior y siguiente a un toque: el libro salta y la lista marca cuál ves.
                if stepping { stepper }
                // Cerrar a la vista, no solo deslizando: la misma ✕ que las demás herramientas del libro.
                CloseButton(label: "Volver al libro", style: .plain, action: close)
            }
                .padding(.horizontal, Theme.Space.xl)
                .padding(.top, Theme.Space.s)
        }
        .frame(height: focused ? typingHeight : height)
        .animation(Theme.Motion.standard, value: focused)
        .onChange(of: focused) { _, now in onTyping(now) }
        .animation(Theme.Motion.standard, value: controller.searchResults.isEmpty)
        .onAppear {
            query = controller.searchedQuery
            if query.isEmpty { focused = true }
        }
    }

    /// Sin resultado elegido, el primero que sigue a donde vas (el de «Aquí vas»): las flechas parten de ahí, no del
    /// principio del libro.
    /// Sin teclado y con resultados: el campo queda en su lupa y la fila es del contador.
    private var stepping: Bool { !focused && !controller.searchResults.isEmpty }

    private var ahead: Int {
        let results = controller.searchResults
        guard let here = controller.location?.fraction else { return 0 }
        return SearchHere.markBefore(pages: results.map(\.page), fractions: results.map(\.fraction),
                                     here: here, page: controller.location?.page) ?? results.count
    }

    /// «‹ 3 de 12 ›»; sin resultado elegido, «68 en total» (un «68» solo no decía qué contaba) y las flechas van al de antes o al de después de donde vas.
    private var stepper: some View {
        let count = controller.searchResults.count
        let index = controller.searchIndex
        let back = index.map { $0 - 1 } ?? ahead - 1
        let forward = index.map { $0 + 1 } ?? ahead
        return HStack(spacing: 0) {
            StepArrow(symbol: "chevron.left", label: "Resultado anterior", enabled: back >= 0) { controller.goToResult(back) }
            // Con la letra grande no se corta («27 en tot…»): si no cabe en un renglón, va en dos.
            ViewThatFits(in: .horizontal) {
                counter(index: index, count: count).lineLimit(1)
                counter(index: index, count: count).lineLimit(Theme.Size.labelLines).multilineTextAlignment(.center)
            }
            // VoiceOver lo dice igual que se ve, con lo que cuenta.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(index.map { "Resultado \($0 + 1) de \(count)" } ?? "\(count.counted("resultado", "resultados")) en total")
            StepArrow(symbol: "chevron.right", label: "Resultado siguiente", enabled: forward < count) { controller.goToResult(forward) }
        }
        .foregroundStyle(Theme.ink)
        // El contador nunca se corta («4 de…»): cede el campo, que ya dice qué buscas.
        .layoutPriority(1)
        // Ocupa lo que la lupa deja: la fila queda de orilla a orilla, sin hueco a la izquierda.
        .frame(maxWidth: .infinity)
        .transition(.opacity)
    }

    private func counter(index: Int?, count: Int) -> some View {
        Text(index.map { "\($0 + 1) de \(count)" } ?? "\(count) en total")
            .font(.subheadlineMedium).monospacedDigit()
            .foregroundStyle(Theme.secondaryInk)
    }
}
