import SwiftUI

/// Google Books en Conexiones (AG2), con la misma forma que Readwise y Hardcover: qué hace, tu
/// llave y dónde la consigues. Open Library siempre va; Google es un extra.
struct DataSourcesScreen: View {
    @State private var key = ""
    @State private var saved = MetadataKeys.google ?? ""
    @State private var confirmingRemove = false
    /// Probando la llave con Google antes de guardarla, y lo que salió mal (y en qué paso).
    @State private var checking = false
    @State private var problem: String?
    @Environment(\.openURL) private var openURL

    /// Los tres pasos, cada uno abre la página exacta de Google Cloud (Fer, 10 dic 2026): antes solo decía
    /// «una llave gratuita de Google Cloud» y había que adivinar dónde.
    private static let steps: [(title: String, url: String)] = [
        ("Crea un proyecto en Google Cloud", "https://console.cloud.google.com/projectcreate"),
        ("Enciende «Books API» en ese proyecto", "https://console.cloud.google.com/apis/library/books.googleapis.com"),
        ("Crea una clave de API y cópiala", "https://console.cloud.google.com/apis/credentials"),
    ]

    private var trimmed: String { key.trimmingCharacters(in: .whitespacesAndNewlines) }
    /// Las llaves de Google empiezan con «AIza» y miden 39.
    private var looksRight: Bool { trimmed.hasPrefix("AIza") && trimmed.count == 39 }

    var body: some View {
        Form {
            Section {
                Text("Busco portadas, sinopsis y datos en Open Library. Con tu llave también busco en Google Books, que sin llave casi siempre está saturado.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryInk)
            }
            if saved.isEmpty {
                Section {
                    ForEach(Array(Self.steps.enumerated()), id: \.offset) { index, step in
                        FormButton(systemImage: "\(index + 1).circle") {
                            if let url = URL(string: step.url) { openURL(url) }
                        } label: {
                            HStack {
                                Text(step.title)
                                Spacer(minLength: Theme.Space.s)
                                Image(systemName: "arrow.up.right").foregroundStyle(Theme.tertiaryInk).accessibilityHidden(true)
                            }
                        }
                        .accessibilityHint("Abre la página de Google")
                    }
                } header: {
                    CapsText(text: "Cómo conseguirla")
                        .formEdge()
                } footer: {
                    Text("Gratis y sin tarjeta, unos 5 minutos con tu cuenta de Google. Cada paso abre su página; al final regresa aquí y pégala.")
                        .formEdge()
                }
                Section {
                    HStack {
                        SecureField("Pega tu llave", text: $key)
                            .textContentType(.password)
                            .autocorrectionDisabled()
                            #if os(iOS)
                            .textInputAutocapitalization(.never)
                            #endif
                        // Pegar sin abrir el teclado ni que el sistema pregunte (al volver de Google la traes copiada).
                        PasteButton(payloadType: String.self) { texts in
                            Task { @MainActor in key = texts.first ?? ""; problem = nil }
                        }
                        .labelStyle(.iconOnly)
                        .buttonBorderShape(.capsule)
                    }
                    FormButton(systemImage: "link.circle") { Task { await connect() } } label: {
                        Text(checking ? "Probando tu llave…" : "Conectar Google Books")
                    }
                    .disabled(trimmed.isEmpty || checking)
                    if let problem {
                        ReasonLine(problem)
                    } else if trimmed.isEmpty {
                        ReasonLine("Copia la llave en el paso 3 y pégala aquí.")
                    } else if !looksRight {
                        ReasonLine(trimmed.hasPrefix("AIza") ? "Parece incompleta: las llaves de Google miden 39 caracteres. Cópiala otra vez (paso 3)." : "Eso no parece una llave de Google: empiezan con «AIza».")
                    }
                } header: {
                    CapsText(text: "Tu llave")
                        .formEdge()
                } footer: {
                    Text("La guardo en tu Llavero de iCloud: la pones una vez y sirve en tu iPhone y tu Mac. Google da unas 1,000 búsquedas al día gratis.")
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

    /// Antes de guardarla pregunto una vez a Google: si algo falla, digo en qué paso.
    private func connect() async {
        checking = true
        defer { checking = false }
        switch await Self.check(trimmed) {
        case .ok, .unreachable: save(trimmed); problem = nil
        case .notEnabled: problem = "Google dice que «Books API» no está encendida en ese proyecto: haz el paso 2 y vuelve a intentar."
        case .invalid: problem = "Google no reconoce esa llave. Revisa que la copiaste completa (paso 3)."
        }
    }

    enum Check { case ok, invalid, notEnabled, unreachable }

    static func check(_ key: String) async -> Check {
        var parts = URLComponents(string: "https://www.googleapis.com/books/v1/volumes")
        parts?.queryItems = [.init(name: "q", value: "isbn:9788420471839"), .init(name: "maxResults", value: "1"), .init(name: "key", value: key)]
        guard let url = parts?.url,
              let (data, response) = try? await URLSession.shared.data(from: url),
              let status = (response as? HTTPURLResponse)?.statusCode else { return .unreachable }
        if status == 200 { return .ok }
        let body = String(data: data, encoding: .utf8) ?? ""
        if status == 403, body.contains("SERVICE_DISABLED") || body.contains("has not been used") || body.contains("disabled") { return .notEnabled }
        if status == 400 || status == 403 { return .invalid }
        // Saturado (429) o caído: la llave puede estar bien; se guarda.
        return .unreachable
    }

    private func save(_ value: String) {
        let clean = value.trimmingCharacters(in: .whitespacesAndNewlines)
        MetadataKeys.google = clean
        saved = clean
        key = ""
    }
}
