import LectoraCore
import SwiftUI

/// «Borrados recientemente» (B2, 7 dic 2026), como en Fotos: los libros que borraste en los últimos
/// 30 días, en cualquier aparato. Tocas uno y eliges: recuperarlo (vuelve en todos tus aparatos) o
/// borrarlo para siempre. Se abre desde Ajustes › Tu Gabinete.
struct RecentlyDeletedScreen: View {
    @EnvironmentObject private var model: AppModel
    @State private var chosen: RecentlyDeleted.Entry?
    @State private var failure: String?

    var body: some View {
        let entries = model.library.recentlyDeleted
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HelpText(text: "Los libros que borras se quedan aquí \(RecentlyDeleted.keepDays.counted("día", "días")), en todos tus aparatos. Toca uno para recuperarlo o borrarlo para siempre.")
                if entries.isEmpty {
                    // vacío-sin-paso: aquí solo llega lo que borras; no hay nada que hacer para llenarlo.
                    EmptyState(title: "No hay libros borrados", message: "Lo que borres se queda aquí \(RecentlyDeleted.keepDays.counted("día", "días")) por si lo quieres de vuelta.")
                } else {
                    CountLine(text: entries.count.counted("libro", "libros"))
                    LazyVStack(spacing: 0) {
                        ForEach(entries) { entry in
                            Button { chosen = entry } label: {
                                BookRow(book: ShelfBook(book: entry.book, library: model.library, facts: .unknown),
                                        detail: RecentlyDeletedCopy.daysLeft(RecentlyDeleted.daysLeft(trashedAt: entry.trashedAt)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, Theme.Space.l)
                }
            }
            .screenContent()
        }
        .pushedScreen(RecentlyDeletedCopy.title)
        .question("¿Qué hago con «\(chosen?.book.title.isolated ?? "")»?", item: $chosen) { entry in
            Button("Recuperar el libro") { act { try model.library.restore(entry.id) } }
            Button("Borrar para siempre", role: .destructive) { act { try model.library.deleteForGood(entry.id) } }
            Button("Dejarlo aquí", role: .cancel) {}
        } message: { _ in
            Text("Si lo recupero, vuelve a tu biblioteca en todos tus aparatos. Si lo borro para siempre, ya no lo podrás recuperar.")
        }
        .errorAlert("No pude hacer eso con el libro", message: $failure, back: "Volver a \(RecentlyDeletedCopy.title)")
    }

    private func act(_ work: () throws -> Void) {
        do { try work() } catch { failure = error.localizedDescription }
    }
}
