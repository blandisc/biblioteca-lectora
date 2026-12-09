import LectoraCore
import SwiftUI

/// Un archivo que hay que bajar de una dirección concreta, con lo que esa dirección pide mandar.
struct RemoteFile {
    let url: URL
    let headers: [String: String]
}

/// Una línea del historial de comprobaciones de una fuente (solo en este aparato).
struct SourceEvent: Identifiable, Equatable {
    let id = UUID()
    let date: Date
    let ok: Bool
    let text: String
}

/// Una fuente de la edición personal (hoy, solo Z-Library): se busca con ella, se baja de ella y se explica por qué falla.
/// La pantalla no sabe cuál es: solo habla con esta puerta, así que la edición de la tienda no lleva ni su nombre.
@MainActor
protocol PersonalSource {
    var source: BookOffer.Source { get }
    var searcher: any BookSearching { get }
    /// Tiene cuenta (y por tanto puede bajar).
    var isConnected: Bool { get }
    /// El enlace del archivo de este libro. Gasta del cupo de la cuenta.
    func fileSource(for offer: BookOffer) async throws -> RemoteFile
    /// Pregunta si funciona y lo dice (la hoja de estado).
    func check() async -> Diagnosis
    func history() -> [SourceEvent]
    /// «Te quedan 7 descargas hoy.»; `nil` si no se sabe o no hay cuenta.
    func quotaLine() async -> String?
    /// Lo que pasó con el archivo bajado, para el historial (por ejemplo, que su huella no coincidió).
    func noteDownload(of offer: BookOffer, hashMatched: Bool?)
    /// `close`: la ✕ de su encabezado (sube como tarjeta desde Buscar).
    func accountScreen(close: @escaping () -> Void) -> AnyView
}

/// La única costura entre lo que va en todas las ediciones y lo que es solo de la personal. Quitar la edición personal
/// de la tienda es quitar `GABINETE_PERSONAL` (configuraciones «Tienda» de `project.yml`): aquí la lista se queda vacía
/// y todo lo demás funciona igual, solo con las fuentes libres (docs/buscar-libros.md).
@MainActor
enum Edition {
    static var isPersonal: Bool {
        #if GABINETE_PERSONAL
        true
        #else
        false
        #endif
    }

    static var personalSources: [any PersonalSource] {
        #if GABINETE_PERSONAL
        [ZLibrarySource()]
        #else
        []
        #endif
    }

    static func personalSource(for source: BookOffer.Source) -> (any PersonalSource)? {
        personalSources.first { $0.source == source }
    }

    /// Dónde se busca: lo libre, para todos, y después lo personal.
    static func searchers() -> [any BookSearching] {
        let free: [any BookSearching] = [GutenbergSearch(), InternetArchiveSearch()]
        return free + personalSources.map(\.searcher)
    }
}
