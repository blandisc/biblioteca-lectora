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

    let data: Data
    /// Las imágenes del cómic, ya en orden de páginas.
    public let pages: [Entry]

    public init(data: Data) throws {
        self.data = data
        let entries = try Self.directory(of: data)
        pages = entries
            .filter { entry in
                let name = (entry.name as NSString).lastPathComponent
                return !name.hasPrefix(".") && !entry.name.contains("__MACOSX")
                    && Self.imageKinds.contains((name as NSString).pathExtension.lowercased())
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    public init(url: URL) throws {
        try self.init(data: Data(contentsOf: url, options: .mappedIfSafe))
    }

    /// Los bytes de la imagen de la página `index`.
    public func image(at index: Int) throws -> Data {
        guard pages.indices.contains(index) else { throw Failure.damaged }
        let entry = pages[index]
        let local = entry.headerOffset
        guard data.count >= local + 30, data.uint32(at: local) == 0x04034b50 else { throw Failure.damaged }
        let start = local + 30 + Int(data.uint16(at: local + 26)) + Int(data.uint16(at: local + 28))
        guard start + entry.compressedSize <= data.count else { throw Failure.damaged }
        let stored = data.subdata(in: start..<start + entry.compressedSize)
        switch entry.method {
        case 0: return stored
        case 8: return try Self.inflate(stored, size: entry.size)
        default: throw Failure.unsupported
        }
    }

    static func directory(of data: Data) throws -> [Entry] {
        // El final del índice está en los últimos 64 KB (más el comentario del ZIP).
        let floor = max(0, data.count - 22 - 0xFFFF)
        var end: Int? = nil
        var i = data.count - 22
        while i >= floor {
            if data.uint32(at: i) == 0x06054b50 { end = i; break }
            i -= 1
        }
        guard let end else { throw Failure.notAZip }
        let count = Int(data.uint16(at: end + 10))
        var offset = Int(data.uint32(at: end + 16))
        var entries: [Entry] = []
        for _ in 0..<count {
            guard offset + 46 <= data.count, data.uint32(at: offset) == 0x02014b50 else { throw Failure.damaged }
            let nameLength = Int(data.uint16(at: offset + 28))
            let extra = Int(data.uint16(at: offset + 30))
            let comment = Int(data.uint16(at: offset + 32))
            guard offset + 46 + nameLength <= data.count else { throw Failure.damaged }
            let nameData = data.subdata(in: offset + 46..<offset + 46 + nameLength)
            let name = String(data: nameData, encoding: .utf8) ?? String(decoding: nameData, as: UTF8.self)
            entries.append(Entry(name: name, method: data.uint16(at: offset + 10),
                                 compressedSize: Int(data.uint32(at: offset + 20)), size: Int(data.uint32(at: offset + 24)),
                                 headerOffset: Int(data.uint32(at: offset + 42))))
            offset += 46 + nameLength + extra + comment
        }
        return entries
    }

    static func inflate(_ input: Data, size: Int) throws -> Data {
        guard size > 0 else { return Data() }
        var output = Data(count: size)
        let written = output.withUnsafeMutableBytes { out in
            input.withUnsafeBytes { inp in
                compression_decode_buffer(out.bindMemory(to: UInt8.self).baseAddress!, size,
                                          inp.bindMemory(to: UInt8.self).baseAddress!, input.count, nil, COMPRESSION_ZLIB)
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
