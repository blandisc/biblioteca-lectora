import Foundation

/// Corre un programa de la Mac y devuelve lo que escribió. En la app de la Mac es un script de usuario de Apple
/// (`NSUserUnixTask`); en las pruebas, una respuesta escrita a mano. En el iPhone no existe.
public protocol CommandRunning: Sendable {
    func run(_ arguments: [String]) async throws -> CommandResult
}

public struct CommandResult: Sendable, Equatable {
    public var status: Int32
    public var output: Data
    public var errorOutput: String
    public init(status: Int32, output: Data, errorOutput: String = "") {
        self.status = status; self.output = output; self.errorOutput = errorOutput
    }
}

/// Z-Library, a través de `zlib` (github.com/heartleo/zlib), el programa de terminal que ya tienes instalado en la Mac.
///
/// Gabinete nunca ve tu contraseña: la sesión se abre una vez en la Terminal (`zlib login`) y la guarda `zlib`. Gabinete
/// solo le pide buscar y bajar, y lee su respuesta en JSON. Solo en la versión personal y solo en la Mac.
public struct ZLibraryCLI: BookSearching {
    public var source: BookOffer.Source { .zlibrary }
    let runner: CommandRunning

    public init(runner: CommandRunning) { self.runner = runner }

    public func search(_ query: String) async throws -> [BookOffer] {
        let result = try await runner.run(["search", query, "--json", "--count", "20", "--ext", "epub", "--ext", "pdf"])
        try Self.check(result)
        return try Self.parseSearch(result.output)
    }

    /// Baja el libro a `directory` (que debe existir) y devuelve el archivo.
    public func download(_ offer: BookOffer, into directory: URL) async throws -> URL {
        let result = try await runner.run(["download", offer.reference, "--dir", directory.path, "--json", "--no-embed"])
        try Self.check(result)
        guard let object = try? JSONSerialization.jsonObject(with: result.output) as? [String: Any],
              let path = object["path"] as? String, !path.isEmpty else {
            throw AcquireError.failed("Z-Library no dijo dónde guardó el libro.")
        }
        return URL(fileURLWithPath: path)
    }

    /// Cuántas descargas te quedan hoy, si Z-Library lo dice. `nil` cuando no se sabe (cero no significa «ya no hay»).
    public func remainingDownloads() async -> Int? {
        guard let result = try? await runner.run(["profile", "--json"]), result.status == 0,
              let object = try? JSONSerialization.jsonObject(with: result.output) as? [String: Any],
              (object["quota_known"] as? Bool) == true else { return nil }
        return Self.int(object["daily_remaining"])
    }

    /// Las salidas de `zlib` que no son éxito, en palabras (ver «Exit codes» de su documentación).
    static func check(_ result: CommandResult) throws {
        switch result.status {
        case 0: return
        case 3: throw AcquireError.notSignedIn
        case 4: throw AcquireError.mirrorDown
        case 130: throw CancellationError()
        default:
            let text = result.errorOutput.lowercased()
            if text.contains("quota") || text.contains("limit") || text.contains("download") && text.contains("today") {
                throw AcquireError.quotaSpent
            }
            throw AcquireError.failed("Z-Library no pudo con esto. Intenta de nuevo más tarde.")
        }
    }

    static func parseSearch(_ data: Data) throws -> [BookOffer] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let books = root["books"] as? [[String: Any]] else {
            throw AcquireError.failed("Z-Library respondió algo que no entiendo.")
        }
        return books.compactMap { book in
            guard let reference = book["id"] as? String, reference.contains(":"),
                  let title = (book["name"] as? String) ?? (book["title"] as? String), !title.isEmpty else { return nil }
            let format = (book["extension"] as? String).flatMap(BookOffer.Format.init(extension:))
            guard format != nil else { return nil } // solo lo que Gabinete sabe leer
            let authors: [String]
            if let list = book["authors"] as? [String] { authors = list }
            else if let text = book["authors"] as? String { authors = text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } }
            else { authors = [] }
            return BookOffer(
                id: "zlibrary:\(reference)", source: .zlibrary, title: title, authors: authors.filter { !$0.isEmpty },
                year: int(book["year"]), language: book["language"] as? String, format: format,
                sizeBytes: int64(book["size"]), coverURL: (book["cover"] as? String).flatMap(URL.init(string:)),
                reference: reference)
        }
    }

    static func int(_ value: Any?) -> Int? {
        if let number = value as? Int { return number }
        if let text = value as? String { return Int(text.filter(\.isNumber)) }
        return (value as? Double).map(Int.init)
    }

    /// El tamaño puede llegar en bytes (número) o como texto («2.1 MB»): se entiende de las dos maneras.
    static func int64(_ value: Any?) -> Int64? {
        if let number = value as? Int64 { return number }
        if let number = value as? Int { return Int64(number) }
        guard let text = value as? String else { return nil }
        let lower = text.lowercased().trimmingCharacters(in: .whitespaces)
        let digits = lower.filter { $0.isNumber || $0 == "." }
        guard let amount = Double(digits) else { return nil }
        let factor: Double = lower.contains("gb") ? 1_000_000_000 : lower.contains("mb") ? 1_000_000
            : lower.contains("kb") ? 1_000 : 1
        return Int64(amount * factor)
    }
}
