import Foundation

/// EX-B (Fer, 10 dic 2026): explorar lo que ya tienes sin pedirte nada. Arriba, «Para hoy»: un libro que
/// nunca has abierto, elegido al azar y el mismo todo el día («Otro» lo cambia). Debajo, repisas que se arman
/// solas con lo que hay: de un autor, de una década, con más de cien años, en otro idioma. Cambian cada día.
///
/// Todo sale de la fecha y de los libros, sin guardar nada más que cuántas veces tocaste «Otro» hoy: en el
/// iPhone y en la Mac, el mismo día, ves lo mismo.
public enum Discovery {
    /// Lo que el motor necesita de un libro.
    public struct Item: Hashable, Sendable {
        public var id: String
        public var title: String
        public var authors: [String]
        public var language: String?
        public var year: Int?
        public var series: String?
        public var seriesIndex: Double?
        /// Nunca lo has abierto (ni marcado leído).
        public var unopened: Bool
        public var finished: Bool

        public init(id: String, title: String, authors: [String], language: String? = nil, year: Int? = nil,
                    series: String? = nil, seriesIndex: Double? = nil, unopened: Bool, finished: Bool = false) {
            self.id = id; self.title = title; self.authors = authors; self.language = language; self.year = year
            self.series = series; self.seriesIndex = seriesIndex; self.unopened = unopened; self.finished = finished
        }
    }

    public struct Shelf: Hashable, Sendable {
        public enum Kind: String, Hashable, Sendable, CaseIterable { case author, century, decade, language }
        public var kind: Kind
        public var title: String
        public var ids: [String]
        /// Si el pie de cada libro dice su título (en la repisa de un autor, repetir su nombre no dice nada).
        public var showsTitles: Bool { kind == .author }
    }

    /// Libros que hacen falta para armar una repisa: 3, o 2 en una biblioteca chica (10 dic 2026: con 22 libros
    /// casi nunca se armaba ninguna y no se sabía por qué).
    public static let shelfMinimum = 3
    public static let smallLibrary = 40
    public static func minimum(forLibraryOf count: Int) -> Int { count < smallLibrary ? 2 : shelfMinimum }
    public static let shelfMaximum = 12
    /// Repisas que se muestran a la vez: más se volvía otra lista larga.
    public static let shelvesShown = 2

    // MARK: Día

