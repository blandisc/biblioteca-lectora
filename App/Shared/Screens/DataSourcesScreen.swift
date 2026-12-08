import SwiftUI

/// Google Books en Conexiones (AG2), con la misma forma que Readwise y Hardcover: qué hace, tu
/// llave y dónde la consigues. Open Library siempre va; Google es un extra.
struct DataSourcesScreen: View {
    @State private var key = ""
    @State private var saved = MetadataKeys.google ?? ""
    @State private var confirmingRemove = false

    var body: some View {
        Form {
            Section {
                Text("Busco portadas, sinopsis y datos en Open Library. Con tu llave también busco en Google Books, que sin llave casi siempre está saturado.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryInk)
            }
            if saved.isEmpty {
                Section {
                    SecureField("Pega tu llave", text: $key)
                        .textContentType(.password)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                    FormButton(systemImage: "link.circle") { save(key) } label: { Text("Conectar Google Books") }
                        .disabled(key.trimmingCharacters(in: .whitespaces).isEmpty)
                    if key.trimmingCharacters(in: .whitespaces).isEmpty {
                        ReasonLine("Pega tu llave de Google arriba para conectarlo.")
                    }
                } header: {
                    CapsText(text: "Tu llave")
                        .formEdge()
                } footer: {
                    Text("Una llave gratuita de Google Cloud, con la API de Google Books encendida. La guardo en tu Llavero de iCloud: la pones una vez y sirve en tu iPhone y tu Mac.")
                        .formEdge()
                }
            } else {
                Section {
                    LabeledContent("Estado", value: "Conectado")
                } header: {
                    CapsText(text: "Estado")
                        .formEdge()
                }
                Section {
                    Button("Desconectar", role: .destructive) { confirmingRemove = true }
                }
            }
        }
        .formScreen()
        .sheetTitle("Google Books")
        .question("¿Desconectar Google Books de tu Gabinete?", isPresented: $confirmingRemove) {
            Button("Desconectar Google Books", role: .destructive) { save("") }
            Button("Seguir conectado", role: .cancel) {}
        } message: {
            Text("Borro tu llave del Llavero. Sigo buscando en Open Library.")
        }
    }

    private func save(_ value: String) {
        let clean = value.trimmingCharacters(in: .whitespacesAndNewlines)
        MetadataKeys.google = clean
        saved = clean
        key = ""
    }
}
