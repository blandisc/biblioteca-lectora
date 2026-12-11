import Foundation

/// Qué mandar a Spotlight: solo lo nuevo o lo que cambió, y qué quitar. Antes se borraba y volvía a indexar toda
/// la biblioteca en cada arranque (con 5000 libros, casi un segundo de trabajo cada vez, 10 dic 2026).
public enum IndexDiff {
    /// Una huella estable de lo que se indexa (FNV-1a de 64 bits): igual en cada arranque, a diferencia de `hashValue`.
    public static func fingerprint(_ parts: [String]) -> UInt64 {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for part in parts {
            for byte in part.utf8 { hash = (hash ^ UInt64(byte)) &* 1_099_511_628_211 }
            hash = (hash ^ 0x1F) &* 1_099_511_628_211
        }
        return hash
    }

    /// Lo que hay que indexar (nuevo o con otra huella) y lo que hay que quitar (ya no está).
    public static func plan(old: [String: UInt64], new: [String: UInt64]) -> (changed: Set<String>, removed: Set<String>) {
        let changed = Set(new.compactMap { old[$0.key] == $0.value ? nil : $0.key })
        let removed = Set(old.keys.filter { new[$0] == nil })
        return (changed, removed)
    }
}
