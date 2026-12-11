import Compression
import Foundation

/// Las páginas de un CBZ (un ZIP de imágenes), sin dependencias: lee el índice del ZIP y saca cada
/// imagen guardada tal cual o comprimida (deflate, con Compression de Apple). Las páginas van en el
/// orden natural de sus nombres («2.jpg» antes que «10.jpg»), como las ordena cualquier lector.
public struct ComicArchive: Sendable {
    public struct Entry: Equatable, Sendable {
        public let name: String
        let method: UInt16
        let compressedSize: Int
        let size: Int
        let headerOffset: Int
    }

    public enum Failure: Error, Equatable { case notAZip, unsupported, damaged }

    static let imageKinds: Set<String> = ["jpg", "jpeg", "png", "gif", "webp", "heic", "avif", "bmp"]

    /// De dónde salen los bytes: un archivo se lee por tramos (AU-3). Antes se abría entero con
    /// `.mappedIfSafe`; un CBZ de 1 GB en iCloud (que no se puede mapear) se cargaba completo en
    /// memoria y la app se cerraba.
    enum Bytes: Sendable {
        case memory(Data)
        case file(URL, length: Int)

        var count: Int {
            switch self {
            case .memory(let data): data.count
            case .file(_, let length): length
            }
        }

        /// Los bytes de `range`, sin leer lo demás.
        func read(_ range: Range<Int>) throws -> Data {
            guard range.lowerBound >= 0, range.upperBound <= count else { throw Failure.damaged }
            switch self {
            case .memory(let data):
                return data.subdata(in: data.startIndex + range.lowerBound..<data.startIndex + range.upperBound)
            case .file(let url, _):
                let handle = try FileHandle(forReadingFrom: url)
                defer { try? handle.close() }
                try handle.seek(toOffset: UInt64(range.lowerBound))
                let read = try handle.read(upToCount: range.count) ?? Data()
                guard read.count == range.count else { throw Failure.damaged }
                return read
            }
        }
    }

    let bytes: Bytes
    /// Las imágenes del cómic, ya en orden de páginas.
    public let pages: [Entry]
    /// La ficha del cómic (ComicInfo.xml, la de ComicRack, Komga y Kavita), si trae una.
    let info: Entry?

    public init(data: Data) throws {
        try self.init(bytes: .memory(data))
    }

    /// Lee solo el índice; cada página se lee después, por su posición en el archivo.
    public init(url: URL) throws {
        let length = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        try self.init(bytes: .file(url, length: length))
    }

