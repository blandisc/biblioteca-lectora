import SwiftUI

/// Google Books en Conexiones (AG2), con la misma forma que Readwise y Hardcover: qué hace, tu
/// llave y dónde la consigues. Open Library siempre va; Google es un extra.
struct DataSourcesScreen: View {
    /// Quien me abrió desde los resultados: al conectar cierro yo y ellos buscan otra vez.
    var onConnected: (() -> Void)? = nil
    @State private var key = ""
    @State private var saved = MetadataKeys.google ?? ""
    @State private var confirmingRemove = false
    /// Probando la llave con Google antes de guardarla, y lo que salió mal (y en qué paso).
    @State private var checking = false
    @State private var problem: String?
    /// Acabas de conectar: lo digo antes de cerrar.
    @State private var justConnected = false
    /// Los pasos que ya abriste, para que al volver de Safari sepas dónde ibas (10 dic 2026).
    @AppStorage("googleBooks.stepsOpened") private var opened = ""
    @Environment(\.openURL) private var openURL

    /// Dos pasos, cada uno abre la página exacta de Google Cloud (Fer, 10 dic 2026). Crear el proyecto
    /// no va aparte: la página de Books API lo pide si no tienes uno.
    private static let steps: [(title: String, detail: String, url: String)] = [
        ("Enciende «Books API»", "Si no tienes proyecto en Google Cloud, ahí te pide crear uno.",
         "https://console.cloud.google.com/apis/library/books.googleapis.com"),
        ("Crea una clave de API y cópiala", "En «Crear credenciales» › «Clave de API». Para protegerla, limítala a Books API.",
         "https://console.cloud.google.com/apis/credentials"),
    ]

    private var trimmed: String { key.trimmingCharacters(in: .whitespacesAndNewlines) }
    /// Las llaves de Google empiezan con «AIza» y miden 39.
    private var looksRight: Bool { trimmed.hasPrefix("AIza") && trimmed.count == 39 }
    private func wasOpened(_ index: Int) -> Bool { opened.contains("\(index)") }
    /// Ya abriste todos los pasos: lo que sigue es pegar, y el campo sube arriba (en el Duo quedaba bajo el pliegue).
    private var keyFirst: Bool { Self.steps.indices.allSatisfy(wasOpened) }

    var body: some View {
        Form {
            Section {
                Text("Busco portadas, sinopsis y datos en Open Library, que tiene pocos libros en español. Con Google Books encuentro muchos más.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryInk)
            }
            if justConnected {
                Section {
                    Label("Conectado. Busco otra vez, ahora también en Google.", systemImage: "checkmark.circle.fill")
                }
            } else if saved.isEmpty {
                if keyFirst { keySection; stepsSection } else { stepsSection; keySection }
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
            Button("Desconectar Google Books", role: .destructive) { save(""); opened = "" }
            Button("Seguir conectado", role: .cancel) {}
        } message: {
            Text("Borro tu llave del Llavero. Sigo buscando en Open Library.")
        }
    }

    private var stepsSection: some View {
        Section {
            ForEach(Array(Self.steps.enumerated()), id: \.offset) { index, step in
                FormButton(systemImage: wasOpened(index) ? "checkmark.circle.fill" : "\(index + 1).circle") {
                    if !wasOpened(index) { opened += "\(index)" }
                    if let url = URL(string: step.url) { openURL(url) }
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: Theme.Space.xs) {
                            Text(step.title)
                            Text(step.detail).font(.footnote).foregroundStyle(Theme.secondaryInk)
                        }
                        Spacer(minLength: Theme.Space.s)
                        Image(systemName: "arrow.up.right").foregroundStyle(Theme.tertiaryInk).accessibilityHidden(true)
                    }
                }
                .accessibilityValue(wasOpened(index) ? "Ya lo abriste" : "")
                .accessibilityHint("Abre la página de Google")
            }
        } header: {
            CapsText(text: "Cómo conseguirla")
                .formEdge()
        } footer: {
            Text("Gratis y sin tarjeta, unos 5 minutos con tu cuenta de Google. Cada paso abre su página; al final regresa aquí y pégala.")
                .formEdge()
        }
    }

    private var keySection: some View {
        Section {
            HStack {
                // Una llave no es contraseña: se ve (para revisar que quedó completa) y el teclado no ofrece las tuyas.
                TextField("Pega tu llave", text: $key)
                    .fontDesign(key.isEmpty ? .default : .monospaced)
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    #endif
                    .onChange(of: key) { _, _ in problem = nil }
                // Pegar sin que el sistema pregunte (al volver de Google la traes copiada).
                PasteButton(payloadType: String.self) { texts in
                    Task { @MainActor in key = texts.first ?? "" }
                }
                .labelStyle(.titleAndIcon)
                .buttonBorderShape(.capsule)
                .tint(Theme.ink)
            }
            FormButton(systemImage: "link.circle") { Task { await connect() } } label: {
                if checking { LoadingLine(text: "Probando tu llave con Google…") } else { Text("Conectar Google Books") }
            }
            .disabled(trimmed.isEmpty || checking)
            if let problem {
                ReasonLine(problem)
            } else if trimmed.isEmpty {
                ReasonLine("Copia la llave en el paso 2 y pégala aquí.")
            } else if !looksRight {
                ReasonLine(trimmed.hasPrefix("AIza") ? "Parece incompleta: las llaves de Google miden 39 caracteres. Cópiala otra vez (paso 2)." : "Eso no parece una llave de Google. Cópiala otra vez en el paso 2.")
            }
        } header: {
            CapsText(text: "Tu llave")
                .formEdge()
        } footer: {
            Text("La guardo en tu Llavero de iCloud: la pones una vez y sirve en tu iPhone y tu Mac. Google da unas 1,000 búsquedas al día gratis.")
                .formEdge()
        }
    }

    /// Antes de guardarla pregunto una vez a Google: si algo falla, digo en qué paso.
    private func connect() async {
        checking = true
        defer { checking = false }
        switch await Self.check(trimmed) {
        case .ok, .unreachable:
            save(trimmed); problem = nil
            if let onConnected {
                withAnimation(Theme.Motion.standard) { justConnected = true }
                try? await Task.sleep(for: Theme.Motion.confirmLinger)
                onConnected()
            }
        case .notEnabled: problem = "Google dice que «Books API» no está encendida en ese proyecto: haz el paso 1 y vuelve a intentar."
        case .invalid: problem = "Google no reconoce esa llave. Revisa que la copiaste completa (paso 2)."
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
