import Foundation

/// Decide qué tanto se parece un candidato al libro, si se puede aplicar solo
/// y cómo se combinan los datos. Afinado con respuestas reales (scripts/sondeo).
public enum MetadataMatcher {
    /// Desde aquí (y con título y autor seguros) se aplica solo; debajo va a «Por revisar».
    public static let autoApplyThreshold = 0.85
    /// Debajo de esto el candidato ni se muestra.
    public static let minimumShown = 0.4

    // MARK: Puntaje

    public struct Match: Sendable {
        public var confidence: Double
        public var title: Double
        public var author: Double
        public var sameISBN: Bool
        public var notes: [MetadataCandidate.Note]
    }

    /// Palabras de libros *sobre* un libro: resúmenes, guías, estuches…
    private static let derivative: Set<String> = [
        "resumen", "summary", "analisis", "analysis", "study", "sparknotes", "cliffsnotes", "guia", "guide",
        "estuche", "trilogia", "boxed", "box", "coleccion", "collection", "obras", "completas", "workbook",
        "selections", "adaptation", "adaptacion", "comentario", "critica", "criticism", "readers",
        // Otra forma del libro (auditoría de medios): «Sapiens: A Graphic History», la novela
        // gráfica, la edición ilustrada, la trilogía en un tomo.
        "graphic", "grafica", "grafico", "illustrated", "ilustrada", "ilustrado", "trilogy", "comic", "comics",
        // Varios libros en uno: «pack», «box set», «estuche».
        "pack",
    ]

    /// Frases de guías y de varios libros juntos (se buscan en el título ya sin acentos).
    private static let derivativePhrases = [
        "guia de lectura", "analisis", "estudio", "comentario", "study guide", "sparknotes", "resumen de",
        "estuche", "obras completas", "pack", "boxed set", "box set", "trilogia completa", "coleccion completa",
    ]

    /// ¿Es un libro sobre el libro (guía, análisis) o varios en uno (estuche, «A / B»)?
    /// Una guía la firma otro autor y suele llevar el nombre del autor del libro en el título:
    /// «Rayuela, Julio Cortázar» de Gnutzmann.
    static func isDerivative(_ candidate: MetadataCandidate, for book: Book, bookTitle: String) -> Bool {
        let raw = [candidate.title, candidate.subtitle, candidate.workTitle].compactMap { $0 }
        let bookWords = Set(TextMatch.words(bookTitle))
        let words = Set(TextMatch.words(raw.joined(separator: " ")))
        if !words.intersection(derivative).subtracting(bookWords).isEmpty { return true }
        // Dos obras unidas con « / » («Dune / El mesías de Dune»), salvo que tu título también lo tenga.
        if raw.contains(where: { $0.contains(" / ") }), !bookTitle.contains(" / ") { return true }
        let folded = " " + raw.map { TextMatch.words($0).joined(separator: " ") }.joined(separator: " | ") + " "
        let mine = " " + TextMatch.words(bookTitle).joined(separator: " ") + " "
        if derivativePhrases.contains(where: { folded.contains(" \($0) ") && !mine.contains(" \($0) ") }) { return true }
        // Otro autor y el nombre del autor del libro en el título: una guía o un estudio.
        let otherAuthor = !book.authors.isEmpty && !candidate.authors.isEmpty
            && TextMatch.sameAuthorScore(book.authors, candidate.authors) < 0.5
        if otherAuthor, let surname = book.authors.first.flatMap({ TextMatch.nameParts($0).last }),
           words.contains(surname), !bookWords.contains(surname) { return true }
        return false
    }

