import LectoraCore
import SwiftUI

/// La entrada de la app. Con las pruebas de la app (`GabineteAppTests`, P3) arranca una app vacía:
/// así correr las pruebas nunca abre ni toca tu Gabinete de verdad; cada prueba arma el suyo en una
/// carpeta temporal.
@main
enum GabineteMain {
    static func main() {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            TestHostApp.main()
        } else {
            LectoraApp.main()
        }
    }
}

/// Lo que se ve mientras corren las pruebas: nada.
private struct TestHostApp: App {
    var body: some Scene {
        WindowGroup { EmptyView() }
    }
}

struct LectoraApp: App {
    /// Uno para toda la app: la ventana de la biblioteca, las de los libros y Ajustes en la Mac.
    @StateObject private var model = AppModel()

    init() {
        LibraryStore.coordinateLineFiles()
        #if os(iOS)
        // Títulos grandes (Ajustes, formularios) iguales a `Font.screenTitle`: New York
        // medium. Antes eran 34 en negrita y se veían distintos al resto de las pantallas.
        UINavigationBar.appearance().largeTitleTextAttributes = [.font: UIFont.screenTitle]
        #endif
    }

    var body: some Scene {
        WindowGroup("Gabinete", id: "biblioteca") {
            RootView(model: model)
                .tint(Theme.accent)
                #if os(macOS) && DEBUG
                .task { await CalibreBatch.runIfAsked(model) }
                #endif
        }
        #if os(macOS)
        .defaultSize(width: Theme.Mac.defaultWindow.width, height: Theme.Mac.defaultWindow.height)
        .windowResizability(.contentMinSize)
        .commands {
            // Archivo › Añadir libros… en lugar de «Nueva ventana».
            CommandGroup(replacing: .newItem) {
                Button("\(LibraryAction.addBooks.title)…") { model.addBooks() }
                    .keyboardShortcut("o")
                    // Mientras bajo tu biblioteca de iCloud, no (auditoría 5).
                    .disabled(model.addBooksBlocked != nil)
                Button("\(SearchWording.online)…") { model.findBooks() }
                    .keyboardShortcut("o", modifiers: [.command, .shift])
                    .disabled(model.addBooksBlocked != nil)
            }
        }
        #endif

        #if os(macOS)
        // En la Mac, cada libro en su ventana: lees con la biblioteca al lado.
        WindowGroup("Libro", id: MacReaderWindow.id, for: OpenBook.self) { $book in
            if let book {
                MacReaderWindow(book: book)
                    .environmentObject(model)
                    .tint(Theme.accent)
            }
        }
        .defaultSize(width: Theme.Size.macReader.width, height: Theme.Size.macReader.height)

        // Traer de Calibre, en su ventana: en Ajustes no cabía el selector de carpetas.
        Window("Traer de Calibre", id: CalibreMigrationScreen.windowID) {
            CalibreWindow()
                .environmentObject(model)
                .macWindowPaper()
                .tint(Theme.accent)
                // El selector de carpetas sale como hoja de esta ventana: más angosta, «Abrir» quedaba fuera.
                .frame(minWidth: Theme.Mac.importWindow.width, minHeight: Theme.Mac.importWindow.height)
        }
        .defaultSize(width: Theme.Mac.importWindow.width, height: Theme.Mac.importWindow.height)

        // Gabinete › Ajustes… (⌘,), como toda app de Mac.
        Settings {
            SettingsScreen()
                .environmentObject(model)
                // El ancho es fijo; el alto, el de cada pestaña (MX-B).
                .frame(width: Theme.Mac.settings)
                .macWindowPaper()
                .tint(Theme.accent)
        }
        #endif
    }
}

#if os(macOS)
/// «Ver mi biblioteca» y la ✕ cierran esta ventana: `dismiss` no cierra una ventana propia y se
/// quedaba encima de la biblioteca (lote 2 de Calibre).
private struct CalibreWindow: View {
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        CalibreMigrationScreen(finishTitle: "Ver mi biblioteca")
            .environment(\.closePanel, CloseButton.Action { dismissWindow(id: CalibreMigrationScreen.windowID) })
    }
}
#endif

#if os(macOS) && DEBUG
/// Migrar Calibre por lotes sin tocar la pantalla (scripts/calibre-lotes): con
/// `-calibre.autoimport <carpeta>` trae ese lote con el mismo motor que «Traer de Calibre»,
/// deja `informe.txt` en la carpeta y cierra la app. Solo en Debug.
enum CalibreBatch {
    @MainActor static func runIfAsked(_ model: AppModel) async {
        let trash = UserDefaults.standard.string(forKey: "library.trash")
        guard let path = UserDefaults.standard.string(forKey: "calibre.autoimport") else { return }
        let folder = URL(fileURLWithPath: path)
        var lines: [String] = []
        // Espero a que la lista de iCloud esté lista: así los repetidos se reconocen.
        let deadline = ContinuousClock.now + .seconds(120)
        try? await Task.sleep(for: CloudFiles.settle)
        while model.library.waitingForCloud, ContinuousClock.now < deadline { try? await Task.sleep(for: CloudFiles.settle) }
        // Con la lista de iCloud a medias, los repetidos se duplicarían: mejor no traer nada (lote 10).
        if model.library.waitingForCloud || model.library.books.isEmpty {
            lines = ["error biblioteca_no_lista"]
        } else { do {
            // `-library.trash "Autor/Título (id)"`: antes de traer, quita ese libro (el Dune de prueba que
            // tapaba al tuyo, DU-1, 7 dic 2026).
            if let trash { lines.append("borrado \(try model.library.trashForMaintenance(folderPath: trash) ?? "no_encontrado")") }
            let entries = try await Task.detached { try CalibreLibrary.read(libraryAt: folder) }.value
            let plan = CalibreMigrationPlan(entries: entries, existing: model.library.books)
            let report = await model.library.migrateFromCalibre(folder, plan: plan, annotations: model.annotations)
            lines += ["traidos \(report.imported)", "ya_estaban \(report.alreadyHere)", "subrayados \(report.annotations)",
                     "total \(model.library.books.count)"]
                + report.withoutFiles.map { "sin_archivo \($0)" }
                + report.failed.map { "fallo \($0.title): \($0.reason)" }
        } catch {
            lines = ["error \(error.localizedDescription)"]
        } }
        // El informe va en la carpeta del lote, fuera de tu Gabinete.
        FileManager.default.createFile(atPath: folder.appendingPathComponent("informe.txt").path,
                                       contents: Data(lines.joined(separator: "\n").utf8))
        NSApplication.shared.terminate(nil)
        // Una hoja abierta (la bienvenida) puede frenar el cierre: el lote ya quedó guardado.
        try? await Task.sleep(for: CloudFiles.settle)
        exit(0)
    }
}
#endif
