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

    /// DT2: un PDF con texto que se puede seleccionar se lee como documento (página completa); uno de
    /// puras imágenes, como cómic. Un CBZ siempre es cómic.
    var looksLikeDocument: Bool {
        guard case .pdf(let document) = source else { return false }
        let letters = PDFKind.samples(pageCount: document.pageCount).map { index in
            document.page(at: index)?.string?.filter { $0.isLetter }.count ?? 0
        }
        return PDFKind.isDocument(lettersPerSample: letters, pageCount: document.pageCount)
    }

    private let source: Source
    private let lock = NSLock()
    let count: Int

    /// Usa el PDF que ya está abierto: abrirlo otra vez reserva su archivo entero de nuevo, y con un
    /// cómic de varios GB la app se quedaba sin espacio y se cerraba (4 dic 2026).
    init(document: PDFDocument) {
        source = .pdf(document)
        count = document.pageCount
    }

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

    /// Hacia dónde se lee según la ficha del cómic (solo los CBZ la traen).
    var declaredDirection: ComicReadingDirection? {
        if case .cbz(let archive) = source { return archive.declaredDirection }
        return nil
    }

    /// La página `index` dibujada a `width` puntos de ancho. Con `unless`, si ya nadie la quiere cuando
    /// le toca su turno, no se dibuja: antes las páginas que pasaste rápido se dibujaban todas en fila
    /// delante de la que sí querías ver.
    func image(_ index: Int, width: CGFloat, unless flag: CancelFlag? = nil) -> CGImage? {
        lock.lock(); defer { lock.unlock() }
        if flag?.isCancelled == true { return nil }
        switch source {
        case .pdf(let document):
            guard index >= 0, index < count, width.isFinite, width > 0,
                  let page = document.page(at: index) else { return nil }
            // PDFKit devuelve los límites sin girar, pero draw ya aplica el giro y el origen
            // del recorte. Repetir el desplazamiento corta un borde y deja otro en blanco.
            let box = page.bounds(for: .cropBox)
            let source = page.rotation % 180 == 0 ? box.size : CGSize(width: box.height, height: box.width)
            guard source.width.isFinite, source.height.isFinite, source.width > 0, source.height > 0 else { return nil }
            let scale = min(width / source.width, Theme.Reader.comicLongestSide / max(source.width, source.height))
            guard scale.isFinite else { return nil }
            let size = CGSize(width: (source.width * scale).rounded(), height: (source.height * scale).rounded())
            guard size.width > 0, size.height > 0 else { return nil }
            guard let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                                          bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
            context.setFillColor(CGColor(gray: 1, alpha: 1))
            context.fill(CGRect(origin: .zero, size: size))
            context.scaleBy(x: scale, y: scale)
            page.draw(with: .cropBox, to: context)
            return context.makeImage()
        case .cbz(let archive):
            guard let data = try? archive.image(at: index),
                  let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
            // Ya reducida al tamaño que se va a ver: una página de 3000×4500 pesaba 54 MB al abrirse entera.
            // El tope es del lado más largo: se calcula para que el ancho quede en `width` (antes una página
            // parada salía angosta y borrosa, y una tira de webtoon, diminuta).
            let facts = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
            let pw = (facts?[kCGImagePropertyPixelWidth] as? Double) ?? 1, ph = (facts?[kCGImagePropertyPixelHeight] as? Double) ?? 1
            let longest = Double(max(width, 1)) * max(1, ph / max(pw, 1))
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceThumbnailMaxPixelSize: Int(min(longest, Double(Theme.Reader.comicLongestSide))),
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
            ]
            return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        }
    }

    /// Alto entre ancho de cada página de un PDF (vacío en un CBZ: sus imágenes no se abren para saberlo).
    func aspects() -> [CGFloat] {
        lock.lock(); defer { lock.unlock() }
        guard case .pdf(let document) = source else { return [] }
        return (0..<document.pageCount).map { index in
            guard let box = document.page(at: index)?.bounds(for: .cropBox), box.width > 0 else { return 0 }
            return box.height / box.width
        }
    }

    /// Los cuadros de la página, buscados en una copia chica en grises.
    /// nil si la página no se pudo dibujar: eso no cuenta como «sin cuadros».
    func panels(_ index: Int) -> [ComicPanel]? {
        guard let image = image(index, width: CGFloat(ComicPanelFinder.sampleWidth)) else { return nil }
        return Self.panels(in: image)
    }

    /// Los cuadros de una página ya dibujada: se buscan en una copia chica de esa misma imagen, sin
    /// volver a dibujar el PDF (antes cada página se dibujaba dos veces y pasar de página tardaba el doble).
    /// Cómo se ve la página completa: lo dibujado sin márgenes y el color del papel de su orilla (nil si la orilla
    /// no es pareja: dibujo a sangre, el fondo se queda negro).
    struct Look: Sendable, Equatable {
        var content: ComicPanel
        var paper: PaperTone?
    }

    struct PaperTone: Sendable, Equatable { var redShare, greenShare, blueShare: Double }

    /// Los cuadros y los márgenes se calculan sobre la misma muestra.
    private static func sample(_ image: CGImage) -> GrayPage? {
        let width = Int(ComicPanelFinder.sampleWidth)
        let height = max(1, Int((CGFloat(image.height) * CGFloat(width) / CGFloat(image.width)).rounded()))
        var gray = [UInt8](repeating: .max, count: width * height)
        let drawn = gray.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                                          bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            context.interpolationQuality = .low
            context.draw(image, in: CGRect(origin: .zero, size: CGSize(width: width, height: height)))
            return true
        }
        return drawn ? GrayPage(width: width, height: height, pixels: gray) : nil
    }

    static func analyze(_ image: CGImage, panels: [ComicPanel]?, look: Look?) -> ([ComicPanel], Look) {
        if let panels, let look { return (panels, look) }
        let page = sample(image)
        let found = panels ?? page.map(ComicPanelFinder.panels(in:)) ?? [.wholePage]
        let appearance = look ?? Look(content: page.map(ComicPanelFinder.content(in:)) ?? .wholePage,
                                      paper: paperTone(of: image))
        return (found, appearance)
    }

    /// El color promedio de la orilla, si es parejo (en una copia de 120 × 120: más chica, la orilla ya tomaba el dibujo).
    static func paperTone(of image: CGImage) -> PaperTone? {
        let side = 120
        var rgba = [UInt8](repeating: 0, count: side * side * 4)
        let drawn = rgba.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8,
                                          bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drawn else { return nil }
        var samples: [(Double, Double, Double)] = []
        for y in 0..<side { for x in 0..<side where x == 0 || y == 0 || x == side - 1 || y == side - 1 {
            let i = (y * side + x) * 4
            samples.append((Double(rgba[i]) / 255, Double(rgba[i + 1]) / 255, Double(rgba[i + 2]) / 255))
        } }
        let n = Double(samples.count)
        let mean = (samples.map(\.0).reduce(0, +) / n, samples.map(\.1).reduce(0, +) / n, samples.map(\.2).reduce(0, +) / n)
        let spread = samples.map { abs($0.0 - mean.0) + abs($0.1 - mean.1) + abs($0.2 - mean.2) }.reduce(0, +) / n
        return spread < 0.12 ? PaperTone(redShare: mean.0, greenShare: mean.1, blueShare: mean.2) : nil
    }

    static func panels(in image: CGImage) -> [ComicPanel] {
        sample(image).map(ComicPanelFinder.panels(in:)) ?? [.wholePage]
    }
}