    public static func match(_ candidate: MetadataCandidate, for book: Book) -> Match {
        let bookTitle = SeriesParser.split(book.title)?.title ?? book.title
        var title = max(TextMatch.titleSimilarity(bookTitle, candidate.title),
                        candidate.workTitle.map { TextMatch.titleSimilarity(bookTitle, $0) } ?? 0)
        if let subtitle = candidate.subtitle {
            title = max(title, TextMatch.titleSimilarity(bookTitle, candidate.title + ": " + subtitle))
        }
        // «Mismo título» solo si cuadra completo: otro tomo u otro subtítulo es otro libro
        // («Dune: tomo diez» no es «Dune») y va a «Por revisar».
        // Con subtítulo propio, el candidato se compara completo; la obra original solo si es otro título.
        let work = candidate.workTitle.flatMap { TextMatch.fold(TextMatch.mainTitle($0)) == TextMatch.fold(TextMatch.mainTitle(candidate.title)) ? nil : $0 }
        let forms = [candidate.subtitle.map { candidate.title + ": " + $0 } ?? candidate.title, work].compactMap { $0 }
        switch forms.map({ TextMatch.titleFit(bookTitle, $0) }).max() ?? .same {
        case .otherVolume: title = min(title, 0.55)
        case .otherSubtitle: title = min(title, 0.7)
        case .same: break
        }
        // Tu archivo no trae subtítulo y el candidato sí lo tiene en su propio título
        // («Los juegos del hambre» / «Los juegos del hambre: En llamas»): puede ser otro libro
        // y va a «Por revisar». El subtítulo aparte de una edición («Sapiens» + «De animales a
        // dioses») sí es el mismo libro.
        if addsSubtitle(to: bookTitle, candidate) { title = min(title, 0.7) }
        // Archivo sin autor: «cervantes don-quijote» trae el autor en el título.
        if book.authors.isEmpty, let author = candidate.authors.first {
            let words = Set(TextMatch.tokens(bookTitle)), withAuthor = Set(TextMatch.tokens(candidate.title + " " + author))
            if words.count >= 2, words.isSubset(of: withAuthor) { title = max(title, 0.95) }
        }
        let author = TextMatch.sameAuthorScore(book.authors, candidate.authors)
        let bookISBN = book.identifiers["isbn"].flatMap(ISBN.normalized)
        let isbnMatches = bookISBN.map { candidate.knownISBNs.contains($0) || candidate.isbn == $0 } ?? false
        // El mismo registro que ya elegiste antes (openlibrary:/google: en el catálogo).
        let sameRecord = candidate.identifiers.contains { book.identifiers[$0.key] == $0.value }
        let sameISBN = isbnMatches || sameRecord

        var notes: [MetadataCandidate.Note] = []
        var score = 0.65 * title + 0.35 * author

        if sameISBN {
            // Un ISBN mal copiado (o reciclado) apunta a otro libro: solo cuenta si el título cuadra.
            if title >= 0.5 || sameRecord {
                score = 0.98
                notes.append(sameRecord ? .sameRecord : .sameISBN)
            } else {
                notes.append(.conflictingISBN)
            }
        }
        if isDerivative(candidate, for: book, bookTitle: bookTitle) {
            score -= 0.3
            notes.append(.notTheBook)
        }
        if let mine = book.language, let theirs = candidate.language, mine != theirs {
            score -= 0.1
            notes.append(.otherLanguage)
        }
        // Entre dos iguales, la obra con más ediciones es la de verdad (no un duplicado).
        score += min(0.04, log10(Double(candidate.editionCount ?? 0) + 1) * 0.015)
        if !sameISBN { score = min(score, 0.97) }

        notes.append(title >= 0.95 ? .sameTitle : (title >= 0.6 ? .similarTitle : .otherTitle))
        notes.append(author >= 0.8 ? .sameAuthor : (author == 0.5 ? .unknownAuthor : .otherAuthor))
        return Match(confidence: max(0, min(score, 0.99)), title: title, author: author, sameISBN: sameISBN, notes: notes)
    }

