import Foundation

extension Bookseller {
    /// Vocabulario abierto a nuevas combinaciones. Solo los conceptos reconocidos se usan
    /// como títulos. Las palabras menos comunes de las fichas también puntúan la afinidad.
    public struct Index: Sendable {
        private static let concepts: [String: String] = [
            "poder":"power authoritarianism autoritarismo", "democracia":"democracy democratic democracia democracias democratico",
            "dinero":"dinero money wealth riqueza", "mercados":"markets mercados investing inversiones bolsa",
            "libertad":"freedom liberty libertad", "justicia":"justice justicia inequality desigualdad",
            "ciudades":"city cities urban ciudad ciudades urbana", "guerra":"wars war guerra guerras",
            "memoria":"memoria recuerdos memories memory", "identidad":"identity identidad identities",
            "futuro":"future futuro futuros", "tiempo":"temporal eternity eternidad",
            "miedo":"miedo terror fear horror", "muerte":"death muerte mortalidad mortality",
            "amor":"love amor enamora romance", "familia":"family familia families familias",
            "mente":"mind mente brain cerebro cognitive cognicion", "conciencia":"consciousness conciencia conscious",
            "decisiones":"decisions decision choices choice elegir decisiones", "hábitos":"habits habitos habit rutinas",
            "aprendizaje":"learning aprendizaje aprender learn educacion education", "lenguaje":"language lenguaje lengua linguistics",
            "ciencia":"science scientific ciencia cientifica", "universo":"universe universo cosmos astronomia astronomy",
            "evolución":"evolution evolutionary evolucion darwin", "naturaleza":"ecology ecologia ecosystems ecosistemas biodiversidad biodiversity planet planeta",
            "tecnología":"technology technologies tecnologia digital software", "diseño":"design designers diseno disenadores",
            "creatividad":"creativity creative creatividad creativo art arte", "liderazgo":"leadership leaders liderazgo lideres",
            "estrategia":"strategy strategies estrategia estrategias", "trabajo":"workplace trabajo empresas business",
            "cultura":"culture cultures cultura cultural", "religión":"religion faith gods dioses dios",
            "historia":"history historical historia historico", "literatura":"literature literary literatura escritores",
            "viajes":"travel viajes viajeros travelers", "secretos":"secrets secretos misterio mystery",
            "sistemas":"systems sistemas complexity complejidad", "infinito":"infinite infinito infinity infinitas",
            "lectura":"libraries biblioteca bibliotecas lectura"
        ]
        private static let alias = Dictionary(concepts.flatMap { key, value in
            value.split(separator: " ").map { (String($0), key) }
        }, uniquingKeysWith: { a, _ in a })
        private static let noise = Set("about after again against almost always among another around author antes between books bestseller best every first desde entre esta estas estos hasta historia libro libros novela nueva nunca other other people readers reading sobre their there these those through todos where which while world would years donde mundo cuando paperback published edition editorial edition paginas todos tambien puede historia".split(separator: " ").map(String.init))
        struct Terms: Sendable {
            var labels: [String: Int] = [:]
            var words = Set<String>()
            init(_ record: Record) {
                func tokens(_ text: String) -> [String] {
                    LibraryQuery.fold(text).split(whereSeparator: { !$0.isLetter }).map(String.init)
                }
                for word in tokens(record.item.title) {
                    if let key = alias[word] { labels[key, default: 0] += 4 }
                }
                for word in tokens(MetadataCleaner.readableSummary(String(record.summary.prefix(3000)))) {
                    if let key = alias[word] { labels[key, default: 0] += 1 }
                    else if word.count >= 6 && !noise.contains(word) { words.insert(word) }
                }
            }
        }
        var docs: [String: Terms] = [:]
        private var frequency: [String: Int] = [:]
        public init(_ records: [Record]) {
            for record in records {
                if Task.isCancelled { break }
                let terms = Terms(record)
                docs[record.item.id] = terms
                for word in terms.words { frequency[word, default: 0] += 1 }
            }
        }
        func link(_ left: String, _ right: String) -> (Int, String)? {
            guard let a = docs[left], let b = docs[right] else { return nil }
            let shared = a.labels.keys.compactMap { key -> (String, Int)? in
                guard let n = b.labels[key] else { return nil }
                return (key, min(n, a.labels[key] ?? 0))
            }.sorted { $0.1 == $1.1 ? $0.0 < $1.0 : $0.1 > $1.1 }
            guard let best = shared.first else { return nil }
            let rare = a.words.intersection(b.words).reduce(0) { sum, word in
                sum + ((frequency[word] ?? 0) <= max(3, docs.count / 30) ? 1 : 0)
            }
            guard best.1 >= 2 || shared.count > 1 || rare >= 2 else { return nil }
            let topic = shared.prefix(2).map(\.0).joined(separator: " y ")
            return (min(5, 2 + shared.count + rare), "En ambas fichas aparecen temas de \(topic).")
        }

        func tables(_ ids: [String], day: Int) -> [Table] {
            var groups: [String: [(String, Int)]] = [:]
            for id in ids {
                guard let doc = docs[id] else { continue }
                let tags = doc.labels.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.prefix(4)
                for a in tags {
                    for b in tags where a.key < b.key && (min(a.value, b.value) >= 2 || max(a.value, b.value) >= 4) {
                        let title = a.key.prefix(1).uppercased() + a.key.dropFirst() + " y " + b.key
                        groups[title, default: []].append((id, min(a.value, b.value)))
                    }
                }
            }
            return groups.keys.sorted().compactMap { title in
                guard let rows = groups[title], rows.count >= 3 else { return nil }
                let ordered = rows.sorted {
                    $0.1 == $1.1 ? Discovery.mix(day, $0.0) < Discovery.mix(day, $1.0) : $0.1 > $1.1
                }
                let name = title.lowercased()
                let questions = ["¿Qué conexiones encuentras entre \(name)?", "Distintas miradas sobre \(name).",
                                 "Una ruta para explorar \(name) desde varios ángulos."]
                return Table(title: title, question: questions[Int(Discovery.mix(day, title) % 3)], ids: ordered.prefix(5).map(\.0))
            }
        }
    }
}
