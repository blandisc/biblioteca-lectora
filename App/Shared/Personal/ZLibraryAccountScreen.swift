#if GABINETE_PERSONAL
import LectoraCore
import SwiftUI

/// Tu cuenta de Z-Library (solo en la edición personal), con la misma forma que Readwise, Hardcover y Google Books: qué
/// hace, tus datos y cómo desconectarlo. La contraseña se usa una sola vez para entrar; lo que se guarda es la sesión,
/// en tu Llavero de iCloud. Sin cuenta: una línea de para qué, los dos campos con su dibujo, «Entrar» y cómo registrarse.
struct ZLibraryAccountScreen: View {
    @Environment(\.foldDepth) private var depth
    @State private var email = ""
    @State private var password = ""
    @State private var connected = ZLibraryAccount.isConnected
    @State private var working = false
    @State private var problem: Diagnosis?
    @State private var confirmingRemove = false
    @State private var quotaLine: String?
    @State private var showsStatus = false

    private var canEnter: Bool { !email.trimmingCharacters(in: .whitespaces).isEmpty && !password.isEmpty && !working }

    var body: some View {
        Group {
            if connected {
                Form { connectedSections }
                    .formScreen()
                    .sheetTitle("Z-Library")
            } else {
                signIn
            }
        }
        .navigationDestination(isPresented: $showsStatus) {
            SourceStatusScreen(source: ZLibrarySource()).environment(\.foldDepth, depth + 1)
        }
        .question("¿Desconectar Z-Library de tu Gabinete?", isPresented: $confirmingRemove) {
            Button("Desconectar Z-Library", role: .destructive) { ZLibraryAccount.signOut(); connected = false; quotaLine = nil }
            Button("Seguir conectado", role: .cancel) {}
        } message: {
            Text("Borro tu sesión del Llavero. Puedes seguir buscando, pero para bajar tendrás que volver a conectarla.")
        }
        .task { await refresh() }
    }

    // MARK: Sin cuenta

    private var signIn: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.xl) {
                Text("Entra para bajar libros a tu Gabinete. Para buscar no hace falta.")
                    .font(.body)
                    .foregroundStyle(Theme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: Theme.Space.s) {
                    IconField(prompt: "Correo", systemImage: "envelope", text: $email, kind: .username)
                    IconField(prompt: "Contraseña", systemImage: "lock", text: $password, kind: .password) { if canEnter { enter() } }
                    // Habla de la contraseña: va pegado a su campo.
                    Text("Uso tu contraseña una vez para entrar; guardo solo la sesión en tu Llavero de iCloud.")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, Theme.Space.l)
                }
                VStack(spacing: Theme.Space.l) {
                    if working {
                        LoadingLine(text: "Entrando a tu cuenta…")
                            .frame(maxWidth: .infinity, minHeight: Theme.Size.control)
                    } else {
                        PrimaryButton(title: "Entrar a Z-Library", fillsWidth: true) { enter() }
                            .disabled(!canEnter)
                    }
                    if let problem {
                        DiagnosisNote(diagnosis: problem, details: { showsStatus = true }, signIn: nil)
                    }
                    signUp
                }
            }
            .screenContent()
        }
        .scrollDismissesKeyboard(.interactively)
        .pushedScreen("Entra a Z-Library", sheet: true)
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
