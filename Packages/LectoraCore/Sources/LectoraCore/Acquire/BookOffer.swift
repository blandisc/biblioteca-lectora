import Foundation

/// Un libro que se puede traer a tu Gabinete desde fuera: lo que sale al buscar libros.
///
/// Es solo lo que hace falta para elegir (título, autor, formato) y para traerlo (de dónde). Al llegar, el libro entra
/// por la misma puerta que cualquier archivo que agregas tú, así que sus datos se limpian y se completan como siempre.
public struct BookOffer: Identifiable, Hashable, Sendable, Codable {
    /// De dónde viene. Cada fuente se llama a sí misma; las de la edición personal se definen fuera de este paquete,
    /// así que ni su nombre viaja en la edición de la tienda.
    public struct Source: Hashable, Sendable, Codable {
        public let id: String
        /// Cómo se llama en la pantalla.
        public let title: String
        /// Libros libres (dominio público, licencias abiertas) que se leen y guardan sin pedir permiso.
        public let isFree: Bool

        public init(id: String, title: String, isFree: Bool = true) {
            self.id = id; self.title = title; self.isFree = isFree
        }

        public static let gutenberg = Source(id: "gutenberg", title: "Project Gutenberg")
        public static let internetArchive = Source(id: "internetArchive", title: "Internet Archive")
    }

    public enum Format: String, Sendable, Hashable, Codable {
        case epub, pdf

        /// «EPUB» o «PDF», como se lee en la fila.
        public var label: String { rawValue.uppercased() }

        public init?(extension ext: String) {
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
    /// Lo que la fuente necesita para traerlo: el identificador del Archive, o lo que pida su conector.
    public var reference: String
    /// Los ISBN que la fuente dice (sin guiones), para saber si ya lo tienes antes de bajarlo.
    public var isbns: [String]
    /// La huella SHA-256 del archivo, en hexadecimal, si la fuente la da.
    public var sha256: String?
    public var publisher: String?
    public var pages: Int?
    /// Sinopsis, si la fuente la da (el Internet Archive la trae al pedir el libro).
    public var summary: String?

    public init(id: String, source: Source, title: String, authors: [String] = [], year: Int? = nil,
                language: String? = nil, format: Format? = nil, sizeBytes: Int64? = nil, coverURL: URL? = nil,
                fileURL: URL? = nil, reference: String, isbns: [String] = [], sha256: String? = nil,
                publisher: String? = nil, pages: Int? = nil, summary: String? = nil) {
        self.id = id; self.source = source; self.title = title; self.authors = authors; self.year = year
        self.language = language; self.format = format; self.sizeBytes = sizeBytes; self.coverURL = coverURL
        self.fileURL = fileURL; self.reference = reference
        self.isbns = isbns; self.sha256 = sha256; self.publisher = publisher; self.pages = pages; self.summary = summary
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
    /// Una fuente que sabe explicar por qué falló: causa, qué hacer y un informe que se copia.
    case diagnosed(Diagnosis)
    /// Lo que bajó no es un libro que Gabinete lea (una página de error, un archivo cortado).
    case corrupt
    /// La fuente contestó, pero no con lo que Gabinete espera: cambió su servicio (no es lo mismo que «no hay nada»).
    case unexpected(String)
    /// No cabe en el aparato.
    case noSpace(needed: Int64)
    /// Se bajó a medias y la fuente no lo dejó seguir.
    case interrupted
    case failed(String)

    public var errorDescription: String? {
        switch self {
        case .offline: "No hay internet. Cuando vuelva, intenta de nuevo."
        case .sourceDown(let name): "\(name) no respondió. Intenta de nuevo en un rato."
        case .nothingToDownload: "Este libro no trae un archivo que se pueda bajar."
        case .diagnosed(let diagnosis): diagnosis.summary
        case .corrupt: "Lo que bajó no es un libro completo, así que no lo guardé. Intenta de nuevo."
        case .unexpected(let name): "\(name) contestó algo que Gabinete no entiende: seguramente cambió su servicio. Intenta más tarde."
        case .noSpace(let needed): "No hay espacio para bajarlo: necesita unos \(ByteCountFormatter.string(fromByteCount: needed, countStyle: .file)) libres."
        case .interrupted: "Se cortó la descarga. Intenta de nuevo: sigue donde se quedó."
        case .failed(let message): message
        }
    }
}
