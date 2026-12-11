import Foundation

/// Lee una línea del registro sin `JSONDecoder`. Con 60 000 cambios (5000 libros), el decodificador de Swift
/// se llevaba casi todo el arranque del iPhone (10 dic 2026): cada línea le cuesta lo mismo, por chica que
/// sea. Este lector recorre los bytes una vez. Da exactamente lo que daría `JSONDecoder`; ante cualquier
/// forma rara (un entero con decimales, una clave repetida, un texto mal escrito) devuelve `nil` y quien
/// llama usa el camino de siempre, así que nunca lee distinto.
enum FastChange {
    static func decode(_ line: Data.SubSequence) -> Change? {
        line.withUnsafeBytes { raw -> Change? in
            var reader = Reader(bytes: raw.bindMemory(to: UInt8.self))
            guard case .object(let object)? = reader.document(), let fields = reader.integers else { return nil }
            guard case .string(let idText)? = object["id"], let id = UUID(uuidString: idText),
                  case .string(let entityText)? = object["entity"], let entity = EntityKind(rawValue: entityText),
                  case .string(let entityIDText)? = object["entityID"], let entityID = UUID(uuidString: entityIDText),
                  case .string(let field)? = object["field"],
                  case .object(let clock)? = object["hlc"], case .string(let node)? = clock["node"],
                  let wall = fields["wallMillis"], let counter = fields["counter"].flatMap(UInt32.init(exactly:)),
                  let value = object["value"] else { return nil }
            return Change(id: id, hlc: HLC(wallMillis: wall, counter: counter, node: node),
                          entity: entity, entityID: entityID, field: field, value: value)
        }
    }

    /// Un lector de JSON por bytes, de una pasada. Solo lo que el registro necesita, con las reglas de JSON.
    struct Reader {
        let bytes: UnsafeBufferPointer<UInt8>
        var at = 0
        /// Los enteros de `hlc` tal como se escribieron (sin punto ni exponente), por nombre; `nil` si alguno no lo era.
        var integers: [String: Int64]? = [:]

        init(bytes: UnsafeBufferPointer<UInt8>) { self.bytes = bytes }

        mutating func document() -> JSONValue? {
            guard let value = value(key: nil) else { return nil }
            skipSpace()
            return at == bytes.count ? value : nil
        }

        private mutating func skipSpace() {
            while at < bytes.count, [32, 9, 10, 13].contains(bytes[at]) { at += 1 }
        }

        private mutating func value(key: String?) -> JSONValue? {
            skipSpace()
            guard at < bytes.count else { return nil }
            switch bytes[at] {
            case UInt8(ascii: "{"): return object()
            case UInt8(ascii: "["): return array()
            case UInt8(ascii: "\""): return string().map(JSONValue.string)
            case UInt8(ascii: "t"): return literal("true", .bool(true))
            case UInt8(ascii: "f"): return literal("false", .bool(false))
            case UInt8(ascii: "n"): return literal("null", .null)
            default: return number(key: key)
            }
        }

        private mutating func literal(_ word: StaticString, _ value: JSONValue) -> JSONValue? {
            let count = word.utf8CodeUnitCount
            guard at + count <= bytes.count else { return nil }
            for index in 0..<count where bytes[at + index] != word.utf8Start[index] { return nil }
            at += count
            return value
        }

        private mutating func object() -> JSONValue? {
            at += 1
            var values: [String: JSONValue] = [:]
            skipSpace()
            if at < bytes.count, bytes[at] == UInt8(ascii: "}") { at += 1; return .object(values) }
            while true {
                skipSpace()
                guard at < bytes.count, bytes[at] == UInt8(ascii: "\""), let key = string() else { return nil }
                skipSpace()
                guard at < bytes.count, bytes[at] == UInt8(ascii: ":") else { return nil }
                at += 1
                guard let item = value(key: key), values.updateValue(item, forKey: key) == nil else { return nil }
                skipSpace()
                guard at < bytes.count else { return nil }
                if bytes[at] == UInt8(ascii: ",") { at += 1; continue }
                if bytes[at] == UInt8(ascii: "}") { at += 1; return .object(values) }
                return nil
            }
        }

        private mutating func array() -> JSONValue? {
            at += 1
            var values: [JSONValue] = []
            skipSpace()
            if at < bytes.count, bytes[at] == UInt8(ascii: "]") { at += 1; return .array(values) }
            while true {
                guard let item = value(key: nil) else { return nil }
                values.append(item)
                skipSpace()
                guard at < bytes.count else { return nil }
                if bytes[at] == UInt8(ascii: ",") { at += 1; continue }
                if bytes[at] == UInt8(ascii: "]") { at += 1; return .array(values) }
                return nil
            }
        }

