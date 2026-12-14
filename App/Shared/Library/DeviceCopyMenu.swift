import LectoraCore
import SwiftUI

/// AL1: al dejar el dedo sobre un libro de iCloud, bajarlo a este aparato o quitarlo de aquí.
/// Quitarlo libera espacio: el libro sigue en tu biblioteca y en tus otros aparatos.
struct DeviceCopyMenu: ViewModifier {
    let book: ShelfBook
    /// La biblioteca, sin observar al modelo: cada portada que lo observaba se volvía a dibujar con
    /// cualquier aviso de la app (revisión de rendimiento, 7 dic 2026).
    private var library: LibraryStore { .shared }

    private var here: String { DeviceKind.current.thisOne }

    func body(content: Content) -> some View {
        content.contextMenu {
            // MT-A (14 dic 2026): dejarlo picado y marcarlo leído, siempre hasta arriba del menú.
            if let id = book.bookID {
                Button { markFinished(id, !book.isFinished) } label: {
                    Label(book.isFinished ? "Marcar como no terminado" : "Marcar como terminado",
                          systemImage: book.isFinished ? "arrow.uturn.backward.circle" : "checkmark.circle")
                }
            }
            if let file = book.file, book.inCloud {
                if book.inCloudOnly {
                    Button {
                        DownloadCenter.shared.download(file)
                    } label: {
                        Label("Bajar a \(here)" + (book.cloudSize.map { " · \(CloudFiles.sizeText($0))" } ?? ""),
                              systemImage: "icloud.and.arrow.down")
                    }
                } else {
                    Button {
                        do {
                            try CloudFiles.removeFromDevice(file)
                            NotificationCenter.default.post(name: DownloadCenter.changed, object: nil)
                        } catch {
                            library.explain("No pude quitarlo de \(here)", error.localizedDescription)
                        }
                    } label: {
                        Label("Quitar de \(here)", systemImage: "icloud.and.arrow.up")
                    }
                }
            }
        }
    }

    /// Terminado viaja a Hardcover como «Leído» en la siguiente sincronización.
    private func markFinished(_ id: UUID, _ finished: Bool) {
        guard var current = library.book(id: id) else { return }
        current.readingStatus = finished ? .finished : (book.progress > 0 && book.progress < 1 ? .reading : .toRead)
        do { _ = try library.update(current) } catch {
            library.explain("No pude marcarlo", error.localizedDescription)
        }
    }
}

extension View {
    func deviceCopyMenu(_ book: ShelfBook) -> some View { modifier(DeviceCopyMenu(book: book)) }
}
