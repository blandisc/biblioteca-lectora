import CryptoKit
import Foundation
import ImageIO
import LectoraCore
import UniformTypeIdentifiers
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// Portadas: todo se guarda como `cover.jpg` (lo que espera Calibre) y se lee con caché.
enum CoverImaging {
    /// Cualquier imagen (JPEG, PNG, HEIC…) a JPEG, con el lado mayor limitado.
    static func jpeg(from data: Data, maxPixel: Int = 1600) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return jpeg(from: image)
    }

    static func jpeg(from image: CGImage, quality: Double = 0.88) -> Data? {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }

    #if os(iOS)
    static func jpeg(from image: UIImage) -> Data? { image.jpegData(compressionQuality: 0.88) }
    #else
    static func jpeg(from image: NSImage) -> Data? {
        image.cgImage(forProposedRect: nil, context: nil, hints: nil).flatMap { jpeg(from: $0) }
    }
    #endif

    /// Con tope: sin él, recorrer mil portadas podía guardar más de 1 GB (revisión 4 dic 2026).
    /// Una portada descifrada y el tamaño que se pidió (la imagen puede ser más chica si el archivo lo es).
    private final class Entry {
        let image: CGImage
        let pixels: Int
        let stamp: Stamp?
        init(image: CGImage, pixels: Int, stamp: Stamp?) {
            self.image = image
            self.pixels = pixels
            self.stamp = stamp
        }
    }

    /// iCloud puede sustituir cover.jpg en la misma ruta sin una edición local.
    private struct Stamp: Equatable, Codable {
        let modified: Date?
        let bytes: Int?

        init?(_ url: URL) {
            guard url.isFileURL, let values = CloudFiles.freshValues(url, keys: [.contentModificationDateKey, .fileSizeKey]) else { return nil }
            modified = values.contentModificationDate
            bytes = values.fileSize
        }
    }

    /// Una miniatura por ruta de la biblioteca, independiente de la versión temporal #v.
    /// Se lee antes de consultar iCloud. La copia se sustituye de forma atómica.
    private struct Preview: Codable {
        let stamp: Stamp
        let jpeg: Data
    }

    private static let directory: URL = {
        var local = URL.applicationSupportDirectory.appendingPathComponent("Gabinete/Miniaturas", isDirectory: true)
        try? FileManager.default.createDirectory(at: local, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? local.setResourceValues(values)
        return local
    }()

    private static func destination(_ url: URL) -> URL {
        // iOS cambia el nombre del contenedor al instalar una actualización.
        let home = NSHomeDirectory() + "/"
        let path = url.standardizedFileURL.path
        let identity = path.hasPrefix(home) ? "local/" + String(path.dropFirst(home.count)) : path
        let key = SHA256.hash(data: Data(identity.precomposedStringWithCanonicalMapping.utf8)).map { String(format: "%02x", $0) }.joined()
        return directory.appendingPathComponent(key)
    }

    private static func preview(_ url: URL) -> Preview? {
        guard let bytes = try? Data(contentsOf: destination(url)) else { return nil }
        return try? PropertyListDecoder().decode(Preview.self, from: bytes)
    }

    static func localPreview(_ url: URL) -> CGImage? {
        guard url.isFileURL, let saved = preview(url) else { return nil }
        return thumbnail(of: saved.jpeg)
    }

    static func schedulePreview(_ url: URL) {
        Task.detached(priority: .utility) { refreshPreview(url) }
    }

    static func refreshPreview(_ url: URL) {
        guard url.isFileURL, FileManager.default.fileExists(atPath: url.path),
              CloudFiles.isDownloaded(url), let stamp = Stamp(url),
              preview(url)?.stamp != stamp, let data = try? Data(contentsOf: url, options: .mappedIfSafe),
              let jpeg = jpeg(from: data, maxPixel: defaultPixels), Stamp(url) == stamp,
              let payload = try? PropertyListEncoder().encode(Preview(stamp: stamp, jpeg: jpeg)) else { return }
        try? payload.write(to: destination(url), options: .atomic)
    }

    /// Un solo recorrido, en segundo plano. Las celdas visibles no esperan su turno.
    static func populate(_ urls: [URL]) async {
        for url in urls {
            guard !Task.isCancelled else { return }
            autoreleasepool { refreshPreview(url) }
            await Task.yield()
        }
    }

    /// Solo mientras la celda está visible. Mientras no exista ni el marcador,
    /// no se solicita una descarga ni se intenta abrir un archivo inexistente.
    static func waitForArrival(_ url: URL) async -> Bool {
        var delay = 250
        while !Task.isCancelled {
            if CloudFile.isTaken(url) { return true }
            do { try await Task.sleep(for: .milliseconds(delay)) }
            catch { return false }
            delay = min(delay * 2, 30_000)
        }
        return false
    }

    /// Solo la Mesa y la recomendación, sin adelantar la biblioteca completa.
    static func prepare(_ url: URL?) -> Task<Void, Never>? {
        guard let url else { return nil }
        return Task.detached(priority: .userInitiated) {
            guard !Task.isCancelled, await CloudFiles.ensureDownloaded(url, timeout: Theme.Motion.coverWait),
                  !Task.isCancelled else { return }
            _ = image(at: url)
        }
    }

    private static let cache: NSCache<NSURL, Entry> = {
        let cache = NSCache<NSURL, Entry>()
        cache.totalCostLimit = cacheBytes
        return cache
    }()
    private static let cacheBytes = 120 * 1024 * 1024
    /// El tamaño de siempre (la ficha, la Mesa): el lado mayor, en píxeles.
    static let defaultPixels = 600

    private static func keep(_ image: CGImage, pixels: Int, for url: URL, stamp: Stamp? = nil) {
        cache.setObject(Entry(image: image, pixels: pixels, stamp: stamp), forKey: url as NSURL, cost: image.bytesPerRow * image.height)
    }

    /// Imagen lista para mostrar, reducida a `pixels` (el lado mayor): la cuadrícula pide el tamaño
    /// en que la dibuja, no 600 px por portada (revisión de rendimiento, 7 dic 2026).
    static func image(at url: URL, pixels: Int = defaultPixels) -> CGImage? {
        let stamp = Stamp(url)
        if let entry = cache.object(forKey: url as NSURL) {
            if entry.stamp != stamp { cache.removeObject(forKey: url as NSURL) }
            else if entry.pixels >= pixels { return entry.image }
        }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: pixels,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        keep(image, pixels: pixels, for: url, stamp: stamp)
        return image
    }

    /// La imagen si ya se descifró antes al menos de ese tamaño; nunca toca el disco (se puede llamar al dibujar).
    static func cached(_ url: URL, pixels: Int = 0) -> CGImage? {
        guard let entry = cache.object(forKey: url as NSURL), entry.pixels >= pixels else { return nil }
        return entry.image
    }

    /// El tamaño que pedir para dibujar algo de `points` de alto con esa escala: en escalones, para
    /// que un cambio mínimo de tamaño no vuelva a descifrar.
    static func pixels(forHeight points: CGFloat, scale: CGFloat) -> Int {
        // La primera medición debe cambiar la identidad de la tarea incluso en miniaturas.
        guard points > 0 else { return 0 }
        let step = 120
        let wanted = Int((points * scale).rounded(.up))
        return min(max(step, (wanted + step - 1) / step * step), 1800)
    }

    static func forget(_ url: URL) {
        cache.removeObject(forKey: url as NSURL)
        if url.isFileURL { try? FileManager.default.removeItem(at: destination(url)) }
    }

    /// Portadas de internet que ya bajó la cuadrícula para elegir (auditoría 9, B2): se dibujan y se
    /// guardan con estos bytes, sin bajarlas dos veces.
    /// Con tope, como `cache`: sin él guardaba todas las portadas bajadas mientras la app viviera.
    private static let downloaded: NSCache<NSURL, NSData> = {
        let cache = NSCache<NSURL, NSData>()
        cache.totalCostLimit = downloadedBytes
        return cache
    }()
    private static let downloadedBytes = 40 * 1024 * 1024

    static func remember(_ data: Data, for url: URL) {
        downloaded.setObject(data as NSData, forKey: url as NSURL, cost: data.count)
        if let source = CGImageSourceCreateWithData(data as CFData, nil),
           let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
           let height = props[kCGImagePropertyPixelHeight] as? Int {
            let print = fingerprint(of: source)
            heightsLock.withLock { heights[url] = height; prints[url] = print }
        }
        if cache.object(forKey: url as NSURL) == nil, let image = thumbnail(of: data) {
            keep(image, pixels: defaultPixels, for: url)
        }
    }

    /// El alto en píxeles de una portada bajada, para decir si es grande al elegirla (10 dic 2026).
    static func pixelHeight(_ url: URL) -> Int? { heightsLock.withLock { heights[url] } }
    // NSLock y no Mutex: la app de Mac también corre en macOS 14.
    private static let heightsLock = NSLock()
    nonisolated(unsafe) private static var heights: [URL: Int] = [:]
    nonisolated(unsafe) private static var prints: [URL: UInt64] = [:]

    /// De las portadas que se ven iguales (misma imagen en otro tamaño), solo la más grande, en el orden
    /// de llegada (10 dic 2026: «Google 1 · grande» y «Google 2 · chica» eran la misma portada).
    static func distinct(_ urls: [URL]) -> [URL] {
        let (known, tall) = heightsLock.withLock { (prints, heights) }
        var kept: [URL] = []
        for url in urls {
            guard let mine = known[url],
                  let twin = kept.firstIndex(where: { known[$0].map { ($0 ^ mine).nonzeroBitCount <= 6 } ?? false }) else {
                kept.append(url); continue
            }
            if (tall[url] ?? 0) > (tall[kept[twin]] ?? 0) { kept[twin] = url }
        }
        return kept
    }

    /// Si dos portadas ya bajadas son la misma imagen (en cualquier tamaño).
    static func same(_ a: URL, as b: URL) -> Bool {
        let known = heightsLock.withLock { prints }
        guard let x = known[a], let y = known[b] else { return false }
        return (x ^ y).nonzeroBitCount <= 6
    }

    /// Huella de 64 bits (dHash): la imagen en 9×8 grises, cada bit dice si un punto es más claro que el de
    /// al lado. Dos tamaños de la misma portada dan casi la misma huella.
    private static func fingerprint(of source: CGImageSource) -> UInt64? {
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceThumbnailMaxPixelSize: 64]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        var pixels = [UInt8](repeating: 0, count: 9 * 8)
        guard let context = CGContext(data: &pixels, width: 9, height: 8, bitsPerComponent: 8, bytesPerRow: 9,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        context.interpolationQuality = .medium
        context.draw(image, in: CGRect(origin: .zero, size: Theme.Size.coverPrint))
        var hash: UInt64 = 0
        for row in 0..<8 { for column in 0..<8 where pixels[row * 9 + column] > pixels[row * 9 + column + 1] {
            hash |= 1 << UInt64(row * 8 + column)
        } }
        return hash
    }

    static func remembered(_ url: URL) -> Data? {
        downloaded.object(forKey: url as NSURL) as Data?
    }

    /// La imagen de una portada de internet que ya bajó (nil si no: se baja al dibujarla).
    static func rememberedImage(_ url: URL) -> CGImage? {
        remembered(url) == nil ? nil : cached(url)
    }

    private static func thumbnail(of data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: defaultPixels,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