    /// El número de día en el calendario de quien lee: cambia a medianoche, no a las 18:00 por UTC.
    public static func day(_ date: Date, calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: date)
        let parts = calendar.dateComponents([.year, .month, .day], from: start)
        // Días desde una fecha fija contados por fecha, no por segundos: un cambio de horario no lo mueve.
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC") ?? .current
        guard let same = utc.date(from: parts) else { return 0 }
        return Int((same.timeIntervalSince1970 / 86_400).rounded(.down))
    }

    // MARK: Para hoy

    /// Los candidatos de «Para hoy», en el orden del día: el primero es el de hoy y «Otro» avanza.
    /// De una serie solo entra el primer tomo que tengas: sugerir el tomo 7 sin el 1 no ayuda.
    public static func candidates(_ items: [Item], day: Int) -> [Item] {
        let unopened = items.filter { $0.unopened && !$0.finished }
        // De cada serie, el de número más bajo; si ya empezaste o leíste uno de esa serie, ninguno.
        let touchedSeries = Set(items.filter { !$0.unopened || $0.finished }.compactMap { seriesKey($0) })
        var firstOfSeries: [String: Item] = [:]
        var loose: [Item] = []
        for item in unopened {
            guard let key = seriesKey(item) else { loose.append(item); continue }
            if touchedSeries.contains(key) { continue }
            if let kept = firstOfSeries[key], (kept.seriesIndex ?? .infinity) <= (item.seriesIndex ?? .infinity) { continue }
            firstOfSeries[key] = item
        }
        return (loose + firstOfSeries.values).map { (mix(day, $0.id), $0) }
            .sorted { $0.0 != $1.0 ? $0.0 < $1.0 : $0.1.id < $1.1.id }.map(\.1)
    }

    /// El libro de hoy tras tocar «Otro» `skips` veces; al acabarse vuelve a empezar. Nada si no hay sin abrir.
    public static func pick(_ items: [Item], day: Int, skips: Int = 0) -> Item? {
        let list = candidates(items, day: day)
        guard !list.isEmpty else { return nil }
        return list[((skips % list.count) + list.count) % list.count]
    }

    // MARK: Repisas

    /// Las repisas de hoy (hasta `shelvesShown`), sin el libro de «Para hoy». Cada tipo entra con una sola
    /// repisa, la que le toca hoy entre las que se pueden armar; y el orden de los tipos también rota.
    public static func shelves(_ items: [Item], day: Int, currentYear: Int, excluding pickID: String? = nil) -> [Shelf] {
        // Dos copias del mismo libro (mismo título y autor) salen una vez: la que ya empezaste (10 dic 2026).
        let pool = onePerBook(items.filter { $0.id != pickID })
        let shelfMinimum = minimum(forLibraryOf: items.count)
        var options: [Shelf.Kind: [Shelf]] = [:]

        // De un autor: los que tienen varios libros. El nombre como lo escribiste, agrupado sin mayúsculas ni acentos.
        var byAuthor: [String: (name: String, ids: [Item])] = [:]
        for item in pool {
            for name in Set(item.authors.map(clean)) where !name.isEmpty && !unknownAuthor(name) {
                byAuthor[fold(name), default: (name, [])].ids.append(item)
            }
        }
        options[.author] = byAuthor.values.filter { $0.ids.count >= shelfMinimum }
            .map { Shelf(kind: .author, title: "De \($0.name)", ids: order($0.ids, day: day)) }

        // Con más de cien años.
        let old = pool.filter { ($0.year ?? Int.max) <= currentYear - 100 }
        if old.count >= shelfMinimum {
            options[.century] = [Shelf(kind: .century, title: "Con más de cien años", ids: order(old, day: day))]
        }

        // De una década (las de los últimos cien años; las anteriores ya están arriba).
        let byDecade = Dictionary(grouping: pool.filter { ($0.year ?? 0) > currentYear - 100 && ($0.year ?? 0) <= currentYear }) { $0.year! / 10 * 10 }
        options[.decade] = byDecade.filter { $0.value.count >= shelfMinimum }
            .map { Shelf(kind: .decade, title: decadeTitle($0.key), ids: order($0.value, day: day)) }

        // En otro idioma: el que más tienes es «el tuyo» y no se vuelve repisa.
        var codes: [String: String?] = [:]
        let byLanguage = Dictionary(grouping: pool.compactMap { item -> (String, Item)? in
            guard let raw = item.language else { return nil }
            if codes[raw] == nil { codes[raw] = .some(BookLanguage.code(for: raw)) }
            return codes[raw]!.map { ($0, item) }
        }) { $0.0 }
        let main = byLanguage.max { $0.value.count < $1.value.count || ($0.value.count == $1.value.count && $0.key > $1.key) }?.key
        options[.language] = byLanguage.filter { $0.key != main && $0.value.count >= shelfMinimum }
            .map { Shelf(kind: .language, title: "En \(BookLanguage.label(for: $0.key).lowercased())", ids: order($0.value.map(\.1), day: day)) }

        let kinds = Shelf.Kind.allCases.sorted { mix(day, $0.rawValue) < mix(day, $1.rawValue) }
        return kinds.compactMap { kind -> Shelf? in
            guard let list = options[kind], !list.isEmpty else { return nil }
            let sorted = list.sorted { $0.title < $1.title }
            return sorted[day.magnitudeIndex(sorted.count)]
        }
        .prefix(shelvesShown).map { $0 }
    }

    /// «2004» o «2004-05-01» → 2004. Lo que no empiece con un año creíble, nada.
    public static func year(from published: String?) -> Int? {
        guard let text = published?.trimmingCharacters(in: .whitespaces), text.count >= 4,
              let year = Int(text.prefix(4)), (1450...9999).contains(year) else { return nil }
        // Calibre pone «0101-01-01» cuando no sabe la fecha: antes de la imprenta no es un año creíble.
        return year
    }

    // MARK: Por dentro

    static func decadeTitle(_ decade: Int) -> String {
        // «De los años sesenta» se lee mejor que «De los 1960»; fuera del siglo pasado, con número.
        let names = [20: "veinte", 30: "treinta", 40: "cuarenta", 50: "cincuenta", 60: "sesenta", 70: "setenta", 80: "ochenta", 90: "noventa"]
        if decade >= 1920 && decade < 2000, let name = names[decade % 100] { return "De los años \(name)" }
        return "De los años \(decade)"
    }

    /// Sin abrir primero (para eso es explorar), luego en el orden del día.
    private static func order(_ items: [Item], day: Int) -> [String] {
        let keyed = items.map { ($0.finished ? 2 : ($0.unopened ? 0 : 1), mix(day, $0.id), $0.id) }
        let sorted = keyed.sorted { $0.0 != $1.0 ? $0.0 < $1.0 : ($0.1 != $1.1 ? $0.1 < $1.1 : $0.2 < $1.2) }
        var seen = Set<String>()
        return sorted.map(\.2).filter { seen.insert($0).inserted }.prefix(shelfMaximum).map { $0 }
    }

    /// Una por libro: de las copias con el mismo título y primer autor, la más avanzada.
    static func onePerBook(_ items: [Item]) -> [Item] {
        func rank(_ item: Item) -> Int { item.finished ? 2 : (item.unopened ? 0 : 1) }
        var best: [String: Item] = [:]
        var order: [String] = []
        for item in items {
            let key = fold(clean(item.title)) + "|" + fold(clean(item.authors.first ?? ""))
            if let kept = best[key] {
                if rank(item) > rank(kept) || (rank(item) == rank(kept) && item.id < kept.id) { best[key] = item }
            } else { best[key] = item; order.append(key) }
        }
        return order.compactMap { best[$0] }
    }

    private static func seriesKey(_ item: Item) -> String? {
        item.series.map(clean).flatMap { $0.isEmpty ? nil : fold($0) }
    }

    private static func clean(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: spanish)
    }

    private static let spanish = Locale(identifier: "es")

    private static func unknownAuthor(_ name: String) -> Bool {
        ["autor desconocido", "desconocido", "unknown", "anonimo", "anónimo"].contains(fold(name))
    }

    /// Un número estable para (día, texto): FNV-1a de 64 bits más una mezcla final. `hashValue` cambia
    /// en cada arranque y no sirve para que el libro de hoy siga siendo el de hoy.
    static func mix(_ day: Int, _ text: String) -> UInt64 {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in String(day).utf8 { hash = (hash ^ UInt64(byte)) &* 1_099_511_628_211 }
        hash = (hash ^ 124) &* 1_099_511_628_211
        for byte in text.utf8 { hash = (hash ^ UInt64(byte)) &* 1_099_511_628_211 }
        hash ^= hash >> 33; hash = hash &* 0xff51afd7ed558ccd; hash ^= hash >> 33
        return hash
    }
}

private extension Int {
    /// Un índice entre 0 y `count` que avanza uno por día, también con días negativos.
    func magnitudeIndex(_ count: Int) -> Int { ((self % count) + count) % count }
}
