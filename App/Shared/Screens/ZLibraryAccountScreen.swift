#if GABINETE_PERSONAL
import LectoraCore
import SwiftUI

/// Tu cuenta de Z-Library (solo en la versión personal), con la misma forma que Readwise, Hardcover y Google Books:
/// qué hace, tus datos y cómo desconectarlo. La contraseña se usa una sola vez para entrar; lo que se guarda es la
/// sesión, en tu Llavero de iCloud.
struct ZLibraryAccountScreen: View {
    @State private var email = ""
    @State private var password = ""
    @State private var connected = ZLibraryAccount.isConnected
    @State private var working = false
    @State private var errorMessage: String?
    @State private var confirmingRemove = false

    private var canEnter: Bool { !email.trimmingCharacters(in: .whitespaces).isEmpty && !password.isEmpty && !working }

    var body: some View {
        Form {
            Section {
                Text("Busco y bajo libros de Z-Library con tu propia cuenta. No es una biblioteca autorizada: casi todo lo que tiene lleva derechos de autor, y usarla es decisión y responsabilidad tuyas. Sus direcciones cambian seguido, así que a veces no responde.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryInk)
            }
            if connected {
                Section {
                    LabeledContent("Estado", value: "Conectado")
                } header: {
                    CapsText(text: "Estado")
                        .formEdge()
                }
                Section {
                    Button("Desconectar", role: .destructive) { confirmingRemove = true }
                }
            } else {
                Section {
                    FieldRow(title: "Correo", prompt: "tu correo de Z-Library", text: $email)
                    FieldRow(title: "Contraseña", prompt: "tu contraseña", text: $password, secret: true)
                    if working {
                        LoadingLine(text: "Entrando a Z-Library…")
                    } else {
                        FormButton(systemImage: "person.crop.circle.badge.checkmark") { enter() } label: { Text("Entrar a Z-Library") }
                            .disabled(!canEnter)
                    }
                    if !canEnter && !working {
                        ReasonLine("Escribe tu correo y tu contraseña de Z-Library para entrar.")
                    }
                } header: {
                    CapsText(text: "Tu cuenta")
                        .formEdge()
                } footer: {
                    Text("Uso tu contraseña una sola vez, para entrar. No la guardo: guardo solo la sesión, en tu Llavero de iCloud, y sirve en tu iPhone y tu Mac.")
                        .formEdge()
                }
            }
        }
        .formScreen()
        .sheetTitle("Z-Library")
        .errorAlert("No pude entrar a Z-Library", message: $errorMessage, back: "Volver a intentar")
        .question("¿Desconectar Z-Library de tu Gabinete?", isPresented: $confirmingRemove) {
            Button("Desconectar Z-Library", role: .destructive) { ZLibraryAccount.signOut(); connected = false }
            Button("Seguir conectado", role: .cancel) {}
        } message: {
            Text("Borro tu sesión del Llavero. Sigo buscando en Project Gutenberg e Internet Archive.")
        }
    }

    private func enter() {
        working = true
        let (mail, secret) = (email, password)
        Task {
            defer { working = false }
            do {
                try await ZLibraryAccount.signIn(email: mail, password: secret)
                password = ""
                connected = true
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
#endif
