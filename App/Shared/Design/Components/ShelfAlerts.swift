import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

// MARK: - Estantes (CB-1): guardar, renombrar y borrar, iguales en el iPhone y la Mac

/// El nombre de un estante en una tarjeta desde abajo (`BottomCard`, TA1), en sus tres modos. El campo
/// empieza vacío y lleva el nombre como pista (UX-7, 27 nov 2026): con el nombre ya escrito, lo que
/// tecleabas se pegaba a lo de antes («CorCortázar»).
/// - `save`: «Guardar como estante» con el nombre propuesto a partir de la búsqueda; vacío, se guarda así.
/// - `new`: «Estante nuevo», solo el nombre; lo que elegiste entra a mano (CO1). Vacío (desde la
///   Biblioteca, CO2) no hay nada elegido que meter: se dice qué sigue.
/// - `rename`: el nombre de ahora como pista; vacío, se queda como está.
struct ShelfNameAlert: ViewModifier {
    enum Mode {
        case save(query: Binding<String?>, save: (SavedShelf) -> Void)
        case new(isPresented: Binding<Bool>, empty: Bool, save: (String) -> Void)
        case rename(shelf: Binding<SavedShelf?>, save: (SavedShelf) -> Void)
    }
    let mode: Mode
    @State private var name = ""

    private var clean: String { name.trimmingCharacters(in: .whitespaces) }

    func body(content: Content) -> some View {
        content
            .sidePanel(isPresented: Binding(get: { presented }, set: { if !$0 { dismiss() } }), typing: true) { card }
            .onChange(of: subject) { _, _ in name = "" }
    }

    @ViewBuilder private var card: some View {
        switch mode {
        case .save(let query, _):
            let suggested = SavedShelf.suggestedName(for: query.wrappedValue ?? "")
            BottomCard(title: "Guardar como estante",
                       message: "Se llena solo con esta búsqueda. Vacío, lo llamo «\(suggested.isolated)».",
                       leave: "Ahora no", confirm: "Guardar",
                       field: { CardField(prompt: suggested, text: $name, onSubmit: commit) },
                       onLeave: dismiss, onConfirm: commit)
        case .new(_, let empty, _):
            BottomCard(title: "Ponle nombre al estante",
                       message: empty ? "Una colección tuya, como una carpeta. Al crearlo eliges qué libros van adentro."
                                      : "Lo que elegiste va adentro; luego agregas más desde el estante.",
                       leave: "Ahora no", confirm: "Crear", confirmDisabled: clean.isEmpty,
                       field: { CardField(prompt: "Para el viaje", text: $name, onSubmit: commit) },
                       onLeave: dismiss, onConfirm: commit)
        case .rename(let shelf, _):
            BottomCard(title: "Renombrar el estante",
                       leave: "Dejar así", confirm: "Guardar", confirmDisabled: clean.isEmpty,
                       field: { CardField(prompt: shelf.wrappedValue?.name ?? "", text: $name, onSubmit: commit) },
                       onLeave: dismiss, onConfirm: commit)
        }
    }

    private var presented: Bool {
        switch mode {
        case .save(let query, _): query.wrappedValue != nil
        case .new(let isPresented, _, _): isPresented.wrappedValue
        case .rename(let shelf, _): shelf.wrappedValue != nil
        }
    }

    /// Lo que se abre: si cambia, el campo vuelve a empezar vacío.
    private var subject: AnyHashable {
        switch mode {
        case .save(let query, _): AnyHashable(query.wrappedValue)
        case .new(let isPresented, _, _): AnyHashable(isPresented.wrappedValue)
        case .rename(let shelf, _): AnyHashable(shelf.wrappedValue)
        }
    }

    private func dismiss() {
        switch mode {
        case .save(let query, _): query.wrappedValue = nil
        case .new(let isPresented, _, _): isPresented.wrappedValue = false
        case .rename(let shelf, _): shelf.wrappedValue = nil
        }
    }

    private func commit() {
        switch mode {
        case .save(let query, let save):
            let suggested = SavedShelf.suggestedName(for: query.wrappedValue ?? "")
            if let text = query.wrappedValue, !(clean.isEmpty ? suggested : clean).isEmpty {
                save(SavedShelf(name: clean.isEmpty ? suggested : clean, query: text))
            }
        case .new(_, _, let save):
            guard !clean.isEmpty else { return }
            save(clean)
        case .rename(let shelf, let save):
            if var renamed = shelf.wrappedValue, !clean.isEmpty {
                renamed.name = clean
                save(renamed)
            }
        }
        dismiss()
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
        modifier(ShelfNameAlert(mode: .save(query: query, save: save)))
    }

    func newShelfAlert(_ isPresented: Binding<Bool>, empty: Bool = false, save: @escaping (String) -> Void) -> some View {
        modifier(ShelfNameAlert(mode: .new(isPresented: isPresented, empty: empty, save: save)))
    }

    func renameShelfAlert(_ shelf: Binding<SavedShelf?>, save: @escaping (SavedShelf) -> Void) -> some View {
        modifier(ShelfNameAlert(mode: .rename(shelf: shelf, save: save)))
    }

    func deleteShelfConfirmation(_ shelf: Binding<SavedShelf?>, delete: @escaping (SavedShelf) -> Void) -> some View {
        modifier(DeleteShelfConfirmation(shelf: shelf, delete: delete))
    }
}