    /// ¿El título del candidato es el tuyo más un subtítulo que tu archivo no tiene? Si su obra
    /// se llama como tu libro, es el mismo y no cuenta.
    static func addsSubtitle(to bookTitle: String, _ candidate: MetadataCandidate) -> Bool {
        let title = TextMatch.withoutBrackets(candidate.title)
        let mine = Set(TextMatch.tokens(TextMatch.withoutBrackets(bookTitle)))
        let main = Set(TextMatch.tokens(TextMatch.mainTitle(title)))
        guard !mine.isEmpty, main == mine, Set(TextMatch.tokens(title)) != mine else { return false }
        if let work = candidate.workTitle, Set(TextMatch.tokens(TextMatch.withoutBrackets(work))) == mine { return false }
        return true
    }

    public static func score(_ candidate: MetadataCandidate, for book: Book) -> Double {
        match(candidate, for: book).confidence
    }

    /// Candidatos con su confianza, sin repetidos (la misma obra duplicada en
    /// Open Library cuenta una vez, completada con lo de sus copias), del más
    /// al menos probable.
    public static func rank(_ candidates: [MetadataCandidate], for book: Book) -> [MetadataCandidate] {
        var scored: [MetadataCandidate] = []
        for candidate in mergeSources(candidates, for: book) {
            let result = match(candidate, for: book)
            guard result.confidence >= minimumShown else { continue }
            var copy = candidate
            copy.confidence = result.confidence
            copy.notes = result.notes
            scored.append(copy)
        }
        scored.sort(by: isMoreLikely)

        var result: [MetadataCandidate] = []
        for candidate in scored {
            if let index = result.firstIndex(where: { sameBook($0, candidate) }) {
                result[index] = merge(result[index], with: candidate)
            } else {
                result.append(candidate)
            }
        }
        // El desempate va después de juntar duplicados: la obra de verdad se queda como base.
        return tieBroken(result, for: book)
    }

    private static func isMoreLikely(_ a: MetadataCandidate, _ b: MetadataCandidate) -> Bool {
        if a.confidence != b.confidence { return a.confidence > b.confidence }
        return (a.editionCount ?? 0) > (b.editionCount ?? 0)
    }

    // MARK: Desempate (en el orden de Calibre)

    /// Hasta esta diferencia de confianza dos candidatos se ordenan por el desempate; más
    /// allá, manda la confianza.
    static let tieWindow = 0.05

    /// Ordena de nuevo: de los que quedan, el primero es el mejor por desempate entre los que
    /// están a `tieWindow` del más seguro. Así nunca sube uno claramente menos probable.
    static func tieBroken(_ sorted: [MetadataCandidate], for book: Book) -> [MetadataCandidate] {
        var rest = sorted, result: [MetadataCandidate] = []
        while let top = rest.first {
            let window = rest.indices.filter { rest[$0].confidence >= top.confidence - tieWindow }
            var pick = window[0]
            for index in window.dropFirst() where goesFirst(rest[index], rest[pick], for: book) { pick = index }
            result.append(rest.remove(at: pick))
        }
        return result
    }

    /// Como Calibre: tu ISBN, con portada, menos datos faltantes, tu idioma, el título exacto
    /// y una sinopsis al menos 10 % más larga. Si todo empata, la confianza.
    static func goesFirst(_ a: MetadataCandidate, _ b: MetadataCandidate, for book: Book) -> Bool {
        let bookISBN = book.identifiers["isbn"].flatMap(ISBN.normalized)
        func hasISBN(_ c: MetadataCandidate) -> Int { bookISBN.map { c.knownISBNs.contains($0) || c.isbn == $0 } == true ? 1 : 0 }
        func hasCover(_ c: MetadataCandidate) -> Int { c.covers.isEmpty ? 0 : 1 }
        func complete(_ c: MetadataCandidate) -> Int {
            -[c.publisher == nil, c.published == nil, c.summary == nil, c.language == nil].filter { $0 }.count
        }
        func language(_ c: MetadataCandidate) -> Int {
            guard let mine = book.language, let theirs = c.language else { return 1 }
            return mine == theirs ? 2 : 0
        }
        let bookTitle = TextMatch.words(SeriesParser.split(book.title)?.title ?? book.title)
        func exact(_ c: MetadataCandidate) -> Int { TextMatch.words(c.title) == bookTitle ? 1 : 0 }
        for key in [hasISBN, hasCover, complete, language, exact] where key(a) != key(b) { return key(a) > key(b) }
        let (left, right) = (a.summary?.count ?? 0, b.summary?.count ?? 0)
        if left * 10 >= right * 11, left > right { return true }
        if right * 10 >= left * 11, right > left { return false }
        return isMoreLikely(a, b)
    }

