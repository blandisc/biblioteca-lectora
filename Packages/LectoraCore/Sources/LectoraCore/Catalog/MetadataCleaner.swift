import Foundation
#if canImport(NaturalLanguage)
import NaturalLanguage
#endif

/// Reglas para «pulir» los datos de un libro antes de guardarlo. Son las mismas
/// para lo que trae el archivo, lo que llega de internet y lo que escribes tú.
public enum MetadataCleaner {
    /// - Parameter manual: datos escritos a mano. Se respetan mayúsculas, número
    ///   de etiquetas y fechas tal cual; solo se quitan espacios sobrantes.
    public static func clean(_ book: Book, fileName: String? = nil, manual: Bool = false) -> Book {
        var book = book
        if manual {
            book.title = collapseSpaces(book.title)
            book.authors = book.authors.map(collapseSpaces).filter { !$0.isEmpty }
            book.tags = cleanTags(book.tags)
            book.series = book.series.map(collapseSpaces).flatMap { $0.isEmpty ? nil : $0 }
            book.seriesIndex = book.series == nil ? nil : Book.sanitizedSeriesIndex(book.seriesIndex)
            book.published = book.published.map { cleanDate($0) ?? collapseSpaces($0) }
            if let isbn = book.identifiers["isbn"] { book.identifiers["isbn"] = cleanISBN(isbn) }
            return book
        }
        var title = cleanTitle(book.title, language: book.language.flatMap(cleanLanguage))
        if title.isEmpty, let fileName {
            // «a03.epub» o un hash no son títulos: mejor «Sin título», que va a «Por revisar».
            let fromFile = titleFromFileName(fileName)
            // Un CBZ sin ficha suele traer solo el nombre de la obra, por ejemplo «Mafalda».
            let comicWord = (fileName as NSString).pathExtension.lowercased() == "cbz"
                && (2...30).contains(fromFile.count) && fromFile.allSatisfy(\.isLetter)
                && !(fromFile.count >= 8 && fromFile.allSatisfy(\.isHexDigit))
            if comicWord || looksLikeTitle(fromFile) { title = fromFile }
        }
        // «Juego de tronos (Canción de hielo y fuego 1)»: la serie va en su campo.
        if let parsed = SeriesParser.split(title) {
            title = parsed.title
            if book.series == nil {
                book.series = parsed.series
                book.seriesIndex = parsed.index
            }
        }
        // «Drácula por Bram Stoker» (con «Koba», quien lo subió, de autor): el autor va en su campo.
        var authors = cleanAuthors(book.authors)
        if let byline = splitByline(title) {
            title = byline.title
            if !authors.contains(where: { sameName($0, byline.author) }) && authors.allSatisfy({ !$0.contains(" ") }) {
                authors = [byline.author]
            }
        }
        // «La vuelta al mundo en 80 días Jules Verne»: el autor pegado al final del título sobra.
        title = withoutTrailingAuthor(title, authors: authors)
        title = spanishSmallWords(title, language: book.language.flatMap(cleanLanguage))
        book.title = title.isEmpty ? untitled : title
        book.authors = authors
        book.language = book.language.flatMap(cleanLanguage)
            ?? guessLanguage([book.summary.map(readableSummary) ?? "", book.title].joined(separator: "\n"))
        book.published = book.published.flatMap(cleanDate)
        book.tags = spanishGenres(cleanTags(book.tags))
        book.series = book.series.map(collapseSpaces).flatMap { $0.isEmpty ? nil : $0 }
        book.seriesIndex = book.series == nil ? nil : Book.sanitizedSeriesIndex(book.seriesIndex)
        book.publisher = book.publisher.map(withoutSourceMarks).flatMap { $0.isEmpty ? nil : $0 }
        book.summary = book.summary.map { hasHTML($0) ? readableSummary($0) : $0 }.flatMap(cleanSummary)
        // Un ISBN que no pasa su dígito de control no es de este libro: mejor ninguno.
        if let isbn = book.identifiers["isbn"] {
            book.identifiers["isbn"] = normalizedISBN(isbn)
        }
        return book
    }

    // MARK: Marcas de la página de descarga

