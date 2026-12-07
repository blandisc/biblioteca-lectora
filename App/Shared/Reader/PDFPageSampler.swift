import CoreGraphics
import Foundation

/// Dibuja hojas chicas de un PDF fuera del hilo de la pantalla: miniaturas de la barra de abajo y las
/// muestras para buscar cuadros. Abre su propia copia ligera (`CGPDFDocument`, que lee del archivo según
/// necesita) para no tocar el `PDFDocument` que se ve, que PDFKit no deja dibujar desde dos hilos. Antes
/// todo esto pasaba en el hilo de la pantalla y la tarjeta «Aa» y la barra se congelaban (6 dic 2026).
final class PDFPageSampler: @unchecked Sendable {
    private let document: CGPDFDocument
    private let lock = NSLock()

    init?(url: URL) {
        guard let document = CGPDFDocument(url as CFURL), document.numberOfPages > 0 else { return nil }
        self.document = document
    }

    /// La hoja `index` (desde 0) a `width` puntos de ancho, sobre blanco.
    func image(_ index: Int, width: CGFloat) -> CGImage? {
        lock.lock(); defer { lock.unlock() }
        guard let page = document.page(at: index + 1) else { return nil }
        let box = page.getBoxRect(.cropBox)
        let turned = page.rotationAngle % 180 != 0
        let source = turned ? CGSize(width: box.height, height: box.width) : box.size
        guard source.width > 0, source.height > 0 else { return nil }
        let pixelsWide = Int(width.rounded()), pixelsHigh = max(1, Int((width * source.height / source.width).rounded()))
        guard pixelsWide > 0, let context = CGContext(data: nil, width: pixelsWide, height: pixelsHigh, bitsPerComponent: 8,
                                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        let target = CGRect(x: 0, y: 0, width: pixelsWide, height: pixelsHigh)
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(target)
        // La hoja cabe en el lienzo: escala y gira como la muestra PDFKit.
        let scale = CGFloat(pixelsWide) / source.width
        context.translateBy(x: target.midX, y: target.midY)
        context.rotate(by: -CGFloat(page.rotationAngle) * .pi / 180)
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -box.midX, y: -box.midY)
        context.drawPDFPage(page)
        return context.makeImage()
    }
}
