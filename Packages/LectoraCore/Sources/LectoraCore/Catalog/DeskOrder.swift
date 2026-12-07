import Foundation

/// El orden de «En la mesa» cuando lo acomodas arrastrando (1 dic 2026). Qué libros van en la Mesa
/// lo siguen diciendo los recientes; el orden es tuyo: lo que acomodaste conserva su lugar y lo que
/// llega nuevo va primero, como lo último que dejas sobre una pila.
public enum DeskOrder {
    /// Los libros de la Mesa en tu orden: primero los que aún no acomodaste (en su orden de recientes),
    /// después los acomodados, como los dejaste.
    public static func arrange<Item>(_ items: [Item], id: (Item) -> String, order: [String]) -> [Item] {
        var rank: [String: Int] = [:]
        for (index, key) in order.enumerated() where rank[key] == nil { rank[key] = index }
        let fresh = items.filter { rank[id($0)] == nil }
        let placed = items.filter { rank[id($0)] != nil }.sorted { rank[id($0)]! < rank[id($1)]! }
        return fresh + placed
    }

    /// Lo que ves después de soltar: `moving` sale de donde estaba y entra antes de `target`
    /// (al final si es `nil` o ya no está). Lo que no está en la Mesa no se mueve ni se inventa.
    public static func move(_ shown: [String], moving: [String], before target: String?) -> [String] {
        let moved = shown.filter { moving.contains($0) }
        var rest = shown.filter { !moving.contains($0) }
        let index = target.flatMap { rest.firstIndex(of: $0) } ?? rest.endIndex
        rest.insert(contentsOf: moved, at: index)
        return rest
    }

    /// Lo que va «En la mesa»: primero lo que fijaste (aunque haga mucho que no lo abres) y luego
    /// lo último que abriste, sin repetir, hasta `limit`. `opened` ya viene del más reciente al más viejo.
    public static func pick<Item>(opened: [Item], pinned: [Item], id: (Item) -> String, limit: Int) -> [Item] {
        var seen = Set<String>()
        var out: [Item] = []
        for item in pinned + opened where out.count < limit && seen.insert(id(item)).inserted { out.append(item) }
        return out
    }
}
