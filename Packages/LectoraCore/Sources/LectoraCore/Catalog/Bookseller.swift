import Foundation

/// El librero solo trabaja con fichas locales. Las estrellas importadas nunca son una señal.
public enum Bookseller {
    public static let preferenceLimit = 5
    public static let savedShelf = "Para después"

    public struct Record: Sendable {
        let item: Discovery.Item
        let genres: [String]
        let saved: Bool
        let reading: Bool
        let summary: String
        let recent: Date?
        public init(_ item: Discovery.Item, genres: [String] = [], saved: Bool = false,
                    reading: Bool = false, recent: Date? = nil, summary: String = "") {
            self.summary = summary
            self.item = item
            self.genres = genres
            self.saved = saved
            self.reading = reading
            self.recent = recent
        }
    }

    public struct Table: Sendable, Equatable {
        public let title: String
        public let question: String
        public let ids: [String]
    }

    public struct Choice: Sendable {
        public let id: String
        public let reason: String
    }

    public struct Plan: Sendable {
        public let choices: [Choice]
        public let tables: [Table]
    }

    /// Semillas editoriales bilingües. El título se compara por palabras completas.
    private static let themes: [(String, String, [String])] = [
        ("Mundos sin salida", "¿Qué pasa cuando el lugar donde vives parece no tener fin?",
         ["biblioteca de babel", "library of babel", "piranesi", "biblioteca de la medianoche", "midnight library", "breve estancia en el infierno", "short stay in hell", "house of leaves", "casa de hojas"]),
        ("¿Qué sostiene el poder?", "De la vida en comunidad a los incentivos de quienes gobiernan.",
         ["democracia", "democracy", "dictator", "authoritarianism", "dictadura", "autoritarismo", "tyranny"]),
        ("El costo de elegir", "¿Cuándo tener más opciones empieza a jugar en contra?",
         ["thinking fast and slow", "thinking in systems", "decisions", "decisiones", "elegir", "choices", "dedicated", "paradox of choice"]),
        ("Diseñar lo invisible", "¿Qué decisiones hay detrás de un producto que parece sencillo?",
         ["design", "diseno", "usabilidad", "usability", "ux", "creative selection"]),
        ("Cómo cambia el mundo", "Distintas escalas para entender el pasado y sus consecuencias.",
         ["historia del mundo", "world history", "civilization", "civilizacion", "imperio", "empire"])
    ]

    private struct Profile {
        let record: Record
        let topics: Set<Int>
        let authors: Set<String>
        let genres: Set<String>
        var note: String?
        init(_ record: Record) {
            self.record = record
            let mainTitle = record.item.title.prefix { $0 != "(" && $0 != ":" }
            let words = " " + LibraryQuery.fold(String(mainTitle)).split { !$0.isLetter }.joined(separator: " ") + " "
            topics = Set(themes.indices.filter { i in
                themes[i].2.contains { words.contains(" " + $0 + " ") }
            })
            authors = Set(record.item.authors.map(LibraryQuery.fold)).subtracting(["", "autor desconocido", "unknown", "anonimo"])
            if words.contains(" piranesi "), authors.contains(where: { $0.contains("clarke") }) {
                note = "Prueba una casa de salas interminables. Con su habitante irás descubriendo qué clase de mundo es ese."
            } else if words.contains(" biblioteca de babel "), authors.contains(where: { $0.contains("borges") }) {
                note = "Borges plantea una pregunta en pocas páginas. ¿Cómo encontrar algo verdadero entre todos los libros posibles?"
            } else if words.contains(" biblioteca de la medianoche "), authors.contains(where: { $0.contains("haig") }) {
                note = "En esta biblioteca, cada libro permite probar una vida distinta. Una forma de explorar el arrepentimiento."
            } else if words.contains(" dedicated "), authors.contains(where: { $0.contains("davis") }) {
                note = "Cuando siempre hay otra opción disponible, ¿qué te hace comprometerte con una?"
            } else if words.contains(" twilight of democracy "), authors.contains(where: { $0.contains("applebaum") }) {
                note = "Applebaum empieza por sus propios amigos. ¿Cómo acabaron en bandos opuestos?"
            }
            genres = Set(record.genres.map(LibraryQuery.fold)).subtracting([""])
        }
    }