        private mutating func number(key: String?) -> JSONValue? {
            let start = at
            var integral = true
            if at < bytes.count, bytes[at] == UInt8(ascii: "-") { at += 1 }
            let digits = at
            while at < bytes.count {
                let byte = bytes[at]
                if byte >= 48 && byte <= 57 { at += 1; continue }
                if byte == UInt8(ascii: ".") || byte == UInt8(ascii: "e") || byte == UInt8(ascii: "E")
                    || byte == UInt8(ascii: "+") || (byte == UInt8(ascii: "-") && at > digits) { integral = false; at += 1; continue }
                break
            }
            guard at > digits else { return nil }
            // Sin ceros a la izquierda («01»), que JSON no admite.
            if at - digits > 1, bytes[digits] == 48, integral { return nil }
            let text = String(decoding: UnsafeBufferPointer(rebasing: bytes[start..<at]), as: UTF8.self)
            guard let double = Double(text), double.isFinite else { return nil }
            if key == "wallMillis" || key == "counter" {
                if integral, let whole = Int64(text) { integers?[key!] = whole } else { integers = nil }
            }
            return .number(double)
        }

        private mutating func string() -> String? {
            at += 1
            let start = at
            // Lo común: sin escapes, se copia de un jalón.
            while at < bytes.count {
                let byte = bytes[at]
                if byte == UInt8(ascii: "\"") {
                    let text = Self.utf8(UnsafeBufferPointer(rebasing: bytes[start..<at]))
                    at += 1
                    return text
                }
                if byte == UInt8(ascii: "\\") { break }
                if byte < 0x20 { return nil }
                at += 1
            }
            var scalars = Array(UnsafeBufferPointer(rebasing: bytes[start..<at]))
            while at < bytes.count {
                let byte = bytes[at]
                if byte == UInt8(ascii: "\"") {
                    at += 1
                    return scalars.withUnsafeBufferPointer { Self.utf8($0) }
                }
                if byte < 0x20 { return nil }
                guard byte == UInt8(ascii: "\\") else { scalars.append(byte); at += 1; continue }
                at += 1
                guard at < bytes.count else { return nil }
                let escape = bytes[at]
                at += 1
                switch escape {
                case UInt8(ascii: "\""), UInt8(ascii: "\\"), UInt8(ascii: "/"): scalars.append(escape)
                case UInt8(ascii: "b"): scalars.append(8)
                case UInt8(ascii: "f"): scalars.append(12)
                case UInt8(ascii: "n"): scalars.append(10)
                case UInt8(ascii: "r"): scalars.append(13)
                case UInt8(ascii: "t"): scalars.append(9)
                case UInt8(ascii: "u"):
                    guard var code = hex4() else { return nil }
                    if (0xD800...0xDBFF).contains(code) {
                        guard at + 1 < bytes.count, bytes[at] == UInt8(ascii: "\\"), bytes[at + 1] == UInt8(ascii: "u") else { return nil }
                        at += 2
                        guard let low = hex4(), (0xDC00...0xDFFF).contains(low) else { return nil }
                        code = 0x10000 + ((code - 0xD800) << 10) + (low - 0xDC00)
                    } else if (0xDC00...0xDFFF).contains(code) { return nil }
                    guard let scalar = Unicode.Scalar(code) else { return nil }
                    scalars.append(contentsOf: Array(String(Character(scalar)).utf8))
                default: return nil
                }
            }
            return nil
        }

        /// Texto en UTF-8 válido, o nada (como `JSONDecoder`, que no acepta bytes rotos).
        private static func utf8(_ buffer: UnsafeBufferPointer<UInt8>) -> String? {
            let text = String(decoding: buffer, as: UTF8.self)
            return text.utf8.elementsEqual(buffer) ? text : nil
        }

        private mutating func hex4() -> UInt32? {
            guard at + 4 <= bytes.count else { return nil }
            var code: UInt32 = 0
            for _ in 0..<4 {
                let byte = bytes[at]
                let digit: UInt8
                switch byte {
                case 48...57: digit = byte - 48
                case 65...70: digit = byte - 55
                case 97...102: digit = byte - 87
                default: return nil
                }
                code = code << 4 | UInt32(digit)
                at += 1
            }
            return code
        }
    }
}