    init(bytes: Bytes) throws {
        self.bytes = bytes
        let entries = try Self.directory(of: bytes)
        info = entries.first { ($0.name as NSString).lastPathComponent.lowercased() == "comicinfo.xml" }
        pages = entries
            .filter { entry in
                let name = (entry.name as NSString).lastPathComponent
                return !name.hasPrefix(".") && !entry.name.contains("__MACOSX")
                    && Self.imageKinds.contains((name as NSString).pathExtension.lowercased())
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Hacia dónde se lee según su ficha: `<Manga>YesAndRightToLeft</Manga>` es de derecha a izquierda;
    /// nil si no lo dice (un «Yes» a secas no dice el sentido).
    public var declaredDirection: ComicReadingDirection? {
        guard let info, info.size < Self.infoLimit, let data = try? read(info),
              let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else { return nil }
        guard let start = text.range(of: "<Manga>", options: .caseInsensitive),
              let end = text.range(of: "</Manga>", options: .caseInsensitive, range: start.upperBound..<text.endIndex) else { return nil }
        switch text[start.upperBound..<end.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "yesandrighttoleft": return .rightToLeft
        case "no": return .leftToRight
        default: return nil
        }
    }

    /// Una ficha más grande que esto no es una ficha: no se lee.
    static let infoLimit = 1_000_000

    /// Los bytes de la imagen de la página `index`.
    public func image(at index: Int) throws -> Data {
        guard pages.indices.contains(index) else { throw Failure.damaged }
        return try read(pages[index])
    }

    func read(_ entry: Entry) throws -> Data {
        let local = entry.headerOffset
        guard bytes.count >= local + 30 else { throw Failure.damaged }
        let header = try bytes.read(local..<local + 30)
        guard header.uint32(at: 0) == 0x04034b50 else { throw Failure.damaged }
        let start = local + 30 + Int(header.uint16(at: 26)) + Int(header.uint16(at: 28))
        guard start + entry.compressedSize <= bytes.count else { throw Failure.damaged }
        let stored = try bytes.read(start..<start + entry.compressedSize)
        switch entry.method {
        case 0: return stored
        case 8: return try Self.inflate(stored, size: entry.size)
        default: throw Failure.unsupported
        }
    }

    static func directory(of data: Data) throws -> [Entry] {
        try directory(of: .memory(data))
    }

    /// El índice del ZIP: se leen solo el final del archivo y el directorio central.
    static func directory(of bytes: Bytes) throws -> [Entry] {
        // El final del índice está en los últimos 64 KB (más el comentario del ZIP).
        guard bytes.count >= 22 else { throw Failure.notAZip }
        let tailStart = max(0, bytes.count - 22 - 0xFFFF)
        let tail = try bytes.read(tailStart..<bytes.count)
        var end: Int? = nil
        var i = tail.count - 22
        while i >= 0 {
            if tail.uint32(at: i) == 0x06054b50 { end = i; break }
            i -= 1
        }
        guard let end else { throw Failure.notAZip }
        let count = Int(tail.uint16(at: end + 10))
        let directorySize = Int(tail.uint32(at: end + 12))
        let directoryStart = Int(tail.uint32(at: end + 16))
        guard directoryStart + directorySize <= bytes.count else { throw Failure.damaged }
        let data = try bytes.read(directoryStart..<directoryStart + directorySize)
        var offset = 0
        var entries: [Entry] = []
        for _ in 0..<count {
            guard offset + 46 <= data.count, data.uint32(at: offset) == 0x02014b50 else { throw Failure.damaged }
            let nameLength = Int(data.uint16(at: offset + 28))
            let extra = Int(data.uint16(at: offset + 30))
            let comment = Int(data.uint16(at: offset + 32))
            guard offset + 46 + nameLength <= data.count else { throw Failure.damaged }
            let nameData = data.subdata(in: data.startIndex + offset + 46..<data.startIndex + offset + 46 + nameLength)
            let name = String(data: nameData, encoding: .utf8) ?? String(decoding: nameData, as: UTF8.self)
            entries.append(Entry(name: name, method: data.uint16(at: offset + 10),
                                 compressedSize: Int(data.uint32(at: offset + 20)), size: Int(data.uint32(at: offset + 24)),
                                 headerOffset: Int(data.uint32(at: offset + 42))))
            offset += 46 + nameLength + extra + comment
        }
        return entries
    }

    /// Lo más que puede pesar una página ya descomprimida. Un CBZ dañado (o hecho para tumbar la app)
    /// dice que su página pesa gigas y pedía esa memoria de golpe (P1, 7 dic 2026).
    static let maxPageSize = 200 * 1024 * 1024
    /// Ninguna imagen real se comprime a una milésima de su tamaño.
    static let maxRatio = 1000

    static func inflate(_ input: Data, size: Int) throws -> Data {
        guard size > 0 else { return Data() }
        guard !input.isEmpty, size <= maxPageSize, size <= input.count * maxRatio else { throw Failure.damaged }
        var output = Data(count: size)
        let written = output.withUnsafeMutableBytes { out -> Int in
            input.withUnsafeBytes { inp -> Int in
                guard let destination = out.bindMemory(to: UInt8.self).baseAddress,
                      let source = inp.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(destination, size, source, input.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard written == size else { throw Failure.damaged }
        return output
    }
}

private extension Data {
    func uint16(at i: Int) -> UInt16 {
        guard i >= 0, i + 2 <= count else { return 0 }
        return UInt16(self[startIndex + i]) | UInt16(self[startIndex + i + 1]) << 8
    }

    func uint32(at i: Int) -> UInt32 {
        guard i >= 0, i + 4 <= count else { return 0 }
        return UInt32(uint16(at: i)) | UInt32(uint16(at: i + 2)) << 16
    }
}
