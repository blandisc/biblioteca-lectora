import Foundation

/// Los formatos de un libro (CB-3): el que se lee y los demás de su carpeta.
public enum BookFormat {
    /// Lo que abre el lector de Gabinete: EPUB, MOBI, AZW3 y FB2 en el lector web (foliate), PDF y
    /// CBZ cuadro por cuadro. Lo demás (CBR, DJVU, TXT, DOCX…) se guarda pero no se abre.
    public static let opens: Set<String> = ["epub", "kepub", "mobi", "azw", "azw3", "fb2", "fbz", "pdf", "cbz"]

    /// Por qué no se puede elegir un formato para leer.
    public static let cannotOpen = "Gabinete no abre este formato. Lo guardo para Calibre u otro lector."

    /// ¿Gabinete abre este archivo?
    public static func canOpen(_ fileName: String) -> Bool {
        opens.contains((fileName as NSString).pathExtension.lowercased())
    }

    /// «EPUB», «PDF»: el nombre del formato, por su extensión.
    public static func name(of fileName: String) -> String {
        (fileName as NSString).pathExtension.uppercased()
    }
}

/// Un formato del libro como se enseña en su ficha.
public struct BookFormatOption: Equatable, Sendable, Identifiable {
    /// Nombre del archivo en la carpeta del libro.
    public var fileName: String
    /// «EPUB», «PDF», «AZW3».
    public var name: String
    /// Es el principal del libro (`filePath`).
    public var isMain: Bool
    /// Es el que se abre al leer: el principal o, si ese no se abre, el primero que sí.
    public var opensWhenReading: Bool
    public var canOpen: Bool

    public var id: String { fileName }
}

extension Book {
    /// Ruta del archivo que se abre al leer, relativa a la biblioteca: el principal si Gabinete lo
    /// abre; si no, el primero de los otros formatos que sí; si ninguno, el principal.
    public var readingPath: String? {
        guard let filePath else { return nil }
        if BookFormat.canOpen(filePath) { return filePath }
        let folder = (filePath as NSString).deletingLastPathComponent
        guard let other = extraFiles.first(where: BookFormat.canOpen) else { return filePath }
        return folder.isEmpty ? other : "\(folder)/\(other)"
    }

    /// Cada formato del libro, el principal primero. Vacío si solo tiene uno.
    public var formatOptions: [BookFormatOption] {
        guard let filePath, !extraFiles.isEmpty else { return [] }
        let main = (filePath as NSString).lastPathComponent
        let reading = readingPath.map { ($0 as NSString).lastPathComponent }
        return ([main] + extraFiles).sorted {
            let left = BookFormat.name(of: $0), right = BookFormat.name(of: $1)
            return left == right ? $0 < $1 : left < right
        }.map { file in
            BookFormatOption(fileName: file, name: BookFormat.name(of: file), isMain: file == main,
                             opensWhenReading: file == reading, canOpen: BookFormat.canOpen(file))
        }
    }

    /// El libro con `fileName` (uno de sus otros formatos) como principal: el de antes pasa a los
    /// otros. `nil` si no es de este libro, ya es el que se abre o Gabinete no lo abre.
    public func choosingFormat(_ fileName: String) -> Book? {
        guard let filePath, extraFiles.contains(fileName), BookFormat.canOpen(fileName),
              readingPath.map({ ($0 as NSString).lastPathComponent }) != fileName else { return nil }
        let folder = (filePath as NSString).deletingLastPathComponent
        var book = self
        book.filePath = folder.isEmpty ? fileName : "\(folder)/\(fileName)"
        book.extraFiles = (extraFiles.filter { $0 != fileName } + [(filePath as NSString).lastPathComponent]).sorted()
        return book
    }

    /// ¿Ya tiene un archivo de este formato (por su extensión)?
    public func hasFormat(_ fileName: String) -> Bool {
        let wanted = (fileName as NSString).pathExtension.lowercased()
        return ([filePath].compactMap { $0 } + extraFiles)
            .contains { ($0 as NSString).pathExtension.lowercased() == wanted }
    }
}
