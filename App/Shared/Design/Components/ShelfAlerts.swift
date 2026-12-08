import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

// MARK: - Estantes (CB-1): guardar, renombrar y borrar, iguales en el iPhone y la Mac

/// «Guardar como estante»: pide el nombre, con uno propuesto a partir de la búsqueda.
/// El campo empieza vacío y propone el nombre como pista (UX-7, 27 nov 2026): con el nombre
/// ya escrito, lo que tecleabas se pegaba a la búsqueda («CorCortázar»). Vacío, se guarda
/// con lo propuesto.
struct SaveShelfAlert: ViewModifier {
    @Binding var query: String?
    let save: (SavedShelf) -> Void
    @State private var name = ""

    func body(content: Content) -> some View {
        let suggested = SavedShelf.suggestedName(for: query ?? "")
        content
            .pageAlert("Guardar como estante", isPresented: Binding(
                get: { query != nil }, set: { if !$0 { query = nil } }
            )) {
                TextField(suggested, text: $name)
                Button("Guardar estante") {
                    let clean = name.trimmingCharacters(in: .whitespaces)
                    if let query, !(clean.isEmpty ? suggested : clean).isEmpty {
                        save(SavedShelf(name: clean.isEmpty ? suggested : clean, query: query))
                    }
                    query = nil
                }
                Button("Dejar sin guardar", role: .cancel) { query = nil }
            } message: {
                // Corto: en un iPhone chico, con la búsqueda entera y el nombre, no cabía.
                Text("Se llena solo con esta búsqueda. Vacío, lo llamo «\(suggested.isolated)».")
            }
            .onChange(of: query) { _, _ in name = "" }
    }
}

/// «Estante nuevo»: solo el nombre; el libro desde donde lo creas entra a mano (CO1).
struct NewShelfAlert: ViewModifier {
    @Binding var isPresented: Bool
    let save: (String) -> Void
    @State private var name = ""

    func body(content: Content) -> some View {
        content
            .pageAlert("Ponle nombre al estante", isPresented: $isPresented) {
                TextField("Para el viaje", text: $name)
                Button("Crear estante") {
                    let clean = name.trimmingCharacters(in: .whitespaces)
                    if !clean.isEmpty { save(clean) }
                    name = ""
                }
                Button("Dejar sin crear", role: .cancel) { name = "" }
            } message: {
                Text("Lo que elegiste va adentro; luego agregas más desde el estante, en Editar.")
            }
    }
}

/// «Renombrar estante»: el nombre de ahora como pista y el campo vacío, para que lo nuevo
/// no se pegue a lo de antes (UX-7). Vacío, se queda como está.
struct RenameShelfAlert: ViewModifier {
    @Binding var shelf: SavedShelf?
    let save: (SavedShelf) -> Void
    @State private var name = ""

    func body(content: Content) -> some View {
        content
            .pageAlert("Renombrar el estante", isPresented: Binding(
                get: { shelf != nil }, set: { if !$0 { shelf = nil } }
            )) {
                TextField(shelf?.name ?? "", text: $name)
                Button("Guardar nombre") {
                    let clean = name.trimmingCharacters(in: .whitespaces)
                    if var renamed = shelf, !clean.isEmpty {
                        renamed.name = clean
                        save(renamed)
                    }
                    shelf = nil
                }
                Button(SheetWording.leave, role: .cancel) { shelf = nil }
            }
            .onChange(of: shelf) { _, _ in name = "" }
    }
}

/// Borrar un estante se confirma, y dice que los libros se quedan.
struct DeleteShelfConfirmation: ViewModifier {
    @Binding var shelf: SavedShelf?
    let delete: (SavedShelf) -> Void

    func body(content: Content) -> some View {
        content
            .question("¿Borrar el estante «\((shelf?.name ?? "").isolated)»?", isPresented: Binding(
                get: { shelf != nil }, set: { if !$0 { shelf = nil } }
            )) {
                Button("Borrar el estante", role: .destructive) {
                    if let shelf { delete(shelf) }
                    shelf = nil
                }
                Button("Conservar el estante", role: .cancel) { shelf = nil }
            } message: {
                Text("Tus libros se quedan donde están; solo se va el estante.")
            }
    }
}

extension View {
    func saveShelfAlert(query: Binding<String?>, save: @escaping (SavedShelf) -> Void) -> some View {
        modifier(SaveShelfAlert(query: query, save: save))
    }

    func newShelfAlert(_ isPresented: Binding<Bool>, save: @escaping (String) -> Void) -> some View {
        modifier(NewShelfAlert(isPresented: isPresented, save: save))
    }

    func renameShelfAlert(_ shelf: Binding<SavedShelf?>, save: @escaping (SavedShelf) -> Void) -> some View {
        modifier(RenameShelfAlert(shelf: shelf, save: save))
    }

    func deleteShelfConfirmation(_ shelf: Binding<SavedShelf?>, delete: @escaping (SavedShelf) -> Void) -> some View {
        modifier(DeleteShelfConfirmation(shelf: shelf, delete: delete))
    }
}