    /// La firma que deja la página de donde bajaste el libro (Fer, 11 dic 2026: «cuando tengan esto de
    /// descargado de Z-Library, lo quita automáticamente»): «The Pyramid Principle Barbara Minto Z-Library»,
    /// «(z-lib.org)», «Downloaded from Z-Library https://z-library.sk». No es parte del libro.
    static let sourceMark = #"(z-?lib(rary)?|1lib|singlelogin|anna['’]?s[ -]?archive|libgen|library genesis)(\.[a-z]{2,}(/\S*)?)?"#

    /// Tiene la firma de una página de descarga en el título, la sinopsis, la editorial o las etiquetas,
    /// o un enlace partido en etiquetas («https:», «archive.org», «details»).
    public static func hasSourceMark(_ book: Book) -> Bool {
        ([book.title, book.summary ?? "", book.publisher ?? ""] + book.tags).contains { marked($0) }
            || book.tags.contains { ["http:", "https:"].contains($0.lowercased()) || $0.range(of: #"^\s*https?://"#, options: .regularExpression) != nil }
    }

    static func marked(_ text: String) -> Bool {
        text.range(of: #"(?<![\p{L}\d])"# + sourceMark + #"(?![\p{L}\d])"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// Sin la firma: «Downloaded from …», el enlace y el nombre, con lo que los separa del resto.
    public static func withoutSourceMarks(_ text: String) -> String {
        let patterns = [
            // «fenix_81 busca mas libros en taringa.net»: la firma de quien lo subió.
            #"\S*\s*busca\s+m[aá]s\s+libros\s+en\s+\S+"#,
            // «Downloaded from Z-Library https://z-library.sk», «Descargado de z-lib.org»: la frase entera.
            #"(downloaded|descargado|baixado)\s+(from|de|desde)\s+"# + sourceMark + #"(\s+https?://\S+)?[.!]?"#,
            // Un enlace a la página.
            #"https?://(www\.)?"# + sourceMark + #"\S*"#,
            // El nombre suelto, entre paréntesis o corchetes o con su guion: «Título (z-lib.org)», «Título - Z-Library».
            #"[\s\-–_|]*[(\[]?(?<![\p{L}\d])"# + sourceMark + #"(?![\p{L}\d])[)\]]?"#,
        ]
        var cleaned = text
        for pattern in patterns {
            cleaned = cleaned.replacingOccurrences(of: pattern, with: " ", options: [.regularExpression, .caseInsensitive])
        }
        return cleaned.components(separatedBy: "\n").map(collapseSpaces)
            .joined(separator: "\n")
            .replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "-–_|,;:")))
    }

    /// La sinopsis sin la firma de la página de descarga; si no quedaba otra cosa, sin sinopsis.
    public static func cleanSummary(_ summary: String) -> String? {
        // Una línea corta con la firma («Tomado de Anna's Archive · libgen») es solo firma: se va entera.
        let lines = summary.components(separatedBy: "\n").filter { line in
            !(line.count <= 100 && (marked(line) || line.range(of: #"busca\s+m[aá]s\s+libros"#, options: [.regularExpression, .caseInsensitive]) != nil))
        }
        let cleaned = withoutSourceMarks(lines.joined(separator: "\n"))
        return cleaned.isEmpty ? nil : cleaned
    }

    /// «The Book of Bill -- Alex Hirsch -- Illustrated 2024 -- Hyperion -- 1368… -- Anna's Archive»: el nombre de
    /// archivo de las páginas de descarga junta título, autor, edición, editorial, ISBN y hash con « -- ». Con dos o
    /// más separadores, el título es lo primero. Con uno solo («… Pay Gap -- and What Women…») es parte del título.
    /// «Planned_The Myth» → «Planned: The Myth».
    public static func withoutDownloadTrail(_ title: String) -> String {
        var text = title
        let parts = text.components(separatedBy: " -- ")
        if parts.count >= 3, let first = parts.first?.trimmingCharacters(in: .whitespaces), !first.isEmpty {
            text = first
        }
        text = text.replacingOccurrences(of: #"[\s\-–_]*anna'?s archive\s*\d*$"#, with: "", options: [.regularExpression, .caseInsensitive])
        text = text.replacingOccurrences(of: #"(\p{Ll})_(\p{Lu})"#, with: "$1: $2", options: .regularExpression)
        return text
    }

    /// Trae etiquetas de HTML o entidades («<p>», «&amp;»).
    public static func hasHTML(_ text: String) -> Bool {
        text.range(of: #"</?[a-zA-Z][^>]*>|&(#\d+|[a-z]+);"#, options: .regularExpression) != nil
    }

    /// Las etiquetas de un libro como géneros en español, tres como mucho: «Business & Economics», «General»,
    /// «Relato» y «Fantástico» se vuelven «Negocios y economía», «Cuento» y «Fantasía». Lo que no es un género
    /// reconocible se va (mejor sin etiqueta que con basura). Si ya eran géneros del catálogo, se quedan.
    public static func spanishGenres(_ tags: [String]) -> [String] {
        let known = Set(GenreMap.names)
        if !tags.isEmpty, tags.count <= 3, tags.allSatisfy(known.contains) { return tags }
        var result: [String] = tags.filter(known.contains)
        for tag in tags {
            if let genre = spanishLabels[TextMatch.fold(tag)] { result.append(genre) }
        }
        result += GenreMap.genres(from: tags.filter { !known.contains($0) && spanishLabels[TextMatch.fold($0)] == nil })
        var seen = Set<String>()
        result = result.filter { seen.insert($0).inserted }
        // «Ficción» solo si no hay nada más preciso.
        if result.count > 1 { result.removeAll { $0 == "Ficción" || $0 == "No ficción" } }
        return Array(result.prefix(3))
    }

    /// Etiquetas sueltas en español (las de epublibre y Calibre) que ya dicen el género.
    static let spanishLabels: [String: String] = [
        "novela": "Ficción", "ficcion": "Ficción", "relato": "Cuento", "relatos": "Cuento", "cuento": "Cuento",
        "fantastico": "Fantasía", "fantasia": "Fantasía", "terror": "Terror", "historico": "Novela histórica",
        "divulgacion": "Ciencia", "aventuras": "Aventura", "aventura": "Aventura", "juvenil": "Infantil y juvenil",
        "infantil": "Infantil y juvenil", "policiaco": "Policiaca", "policiaca": "Policiaca", "intriga": "Suspenso",
        "romantico": "Romance", "memorias": "Biografía y memorias", "biografia": "Biografía y memorias",
        "autoayuda": "Desarrollo personal", "espiritualidad": "Religión y espiritualidad", "ensayo": "Ensayo",
        "historia": "Historia", "filosofia": "Filosofía", "psicologia": "Psicología", "humor": "Humor",
        "ciencias sociales": "Política y sociedad", "poesia": "Poesía", "teatro": "Teatro", "drama": "Teatro",
        "economia": "Negocios y economía", "ciencia ficcion": "Ciencia ficción", "distopia": "Distopía",
        "no ficcion": "No ficción", "cronica": "Ensayo", "realista": "Ficción", "comic": "Cómic",
        // Una sola palabra en inglés ya dice el género cuando es la etiqueta entera.
        "horror": "Terror", "history": "Historia", "fantasy": "Fantasía", "mystery": "Policiaca", "romance": "Romance",
        "thriller": "Suspenso", "thrillers": "Suspenso", "science": "Ciencia", "mathematics": "Ciencia",
        "politics": "Política y sociedad", "political": "Política y sociedad", "art": "Arte", "music": "Arte",
        "biography & autobiography": "Biografía y memorias", "body, mind & spirit": "Religión y espiritualidad",
        "body; mind & spirit": "Religión y espiritualidad", "literary criticism": "Ensayo", "literary collections": "Ensayo",
        "fiction": "Ficción", "nonfiction": "No ficción", "non-fiction": "No ficción", "true crime": "Policiaca",
        "education": "Ensayo", "medical": "Ciencia", "nature": "Ciencia", "health & fitness": "Desarrollo personal",
        "language arts & disciplines": "Ensayo", "sports & recreation": "No ficción", "design": "Arte", "architecture": "Arte",
        "terror y sobrenatural": "Terror", "sf": "Ciencia ficción", "sf_fantasy": "Fantasía", "filosofico": "Filosofía",
        "satira": "Humor", "business": "Negocios y economía", "success": "Desarrollo personal",
        "self development": "Desarrollo personal", "self-development": "Desarrollo personal",
    ]

    /// El título de un libro que no trae ninguno.
    public static let untitled = "Sin título"

    /// Un nombre de archivo que parece título: dos o más palabras de solo letras
    /// («cervantes don quijote»), no «a03», «b3» ni un hash.
    static func looksLikeTitle(_ text: String) -> Bool {
        let words = text.split { $0.isWhitespace || $0 == "-" }
        guard !words.contains(where: { word in word.contains(where: \.isNumber) && word.contains(where: \.isLetter) }) else { return false }
        return words.filter { $0.count >= 2 && $0.allSatisfy { $0.isLetter || $0 == "'" || $0 == "." } }.count >= 2
    }

    /// Quita lo que las tiendas y los archivos le agregan al título.
    public static func cleanTitle(_ title: String, language: String? = nil) -> String {
        var cleaned = withoutDownloadTrail(withoutSourceMarks(title))
        let junk = [
            #"\((Spanish|English) Edition\)"#, #"\(Edición española\)"#, #"\[(epub|mobi|pdf|azw3?)\]"#,
            #"\((epub|mobi|pdf)\)"#, #"[ _-]v\d+(\.\d+)?$"#, #" - Copy$"#, #" - copia$"#,
            // «Rayuela - 1. ed.», «El túnel, 2a edición», «Dune (3rd edition)».
            #"[\s,.\-–(]+\d+\s*(a|ª|º|st|nd|rd|th)?\.?\s*(ed|edición|edicion|edition)\.?\)?$"#,
            // «El corazón de las tinieblas [T. Sergio Pitol]»: el traductor no va en el título.
            #"\s*\[(T\.|Trad\.|Tr\.|Traducción|Translated by)[^\]]*\]"#,
            // «Persepolis-Vol-1-4-Spanish»: el idioma pegado al nombre del archivo.
            #"[\s\-_]+(Spanish|English|Español)$"#,
        ]
        for pattern in junk {
            cleaned = cleaned.replacingOccurrences(of: pattern, with: "", options: [.regularExpression, .caseInsensitive])
        }
        let abbreviation = cleaned.range(of: #"\b(Inc|Co|Ltd|Jr|Sr|Corp|Vol|St)\.$"#, options: .regularExpression) != nil
        cleaned = collapseSpaces(cleaned).trimmingCharacters(in: CharacterSet(charactersIn: " -_.,:;"))
        // «Woke, Inc.»: el punto de una abreviatura es parte del título.
        if abbreviation { cleaned += "." }
        // «B07QT9QR41 (NF)» o «0465004836 text.qxd»: un código de tienda o un ISBN no es título.
        if isStoreCode(cleaned) { return "" }
        cleaned = withoutRepeatedPart(cleaned)
        // TODO EN MAYÚSCULAS (de tiendas y archivos): en español solo va mayúscula
        // al inicio («Cien años de soledad»); en inglés, en cada palabra.
        // Las siglas cortas («SPQR», «IT») se respetan.
        let letters = cleaned.filter(\.isLetter)
        // Igual todo en minúsculas («a general introduction to the great books»).
        if letters.count > 5, (cleaned == cleaned.uppercased()) != (cleaned == cleaned.lowercased()) {
            if language == "en" {
                // «PRIDE AND PREJUDICE» → «Pride and Prejudice»: las palabras cortas, en minúscula.
                let small: Set<String> = ["a", "an", "the", "and", "of", "in", "on", "at", "to", "for", "or", "but", "by", "with"]
                cleaned = cleaned.lowercased().split(separator: " ").enumerated().map { index, word in
                    index > 0 && small.contains(String(word)) ? String(word) : word.prefix(1).uppercased() + word.dropFirst()
                }.joined(separator: " ")
            } else {
                let lower = cleaned.lowercased()
                cleaned = lower.prefix(1).uppercased() + lower.dropFirst()
            }
        }
        return cleaned
    }

    /// Un código de Amazon (ASIN «B07QT9QR41») o un ISBN al principio, en lugar del título.
    static func isStoreCode(_ title: String) -> Bool {
        title.range(of: #"^(B0[0-9A-Z]{8}|\d{9}[\dX]|\d{13})\b"#, options: .regularExpression) != nil
    }

    /// «EMPOWERED: Ordinary People, Extraordinary Products: Ordinary People, Extraordinary Products» → una sola vez.
    /// También cuando la segunda copia viene recortada («…: How to Vi»).
    static func withoutRepeatedPart(_ title: String) -> String {
        let parts = title.components(separatedBy: ":").map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count >= 3 else { return title }
        var kept: [String] = []
        var removed = false
        for part in parts where !part.isEmpty {
            let lower = part.lowercased()
            if kept.contains(where: { $0.lowercased() == lower || ($0.lowercased().hasPrefix(lower) && lower.count >= 12) }) {
                removed = true
                continue
            }
            kept.append(part)
        }
        // «Slide:ology: The Art…» no tenía nada repetido: se deja como venía.
        return removed ? kept.joined(separator: ": ") : title
    }

    /// «Drácula por bram stoker» → («Drácula», «Bram Stoker»). Solo si lo de después de «por» parece un nombre (2 o 3
    /// palabras de letras) y lo de antes no queda vacío.
    static func splitByline(_ title: String) -> (title: String, author: String)? {
        guard let range = title.range(of: #"\s+(por|by)\s+([\p{L}.' ]+)$"#, options: [.regularExpression, .caseInsensitive]) else { return nil }
        let head = collapseSpaces(String(title[..<range.lowerBound]))
        let tail = String(title[range]).trimmingCharacters(in: .whitespaces)
        let name = tail.split(separator: " ").dropFirst().map(String.init)
        guard !head.isEmpty, (2...3).contains(name.count), name.allSatisfy({ $0.count >= 2 }) else { return nil }
        let author = name.map { $0.prefix(1).uppercased() + $0.dropFirst().lowercased() }.joined(separator: " ")
        // «Drácula por bram stoker»: el título también venía sin pulir.
        return (head, author)
    }

    /// Quita del final del título el nombre de su autor, aunque venga en otro idioma («Jules Verne» de «Julio Verne»):
    /// basta con que coincida el apellido y que antes haya una palabra más (el nombre).
    static func withoutTrailingAuthor(_ title: String, authors: [String]) -> String {
        var words = title.split(separator: " ").map(String.init)
        guard words.count >= 4 else { return title }
        for author in authors {
            guard let surname = author.split(separator: " ").last.map(String.init), surname.count >= 3 else { continue }
            if words.last.map({ sameName($0, surname) }) == true {
                words.removeLast()
                // El nombre solo si se le parece («Jules» y «Julio»): en «Romeo y Julieta Shakespeare» se queda «Julieta».
                let first = author.split(separator: " ").first.map(String.init) ?? ""
                if let given = words.last, given.count >= 3, first.count >= 3,
                   sameName(String(given.prefix(3)), String(first.prefix(3))) {
                    words.removeLast()
                }
                return words.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " -_.,:;"))
            }
        }
        return title
    }

    /// «La Vuelta Al Mundo En 80 Dias» → «La Vuelta al Mundo en 80 Dias»: en español las palabras cortas (al, en, de,
    /// la…) van en minúscula dentro del título. Las demás se respetan (pueden ser nombres propios).
    static func spanishSmallWords(_ title: String, language: String?) -> String {
        guard language == nil || language == "es" else { return title }
        let small: Set<String> = ["a", "al", "con", "de", "del", "el", "en", "la", "las", "los", "o", "para", "por", "un", "una", "y"]
        var words = title.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        let capitalized = words.dropFirst().filter { small.contains($0.lowercased()) && $0.first?.isUppercase == true }
        // Solo cuando el título viene «Así Con Todo En Mayúscula» (dos o más): «El Señor de los Anillos» se deja.
        guard capitalized.count >= 2 else { return title }
        for index in words.indices.dropFirst() where small.contains(words[index].lowercased()) {
            words[index] = words[index].lowercased()
        }
        return words.joined(separator: " ")
    }

    static func sameName(_ a: String, _ b: String) -> Bool {
        a.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            == b.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    /// «cervantes_don-quijote» → «cervantes don quijote».
    public static func titleFromFileName(_ fileName: String) -> String {
        let base = (fileName as NSString).deletingPathExtension
        return cleanTitle(base.replacingOccurrences(of: "[_]+", with: " ", options: .regularExpression))
    }

    /// «Cortázar, Julio» → «Julio Cortázar»; sin repetidos ni «Desconocido».
    /// «Anónimo» sí es un autor y se queda como viene.
    public static func cleanAuthors(_ authors: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for raw in joinedInitials(authors.flatMap(splitAuthorField).map(withoutRole)) {
            var name = collapseSpaces(raw)
            let parts = name.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            // «Martin Luther King, Jr.» y «Planeta, S.A.» no se invierten.
            let suffixes: Set<String> = ["jr", "jr.", "sr", "sr.", "ii", "iii", "iv", "s.a.", "s.l.", "inc.", "ltd."]
            if parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty, !suffixes.contains(parts[1].lowercased()),
               !parts[1].contains(" ") || parts[0].split(separator: " ").count == 1 {
                name = "\(parts[1]) \(parts[0])"
            }
            name = properCase(name)
            let key = name.lowercased()
            guard !name.isEmpty, !["unknown", "desconocido"].contains(key), seen.insert(key).inserted else { continue }
            result.append(name)
        }
        return result
    }

    /// Sin el rol ni lo que no es nombre: «Jocelyn K. Glei (editor)», «(coord.)», «(tr. H. Cortes)», «Ed.», «PhD»,
    /// «Et Al», años sueltos («1899-1977») y lo que sigue a un corchete del archivo («[12894] (r1.4)»).
    /// «AA. VV.» (varios autores) sí es un autor y se queda.
    static func withoutRole(_ raw: String) -> String {
        var name = raw.replacingOccurrences(of: #"\s*\[.*$"#, with: "", options: .regularExpression)
        let patterns = [
            #"\s*\((ed|eds|editor|editora|editores|ed\. lit|coord|coords|coordinador|coordinadora|comp|comps|compilador|tr|trad|traductor|traductora|translator|ilustrador|illustrator|prólogo|prologo|introd)\.?[^)]*\)"#,
            // El cargo pegado al nombre («K. David Harrison Assistant Professor Of Linguistics Swarthmore College»).
            #"\s+(assistant |associate |emeritus )?professor\s+(of|at)\b.*$"#,
            #"^\s*(ph\.?\s?d\.?|dr\.?)\s+"#, #",?\s+(ph\.?\s?d\.?|psyd)\s*$"#, #",?\s+(ed|eds|editor)\.\s*$"#,
        ]
        for pattern in patterns {
            name = name.replacingOccurrences(of: pattern, with: "", options: [.regularExpression, .caseInsensitive])
        }
        name = collapseSpaces(name)
        let bare = name.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ". "))
        // El programa que convirtió o armó el archivo tampoco es autor («Zamzar», 14 dic 2026).
        if ["et al", "ed", "eds", "editor", "trad", "tr", "coord", "phd", "staff",
            "zamzar", "calibre", "pdfelement", "microsoft word", "hp_administrator", "administrator", "admin"].contains(bare)
            || name.range(of: #"^[\d\s\-–?]+$"#, options: .regularExpression) != nil {
            return ""
        }
        return name
    }

    /// Calibre a veces parte «Jung, C. G.» en dos autores: «Jung» y «C. G.». Solo iniciales no son un autor: van
    /// delante del apellido de antes («C. G. Jung»).
    static func joinedInitials(_ names: [String]) -> [String] {
        var result: [String] = []
        for name in names.map(collapseSpaces) where !name.isEmpty {
            let isInitials = name.range(of: #"^(\p{Lu}\.\s?)+$"#, options: .regularExpression) != nil
            if isInitials, let previous = result.last, !previous.contains(" ") {
                let initials = name.replacingOccurrences(of: #"\.(?=\p{Lu})"#, with: ". ", options: .regularExpression)
                result[result.count - 1] = "\(initials) \(previous)"
            } else {
                result.append(name)
            }
        }
        return result
    }

    /// «CAMILLA TOWNSEND» o «cole nussbaumer knaflic» → «Camilla Townsend», «Cole Nussbaumer Knaflic». Un nombre de
    /// una sola palabra en minúsculas («qntm») es un seudónimo y se respeta; «AA. VV.» también.
    static func properCase(_ name: String) -> String {
        let letters = name.filter(\.isLetter)
        guard letters.count > 3, name.contains(" "), name != "AA. VV." else { return name }
        guard name == name.uppercased() || name == name.lowercased() else { return name }
        let lowerParticles: Set<String> = ["de", "del", "la", "las", "los", "y", "van", "von", "da", "di"]
        return name.lowercased().split(separator: " ").enumerated().map { index, word in
            index > 0 && lowerParticles.contains(String(word)) ? String(word) : word.prefix(1).uppercased() + word.dropFirst()
        }.joined(separator: " ")
    }

    /// «Jorgenson| Eric» es un nombre al revés (→ «Eric Jorgenson», con la coma de siempre); «Ana Pérez| Luis Gómez» y
    /// «Ana; Luis» son varios autores en un solo campo.
    static func splitAuthorField(_ raw: String) -> [String] {
        let parts = raw.components(separatedBy: CharacterSet(charactersIn: "|;"))
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        if raw.contains("|"), parts.count == 2, parts[1].split(separator: " ").count == 1 {
            return ["\(parts[0]), \(parts[1])"]
        }
        return parts.flatMap { $0.components(separatedBy: " & ") }
    }

    /// «spa», «es-MX», «Spanish» → «es».
    public static func cleanLanguage(_ language: String) -> String? {
        let lower = language.lowercased().trimmingCharacters(in: .whitespaces)
        // «und» (sin definir), «zxx» y «mul» no dicen el idioma: se deduce del texto.
        if ["und", "zxx", "mul", "unknown", ""].contains(lower) { return nil }
        let names = ["spanish": "es", "español": "es", "castellano": "es", "english": "en", "inglés": "en"]
        if let code = names[lower] { return code }
        let short = CalibreOPF.iso639_1(lower)
        if short.count == 2 { return short }
        let prefix = short.split(separator: "-").first.map(String.init) ?? short
        return prefix.count == 2 ? prefix : (short.isEmpty ? nil : short)
    }

    /// El idioma del texto (la sinopsis, o el título si no hay), solo si se reconoce con mucha seguridad.
    public static func guessLanguage(_ text: String) -> String? {
        #if canImport(NaturalLanguage)
        let sample = collapseSpaces(text)
        guard sample.filter(\.isLetter).count >= 40 else { return nil }
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(sample)
        guard let (language, confidence) = recognizer.languageHypotheses(withMaximum: 1).first, confidence >= 0.9 else { return nil }
        return language.rawValue.split(separator: "-").first.map(String.init)
        #else
        return nil
        #endif
    }

    /// Fechas a «AAAA» o «AAAA-MM-DD»; descarta lo que no sea fecha.
    public static func cleanDate(_ date: String) -> String? {
        let trimmed = date.trimmingCharacters(in: .whitespaces)
        if trimmed.contains("T"), let day = CalibreOPF.calendarDay(trimmed) {
            return day.hasSuffix("-01-01") ? String(day.prefix(4)) : day
        }
        guard let match = trimmed.range(of: #"^\d{4}(-\d{2}(-\d{2})?)?"#, options: .regularExpression) else { return nil }
        let value = String(trimmed[match])
        // «0101» (el vacío de Calibre) o «2057»: un año imposible no es fecha.
        let year = Int(value.prefix(4)) ?? 0
        let thisYear = Calendar(identifier: .gregorian).component(.year, from: Date())
        guard year >= 1000, year <= thisYear + 1 else { return nil }
        if value.hasSuffix("-01-01") { return String(value.prefix(4)) }
        if value.count == 7 { return value + "-01" }
        return value
    }

    public static func cleanTags(_ tags: [String]) -> [String] {
        var seen = Set<String>()
        // Un enlace ya partido en etiquetas («https:», «archive.org», «details», «laladrona0000zusa»): se va
        // «https:» y los pedazos en minúsculas que lo siguen.
        var inLink = false
        let tags = tags.filter { tag in
            let bare = tag.trimmingCharacters(in: .whitespaces).lowercased()
            if bare == "http:" || bare == "https:" { inLink = true; return false }
            // Los pedazos de un enlace van en minúsculas y sin espacios; «Novela» ya es otra etiqueta.
            let piece = tag.trimmingCharacters(in: .whitespaces)
            if inLink, !piece.isEmpty, !piece.contains(" "), piece == piece.lowercased() { return false }
            inLink = false
            return true
        }
        // Un enlace no es una etiqueta: partido en «/» dejaba «https:», «archive.org», «details»…
        return tags
            .filter { $0.range(of: #"^\s*https?://|^\s*www\."#, options: [.regularExpression, .caseInsensitive]) == nil && !marked($0) }
            .flatMap { $0.components(separatedBy: CharacterSet(charactersIn: ",;/")) }
            .map(collapseSpaces)
            .filter { !$0.isEmpty && $0.count <= 40 }
            .filter { seen.insert($0.lowercased()).inserted }
    }

    /// Solo dígitos (y X final); si no tiene 10 o 13, se deja como venía.
    public static func cleanISBN(_ isbn: String) -> String {
        let digits = isbn.uppercased().filter { $0.isNumber || $0 == "X" }
        return [10, 13].contains(digits.count) ? digits : isbn
    }

    /// El ISBN en 13 dígitos (un ISBN-10 válido se pasa a 13); `nil` si no pasa su dígito de control.
    public static func normalizedISBN(_ isbn: String) -> String? {
        let digits = isbn.uppercased().filter { $0.isNumber || $0 == "X" }
        if digits.count == 13, !digits.contains("X") {
            let values = digits.compactMap(\.wholeNumberValue)
            let sum = values.enumerated().reduce(0) { $0 + $1.element * ($1.offset % 2 == 0 ? 1 : 3) }
            return sum % 10 == 0 ? digits : nil
        }
        guard digits.count == 10 else { return nil }
        let chars = Array(digits)
        guard chars.dropLast().allSatisfy(\.isNumber) else { return nil }
        let sum10 = chars.enumerated().reduce(0) { total, item in
            total + (10 - item.offset) * (item.element == "X" ? 10 : item.element.wholeNumberValue ?? 0)
        }
        guard sum10 % 11 == 0 else { return nil }
        let body = "978" + String(chars.dropLast())
        let sum = body.compactMap(\.wholeNumberValue).enumerated().reduce(0) { $0 + $1.element * ($1.offset % 2 == 0 ? 1 : 3) }
        return body + String((10 - sum % 10) % 10)
    }

    /// Una sinopsis lista para leer. Las de Calibre y los EPUB traen HTML, y las de Google Books
    /// llegan pegadas («dos prólogos.La crítica») y recortadas con « ...»: se separan las frases
    /// y el corte se vuelve «…», como en el resto de la app (barrida del Duo, 1 dic 2026).
    public static func readableSummary(_ html: String) -> String {
        html.replacingOccurrences(of: "<br\\s*/?>|</p>", with: "\n", options: .regularExpression)
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&[a-z]+;|&#\\d+;", with: "", options: .regularExpression)
            .replacingOccurrences(of: "[ \t]+", with: " ", options: .regularExpression)
            .replacingOccurrences(of: " *\n *", with: "\n", options: .regularExpression)
            .replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression)
            // Una frase que termina pegada a la siguiente: minúscula, punto y mayúscula.
            .replacingOccurrences(of: "(\\p{Ll}{2})([.!?])(\\p{Lu}\\p{Ll})", with: "$1$2 $3", options: .regularExpression)
            .replacingOccurrences(of: "\\s*(\\.\\.\\.|…)\\s*$", with: "…", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func collapseSpaces(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