extension ComicPlanStore {
    /// Donde la app guarda lo que ya sabe de cada cómic (sus cuadros, si los tiene y dónde ibas).
    static let app = ComicPlanStore(folder: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Comics", isDirectory: true))
}

/// Una bandera para soltar un dibujo pendiente: la tarea que lo pidió se canceló.
final class CancelFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false
    var isCancelled: Bool { lock.lock(); defer { lock.unlock() }; return cancelled }
    func cancel() { lock.lock(); cancelled = true; lock.unlock() }
}

/// DT2: cómo se abre un PDF. Sin elección tuya, lo decide `ComicPages.looksLikeDocument`; desde la
/// ficha («Abrir como») lo corriges y se recuerda para ese libro.
enum PDFReadMode: String, CaseIterable {
    case comic, document

    var name: String { self == .comic ? "Cómic, cuadro por cuadro" : "Documento, página completa" }

    private static func key(_ book: String) -> String { "pdfReadMode." + book }
    static func chosen(for book: String) -> PDFReadMode? {
        UserDefaults.standard.string(forKey: key(book)).flatMap(PDFReadMode.init)
    }
    static func choose(_ mode: PDFReadMode, for book: String) {
        UserDefaults.standard.set(mode.rawValue, forKey: key(book))
    }
}
