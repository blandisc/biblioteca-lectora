#if os(macOS) && GABINETE_PERSONAL
import AppKit
import Foundation
import LectoraCore

/// Z-Library, solo en la versión personal de la Mac (`GABINETE_PERSONAL`): Gabinete no habla con Z-Library por su
/// cuenta. Le pide al programa `zlib` (el que tú instalaste y en el que entraste con tu cuenta) que busque y baje, y
/// recibe lo que dice en JSON. Gabinete nunca ve tu contraseña.
///
/// La app de la Mac vive en una caja cerrada (sandbox): no puede correr cualquier programa. Lo que sí puede es correr
/// un script que tú dejas en su carpeta de scripts (`NSUserUnixTask`). «Preparar» te pide guardar ese script una vez.
@MainActor
final class ZLibraryConnector: CommandRunning, @unchecked Sendable {
    static let shared = ZLibraryConnector()

    static let scriptName = "zlib-gabinete.sh"

    /// El script que Gabinete te pide guardar: solo ajusta el PATH de Homebrew y le pasa todo a `zlib`.
    static let script = """
    #!/bin/zsh
    export PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/go/bin:$PATH"
    exec zlib "$@"
    """

    private var folder: URL? {
        try? FileManager.default.url(for: .applicationScriptsDirectory, in: .userDomainMask, appropriateFor: nil, create: false)
    }

    var scriptURL: URL? { folder?.appendingPathComponent(Self.scriptName) }

    /// Si el script ya está guardado donde la app puede correrlo.
    var isInstalled: Bool { scriptURL.map { FileManager.default.fileExists(atPath: $0.path) } ?? false }

    /// Pide guardar el script en la carpeta de scripts de Gabinete (una vez). Devuelve si quedó listo.
    func install() async -> Bool {
        guard let folder else { return false }
        let panel = NSSavePanel()
        panel.directoryURL = folder
        panel.nameFieldStringValue = Self.scriptName
        panel.message = "Guarda aquí el conector de Z-Library. Es un script de dos líneas que solo le pasa tu búsqueda al programa zlib."
        panel.prompt = "Guardar conector"
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        do {
            try Self.script.write(to: url, atomically: true, encoding: .utf8)  // fuera del Gabinete (script)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
            return isInstalled
        } catch {
            return false
        }
    }

    nonisolated func run(_ arguments: [String]) async throws -> CommandResult {
        let script = await MainActor.run { self.scriptURL }
        guard let script, FileManager.default.fileExists(atPath: script.path) else { throw AcquireError.connectorMissing }
        let task = try NSUserUnixTask(url: script)
        let output = Pipe(), errors = Pipe()
        task.standardOutput = output.fileHandleForWriting
        task.standardError = errors.fileHandleForWriting
        // Leer mientras corre: si no, un resultado grande llena la tubería y el programa se queda esperando.
        async let out = Self.drain(output.fileHandleForReading)
        async let err = Self.drain(errors.fileHandleForReading)
        let status: Int32 = await withCheckedContinuation { continuation in
            task.execute(withArguments: arguments) { error in
                try? output.fileHandleForWriting.close()
                try? errors.fileHandleForWriting.close()
                if let error = error as NSError?, error.domain == NSPOSIXErrorDomain || error.domain == NSCocoaErrorDomain {
                    continuation.resume(returning: Int32(truncatingIfNeeded: error.code == 0 ? 1 : error.code))
                } else {
                    continuation.resume(returning: error == nil ? 0 : 1)
                }
            }
        }
        let data = await out
        let text = String(decoding: await err, as: UTF8.self)
        return CommandResult(status: status, output: data, errorOutput: text)
    }

    private nonisolated static func drain(_ handle: FileHandle) async -> Data {
        await Task.detached { handle.readDataToEndOfFile() }.value
    }
}
#endif
