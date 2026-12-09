#if GABINETE_PERSONAL
import Foundation
import LectoraCore

/// Tu cuenta de Z-Library en la edición personal: se guarda solo la sesión (nunca la contraseña) en el Llavero, que
/// viaja por iCloud a tus otros aparatos, como las llaves de Readwise y Hardcover.
enum ZLibraryAccount {
    private static let keychainAccount = "zlibrary.session"

    static var session: ZLibrarySession? {
        get { ConnectorKeychain.value(keychainAccount).flatMap { try? JSONDecoder().decode(ZLibrarySession.self, from: Data($0.utf8)) } }
        set {
            guard let newValue, let data = try? JSONEncoder().encode(newValue) else { return ConnectorKeychain.remove(keychainAccount) }
            ConnectorKeychain.set(String(decoding: data, as: UTF8.self), keychainAccount)
        }
    }

    static var isConnected: Bool { session != nil }

    /// El cliente: con tu sesión si la hay (para pedir archivos y leer tu perfil) y sin ella para buscar. Recuerda la
    /// dirección que contesta para empezar por ella la próxima vez.
    static func client() -> ZLibraryClient {
        ZLibraryClient(session: session, onSession: { session = $0 })
    }

    /// Entra con tu correo y contraseña, que solo se usan aquí; lo que queda guardado es la sesión.
    static func signIn(email: String, password: String) async throws {
        session = try await ZLibraryClient.login(email: email, password: password)
    }

    static func signOut() { session = nil }
}
#endif
