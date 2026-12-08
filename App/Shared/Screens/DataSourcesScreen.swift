import SwiftUI

/// «Fuentes de datos» (AJ2): de dónde salen portadas y datos, y la clave de Google Books.
struct DataSourcesScreen: View {
    @State private var googleKey = MetadataKeys.google ?? ""

    var body: some View {
        Form {
            Section {
                LabeledContent("Open Library", value: "Siempre")
                LabeledContent("Google Books", value: googleKey.isEmpty ? "Sin clave" : "Con tu clave")
            } footer: {
                Text("Busco portadas, sinopsis y datos en Open Library. Google Books sin clave casi siempre está saturado.")
                    .formEdge()
            }
            Section {
                FieldRow(title: "Clave de Google Books", prompt: "Pega tu clave", text: $googleKey)
                    .onChange(of: googleKey) { _, key in MetadataKeys.google = key.trimmingCharacters(in: .whitespacesAndNewlines) }
            } footer: {
                Text("Una clave gratuita de Google Cloud. La guardo en tu Llavero de iCloud.")
                    .formEdge()
            }
        }
        .formScreen()
        .sheetTitle("Fuentes de datos")
    }
}