    // MARK: Unir fuentes (como Calibre)

    /// Un mismo libro en Open Library y en Google se vuelve un solo candidato: por ISBN-13 en
    /// común o, sin él, por título y apellido del primer autor.
    static func mergeSources(_ candidates: [MetadataCandidate], for book: Book) -> [MetadataCandidate] {
        var result: [MetadataCandidate] = []
        for candidate in candidates {
            if let index = result.firstIndex(where: { sameAcrossSources($0, candidate) }) {
                result[index] = combine(result[index], candidate, for: book)
            } else {
                result.append(candidate)
            }
        }
        return result
    }

    static func sameAcrossSources(_ a: MetadataCandidate, _ b: MetadataCandidate) -> Bool {
        guard a.source != b.source else { return false }
        let left = a.knownISBNs.union([a.isbn].compactMap { $0 }), right = b.knownISBNs.union([b.isbn].compactMap { $0 })
        // Con ISBN en los dos, solo el ISBN decide (dos ediciones distintas no se mezclan).
        if !left.isEmpty, !right.isEmpty { return !left.isDisjoint(with: right) }
        return groupKey(a).map { $0 == groupKey(b) } ?? false
    }

    /// Título principal sin acentos más el apellido del primer autor.
    static func groupKey(_ c: MetadataCandidate) -> String? {
        let title = TextMatch.words(TextMatch.mainTitle(c.title)).joined(separator: " ")
        guard !title.isEmpty, let surname = c.authors.first.flatMap({ TextMatch.nameParts($0).last }) else { return nil }
        return title + "|" + surname
    }

    /// Las reglas de Calibre: el título más corto (en tu idioma si se sabe), la lista de autores
    /// más larga, la sinopsis más larga en tu idioma, la fecha más antigua, todos los
    /// identificadores y todas las portadas (Open Library primero).
    static func combine(_ a: MetadataCandidate, _ b: MetadataCandidate, for book: Book) -> MetadataCandidate {
        let (first, second) = b.source == .googleBooks ? (a, b) : (b, a)
        var result = first
        result.source = .openLibraryAndGoogle

        let fits = [first, second].filter { book.language == nil || $0.language == nil || $0.language == book.language }
        if let titled = (fits.isEmpty ? [first, second] : fits).min(by: { $0.title.count < $1.title.count }) {
            result.title = titled.title
            result.subtitle = titled.subtitle
        }
        if second.authors.count > first.authors.count { result.authors = second.authors }

        var pool: [String] = []
        for text in [first.summary, second.summary].compactMap({ $0 }) + first.otherSummaries + second.otherSummaries
        where !pool.contains(text) { pool.append(text) }
        let inLanguage = pool.filter { book.language == nil || TextMatch.language(of: $0) == book.language }
        result.summary = (inLanguage.isEmpty ? pool : inLanguage).max { $0.count < $1.count }
        result.otherSummaries = pool.filter { $0 != result.summary }

        result.published = [first.published, second.published].compactMap { $0 }.min { $0.prefix(4) < $1.prefix(4) }
        result.publisher = first.publisher ?? second.publisher
        result.language = first.language ?? second.language
        if result.series == nil { result.series = second.series; result.seriesIndex = second.seriesIndex }
        if result.subjects.isEmpty { result.subjects = second.subjects }
        result.workKey = first.workKey ?? second.workKey
        result.workTitle = first.workTitle ?? second.workTitle
        result.editionCount = max(first.editionCount ?? 0, second.editionCount ?? 0)
        result.knownISBNs = first.knownISBNs.union(second.knownISBNs)
        let bookISBN = book.identifiers["isbn"].flatMap(ISBN.normalized)
        result.isbn = bookISBN.flatMap { result.knownISBNs.contains($0) ? $0 : nil } ?? first.isbn ?? second.isbn
        result.extraIdentifiers = second.identifiers.merging(first.identifiers) { mine, _ in mine }

        var covers = first.covers
        for url in second.covers where !covers.contains(url) { covers.append(url) }
        result.coverURL = covers.first
        result.coverAlternatives = Array(covers.dropFirst())
        return result
    }