    public static func plan(_ records: [Record], day: Int, postponed: Set<String> = [], seen: [String: Int] = [:],
                            shownTables: [String: Int] = [:], preferred: Set<String> = [], index ready: Index? = nil) -> Plan {
        let index = ready ?? Index(records)
        let byID = Dictionary(records.map { ($0.item.id, $0) }, uniquingKeysWith: { first, _ in first })
        let savedIDs = Set(records.filter(\.saved).map { $0.item.id })
        let unique = Discovery.onePerBook(records.map { record in
            var item = record.item
            if savedIDs.contains(item.id) { item.unopened = false }
            return item
        })
        let available = Discovery.candidates(unique, day: day).compactMap { byID[$0.id] }
        // Reservar espacio para ambas señales aunque el estante de pendientes sea enorme.
        let signals = records.filter { $0.saved || $0.reading }.sorted {
            if $0.recent != $1.recent { return ($0.recent ?? .distantPast) > ($1.recent ?? .distantPast) }
            return $0.item.id < $1.item.id
        }
        let reading = signals.filter(\.reading).prefix(6)
        let saved = signals.filter { $0.saved && !$0.reading }.sorted {
            Discovery.mix(day, $0.item.id) < Discovery.mix(day, $1.item.id)
        }.prefix(6)
        let anchors = (Array(reading) + saved).map(Profile.init)
        let favorites = preferred.sorted().compactMap { byID[$0] }.prefix(preferenceLimit).map(Profile.init)
        var groups = Array(repeating: [String](), count: themes.count)
        var ranked: [(order: Int, score: Int, source: String, choice: Choice)] = []
        for (order, record) in available.enumerated() {
            if Task.isCancelled { break }
            let item = record.item

            let profile = Profile(record)
            for i in profile.topics { groups[i].append(item.id) }

            var score = 0
            var source = item.id
            var reason = record.genres.first.map { "Para explorar tu estante de «\($0)». Aún no has abierto este libro." }
                ?? "Un hallazgo entre los libros que aún no has abierto."
            if let i = profile.topics.min() { reason = themes[i].1 }
            if let note = profile.note { reason = note }
            for (position, anchor) in (Array(favorites) + anchors).enumerated() {
                guard anchor.record.item.id != item.id else { continue }
                let reference = anchor.record.item.title.components(separatedBy: ": ").first ?? anchor.record.item.title
                let favorite = preferred.contains(anchor.record.item.id)
                let title = reference.clipped(to: 42)
                let origin = favorite ? "Pediste más como «\(title)»." : anchor.record.saved ? "Guardaste «\(title)»." : "Abriste «\(title)»."
                var linkReason: String?
                let match: (Int, String)
                if !profile.authors.isDisjoint(with: anchor.authors) {
                    match = (5, "Del mismo autor.")
                } else if let i = profile.topics.intersection(anchor.topics).min() {
                    match = (4, profile.note ?? themes[i].1)
                } else if let connection = index.link(item.id, anchor.record.item.id) {
                    match = (connection.0, "Otra mirada sobre \(connection.1).")
                    linkReason = "Como «\(title)», explora \(connection.1)."
                } else if let genre = record.genres.first(where: { anchor.genres.contains(LibraryQuery.fold($0)) }) {
                    match = (2, "Otra lectura de \(genre).")
                } else { continue }
                let value = match.0 * 2 + (favorite ? 12 : anchor.record.saved ? 5 : max(0, 8 - position * 2))
                if value > score {
                    score = value
                    source = anchor.record.item.id
                    if favorite || anchor.record.saved {
                        reason = origin + " " + match.1
                    } else if !profile.authors.isDisjoint(with: anchor.authors) {
                        reason = reference.count > 42
                            ? "Para seguir con el mismo autor."
                            : "Del mismo autor que «\(title)»."
                    } else if let linkReason {
                        reason = linkReason
                    } else {
                        reason = origin + " " + match.1
                    }
                }
            }
            ranked.append((order, score, source, Choice(id: item.id, reason: reason)))
        }
        ranked.sort { $0.score == $1.score ? $0.order < $1.order : $0.score > $1.score }
        // Alternar motivos antes de aplazar: «Hoy no» no encadena diez libros del mismo autor.
        var appearances: [String: Int] = [:]
        var first: [Choice] = [], rest: [Choice] = []
        for row in ranked {
            let seen = appearances[row.source, default: 0]
            appearances[row.source] = seen + 1
            guard !postponed.contains(row.choice.id) else { continue }
            if seen == 0 && row.score > 0 { first.append(row.choice) }
            else { rest.append(row.choice) }
        }
        // Una sugerencia vista hoy se conserva al volver. Con poca oferta se recupera la más antigua.
        let order = first + rest
        var fresh: [Choice] = [], recent: [Choice] = []
        for choice in order {
            if let last = seen[choice.id], last < day, day - last <= 30 { recent.append(choice) }
            else { fresh.append(choice) }
        }
        if day.isMultiple(of: 5), let surprise = fresh.firstIndex(where: { id in
            !first.contains(where: { $0.id == id.id })
        }) { fresh.insert(fresh.remove(at: surprise), at: 0) }
        let choices = fresh + recent.sorted { (seen[$0.id] ?? 0) < (seen[$1.id] ?? 0) }
        let tables = themes.indices.compactMap { i -> Table? in
            let ids = groups[i].filter { $0 != choices.first?.id && !postponed.contains($0) }
            guard ids.count >= 2 else { return nil }
            return Table(title: themes[i].0, question: themes[i].1, ids: Array(ids.prefix(6)))
        }
        let generated = index.tables(choices.dropFirst().map(\.id), day: day)
        let ordered = (tables + generated).sorted { a, b in
            let left = shownTables[a.title].flatMap { $0 < day ? $0 : nil } ?? Int.min
            let right = shownTables[b.title].flatMap { $0 < day ? $0 : nil } ?? Int.min
            if left != right { return left < right }
            return Discovery.mix(day, a.title) < Discovery.mix(day, b.title)
        }
        return Plan(choices: choices, tables: ordered)
    }
}
