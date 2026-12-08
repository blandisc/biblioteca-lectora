import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

// MARK: - Estantes (CB-1): guardar, renombrar y borrar, iguales en el iPhone y la Mac

/// «Guardar como estante»: pide el nombre, con uno propuesto a partir de la búsqueda.
/// El campo empieza vacío y propone el nombre como pista (UX-7, 27 nov 2026): con el nombre
/// ya escrito, lo que tecleabas se pegaba a la búsqueda («CorCortázar»). Vacío, se guarda
/// con lo propuesto. Tarjeta desde abajo (`BottomCard`, TA1).
struct SaveShelfAlert: ViewModifier {
    @Binding var query: String?
    let save: (SavedShelf) -> Void
    @State private var name = ""

    func body(content: Content) -> some View {
        let suggested = SavedShelf.suggestedName(for: query ?? "")
        content
            .sidePanel(isPresented: Binding(get: { query != nil }, set: { if !$0 { query = nil } }), typing: true) {
                BottomCard(title: "Guardar como estante",
                           message: "Se llena solo con esta búsqueda. Vacío, lo llamo «\(suggested.isolated)».",
                           leave: "Ahora no", confirm: "Guardar",
                           field: { CardField(prompt: suggested, text: $name, onSubmit: commit) },
                           onLeave: { query = nil }, onConfirm: commit)
            }
            .onChange(of: query) { _, _ in name = "" }
    }

    private func commit() {
        let suggested = SavedShelf.suggestedName(for: query ?? "")
        let clean = name.trimmingCharacters(in: .whitespaces)
        if let query, !(clean.isEmpty ? suggested : clean).isEmpty {
            save(SavedShelf(name: clean.isEmpty ? suggested : clean, query: query))
        }
        query = nil
    }
}

/// «Estante nuevo»: solo el nombre; lo que elegiste entra a mano (CO1). Tarjeta desde abajo (TA1).
struct NewShelfAlert: ViewModifier {
    @Binding var isPresented: Bool
    /// Vacío (desde la Biblioteca, CO2) no hay nada elegido que meter: se dice qué sigue.
    var empty = false
    let save: (String) -> Void
    @State private var name = ""

    private var clean: String { name.trimmingCharacters(in: .whitespaces) }

    func body(content: Content) -> some View {
        content
            .sidePanel(isPresented: $isPresented, typing: true) {
                BottomCard(title: "Ponle nombre al estante",
                           message: empty ? "Una colección tuya, como una carpeta. Al crearlo eliges qué libros van adentro."
                                          : "Lo que elegiste va adentro; luego agregas más desde el estante.",
                           leave: "Ahora no", confirm: "Crear", confirmDisabled: clean.isEmpty,
                           field: { CardField(prompt: "Para el viaje", text: $name, onSubmit: commit) },
                           onLeave: { isPresented = false }, onConfirm: commit)
            }
            .onChange(of: isPresented) { _, _ in name = "" }
    }

    private func commit() {
        guard !clean.isEmpty else { return }
        save(clean)
        isPresented = false
    }
}

/// «Renombrar estante»: el nombre de ahora como pista y el campo vacío, para que lo nuevo
/// no se pegue a lo de antes (UX-7). Vacío, se queda como está. Tarjeta desde abajo (TA1).
struct RenameShelfAlert: ViewModifier {
    @Binding var shelf: SavedShelf?
    let save: (SavedShelf) -> Void
    @State private var name = ""

    func body(content: Content) -> some View {
        content
            .sidePanel(isPresented: Binding(get: { shelf != nil }, set: { if !$0 { shelf = nil } }), typing: true) {
                BottomCard(title: "Renombrar el estante",
                           leave: "Dejar así", confirm: "Guardar",
                           confirmDisabled: name.trimmingCharacters(in: .whitespaces).isEmpty,
                           field: { CardField(prompt: shelf?.name ?? "", text: $name, onSubmit: commit) },
                           onLeave: { shelf = nil }, onConfirm: commit)
            }
            .onChange(of: shelf) { _, _ in name = "" }
    }

    private func commit() {
        let clean = name.trimmingCharacters(in: .whitespaces)
        if var renamed = shelf, !clean.isEmpty {
            renamed.name = clean
            save(renamed)
        }
        shelf = nil
    }
}

/// Borrar un estante se confirma, y dice que los libros se quedan. Tarjeta desde abajo (TA1).
struct DeleteShelfConfirmation: ViewModifier {
    @Binding var shelf: SavedShelf?
    let delete: (SavedShelf) -> Void

    func body(content: Content) -> some View {
        content
            .sidePanel(isPresented: Binding(get: { shelf != nil }, set: { if !$0 { shelf = nil } })) {
                BottomCard(title: "¿Borrar el estante «\((shelf?.name ?? "").isolated)»?",
                           message: "Tus libros se quedan donde están; solo se va el estante.",
                           leave: "Conservar", confirm: "Borrar", destructive: true,
                           onLeave: { shelf = nil },
                           onConfirm: {
                               if let shelf { delete(shelf) }
                               shelf = nil
                           })
            }
    }
}

extension View {
    func saveShelfAlert(query: Binding<String?>, save: @escaping (SavedShelf) -> Void) -> some View {
        modifier(SaveShelfAlert(query: query, save: save))
    }

    func newShelfAlert(_ isPresented: Binding<Bool>, empty: Bool = false, save: @escaping (String) -> Void) -> some View {
        modifier(NewShelfAlert(isPresented: isPresented, empty: empty, save: save))
    }

    func renameShelfAlert(_ shelf: Binding<SavedShelf?>, save: @escaping (SavedShelf) -> Void) -> some View {
        modifier(RenameShelfAlert(shelf: shelf, save: save))
    }

    func deleteShelfConfirmation(_ shelf: Binding<SavedShelf?>, delete: @escaping (SavedShelf) -> Void) -> some View {
        modifier(DeleteShelfConfirmation(shelf: shelf, delete: delete))
    }
}
