import Foundation

/// ¿Cabe? Antes de añadir un libro o mover el Gabinete se mira el espacio libre del aparato
/// (AU-3, 9 dic 2026). Sin esto, con el iPhone lleno la copia fallaba a medias y el aviso era
/// un error del sistema en inglés.
public enum StorageCheck {
    /// Lo que se deja libre siempre: el sistema y las demás apps también lo necesitan.
    public static let reserve: Int64 = 50 * 1_000_000

    /// Cuánto falta para `needed` bytes (con la reserva), o `nil` si cabe. Sin saber cuánto hay
    /// libre (`available == nil`) no se frena: mejor intentarlo que bloquear por una duda.
    public static func shortfall(needed: Int64, available: Int64?) -> Int64? {
        guard let available else { return nil }
        let missing = needed + reserve - available
        return missing > 0 ? missing : nil
    }

    /// «300 MB» o «1.2 GB», redondeado hacia arriba: nunca dice que falta menos de lo que falta.
    public static func amount(_ bytes: Int64) -> String {
        let megabytes = (bytes + 999_999) / 1_000_000
        guard megabytes >= 1_000 else { return "\(max(megabytes, 1)) MB" }
        let tenths = (bytes + 99_999_999) / 100_000_000
        return tenths % 10 == 0 ? "\(tenths / 10) GB" : "\(tenths / 10).\(tenths % 10) GB"
    }

    /// «Te faltan 300 MB para agregar este libro. Libera espacio en este aparato y vuelve a intentarlo.»
    public static func addBookMessage(missing: Int64) -> String {
        "Te faltan \(amount(missing)) para agregar este libro. Libera espacio en este aparato y vuelve a intentarlo."
    }

    public static func moveCabinetMessage(missing: Int64) -> String {
        "Te faltan \(amount(missing)) para mover tu Gabinete aquí. Libera espacio en este aparato y vuelve a intentarlo. Tu Gabinete sigue donde estaba."
    }

    /// El espacio libre para lo importante (lo que el usuario pidió) en el disco de `url`.
    public static func available(at url: URL) -> Int64? {
        var probe = url
        // La carpeta puede no existir todavía: se pregunta por la primera que sí.
        while !FileManager.default.fileExists(atPath: probe.path), probe.pathComponents.count > 1 {
            probe = probe.deletingLastPathComponent()
        }
        #if os(Linux)
        return (try? probe.resourceValues(forKeys: [.volumeAvailableCapacityKey]).volumeAvailableCapacity).map(Int64.init)
        #else
        return try? probe.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]).volumeAvailableCapacityForImportantUsage
        #endif
    }

    /// Lo que ocupan los archivos de una carpeta (o un archivo), sumados.
    public static func size(of url: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [.fileSizeKey, .isRegularFileKey]
        guard let values = try? url.resourceValues(forKeys: keys) else { return 0 }
        if values.isRegularFile == true { return Int64(values.fileSize ?? 0) }
        var total: Int64 = 0
        let items = FileManager.default.enumerator(at: url, includingPropertiesForKeys: Array(keys))
        while let item = items?.nextObject() as? URL {
            if let file = try? item.resourceValues(forKeys: keys), file.isRegularFile == true { total += Int64(file.fileSize ?? 0) }
        }
        return total
    }
}
