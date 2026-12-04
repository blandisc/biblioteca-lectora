import Foundation
import ImageIO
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
    private static let cache: NSCache<NSURL, CGImage> = {
        let cache = NSCache<NSURL, CGImage>()
        cache.totalCostLimit = cacheBytes
        return cache
    }()
    private static let cacheBytes = 120 * 1024 * 1024

    private static func keep(_ image: CGImage, for url: URL) {
        cache.setObject(image, forKey: url as NSURL, cost: image.bytesPerRow * image.height)
    }

    /// Imagen lista para mostrar; se reduce a 600 px para no cargar portadas enormes.
    static func image(at url: URL) -> CGImage? {
        if let cached = cache.object(forKey: url as NSURL) { return cached }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 600,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        keep(image, for: url)
        return image
    }

    /// La imagen si ya se descifró antes; nunca toca el disco (se puede llamar al dibujar).
    static func cached(_ url: URL) -> CGImage? { cache.object(forKey: url as NSURL) }

    static func forget(_ url: URL) {
        cache.removeObject(forKey: url as NSURL)
    }

    /// Portadas de internet que ya bajó la cuadrícula para elegir (auditoría 9, B2): se dibujan y se
    /// guardan con estos bytes, sin bajarlas dos veces.
    private static let downloaded = NSCache<NSURL, NSData>()

    static func remember(_ data: Data, for url: URL) {
        downloaded.setObject(data as NSData, forKey: url as NSURL)
        if cache.object(forKey: url as NSURL) == nil, let image = thumbnail(of: data) {
            keep(image, for: url)
        }
    }

    static func remembered(_ url: URL) -> Data? {
        downloaded.object(forKey: url as NSURL) as Data?
    }

    /// La imagen de una portada de internet que ya bajó (nil si no: se baja al dibujarla).
    static func rememberedImage(_ url: URL) -> CGImage? {
        remembered(url) == nil ? nil : cache.object(forKey: url as NSURL)
    }

    private static func thumbnail(of data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 600,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
