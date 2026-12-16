import LectoraCore
import SwiftUI

/// Nota a abrir: una que ya existe (`fileName`) o una nueva con un borrador.
struct NoteRef: Hashable {
    var fileName: String?
    var draft = ""
    /// Abre una nota que ya existe directo en el editor («Escribir sobre ella»).
    var writes = false
    /// Cada «Nota nueva» es una pantalla distinta.
    var token = UUID()

    static func new(draft: String = "") -> NoteRef { NoteRef(fileName: nil, draft: draft) }
}

extension NoteRef: Identifiable {
    var id: UUID { token }
}

/// Una nota: se lee con sus enlaces y se escribe en Markdown con «Editar».
/// Al escribir `[[` sugiere libros de tu biblioteca. Se guarda al tocar «Listo»
/// y al salir.
struct NoteScreen: View {
    let ref: NoteRef
    @EnvironmentObject private var model: AppModel
    @ObservedObject private var notes = NotesStore.shared
    /// Empujada, regresa; abierta como hoja o panel (la nota de una sesión), se cierra.
    private let dismiss = SheetDismiss()
    /// Lo que se ve y se escribe: sin los comentarios de la nota (`hidden`).
    @State private var text = ""
    /// Los comentarios (`<!-- … -->`, como la marca de su sesión): no se ven ni se pueden borrar
    /// sin querer; se vuelven a poner al guardar (auditoría 3).
    @State private var hidden: [String] = []
    @State private var fileName: String?
    @State private var editing = false
    @State private var original: String?
    /// Empezar a escribir en la nota que abrió sola la página derecha la vuelve tuya: al doblar ya no se quita (C2).
    @Environment(\.foldKeep) private var foldKeep
    @Environment(\.foldDepth) private var depth
    @State private var loaded = false
    @State private var linkedBook: ShelfBook?
    @State private var errorMessage: String?
    @State private var confirmingDelete = false
    @FocusState private var focused: Bool

    private var note: Note? { fileName.flatMap(notes.note(fileName:)) }

    /// Libros para el `[[` que se está escribiendo.
    private var suggestions: [ShelfBook] {
        guard editing, let query = NoteMarkdown.openLinkQuery(in: text) else { return [] }
        let term = query.trimmingCharacters(in: .whitespaces)
        let books = term.isEmpty ? Array(model.shelf.prefix(Theme.Lists.linkShelf)) : model.shelf.filter {
            $0.title.localizedStandardContains(term) || $0.author.localizedStandardContains(term)
        }
        return Array(books.prefix(Theme.Lists.linkSuggestions))
    }

