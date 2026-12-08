import SwiftUI
import LectoraCore

/// TG1 · «Dónde se guarda tu Gabinete», una pantalla adentro de Ajustes: tres opciones dichas en lo
/// que cambia para ti (la misma en tu Mac y tu iPhone, solo aquí, otra carpeta), con la marca en la
/// de hoy. Antes eran dos botones sueltos («Mover a otra carpeta o a iCloud Drive», «Volver a la
/// carpeta de este dispositivo») que no se entendían (3 dic 2026).
struct CabinetLocationScreen: View {
    @EnvironmentObject private var model: AppModel
    @State private var choosingFolder = false
    @State private var chosenFolder: URL?
    @State private var confirmingLocal = false
    @State private var errorMessage: String?

    enum Where { case iCloud, device, folder }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                if model.library.moving {
                    LoadingLine(text: "Moviendo tu Gabinete…")
                        .frame(minHeight: Theme.Size.row)
                }
                Button { run { try await model.library.useAppCloud() } } label: {
                    OptionRow(systemImage: "icloud", title: "En iCloud (recomendado)",
                              detail: "La misma biblioteca en tu Mac y tu iPhone. Lo que añades o subrayas en uno aparece en el otro.",
                              selected: current == .iCloud)
                }
                .disabled(current == .iCloud || blocked)
                Button { confirmingLocal = true } label: {
                    OptionRow(systemImage: DeviceKind.current == .mac ? "laptopcomputer" : "iphone",
                              title: "Solo en \(DeviceKind.current.thisOne)",
                              detail: "No se ve en tus otros aparatos. Tus libros de iCloud se quedan allá, sin tocar.",
                              selected: current == .device)
                }
                .disabled(current == .device || blocked)
                Button { choosingFolder = true } label: {
                    OptionRow(systemImage: "folder", title: "Otra carpeta…",
                              detail: "Una que tú eliges, por ejemplo en Dropbox. Copio tus libros y notas y compruebo la copia antes de quitar la de antes.",
                              selected: current == .folder)
                }
                .disabled(blocked)
                if let reason = model.cabinetChangeBlocked ?? model.library.busyReason, !model.library.moving {
                    ReasonLine(reason)
                        .padding(.vertical, Theme.Space.s)
                }
                // Lo que antes se escondía tras «Más» en Ajustes (AM2).
                Text("Dentro hay dos carpetas: Biblioteca, con la misma forma que una de Calibre (puedes abrirla en Calibre), y Notas, en texto que abre también Obsidian.")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryInk)
                    .padding(.top, Theme.Space.l)
            }
            .buttonStyle(.plain)
            .screenContent()
        }
        .pushedScreen("Dónde se guarda")
        .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { result in
            switch result {
            case .success(let url): chosenFolder = url
            case .failure(let error): errorMessage = error.localizedDescription
            }
        }
        .question(folderTitle, item: $chosenFolder) { folder in
            if CabinetLocation.hasLibrary(in: folder) {
                Button("Abrir la biblioteca que ya está ahí") { run { try model.library.use(cabinet: folder) } }
            } else {
                Button("Mover mi Gabinete ahí") { run { try await model.library.move(toCabinet: folder) } }
            }
            Button("Dejar el Gabinete donde está", role: .cancel) {}
        } message: { folder in
            Text(CabinetLocation.hasLibrary(in: folder)
                 ? "Uso esa biblioteca (por ejemplo, la de tu Mac). La de ahora se queda donde está."
                 : "Copio tus libros y notas, compruebo la copia y luego borro la de ahora.")
        }
        .question("¿Guardar tu Gabinete solo en \(DeviceKind.current.thisOne)?", isPresented: $confirmingLocal) {
            Button("Usar solo \(DeviceKind.current.thisOne)") { run { try model.library.useLocalCabinet() } }
            Button("Dejarlo como está", role: .cancel) {}
        } message: {
            Text("Abro la carpeta de \(DeviceKind.current.thisOne). Lo que está en iCloud no lo borro y puedes volver cuando quieras.")
        }
        .errorAlert("No pude cambiar dónde se guarda", message: $errorMessage, back: StayWords.back(to: "Ajustes"))
    }

    private var blocked: Bool { model.library.moving || model.library.busyReason != nil || model.cabinetChangeBlocked != nil }

    private var current: Where {
        if model.library.isLocal { return .device }
        return CabinetLocation.isAppCloud(model.library.cabinet) ? .iCloud : .folder
    }

    private var folderTitle: String {
        guard let folder = chosenFolder else { return "" }
        return CabinetLocation.hasLibrary(in: folder) ? "Ya hay un Gabinete aquí" : "¿Mover tu Gabinete a «\(folder.lastPathComponent.isolated)»?"
    }

    private func run(_ action: @escaping () async throws -> Void) {
        Task {
            do { try await action() } catch { errorMessage = error.localizedDescription }
        }
    }
}
