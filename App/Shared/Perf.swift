import Foundation
import os

/// Marcas de tiempo (signposts) de lo que se siente lento: abrir un libro, pasar página, abrir un
/// PDF o un cómic. Instruments las cuenta en milisegundos y así se compara antes y después
/// (`scripts/rendimiento`). No guardan nada ni salen del aparato.
enum Perf {
    static let signposter = OSSignposter(subsystem: "mx.iracheta.gabinete", category: "Rendimiento")
    nonisolated(unsafe) private static var open: [String: OSSignpostIntervalState] = [:]
    private static let lock = NSLock()

    /// Empieza una medida; si ya había una con ese nombre, la reemplaza.
    static func begin(_ name: StaticString) {
        let state = signposter.beginInterval(name, id: signposter.makeSignpostID())
        lock.withLock { open["\(name)"] = state }
    }

    /// Termina la medida de ese nombre, si había una.
    static func end(_ name: StaticString) {
        guard let state = lock.withLock({ open.removeValue(forKey: "\(name)") }) else { return }
        signposter.endInterval(name, state)
    }
}