    var body: some View {
        content
            // Mientras escribes hay una sola salida y dice que guarda: con «‹» y «Terminar la nota» a la
            // vez no se sabía cuál guardaba (ronda 4, A13). Antes de la receta: después le ganaba a la de
            // `FoldBack` y la nota que llega sola a su página traía el «‹» del sistema (ronda 7, B16).
            .navigationBarBackButtonHidden(editing)
            .pushedScreen(name: note?.title)
            .environment(\.hidesBack, editing)
            .toolbar {
                ScreenAction(typing: editing) {
                    if editing {
                        BarButton("Guardar la nota") { finishEditing() }
                            .strongWeight()
                    } else {
                        BarMenu(title: "Editar") {
                            Button { startEditing() } label: { Label("Escribir", systemImage: "pencil") }
                            if fileName != nil {
                                Button(role: .destructive) { confirmingDelete = true } label: {
                                    Label("Borrar nota", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !suggestions.isEmpty { suggestionList }
            }
            .environment(\.openURL, OpenURLAction(handler: open))
            .navigationDestination(item: $linkedBook) { BookDetailScreen(book: $0).environment(\.foldDepth, depth + 1) }
            .question("¿Borrar «\((note?.title ?? "esta nota").isolated)»?", isPresented: $confirmingDelete) {
                Button("Borrar la nota", role: .destructive) { deleteNote() }
                Button("Conservar la nota", role: .cancel) {}
            } message: {
                Text("Muevo el archivo a Recuperación dentro de Notas. Puedes devolverlo a Notas desde esa carpeta.")
            }
            .errorAlert("No pude guardar la nota", message: $errorMessage, back: "Seguir editando")
            .errorAlert("Guardé una copia", message: $notes.conflictCopy, back: "Volver a la nota")
            .onAppear(perform: load)
            .onDisappear { if editing { save() } }
            .onChange(of: text) { _, _ in remember() }
            .onChange(of: editing) { _, now in
                remember()
                if now { foldKeep?.adopt() }
            }
    }

    @ViewBuilder
    private var content: some View {
        if editing {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                location
                // Lo que sube al escribir se pierde bajo una línea, no a media letra bajo la fecha
                // (ronda 4, A12).
                Hairline()
                TextEditor(text: $text)
                    .font(.prose)
                    .lineSpacing(Theme.Space.xs)
                    .scrollContentBackground(.hidden)
                    .focused($focused)
                    .foregroundStyle(Theme.ink)
                    // Lo escrito en la orilla de «Hoy»: el editor dejaba 5 pt de más (ronda 6, A28).
                    .padding(.horizontal, -Theme.Size.editorInset)
                    // Lo que sube al escribir se desvanece arriba, no queda a medio renglón (ronda 8, A1).
                    .fadesUnderTop()
            }
            .gutter()
            // Lo escrito, en el renglón cómodo también acostado (ronda 7, A16).
            .readingColumn(prose: true)
            .padding(.top, Theme.Space.l)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.l) {
                    location
                    NoteBody(text: text) { model.shelfBook(titled: $0) != nil }
                }
                .screenContent(prose: true)
            }
            .onTapGesture(count: 2) { startEditing() }
            .accessibilityAction(named: "Editar la nota") { startEditing() }
        }
    }

    /// Cuándo la escribiste («Hoy»), no su archivo: «Notas/El silencio en Rulfo.md» es cosa del
    /// disco, no de quien lee la nota.
    private var location: some View {
        Text(fileName == nil ? "Nota nueva · la guardo en tu carpeta de notas"
             : NoteRow.day(note?.modifiedAt ?? Date()))
            .font(.footnote)
            .foregroundStyle(Theme.tertiaryInk)
            .lineLimit(1)
    }

    private var suggestionList: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Enlazar un libro de tu biblioteca")
                .font(.caption)
                .foregroundStyle(Theme.tertiaryInk)
                .padding(.top, Theme.Space.s)
            ForEach(suggestions) { book in
                Button {
                    text = NoteMarkdown.completingLink(in: text, with: book.title)
                } label: {
                    BookRow(book: book, detail: book.author)
                }
                .buttonStyle(.plain)
            }
        }
        .gutter()
        .background(Theme.paper)
        .overlay(alignment: .top) { Hairline() }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        // La misma nota abierta en una pantalla que se rehízo (al doblar el Duo): sigue donde iba.
        if let kept = notes.openNote(ref.token) {
            fileName = kept.fileName
            text = kept.text
            hidden = kept.hidden
            original = kept.original
            if kept.editing { startEditing() }
            return
        }
        if let name = ref.fileName, let existing = notes.note(fileName: name) {
            fileName = name
            original = existing.text
            (text, hidden) = NoteMarkdown.editable(existing.text)
            if ref.writes { startEditing() }
        } else {
            (text, hidden) = NoteMarkdown.editable(ref.draft.isEmpty ? "# " : ref.draft)
            startEditing()
        }
    }

    private func startEditing() {
        editing = true
        focused = true
    }

    private func finishEditing() {
        if let original, NoteMarkdown.isBlank(text) {
            (text, hidden) = NoteMarkdown.editable(original)
            errorMessage = "Recuperé el texto anterior. Si quieres eliminar la nota, usa Borrar nota en Editar."
            return
        }
        guard save() else { return }
        focused = false
        if fileName == nil {
            notes.closeNote(ref.token)
            dismiss()
        } else {
            editing = false
        }
    }

    @discardableResult
    private func save() -> Bool {
        do {
            // Vacía se borra, también la de una sesión: la marca no vuelve a una nota sin nada (auditoría 4).
            // El archivo es el de esta nota abierta aunque otra pantalla de ella ya la haya guardado:
            // así una nota nueva nunca queda en dos archivos.
            let current = notes.openNote(ref.token)?.fileName ?? fileName
            let saved = try notes.save(text: NoteMarkdown.savedText(text, restoring: hidden), fileName: current, original: original)
            fileName = saved?.fileName
            original = saved?.text
            remember(file: fileName)
            return true
        } catch {
            remember()
            errorMessage = error.localizedDescription
            return false
        }
    }

    /// Lo que llevas, fuera de la pantalla (`NotesStore.openNote`). Sin `file`, el archivo que ya
    /// tenga esta nota abierta (otra pantalla de ella pudo guardarla antes).
    private func remember(file: String?? = nil) {
        guard loaded else { return }
        let name = file ?? (notes.openNote(ref.token)?.fileName ?? fileName)
        notes.keepOpen(.init(fileName: name, text: text, hidden: hidden, editing: editing, original: original), for: ref.token)
        // La pila la olvida cuando se vacía (C16).
        let token = ref.token, notes = notes
        foldKeep?.forgetOnReset(token) { notes.closeNote(token) }
    }

    private func deleteNote() {
        guard let fileName else { return }
        do {
            try notes.delete(fileName: fileName, original: original)
            notes.closeNote(ref.token)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// `[[Libro]]` abre su ficha; «ir al pasaje», el libro en ese subrayado.
    private func open(_ url: URL) -> OpenURLAction.Result {
        switch NoteMarkdown.target(of: url) {
        case .book(let title):
            linkedBook = model.shelfBook(titled: title)
            return .handled
        case .passage(let id):
            model.openPassage(annotationID: id)
            return .handled
        case nil:
            return .systemAction
        }
    }
}
