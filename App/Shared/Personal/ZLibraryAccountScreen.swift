#if GABINETE_PERSONAL
import LectoraCore
import SwiftUI

/// Tu cuenta de Z-Library (solo en la edición personal), con la misma forma que Readwise, Hardcover y Google Books: qué
/// hace, tus datos y cómo desconectarlo. La contraseña se usa una sola vez para entrar; lo que se guarda es la sesión,
/// en tu Llavero de iCloud. Sin cuenta: una línea de para qué, los dos campos con su dibujo, «Entrar» y cómo registrarse.
struct ZLibraryAccountScreen: View {
    /// La ✕ de la tarjeta que sube desde Buscar; desde Ajustes es una página empujada, con su «atrás».
    var close: (() -> Void)?
    @Environment(\.foldDepth) private var depth
    @State private var email = ""
    @State private var password = ""
    @State private var connected = ZLibraryAccount.isConnected || LaunchOptions.demo == "zlibrary-connected"
    @State private var working = false
    @State private var problem: Diagnosis?
    @State private var contentHeight: CGFloat = Theme.Size.collapsed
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
                    .toolbar {
                        if let close {
                            ToolbarItem(placement: .cancellationAction) {
                                CloseButton(label: "Cerrar la cuenta de Z-Library", style: .bar, action: close)
                            }
                        }
                    }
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

    /// Tres grupos y dos medidas (sistema base, cursos 06 y 10): dentro de un grupo `s` (el título y su línea; los dos
    /// campos y la nota de la contraseña; «Entrar» y «Regístrate»), entre grupos `xl`, que es también el margen de la
    /// tarjeta: ningún hueco de adentro pasa al de la orilla, y el de entre grupos es al menos el doble del de dentro.
    /// El título en un renglón («Z-Library», con su ✕) y el botón dice qué hace («Entrar»). Abre a su alto.
    private var signIn: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.xl) {
                VStack(alignment: .leading, spacing: Theme.Space.s) {
                    if let close {
                        ScreenHeading(title: "Z-Library") {
                            CloseButton(label: "Cerrar la cuenta de Z-Library", style: .glass, action: close)
                        }
                    }
                    Text("Entra con tu cuenta para bajar libros a tu Gabinete. Para buscar no hace falta.")
                        .font(.body)
                        .foregroundStyle(Theme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                VStack(alignment: .leading, spacing: Theme.Space.s) {
                    IconField(prompt: "Correo", systemImage: "envelope", text: $email, kind: .username)
                    IconField(prompt: "Contraseña", systemImage: "lock", text: $password, kind: .password) { if canEnter { enter() } }
                    // Habla de la contraseña: va pegado a su campo, con su candado a la par del de arriba.
                    Label {
                        Text("Uso tu contraseña una vez para entrar; guardo solo la sesión en tu Llavero de iCloud.")
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "key").frame(width: Theme.Size.iconColumn)
                    }
                    .labelStyle(AlignedNoteStyle())
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryInk)
                    .padding(.horizontal, Theme.Space.l)
                }
                VStack(spacing: Theme.Space.s) {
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
            }
            .screenContent(card: true)
            .measuresSheet($contentHeight)
        }
        .modifier(CardHeight(card: close != nil, content: contentHeight))
        .scrollDismissesKeyboard(.interactively)
        .pushedScreen(close == nil ? "Z-Library" : "", sheet: close == nil, bar: close == nil)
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

    /// Conectada: qué hace y que está bien, de un vistazo (palomita verde, y cuánto te queda hoy en la misma línea);
    /// luego lo que se hace con ella; al final, desconectar, aparte. Antes: «Estado: Conectada» en una fila de dato y
    /// el cupo suelto debajo, como un pie de página.
    @ViewBuilder private var connectedSections: some View {
        Section {
            Text("Bajas libros de Z-Library a tu Gabinete. Tu sesión vive en tu Llavero de iCloud; tu contraseña no se guarda.")
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
        Section {
            Label {
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Text("Conectada").font(.body).foregroundStyle(Theme.ink)
                    if let quotaLine { Text(quotaLine).font(.footnote).foregroundStyle(Theme.secondaryInk) }
                }
            } icon: {
                Image(systemName: "checkmark.circle.fill").font(.icon).foregroundStyle(Theme.accent)
            }
            if let problem { DiagnosisNote(diagnosis: problem, details: { showsStatus = true }, signIn: nil).padding(.vertical, Theme.Space.xs) }
            FormButton(systemImage: "arrow.clockwise") { Task { await test() } } label: {
                if working { LoadingLine(text: "Probando la conexión…") } else { Text("Probar la conexión") }
            }
            .disabled(working)
            FormButton(systemImage: "stethoscope") { showsStatus = true } label: { Text("Ver estado de Z-Library") }
        } header: {
            CapsText(text: "Tu cuenta").formEdge()
        }
        Section {
            Button("Desconectar Z-Library", role: .destructive) { confirmingRemove = true }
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

#if GABINETE_PERSONAL
/// A su alto solo como tarjeta de Buscar; en Ajustes es una página y no toca el alto de la hoja de Ajustes.
private struct CardHeight: ViewModifier {
    let card: Bool
    let content: CGFloat
    func body(content view: Content) -> some View {
        if card { view.fitsSheet(content: content) } else { view }
    }
}

/// La nota bajo un campo con dibujo: su dibujo en la misma columna que el del campo y alineado con la primera línea
/// (con `Label` a secas la llave quedaba centrada contra dos renglones).
private struct AlignedNoteStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
            configuration.icon
            configuration.title.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
#endif
