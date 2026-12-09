#if GABINETE_PERSONAL
import LectoraCore
import SwiftUI

/// Tu cuenta de Z-Library (solo en la edición personal), con la misma forma que Readwise, Hardcover y Google Books: qué
/// hace, tus datos y cómo desconectarlo. La contraseña se usa una sola vez para entrar; lo que se guarda es la sesión,
/// en tu Llavero de iCloud. El formulario va primero; el aviso legal, después y plegado una vez que ya lo viste.
struct ZLibraryAccountScreen: View {
    @Environment(\.foldDepth) private var depth
    @AppStorage("zlibrary.noticeSeen") private var noticeSeen = false
    @State private var email = ""
    @State private var password = ""
    @State private var connected = ZLibraryAccount.isConnected
    @State private var working = false
    @State private var problem: Diagnosis?
    @State private var confirmingRemove = false
    @State private var quotaLine: String?
    @State private var showsStatus = false
    @State private var showsNotice = false

    private var canEnter: Bool { !email.trimmingCharacters(in: .whitespaces).isEmpty && !password.isEmpty && !working }

    var body: some View {
        Form {
            if connected { connectedSections } else { signInSections }
            notice
        }
        .formScreen()
        .sheetTitle(connected ? "Z-Library" : "Entra a Z-Library")
        .navigationDestination(isPresented: $showsStatus) {
            SourceStatusScreen(source: ZLibrarySource()).environment(\.foldDepth, depth + 1)
        }
        .question("¿Desconectar Z-Library de tu Gabinete?", isPresented: $confirmingRemove) {
            Button("Desconectar Z-Library", role: .destructive) { ZLibraryAccount.signOut(); connected = false; quotaLine = nil }
            Button("Seguir conectado", role: .cancel) {}
        } message: {
            Text("Borro tu sesión del Llavero. Puedes seguir buscando, pero para bajar tendrás que volver a conectarla.")
        }
        .onAppear { showsNotice = !noticeSeen }
        .task { await refresh() }
    }

    // MARK: Sin cuenta

    @ViewBuilder private var signInSections: some View {
        Section {
            FieldRow(title: "Correo", prompt: "tu@correo.com", text: $email, username: true)
            FieldRow(title: "Contraseña", prompt: "Tu contraseña", text: $password, secret: true)
        } header: {
            // Para qué es, antes de pedir nada: una línea, sin caja.
            Text("Con tu cuenta bajas a tu Gabinete los libros que encuentres. Para buscar no hace falta.")
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryInk)
                .textCase(nil)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, Theme.Space.s)
                .formEdge()
        } footer: {
            Text("Uso tu contraseña una sola vez para entrar; guardo solo la sesión, en tu Llavero de iCloud, y sirve en tu iPhone y tu Mac.")
                .formEdge()
        }
        // La acción principal, a lo ancho y fuera de la lista: se ve como lo que es.
        Section {
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                if working {
                    LoadingLine(text: "Entrando a tu cuenta…")
                        .frame(maxWidth: .infinity, minHeight: Theme.Size.control)
                } else {
                    PrimaryButton(title: "Entrar", fillsWidth: true) { enter() }
                        .disabled(!canEnter)
                }
                if let problem {
                    DiagnosisNote(diagnosis: problem, details: { showsStatus = true }, signIn: nil)
                }
                signUp
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
    }

    /// Quien no tiene cuenta: se abre en el navegador (la crea con Z-Library, no con Gabinete) y vuelve a entrar aquí.
    private var signUp: some View {
        HStack(spacing: Theme.Space.xs) {
            Text("¿No tienes cuenta?").font(.subheadline).foregroundStyle(Theme.secondaryInk)
            Link(destination: ZLibraryMirrors.signUp) {
                Text("Regístrate aquí").font(.subheadlineMedium).foregroundStyle(Theme.ink).underline()
            }
            .accessibilityHint("Abre la página de Z-Library para crear tu cuenta")
        }
        .frame(maxWidth: .infinity, minHeight: Theme.Size.tapTarget)
    }

    // MARK: Con cuenta

    @ViewBuilder private var connectedSections: some View {
        Section {
            LabeledContent("Estado", value: "Conectada")
            if let quotaLine { Text(quotaLine).font(.footnote).foregroundStyle(Theme.secondaryInk) }
            if let problem { DiagnosisNote(diagnosis: problem, details: { showsStatus = true }, signIn: nil).padding(.vertical, Theme.Space.xs) }
            FormButton(systemImage: "arrow.clockwise") { Task { await test() } } label: { Text("Probar la conexión") }
                .disabled(working)
            FormButton(systemImage: "stethoscope") { showsStatus = true } label: { Text("Ver estado de Z-Library") }
        } header: {
            CapsText(text: "Tu cuenta").formEdge()
        }
        Section {
            Button("Desconectar", role: .destructive) { confirmingRemove = true }
        }
    }

    // MARK: Aviso

    private var notice: some View {
        Section {
            DisclosureGroup("Qué debes saber", isExpanded: $showsNotice) {
                Text("Z-Library no es una biblioteca autorizada: casi todo lo que ofrece lleva derechos de autor, y usarla es decisión y responsabilidad tuyas. Sus direcciones cambian seguido, así que a veces no responde: Gabinete te dice por qué y qué hacer. Esta opción existe solo en tu edición de Gabinete.")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryInk)
                    .padding(.top, Theme.Space.xs)
            }
            .tint(Theme.ink)
        }
    }

    // MARK: Acciones

    private func enter() {
        working = true
        problem = nil
        let (mail, secret) = (email, password)
        Task {
            defer { working = false }
            do {
                try await ZLibraryAccount.signIn(email: mail, password: secret)
                password = ""
                connected = true
                noticeSeen = true
                showsNotice = false
                await refresh()
            } catch AcquireError.diagnosed(let diagnosis) {
                problem = diagnosis
            } catch {
                problem = ZLibraryDiagnosis.make(.other, attempts: [], hasSession: false, serverText: error.localizedDescription)
            }
        }
    }

    private func test() async {
        working = true
        defer { working = false }
        let result = await ZLibraryAccount.client().check()
        problem = result.isProblem ? result : nil
        if !result.isProblem { await refresh() }
    }

    private func refresh() async {
        guard ZLibraryAccount.isConnected else { return }
        quotaLine = await ZLibrarySource().quotaLine()
    }
}
#endif