    /// «Completar los muy probables» en «Por revisar» (UX-5): la mejor opción es «Muy probable»
    /// y nada dice lo contrario (otro título, otro autor, una guía, un ISBN de otro libro). Al
    /// completarla solo se llena lo que le falta al libro (`fillMissing`), así que nada tuyo cambia.
    public static func isSafeSuggestion(_ ranked: [MetadataCandidate]) -> Bool {
        guard let best = ranked.first, best.confidence >= autoApplyThreshold else { return false }
        let against: Set<MetadataCandidate.Note> = [.otherTitle, .otherAuthor, .notTheBook, .conflictingISBN]
        return against.isDisjoint(with: best.notes ?? [])
    }

    /// ¿Se aplica solo? Hace falta: confianza alta, título y autor seguros (o
    /// el mismo ISBN), y que no haya otro libro distinto casi igual de probable.
    public static func shouldAutoApply(_ ranked: [MetadataCandidate], for book: Book) -> Bool {
        guard let best = ranked.first, best.confidence >= autoApplyThreshold else { return false }
        let result = match(best, for: book)
        guard result.sameISBN || (result.title >= 0.95 && result.author >= 0.8) else { return false }
        // Otro libro distinto casi igual de probable: mejor preguntar. Otra
        // edición del mismo (mismo título, algún autor en común) no cuenta.
        // Un rival tiene que parecerse por su propio título, no solo por un
        // subtítulo mal catalogado («Harry Potter» + «y la piedra filosofal»
        // colgado de «La Orden del Fénix»).
        let bookTitle = SeriesParser.split(book.title)?.title ?? book.title
        let rivals = ranked.dropFirst().filter { other in
            other.confidence >= best.confidence - 0.05 && !sameWork(best, other)
                && max(TextMatch.titleSimilarity(bookTitle, other.title),
                       other.workTitle.map { TextMatch.titleSimilarity(bookTitle, $0) } ?? 0) >= 0.9
        }
        return result.sameISBN || rivals.isEmpty
    }

    /// Mismo título y algún autor en común: otra edición (o un duplicado) del mismo libro.
    static func sameWork(_ a: MetadataCandidate, _ b: MetadataCandidate) -> Bool {
        let titles = [a.title, a.workTitle].compactMap { $0 }
        let others = [b.title, b.workTitle].compactMap { $0 }
        let sameTitle = titles.contains { x in
            others.contains { y in
                TextMatch.titleSimilarity(x, y) >= 0.9
                    || TextMatch.fold(TextMatch.mainTitle(x)) == TextMatch.fold(TextMatch.mainTitle(y))
            }
        }
        return sameTitle && TextMatch.sameAuthorScore(a.authors, b.authors) >= 0.5
    }

    /// Misma obra o mismo título y autor (Open Library tiene duplicados).
    static func sameBook(_ a: MetadataCandidate, _ b: MetadataCandidate) -> Bool {
        if let left = a.workKey, let right = b.workKey, left == right { return true }
        if let left = a.isbn, let right = b.isbn, left == right { return true }
        let sameWorkTitle = a.workTitle.map { TextMatch.fold($0) == TextMatch.fold(b.workTitle ?? "") } ?? false
        let sameTitle = sameWorkTitle || TextMatch.fold(TextMatch.mainTitle(a.title)) == TextMatch.fold(TextMatch.mainTitle(b.title))
        return sameTitle && TextMatch.sameAuthorScore(Array(a.authors.prefix(1)), Array(b.authors.prefix(1))) >= 0.8
    }

