import LectoraCore
import SwiftUI

/// Reglas tuyas para autores y etiquetas (como los mapas de Calibre). Se
/// aplican a lo que llega de archivos e internet; lo que escribes a mano no.
struct RulesScreen: View {
    enum Kind: String, CaseIterable, Identifiable {
        case author, tag
        var id: Self { self }
        var title: String { self == .author ? "Autor" : "Etiqueta" }
    }

    @EnvironmentObject private var model: AppModel
    @State private var kind: Kind = .author
    @State private var from = ""
    @State private var to = ""
    @State private var appliedMessage: String?

    private var rules: MetadataRules { model.library.rules }

    var body: some View {
        Form {
            Section {
                Picker("Tipo", selection: $kind) {
                    ForEach(Kind.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented) // ds-exception: control nativo de Form
                // Cada campo con su nombre arriba y la pista adentro: en la Mac, sin borde, se leían
                // como texto fijo.
                LabeledField(label: "Cuando diga", prompt: kind == .author ? "Por ejemplo, Gabo" : "Por ejemplo, Fiction", text: $from)
                    .autocorrectionDisabled()
                LabeledField(label: "Cambiar por", prompt: kind == .author ? "Por ejemplo, Gabriel García Márquez" : "Vacío: la quito", text: $to)
                    .autocorrectionDisabled()
                FormButton("Agregar regla", systemImage: "plus.circle") { add() }
                    .disabled(missing != nil)
                // Apagado dice por qué (regla 7; ronda 3 del Duo, A47).
                if let missing { ReasonLine(missing) }
            } header: {
                CapsText(text: "Nueva regla")
                    .formEdge()
            } footer: {
                Text("Sin importar acentos ni mayúsculas. Las aplico a los libros que importes y a los datos de internet.")
                    .formEdge()
            }

            if !rules.authors.isEmpty {
                Section {
                    ForEach(rules.authors) { rule in row(rule) }
                        .onDelete { remove(at: $0, kind: .author) }
                } header: {
                    CapsText(text: "Autores")
                        .formEdge()
                }
            }
            if !rules.tags.isEmpty {
                Section {
                    ForEach(rules.tags) { rule in row(rule) }
                        .onDelete { remove(at: $0, kind: .tag) }
                } header: {
                    CapsText(text: "Etiquetas")
                        .formEdge()
                }
            }
            if !rules.isEmpty {
                Section {
                    Button("Aplicar a toda la biblioteca") {
                        let count = model.library.applyRulesToLibrary()
                        appliedMessage = "Cambié \(count.counted("libro", "libros"))."
                    }
                    // No mientras ordeno, muevo o traigo de Calibre (auditoría 5): te digo por qué.
                    .disabled(model.library.busyReason != nil)
                    if let reason = model.library.busyReason {
                        ReasonLine(reason)
                    }
                }
            }
        }
        .formScreen()
        // Título grande, como toda hoja (ronda 3 del Duo, A44).
        .sheetTitle("Reglas")
        .noticeAlert("Apliqué tus reglas", message: $appliedMessage, back: "Volver a Reglas")
    }

    /// Lo que falta para poder agregar la regla, o `nil`.
    private var missing: String? {
        if from.trimmingCharacters(in: .whitespaces).isEmpty {
            return kind == .author ? "Escribe en «Cuando diga» el nombre que quieres cambiar." : "Escribe en «Cuando diga» la etiqueta que quieres cambiar."
        }
        if kind == .author, to.trimmingCharacters(in: .whitespaces).isEmpty { return "Escribe en «Cambiar por» cómo se debe llamar." }
        return nil
    }

    private func row(_ rule: MetadataRules.Rule) -> some View {
        LabeledContent(rule.from, value: rule.to.isEmpty ? "Quitar" : rule.to)
    }

    private func add() {
        var updated = rules
        let rule = MetadataRules.Rule(from: from.trimmingCharacters(in: .whitespaces), to: to.trimmingCharacters(in: .whitespaces))
        switch kind {
        case .author: updated.authors.append(rule)
        case .tag: updated.tags.append(rule)
        }
        model.library.saveRules(updated)
        from = ""
        to = ""
    }

    private func remove(at offsets: IndexSet, kind: Kind) {
        var updated = rules
        switch kind {
        case .author: updated.authors.remove(atOffsets: offsets)
        case .tag: updated.tags.remove(atOffsets: offsets)
        }
        model.library.saveRules(updated)
    }
}
