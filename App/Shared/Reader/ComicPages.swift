import CoreGraphics
import Foundation
import ImageIO
import LectoraCore
import PDFKit

/// Las páginas de un PDF o un CBZ como imágenes, y sus cuadros (CU-1). Todo fuera del hilo de la
/// interfaz: un PDF de cómic pesa decenas de megas.
final class ComicPages: @unchecked Sendable {
    enum Source { case pdf(PDFDocument), cbz(ComicArchive) }

    /// Los formatos que abre el lector de cómics: el PDF no lo sabe leer el lector web.
    static let formats: Set<String> = ["pdf", "cbz"]

    static func opens(_ file: URL) -> Bool { formats.contains(file.pathExtension.lowercased()) }

    private let source: Source
    private let lock = NSLock()
    let count: Int

    init(file: URL) throws {
        if file.pathExtension.lowercased() == "pdf" {
            guard let document = PDFDocument(url: file), document.pageCount > 0 else { throw ComicArchive.Failure.damaged }
            source = .pdf(document)
            count = document.pageCount
        } else {
            let archive = try ComicArchive(url: file)
            guard !archive.pages.isEmpty else { throw ComicArchive.Failure.damaged }
            source = .cbz(archive)
            count = archive.pages.count
        }
    }

    /// La página `index` dibujada a `width` puntos de ancho (en un CBZ, la imagen tal cual).
    func image(_ index: Int, width: CGFloat) -> CGImage? {
        lock.lock(); defer { lock.unlock() }
        switch source {
        case .pdf(let document):
            guard let page = document.page(at: index) else { return nil }
            let box = page.bounds(for: .cropBox)
            guard box.width > 0, box.height > 0 else { return nil }
            let scale = width / box.width
            let size = CGSize(width: (box.width * scale).rounded(), height: (box.height * scale).rounded())
            guard let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                                          bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
            context.setFillColor(CGColor(gray: 1, alpha: 1))
            context.fill(CGRect(origin: .zero, size: size))
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -box.minX, y: -box.minY)
            page.draw(with: .cropBox, to: context)
            return context.makeImage()
        case .cbz(let archive):
            guard let data = try? archive.image(at: index),
                  let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
            return CGImageSourceCreateImageAtIndex(source, 0, nil)
        }
    }

    /// Los cuadros de la página, buscados en una copia chica en grises.
    func panels(_ index: Int) -> [ComicPanel] {
        guard let image = image(index, width: CGFloat(ComicPanelFinder.sampleWidth)) else { return [.wholePage] }
        let width = Int(ComicPanelFinder.sampleWidth)
        let height = max(1, Int((CGFloat(image.height) * CGFloat(width) / CGFloat(image.width)).rounded()))
        var pixels = [UInt8](repeating: .max, count: width * height)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                                          bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            context.draw(image, in: CGRect(origin: .zero, size: CGSize(width: width, height: height)))
            return true
        }
        guard drawn else { return [.wholePage] }
        return ComicPanelFinder.panels(in: GrayPage(width: width, height: height, pixels: pixels))
    }
}