    /// Completa lo que le falte al primero con lo de otro que es el mismo libro
    /// (p. ej. la portada de un duplicado o la sinopsis de Google).
    public static func merge(_ best: MetadataCandidate, with other: MetadataCandidate) -> MetadataCandidate {
        var result = best
        // Todas las sinopsis se guardan para elegir luego la mejor en tu idioma.
        let summaries = ([other.summary].compactMap { $0 } + other.otherSummaries)
        if result.summary == nil { result.summary = summaries.first }
        for summary in summaries where summary != result.summary && !result.otherSummaries.contains(summary) {
            result.otherSummaries.append(summary)
        }
        if result.publisher == nil { result.publisher = other.publisher }
        if result.published == nil { result.published = other.published }
        if result.isbn == nil { result.isbn = other.isbn }
        if result.language == nil { result.language = other.language }
        if result.series == nil { result.series = other.series; result.seriesIndex = other.seriesIndex }
        if result.subjects.isEmpty { result.subjects = other.subjects }
        var covers = result.covers
        for url in other.covers where !covers.contains(url) { covers.append(url) }
        result.coverURL = covers.first
        result.coverAlternatives = Array(covers.dropFirst())
        result.knownISBNs.formUnion(other.knownISBNs)
        return result
    }

    public static func enrich(_ best: MetadataCandidate, with others: [MetadataCandidate]) -> MetadataCandidate {
        others.filter { $0.id != best.id && sameBook(best, $0) }.reduce(best, merge)
    }

    // MARK: Combinar

    /// Importación automática: solo llena lo que falta. Lo que trae el archivo
    /// (que suele venir de la editorial) y lo que escribiste no se toca. Los
    /// datos propios de una edición (editorial, ISBN) solo si es de tu idioma.
    public static func fillMissing(_ book: Book, from candidate: MetadataCandidate) -> Book {
        var book = book
        let sameLanguage = book.language == nil || candidate.language == nil || book.language == candidate.language
        if book.authors.isEmpty, let author = candidate.authors.first { book.authors = [author] }
        if book.published == nil { book.published = candidate.published }
        if book.language == nil { book.language = candidate.language }
        if book.tags.isEmpty { book.tags = candidate.subjects }
        if book.summary?.isEmpty ?? true, let summary = candidate.summary, summaryFits(summary, book: book) {
            book.summary = summary
        }
        if sameLanguage {
            if book.publisher == nil { book.publisher = candidate.publisher }
            // Un ISBN imposible («1125246», venido de Calibre) cuenta como que falta (SY-1, 7 dic 2026).
            if book.identifiers["isbn"].flatMap(ISBN.normalized) == nil, let isbn = candidate.isbn { book.identifiers["isbn"] = isbn }
        }
        if book.series == nil, let series = candidate.series {
            book.series = series
            book.seriesIndex = candidate.seriesIndex
        }
        for (scheme, value) in candidate.identifiers where book.identifiers[scheme] == nil {
            book.identifiers[scheme] = value
        }
        return MetadataCleaner.clean(book)
    }

