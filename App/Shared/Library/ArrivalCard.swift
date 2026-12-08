import LectoraCore
import SwiftUI

// MARK: - Tarjeta de llegada (AL1 + DA1, 8 dic 2026)

/// Lo que acabas de añadir. Antes, si todo salía bien, Gabinete no decía nada.
struct Arrival: Identifiable, Equatable {
    let id = UUID()
    let books: [UUID]
    /// Lo que no entró o ya estaba, dicho en la misma tarjeta.
    var notes: [String] = []
}

/// Adónde lleva la tarjeta de llegada dentro de la Biblioteca.
enum LibraryRequest: Equatable {
    case book(String)
    case review
}

/// Sube como `BottomCard`: la portada, qué encontré y qué no, y un botón fuerte según haga falta
/// (DA1): con sus datos, «Leer ahora»; sin ellos, «Revisar» y «Después» lo deja en «Por revisar».
/// Se lee del catálogo en vivo: mientras busco en internet dice «Buscando…» y cambia al encontrar.
struct ArrivalCard: View {
    let arrival: Arrival
    @EnvironmentObject private var model: AppModel
    @ObservedObject private var library = LibraryStore.shared
    private let dismiss = SheetDismiss()
    @State private var height: CGFloat = Theme.Size.collapsed

    private var books: [Book] { arrival.books.compactMap { library.book(id: $0) } }
    private func searching(_ book: Book) -> Bool { library.identifying.contains(book.id) }
    /// Encontré algo pero no estoy seguro: espera tu decisión en «Por revisar».
    private func doubtful(_ book: Book) -> Bool { !searching(book) && library.reviews[book.id] != nil }
    /// Le faltan datos: sin autor, o con dudas en «Por revisar».
    private func missing(_ book: Book) -> Bool {
        !searching(book) && (book.authors.isEmpty || doubtful(book))
    }
    private var lacking: [Book] { books.filter(missing) }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            if books.count == 1, let book = books.first {
                single(book)
            } else {
                many
            }
            if !arrival.notes.isEmpty {
                Text(arrival.notes.joined(separator: " "))
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            buttons
        }
        .padding(.horizontal, Theme.Space.gutter)
        .padding(.top, Theme.Space.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .measuresSheet($height)
        .frame(maxHeight: .infinity, alignment: .top)
        #if os(iOS)
        .presentationDetents(detents)
        .presentationCornerRadius(Theme.Radius.panel)
        #else
        .frame(width: Theme.Mac.sheet.width)
        #endif
        .presentationDragIndicator(.hidden)
        .presentationBackground(Theme.paper)
        .animation(Theme.Motion.standard, value: lacking.map(\.id))
        // Lo borraste mientras la tarjeta estaba abierta: no hay nada que enseñar.
        .onChange(of: books.isEmpty) { _, empty in if empty { dismiss() } }
    }

    #if os(iOS)
    private var detents: Set<PresentationDetent> {
        height > Theme.Size.collapsed ? [.height(height)] : [.medium]
    }
    #endif

    private func single(_ book: Book) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            HStack(alignment: .top, spacing: Theme.Space.l) {
                cover(book).frame(width: Theme.Size.coverArrival)
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Text("Ya está en tu biblioteca")
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondaryInk)
                    Text(book.title.isEmpty ? MetadataCleaner.untitled : book.title)
                        .font(.bookTitleShort)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(Theme.Size.labelLines)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            VStack(spacing: Theme.Space.s) {
                fact("Autor", value: searching(book) ? nil : book.authors.isEmpty ? nil : book.authors.joined(separator: ", "),
                     searching: searching(book))
                fact("Portada", value: library.coverURL(for: book) != nil ? "Encontrada" : nil, missingText: "No la encontré",
                     searching: searching(book))
                // Lo que se ve completo pero dudo (otra edición posible): por eso pido revisar.
                if doubtful(book) {
                    fact("Edición", value: nil, missingText: "Hay más de una, elige", searching: false)
                }
            }
            .padding(Theme.Space.l)
            .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.inset))
        }
    }

    private var many: some View {
        HStack(alignment: .top, spacing: Theme.Space.l) {
            ZStack(alignment: .topLeading) {
                ForEach(Array(books.prefix(Theme.Lists.arrivalStack).enumerated().reversed()), id: \.element.id) { index, book in
                    cover(book).frame(width: Theme.Size.coverArrival)
                        // Detrás, solo asoma el canto a la derecha: hacia abajo chocaban con los botones.
                        .offset(x: CGFloat(index) * Theme.Space.stackPeek)
                }
            }
            .padding(.trailing, CGFloat(min(books.count, Theme.Lists.arrivalStack) - 1) * Theme.Space.stackPeek)
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text("Ya están en tu biblioteca")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryInk)
                Text(books.count.counted("libro nuevo", "libros nuevos"))
                    .font(.bookTitleShort)
                    .foregroundStyle(Theme.ink)
                Text(manySummary)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var manySummary: String {
        if books.contains(where: searching) { return "Buscando sus datos…" }
        if lacking.isEmpty { return "Todos con sus datos." }
        let ready = books.count - lacking.count
        return ready == 0 ? "Todos por revisar." : "\(ready) con sus datos · \(lacking.count) por revisar"
    }

    private func cover(_ book: Book) -> some View {
        CoverView(title: book.title, author: book.authors.first ?? "", style: .generated(for: book.title),
                  image: library.coverURL(for: book))
            .accessibilityHidden(true)
    }

    private func fact(_ name: String, value: String?, missingText: String = "No lo encontré", searching: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.l) {
            Text(name)
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryInk)
                .frame(width: Theme.Size.factLabel, alignment: .leading)
            Text(searching ? "Buscando…" : value ?? missingText)
                .font(.subheadlineMedium)
                .foregroundStyle(value != nil ? Theme.ink : Theme.secondaryInk)
                .lineLimit(Theme.Size.labelLines)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var buttons: some View {
        if lacking.isEmpty {
            // Con todo en orden lo fuerte es leer; cerrar es no hacer nada, así que va callado.
            VStack(spacing: Theme.Space.s) {
                if books.count == 1, let book = books.first {
                    ButtonPair {
                        SecondaryButton(title: "Ver ficha") { go(.book(book.id.uuidString)) }
                        PrimaryButton(title: "Leer ahora", fillsWidth: true) {
                            dismiss()
                            if let shelf = model.shelfBook(id: book.id.uuidString) { _ = model.open(shelf) }
                        }
                    }
                }
                QuietButton(title: "Cerrar aviso") { dismiss() }
                    .frame(maxWidth: .infinity)
            }
        } else {
            ButtonPair {
                SecondaryButton(title: "Después") { dismiss() }
                PrimaryButton(title: lacking.count == 1 ? "Revisar" : "Revisar \(lacking.count)", fillsWidth: true) {
                    go(lacking.count == 1 && library.reviews[lacking[0].id] == nil ? .book(lacking[0].id.uuidString) : .review)
                }
            }
        }
    }

    private func go(_ request: LibraryRequest) {
        dismiss()
        model.libraryRequest = request
    }
}
