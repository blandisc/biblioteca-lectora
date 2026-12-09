import Foundation

/// Un libro que se puede traer a tu Gabinete desde fuera: lo que sale al buscar libros.
///
/// Es solo lo que hace falta para elegir (título, autor, formato) y para traerlo (de dónde). Al llegar, el libro entra
/// por la misma puerta que cualquier archivo que agregas tú, así que sus datos se limpian y se completan como siempre.
public struct BookOffer: Identifiable, Hashable, Sendable {
    /// De dónde viene. Cada fuente dice en palabras cómo se llama y si es de libros libres.
    public enum Source: String, Sendable, CaseIterable, Hashable {
        case gutenberg
        case internetArchive
        /// Solo en la versión personal y solo en la Mac (`ZLibraryCLI`).
        case zlibrary

        /// Cómo se llama en la pantalla.
        public var title: String {
            switch self {
            case .gutenberg: "Project Gutenberg"
            case .internetArchive: "Internet Archive"
            case .zlibrary: "Z-Library"
            }
        }
    }

    public enum Format: String, Sendable, Hashable {
        case epub, pdf

        /// «EPUB» o «PDF», como se lee en la fila.
        public var label: String { rawValue.uppercased() }

        init?(extension ext: String) {
            self.init(rawValue: ext.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ". ")))
        }
    }

    /// Estable entre búsquedas: `gutenberg:2000`, `internetArchive:elquijote0000fern`, `zlibrary:123:abc`.
    public var id: String
    public var source: Source
    public var title: String
    public var authors: [String]
    public var year: Int?
    /// Código de idioma de tres letras (`spa`, `eng`) o de dos, tal como lo dio la fuente. Puede faltar.
    public var language: String?
    /// `nil` hasta que la fuente lo diga (el Internet Archive lo sabe al pedir el archivo).
    public var format: Format?
    public var sizeBytes: Int64?
    public var coverURL: URL?
    /// El archivo, si ya se sabe de dónde bajarlo. En Z-Library no hay enlace: lo baja el conector.
    public var fileURL: URL?
    /// Lo que la fuente necesita para traerlo: el identificador del Archive, o `id:hash` de Z-Library.
    public var reference: String

    public init(id: String, source: Source, title: String, authors: [String] = [], year: Int? = nil,
                language: String? = nil, format: Format? = nil, sizeBytes: Int64? = nil, coverURL: URL? = nil,
                fileURL: URL? = nil, reference: String) {
        self.id = id; self.source = source; self.title = title; self.authors = authors; self.year = year
        self.language = language; self.format = format; self.sizeBytes = sizeBytes; self.coverURL = coverURL
        self.fileURL = fileURL; self.reference = reference
    }

    /// «Miguel de Cervantes Saavedra», o «Varios autores» si hay más de dos, o vacío.
    public var authorLine: String {
        switch authors.count {
        case 0: ""
        case 1, 2: authors.joined(separator: " y ")
        default: "\(authors[0]) y otros"
        }
    }

    /// El nombre del archivo al guardarlo, sin caracteres que un disco no acepta: «Título - Autor.epub».
    public var fileName: String {
        let base = [title, authors.first].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " - ")
        let clean = base.components(separatedBy: CharacterSet(charactersIn: "/\\:*?\"<>|\n\r\t")).joined(separator: " ")
        let squeezed = clean.split(separator: " ").joined(separator: " ")
        let name = String((squeezed.isEmpty ? "Libro" : squeezed).prefix(120))
        return name + "." + (format ?? .epub).rawValue
    }
}

/// Lo que puede salir mal al buscar o traer un libro, dicho en palabras.
public enum AcquireError: LocalizedError, Equatable, Sendable {
    case offline
    case sourceDown(String)
    case nothingToDownload
    case badLogin
    case notSignedIn
    case mirrorDown
    case quotaSpent
    case failed(String)

    public var errorDescription: String? {
        switch self {
        case .offline: "No hay internet. Cuando vuelva, intenta de nuevo."
        case .sourceDown(let name): "\(name) no respondió. Intenta de nuevo en un rato."
        case .nothingToDownload: "Este libro no trae un archivo que se pueda bajar."
        case .badLogin: "Z-Library no aceptó tu correo o tu contraseña. Revísalos e intenta de nuevo."
        case .notSignedIn: "Tu sesión de Z-Library ya no sirve. Vuelve a conectar tu cuenta en Buscar libros."
        case .mirrorDown: "Z-Library no responde hoy. Sus direcciones cambian seguido: prueba más tarde."
        case .quotaSpent: "Ya no te quedan descargas de Z-Library hoy."
        case .failed(let message): message
        }
    }
}
