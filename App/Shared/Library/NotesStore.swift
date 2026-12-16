import Foundation
import LectoraCore

/// Las notas del Gabinete (`Gabinete/Notas/*.md`). Lee la carpeta al arrancar,
/// al volver a la app y al cambiar de Gabinete; escribe cada nota al guardarla.
@MainActor
final class NotesStore: ObservableObject {
    static let shared = NotesStore()

    /// Buscar solo necesita saber si cambió la colección, sin retener todos los textos anteriores.
    private(set) var revision = 0
    @Published private(set) var notes: [Note] = [] {
        didSet { revision &+= 1 }
    }
    private(set) var folder: NoteFolder

    init(folder: URL? = nil) {
        self.folder = NoteFolder(url: folder ?? CabinetLocation.notes(in: LibraryStore.shared.cabinet))
        reload()
    }

    /// Cambió la carpeta del Gabinete (Ajustes › Gabinete).
    func use(cabinet: URL) {
        let url = CabinetLocation.notes(in: cabinet)
        guard url != folder.url else { return }
        folder = NoteFolder(url: url)
        reload()
    }

    func reload() {
        notes = folder.all()
    }

    /// Al volver a la app: pide a iCloud las notas que falten y vuelve a leer.
    func refreshFromCloud() {
        let url = folder.url
        Task.detached(priority: .utility) { [weak self] in
            CloudFiles.requestSmallFiles(in: url, preserveNotes: true)
            try? await Task.sleep(for: CloudFiles.settle)
            await self?.reload(ifStillAt: url)
        }
    }

    private func reload(ifStillAt url: URL) {
        guard folder.url == url else { return }
        reload()
    }

    /// Lo que llevas en cada nota abierta, por pantalla (`NoteRef.token`). Vive aquí y no en la
    /// pantalla: con el Duo abierto la nota va en la página derecha y, al doblarlo, la pantalla se
    /// rehace; con lo suyo en la pantalla, la nota nueva se guardaba dos veces (dos archivos).
    struct OpenNote {
        var fileName: String?
        var text: String
        var hidden: [String]
        var editing: Bool
        var original: String?
    }

    /// No se publica: lo leen las pantallas al aparecer y al guardar, no para pintarse.
    private var open: [UUID: OpenNote] = [:]

    func openNote(_ token: UUID) -> OpenNote? { open[token] }
    func keepOpen(_ note: OpenNote, for token: UUID) { open[token] = note }
    func closeNote(_ token: UUID) { open[token] = nil }

    func note(fileName: String) -> Note? {
        notes.first { $0.fileName == fileName }
    }

    /// Notas que enlazan un libro con `[[Título]]`.
    func notes(linking bookTitle: String) -> [Note] {
        notes.filter { $0.links(bookTitle: bookTitle) }
    }

    enum NoteIssue: LocalizedError {
        case blank, changed
        var errorDescription: String? {
            switch self {
            case .blank: "La nota sigue guardada. Escribe algo o usa Borrar nota para quitarla."
            case .changed: "Esta nota cambió en otra ventana. Vuelve a abrirla antes de borrarla."
            }
        }
    }

    @Published var conflictCopy: String?

    /// Compara dentro de la misma operación que escribe, incluso si Obsidian modificó la nota.
    private func coordinated<T>(_ name: String, _ work: () throws -> T) throws -> T {
        let file = folder.file(for: name)
        var error: NSError?
        var result: Result<T, Error>?
        NSFileCoordinator().coordinate(writingItemAt: file, options: .forMerging, error: &error) { target in
            result = Result {
                guard target.standardizedFileURL == file.standardizedFileURL else { throw NoteIssue.changed }
                return try work()
            }
        }
        if let error { throw error }
        guard let result else { throw NoteIssue.changed }
        return try result.get()
    }

    /// Vaciar el editor nunca borra una nota guardada.
    @discardableResult
    func save(text: String, fileName: String?, original: String? = nil) throws -> Note? {
        if NoteMarkdown.isBlank(text) {
            if fileName != nil { throw NoteIssue.blank }
            return nil
        }
        var previous = fileName
        let saved: Note
        if let name = fileName {
            let baseline = original ?? note(fileName: name)?.text
            saved = try coordinated(name) {
                let file = folder.file(for: name)
                if CloudFile.isPlaceholder(file) {
                    CloudFile.requestDownload(file)
                    throw NoteFolderError.notDownloaded
                }
                let latest = folder.read(file)
                if let latest, latest.text == text { return latest }
                guard let latest, let baseline, latest.text == baseline else {
                    previous = nil
                    let copy = try folder.save(text: text)
                    notes.removeAll { $0.fileName == name }
                    if let latest { notes.append(latest) }
                    conflictCopy = "Conservé tu edición en «\(copy.fileName)». La nota original cambió o se movió."
                    return copy
                }
                return try folder.save(text: text, fileName: name)
            }
        } else {
            saved = try folder.save(text: text)
        }
        var updated = notes.filter { $0.fileName != previous && $0.fileName != saved.fileName }
        updated.insert(saved, at: 0)
        notes = updated
        return saved
    }

    /// Una carpeta por borrado mantiene el nombre original aun con títulos repetidos.
    func delete(fileName: String, original: String? = nil) throws {
        let baseline = original ?? note(fileName: fileName)?.text
        try coordinated(fileName) {
            let file = folder.file(for: fileName)
            guard let baseline, folder.read(file)?.text == baseline else { throw NoteIssue.changed }
            let path = try FolderMove.createFolder("Recuperación/" + UUID().uuidString, in: folder.url)
            let archive = folder.url.appendingPathComponent(path)
            let destination = archive.appendingPathComponent(file.lastPathComponent)
            try FileManager.default.moveItem(at: file, to: destination)
            WriteJournal.shared.note(destination)
            WriteJournal.shared.note(file)
        }
        notes.removeAll { $0.fileName == fileName }
    }

    /// Añade la cita de un subrayado al final de una nota (o crea una nueva con ese título).
    @discardableResult
    func add(_ annotation: Annotation, bookTitle: String, to fileName: String?, newTitle: String? = nil) throws -> Note? {
        let quote = NoteMarkdown.quote(annotation.quote, bookTitle: bookTitle, annotationID: annotation.id)
        var text = fileName.flatMap { note(fileName: $0)?.text } ?? "# \(newTitle ?? bookTitle)\n"
        text = NoteMarkdown.appending(quote, to: text)
        // Con el final de renglón de la nota (auditoría 6): una de Windows no se queda con renglones mezclados.
        if let note = annotation.note, !note.isEmpty { text = NoteMarkdown.appendingParagraph(note, to: text) }
        return try save(text: text, fileName: fileName)
    }
}
