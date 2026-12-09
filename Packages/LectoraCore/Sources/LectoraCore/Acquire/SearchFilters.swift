import Foundation

/// Lo que una fuente puede filtrar por sí misma; lo demás lo filtra Gabinete sobre lo que llega.
public struct FilterSupport: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let language = FilterSupport(rawValue: 1)
    public static let format = FilterSupport(rawValue: 2)
    public static let years = FilterSupport(rawValue: 4)
    public static let order = FilterSupport(rawValue: 8)
    public static let exactPhrase = FilterSupport(rawValue: 16)
}

/// Los filtros de «Buscar libros»: los mismos para todas las fuentes.
public struct SearchFilters: Equatable, Sendable {
    public enum Order: String, Sendable, CaseIterable, Identifiable {
        case relevance, newest
        public var id: String { rawValue }
    }

    /// Código de dos letras («es»); nil = todos los idiomas.
    public var language: String?
    /// nil = EPUB y PDF.
    public var format: BookOffer.Format?
    public var yearFrom: Int?
    public var yearTo: Int?
    public var order: Order = .relevance
    public var exactPhrase = false

    public init(language: String? = nil, format: BookOffer.Format? = nil, yearFrom: Int? = nil, yearTo: Int? = nil,
                order: Order = .relevance, exactPhrase: Bool = false) {
        self.language = language; self.format = format; self.yearFrom = yearFrom; self.yearTo = yearTo
        self.order = order; self.exactPhrase = exactPhrase
    }

    /// Cuántos filtros hay puestos (el número que lleva el botón). El idioma de fábrica no cuenta como puesto por la
    /// persona: lo cuenta quien llama con `ignoring`.
    public func activeCount(ignoring defaultLanguage: String? = nil) -> Int {
        var count = 0
        if let language, language != defaultLanguage { count += 1 }
        if format != nil { count += 1 }
        if yearFrom != nil || yearTo != nil { count += 1 }
        if order != .relevance { count += 1 }
        if exactPhrase { count += 1 }
        return count
    }

    /// ¿Este libro pasa los filtros que su fuente no hizo por sí misma? Lo que la fuente no dice (idioma, año o formato
    /// que faltan) no se esconde: es mejor ver de más que perder un libro bueno.
    public func matches(_ offer: BookOffer, native: FilterSupport) -> Bool {
        if !native.contains(.language), let language, let code = offer.language.flatMap(BookLanguage.code(for:)), code != language {
            return false
        }
        if !native.contains(.format), let format, let own = offer.format, own != format { return false }
        if !native.contains(.years), let year = offer.year {
            if let yearFrom, year < yearFrom { return false }
            if let yearTo, year > yearTo { return false }
        }
        return true
    }
}

/// Idiomas: cada fuente los dice a su manera («spa», «es», «Spanish»); aquí se entienden todos como «es».
public enum BookLanguage {
    /// Los que se ofrecen para elegir, en el orden en que salen.
    public static let common = ["es", "en", "fr", "de", "it", "pt", "ca", "la"]

    private static let names: [String: String] = [
        "es": "spanish", "en": "english", "fr": "french", "de": "german", "it": "italian", "pt": "portuguese",
        "ca": "catalan", "la": "latin", "ru": "russian", "zh": "chinese", "ja": "japanese",
    ]
    private static let threeLetters: [String: String] = [
        "spa": "es", "eng": "en", "fre": "fr", "fra": "fr", "ger": "de", "deu": "de", "ita": "it", "por": "pt",
        "cat": "ca", "lat": "la", "rus": "ru", "chi": "zh", "zho": "zh", "jpn": "ja",
    ]

    /// «spa», «ES», «Spanish», «español» → «es»; nil si no se reconoce. Entiende todos los idiomas del estándar ISO
    /// (no solo los que se ofrecen para elegir): un libro en finés no se hace pasar por uno sin idioma.
    public static func code(for raw: String) -> String? {
        let text = raw.trimmingCharacters(in: .whitespaces).lowercased()
        guard !text.isEmpty else { return nil }
        if text.count == 2, Locale.LanguageCode(text).isISOLanguage { return text }
        if let code = threeLetters[text] { return code }
        if text.count == 3, let two = Locale.LanguageCode(text).identifier(.alpha2) { return two }
        if let found = names.first(where: { $0.value == text }) { return found.key }
        let spanish = ["español": "es", "inglés": "en", "francés": "fr", "alemán": "de", "italiano": "it", "portugués": "pt",
                       "catalán": "ca", "latín": "la"]
        if let code = spanish[text] { return code }
        return byEnglishName[text]
    }

    /// «hungarian» → «hu», con los nombres en inglés de todos los idiomas ISO (así los escribe Project Gutenberg).
    private static let byEnglishName: [String: String] = {
        let english = Locale(identifier: "en")
        var map: [String: String] = [:]
        for language in Locale.LanguageCode.isoLanguageCodes {
            let id = language.identifier
            guard id.count == 2, let name = english.localizedString(forLanguageCode: id)?.lowercased() else { continue }
            map[name] = id
        }
        return map
    }()

    /// El código de un nombre de idioma en inglés («Hungarian» → «hu»); nil si no es un idioma.
    public static func code(forEnglishName name: String) -> String? {
        byEnglishName[name.trimmingCharacters(in: .whitespaces).lowercased()]
    }

    /// El nombre en inglés que usan las fuentes que filtran por nombre («spanish»).
    public static func englishName(for code: String) -> String? { names[code] }

    /// «Español», en el idioma de la app.
    public static func label(for code: String) -> String {
        Locale(identifier: "es").localizedString(forLanguageCode: code)?.capitalizedFirst ?? code.uppercased()
    }

    /// Todos los idiomas que se pueden elegir: los comunes primero y luego el resto, por orden alfabético.
    public static var all: [String] {
        let rest = Set(byEnglishName.values).subtracting(common)
        return common + rest.sorted { label(for: $0).localizedStandardCompare(label(for: $1)) == .orderedAscending }
    }

    /// El idioma del aparato, si es uno de los que se ofrecen.
    public static var device: String? {
        let code = Locale.current.language.languageCode?.identifier
        return code.flatMap { common.contains($0) ? $0 : nil }
    }
}

private extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
