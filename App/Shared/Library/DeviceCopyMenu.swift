import LectoraCore
import SwiftUI

/// AL1: al dejar el dedo sobre un libro de iCloud, bajarlo a este aparato o quitarlo de aquí.
/// Quitarlo libera espacio: el libro sigue en tu biblioteca y en tus otros aparatos.
struct DeviceCopyMenu: ViewModifier {
    let book: ShelfBook
    @EnvironmentObject private var model: AppModel

    private var here: String { DeviceKind.current.thisOne }

    func body(content: Content) -> some View {
        if let file = book.file, CloudFiles.isInCloud(file) {
            content.contextMenu {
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
                            model.library.objectWillChange.send()
                        } catch {
                            model.library.explain("No pude quitarlo de \(here)", error.localizedDescription)
                        }
                    } label: {
                        Label("Quitar de \(here)", systemImage: "icloud.and.arrow.up")
                    }
                }
            }
        } else {
            content
        }
    }
}

extension View {
    func deviceCopyMenu(_ book: ShelfBook) -> some View { modifier(DeviceCopyMenu(book: book)) }
}
