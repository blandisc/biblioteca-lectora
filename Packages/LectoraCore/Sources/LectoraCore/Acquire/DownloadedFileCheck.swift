import CryptoKit
import Foundation

/// Revisa lo que bajó antes de dejarlo entrar al Gabinete: que sea de verdad un libro (y no la página de error de un
/// espejo con un nombre de libro) y, si la fuente dio su huella, que sea el archivo que se anunciaba.
///
/// Lo que cuenta como «no es un libro» es lo que se puede afirmar sin dudar: un EPUB es un zip («PK») y un PDF
/// empieza con «%PDF». La huella SHA-256 se compara y se informa, pero una diferencia sola no bloquea: la fuente puede
/// haber vuelto a empaquetar el archivo, y perder un libro bueno es peor que dejar pasar uno distinto.
public enum DownloadedFileCheck {
    public struct Verdict: Equatable, Sendable {
        /// Tiene la forma de un EPUB o de un PDF.
        public let looksLikeBook: Bool
        /// `nil` si la fuente no dio huella; si la dio, si coincide.
        public let hashMatches: Bool?
        /// La huella del archivo, en hexadecimal.
        public let sha256: String
    }

    public static func inspect(_ file: URL, format: BookOffer.Format?, expectedSHA256: String?) throws -> Verdict {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        let head = try handle.read(upToCount: 1024) ?? Data()
        let isZip = head.starts(with: [0x50, 0x4B, 0x03, 0x04])
        let isPDF = head.range(of: Data("%PDF".utf8)) != nil
        let looks: Bool
        switch format {
        case .epub?: looks = isZip
        case .pdf?: looks = isPDF
        case nil: looks = isZip || isPDF
        }
        var hasher = SHA256()
        hasher.update(data: head)
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty { hasher.update(data: chunk) }
        let hex = hasher.finalize().map { String(format: "%02x", $0) }.joined()
        let matches = expectedSHA256.map { $0.lowercased() == hex }
        return Verdict(looksLikeBook: looks, hashMatches: matches, sha256: hex)
    }
}
