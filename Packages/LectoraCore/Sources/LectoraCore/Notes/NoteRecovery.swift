import CryptoKit
import Foundation

extension NoteFolder {
    /// Copia una versión pendiente en el archivo de recuperación. No reemplaza la nota
    /// activa ni resuelve el conflicto del proveedor. La misma entrega usa la misma ruta.
    @discardableResult
    public func preserveConflict(of file: URL, bytes: Data) throws -> URL {
        let manager = FileManager.default
        guard file.isFileURL, file.pathExtension.lowercased() == Self.fileExtension,
              file.deletingLastPathComponent().standardizedFileURL.path == url.standardizedFileURL.path else {
            throw CocoaError(.fileReadInvalidFileName)
        }
        let name = file.lastPathComponent
        var digest = SHA256()
        digest.update(data: Data(name.precomposedStringWithCanonicalMapping.utf8))
        digest.update(data: Data([0]))
        digest.update(data: bytes)
        let key = digest.finalize().map { String(format: "%02x", $0) }.joined()
        let recovery = try FolderMove.createFolder("Recuperación", in: url)
        let root = url.appendingPathComponent(recovery, isDirectory: true)
        let directory = root.appendingPathComponent(key, isDirectory: true)
        let destination = directory.appendingPathComponent(name)
        guard root.resolvingSymlinksInPath().path == url.resolvingSymlinksInPath().appendingPathComponent(recovery).path else {
            throw CocoaError(.fileWriteNoPermission)
        }
        do {
            try FolderMove.placeNew(directory, empty: true) { temporary in
                let copy = temporary.appendingPathComponent(name)
                try bytes.write(to: copy, options: .atomic)
                guard try Data(contentsOf: copy) == bytes else { throw CocoaError(.fileWriteUnknown) }
            }
        } catch FolderMove.MoveError.occupied {
            // Puede llegar dos veces o desde otro dispositivo. Nunca sobrescribir una
            // copia editada, incompleta o aún sin descargar.
            guard !CloudFile.isPlaceholder(destination) else {
                CloudFile.requestDownload(destination)
                throw NoteFolderError.notDownloaded
            }
            guard manager.fileExists(atPath: destination.path),
                  destination.resolvingSymlinksInPath().path == root.resolvingSymlinksInPath()
                    .appendingPathComponent(key).appendingPathComponent(name).path,
                  try Data(contentsOf: destination) == bytes else { throw FolderMove.MoveError.occupied }
        }
        return destination
    }
}