    /// Elegiste este candidato: sus datos reemplazan a los del libro. Se
    /// conservan identidad, archivo, estado, valoración y etiquetas tuyas, y la
    /// forma en que escribiste título y autor si son los mismos («Gabriel García
    /// Márquez» con acentos no se cambia por «Gabriel Garcia Marquez»).
    public static func replace(_ book: Book, with candidate: MetadataCandidate) -> Book {
        var book = book
        let current = SeriesParser.split(book.title)?.title ?? book.title
        book.title = betterSpelling(current, candidate.title)
        if let author = candidate.authors.first {
            if let mine = book.authors.first, TextMatch.sameAuthorScore([mine], [author]) == 1 {
                book.authors[0] = betterSpelling(mine, author)
            } else {
                book.authors = [author]
            }
        }
        book.publisher = candidate.publisher ?? book.publisher
        book.published = candidate.published ?? book.published
        book.language = candidate.language ?? book.language
        if let summary = candidate.summary, summaryFits(summary, book: book) { book.summary = summary }
        if book.tags.isEmpty { book.tags = candidate.subjects }
        if let isbn = candidate.isbn { book.identifiers["isbn"] = isbn }
        // Otro registro de la misma fuente reemplaza al anterior.
        for (scheme, value) in candidate.identifiers { book.identifiers[scheme] = value }
        if let series = candidate.series {
            book.series = series
            book.seriesIndex = candidate.seriesIndex
        }
        return MetadataCleaner.clean(book)
    }

    /// Los datos que se pueden dejar como estaban al usar los de internet (como en Calibre: tú
    /// eliges qué entra y qué se queda; Fer, 10 dic 2026).
    public enum Field: String, CaseIterable, Hashable, Sendable {
        case title, author, published, publisher, language, isbn, series, tags, summary
    }

    /// Como `replace`, pero lo de `keeping` se queda como lo tenías.
    public static func replace(_ book: Book, with candidate: MetadataCandidate, keeping: Set<Field>) -> Book {
        var new = replace(book, with: candidate)
        let old = MetadataCleaner.clean(book)
        for field in keeping {
            switch field {
            case .title: new.title = old.title
            case .author: new.authors = old.authors
            case .published: new.published = old.published
            case .publisher: new.publisher = old.publisher
            case .language: new.language = old.language
            case .isbn: new.identifiers["isbn"] = old.identifiers["isbn"]
            case .series: new.series = old.series; new.seriesIndex = old.seriesIndex
            case .tags: new.tags = old.tags
            case .summary: new.summary = old.summary
            }
        }
        return new
    }

    /// El mismo texto escrito de dos formas: se queda la tuya, salvo que la otra
    /// tenga los acentos que a la tuya le faltan. Si no es el mismo, la otra.
    static func betterSpelling(_ mine: String, _ theirs: String) -> String {
        guard TextMatch.fold(mine) == TextMatch.fold(theirs) else { return theirs }
        let accents = { (text: String) in text.unicodeScalars.filter { $0.value > 0x7F && CharacterSet.letters.contains($0) }.count }
        let shouting = theirs == theirs.uppercased() && theirs != theirs.lowercased()
        return accents(theirs) > accents(mine) && !shouting ? theirs : mine
    }

    /// Una sinopsis en otro idioma no se pone sola en tu libro (luego la podrá
    /// traducir la IA); si no se sabe el idioma de alguno de los dos, sí.
    static func summaryFits(_ summary: String, book: Book) -> Bool {
        guard !SummaryCleaner.isBroken(summary) else { return false }
        guard let language = book.language else { return true }
        // Hay que reconocer el idioma: «no sé» no basta (así se colaban en holandés).
        return TextMatch.language(of: summary) == language
    }

    /// La mejor sinopsis para el libro: en su idioma, sana y la más completa
    /// (como Calibre, que se queda con la más larga).
    public static func bestSummary(_ summaries: [String], for book: Book) -> String? {
        summaries.filter { summaryFits($0, book: book) && $0.count >= 80 }.max { $0.count < $1.count }
    }

    // MARK: Compatibilidad

    static func tokens(_ text: String) -> [String] { TextMatch.tokens(text) }

    static func titleSimilarity(_ a: String, _ b: String, subtitle: String?) -> Double {
        let plain = TextMatch.titleSimilarity(a, b)
        guard let subtitle else { return plain }
        return max(plain, TextMatch.titleSimilarity(a, b + ": " + subtitle))
    }

    static func authorSimilarity(_ a: [String], _ b: [String]) -> Double {
        TextMatch.sameAuthorScore(a, b)
    }
}
