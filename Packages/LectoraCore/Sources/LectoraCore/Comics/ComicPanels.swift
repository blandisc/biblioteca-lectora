import Foundation

/// Lectura de cómics cuadro por cuadro (CU-1, 3 dic 2026: E1 A1 M1 S1 O1). Encuentra los cuadros de
/// una página en el aparato, sin servidor, los pone en orden de lectura y los guarda por página.

/// Un cuadro de la página, en fracciones de su ancho y su alto (0…1, el origen arriba a la izquierda):
/// así sirve igual a la página chica con que se busca y a la grande que se ve.
public struct ComicPanel: Codable, Equatable, Hashable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x; self.y = y; self.width = width; self.height = height
    }

    /// La página entera: lo que cuenta como cuadro cuando no encuentro ninguno.
    public static let wholePage = ComicPanel(x: 0, y: 0, width: 1, height: 1)

    public var area: Double { width * height }
}

/// Hacia dónde se lee un cómic. El manga, de derecha a izquierda. Se elige por libro (O1).
public enum ComicReadingDirection: String, Codable, CaseIterable, Sendable {
    case leftToRight
    case rightToLeft

    public var name: String {
        switch self {
        case .leftToRight: "Izquierda a derecha"
        case .rightToLeft: "Derecha a izquierda (manga)"
        }
    }
}

/// Una página en grises, chica, como la que se le pasa al buscador: un byte por punto, 0 negro y 255 blanco.
public struct GrayPage: Sendable {
    public let width: Int
    public let height: Int
    public let pixels: [UInt8]

    public init(width: Int, height: Int, pixels: [UInt8]) {
        precondition(pixels.count == width * height, "La página no mide lo que dice")
        self.width = width; self.height = height; self.pixels = pixels
    }

    @inline(__always) func value(_ x: Int, _ y: Int) -> UInt8 { pixels[y * width + x] }
}

/// Busca los cuadros cortando la página por sus calles: las franjas claras que la cruzan de orilla a
/// orilla (el corte X-Y de las páginas impresas). Primero en bandas de arriba abajo, luego cada banda
/// en columnas, y así hasta que ningún pedazo tiene calle. Lo que queda son los cuadros, ya en orden.
public enum ComicPanelFinder {
    /// El ancho de la copia en grises donde busco: chica para que sea rápido (unos 7 ms por página),
    /// grande para que una calle de 2 mm siga midiendo varios puntos.
    public static let sampleWidth = 360.0
    /// Desde qué gris un punto cuenta como papel.
    static let paperLevel: UInt8 = 215
    /// Qué parte de una franja tiene que ser papel para ser calle (deja pasar un globo que la cruza).
    static let gutterShare = 0.97
    /// Lo mínimo que mide una calle, en fracción del lado de la página.
    static let gutterMinimum = 0.006
    /// Un pedazo más chico que esto (en fracción del área de la página) es basura, no un cuadro.
    static let panelMinimumArea = 0.012
    /// Un pedazo más angosto o más bajo que esto (en fracción de la página) tampoco es un cuadro.
    static let panelMinimumSide = 0.06
    /// Hasta dónde se parte: banda, columna, banda dentro de la columna…
    static let maximumDepth = 6

    /// Los cuadros de izquierda a derecha y de arriba abajo; el manga se reordena en `ComicPlan.ordered`.
    public static func panels(in page: GrayPage) -> [ComicPanel] {
        guard page.width > 0, page.height > 0 else { return [.wholePage] }
        let full = Box(x0: 0, y0: 0, x1: page.width, y1: page.height)
        var found: [Box] = []
        split(full.trimmed(in: page) ?? full, page: page, horizontal: true, depth: 0, into: &found)
        let total = Double(page.width * page.height)
        let panels = found
            .filter { Double($0.area) / total >= panelMinimumArea
                && Double($0.width) / Double(page.width) >= panelMinimumSide
                && Double($0.height) / Double(page.height) >= panelMinimumSide }
            .map { ComicPanel(x: Double($0.x0) / Double(page.width), y: Double($0.y0) / Double(page.height),
                              width: Double($0.width) / Double(page.width), height: Double($0.height) / Double(page.height)) }
        if panels.count <= 1 { return [.wholePage] }
        return panels
    }

    struct Box: Equatable {
        var x0, y0, x1, y1: Int
        var width: Int { x1 - x0 }
        var height: Int { y1 - y0 }
        var area: Int { width * height }

        /// La caja sin sus orillas de papel; nil si es toda papel.
        func trimmed(in page: GrayPage) -> Box? {
            var b = self
            while b.y0 < b.y1, ComicPanelFinder.isPaper(row: b.y0, from: b.x0, to: b.x1, page: page) { b.y0 += 1 }
            while b.y1 > b.y0, ComicPanelFinder.isPaper(row: b.y1 - 1, from: b.x0, to: b.x1, page: page) { b.y1 -= 1 }
            while b.x0 < b.x1, ComicPanelFinder.isPaper(column: b.x0, from: b.y0, to: b.y1, page: page) { b.x0 += 1 }
            while b.x1 > b.x0, ComicPanelFinder.isPaper(column: b.x1 - 1, from: b.y0, to: b.y1, page: page) { b.x1 -= 1 }
            return b.width > 0 && b.height > 0 ? b : nil
        }
    }

    static func isPaper(row y: Int, from x0: Int, to x1: Int, page: GrayPage) -> Bool {
        guard x1 > x0 else { return true }
        var light = 0
        for x in x0..<x1 where page.value(x, y) >= paperLevel { light += 1 }
        return Double(light) / Double(x1 - x0) >= gutterShare
    }

    static func isPaper(column x: Int, from y0: Int, to y1: Int, page: GrayPage) -> Bool {
        guard y1 > y0 else { return true }
        var light = 0
        for y in y0..<y1 where page.value(x, y) >= paperLevel { light += 1 }
        return Double(light) / Double(y1 - y0) >= gutterShare
    }

    /// Parte la caja por sus calles en un sentido; cada pedazo se parte en el otro.
    static func split(_ box: Box, page: GrayPage, horizontal: Bool, depth: Int, into found: inout [Box]) {
        let pieces = cut(box, page: page, horizontal: horizontal)
        if pieces.count <= 1 {
            // Sin calle en este sentido: pruebo el otro una vez antes de darlo por cuadro.
            let other = depth < maximumDepth ? cut(box, page: page, horizontal: !horizontal) : []
            if other.count <= 1 { found.append(box); return }
            for piece in other { split(piece, page: page, horizontal: horizontal, depth: depth + 1, into: &found) }
            return
        }
        for piece in pieces {
            if depth >= maximumDepth { found.append(piece) } else {
                split(piece, page: page, horizontal: !horizontal, depth: depth + 1, into: &found)
            }
        }
    }

    /// Los pedazos que quedan entre calles; arriba abajo (horizontal) o izquierda a derecha.
    static func cut(_ box: Box, page: GrayPage, horizontal: Bool) -> [Box] {
        let length = horizontal ? box.height : box.width
        let minimum = max(1, Int((Double(horizontal ? page.height : page.width) * gutterMinimum).rounded()))
        var pieces: [Box] = []
        var start: Int? = nil
        var paperRun = 0
        for i in 0..<length {
            let paper = horizontal
                ? isPaper(row: box.y0 + i, from: box.x0, to: box.x1, page: page)
                : isPaper(column: box.x0 + i, from: box.y0, to: box.y1, page: page)
            if paper {
                paperRun += 1
                if paperRun >= minimum, let s = start {
                    pieces.append(piece(box, s, i - paperRun + 1, horizontal))
                    start = nil
                }
            } else {
                if start == nil { start = i }
                paperRun = 0
            }
        }
        if let s = start { pieces.append(piece(box, s, length, horizontal)) }
        return pieces.compactMap { $0.trimmed(in: page) }
    }

    static func piece(_ box: Box, _ from: Int, _ to: Int, _ horizontal: Bool) -> Box {
        horizontal ? Box(x0: box.x0, y0: box.y0 + from, x1: box.x1, y1: box.y0 + to)
                   : Box(x0: box.x0 + from, y0: box.y0, x1: box.x0 + to, y1: box.y1)
    }
}

/// Lo que guardo de un cómic: sus cuadros por página (para no buscarlos dos veces), hacia dónde se
/// lee y dónde ibas. Un archivo por libro.
public struct ComicPlan: Codable, Equatable, Sendable {
    /// Sube si cambia cómo se buscan los cuadros: los guardados con otra versión se buscan otra vez.
    public static let finderVersion = 1

    public var version = ComicPlan.finderVersion
    public var direction: ComicReadingDirection = .leftToRight
    public var pages: [Int: [ComicPanel]] = [:]
    public var page = 0
    public var panel = 0
    /// Lo que salió al mirar si el PDF tiene cuadros: así no se vuelve a buscar (nil: no se ha mirado).
    public var hasPanels: Bool?

    public init() {}

    /// Este plan con los cuadros recién buscados y lo que salió de mirarlos; dónde ibas no cambia.
    public func merging(found: [Int: [ComicPanel]], hasPanels: Bool) -> ComicPlan {
        var plan = self
        plan.pages.merge(found) { kept, _ in kept }
        plan.hasPanels = hasPanels
        return plan
    }

    /// Los cuadros de una página en el orden de este libro. Se guardan de izquierda a derecha; para
    /// manga se reordena cada banda (los cuadros que comparten renglón) de derecha a izquierda.
    public func panels(on page: Int) -> [ComicPanel]? {
        guard let stored = pages[page] else { return nil }
        return Self.ordered(stored, direction: direction)
    }

    /// Ordena cuadros guardados de izquierda a derecha según hacia dónde se lee: por bandas de arriba
    /// abajo (un cuadro empieza banda nueva si queda debajo de la mitad del anterior), y dentro de cada
    /// banda de izquierda a derecha o al revés.
    public static func ordered(_ panels: [ComicPanel], direction: ComicReadingDirection) -> [ComicPanel] {
        guard direction == .rightToLeft else { return panels }
        var bands: [[ComicPanel]] = []
        for panel in panels {
            if let last = bands.last?.last, panel.y < last.y + last.height / 2, panel.x != last.x {
                bands[bands.count - 1].append(panel)
            } else {
                bands.append([panel])
            }
        }
        return bands.flatMap { $0.sorted { $0.x > $1.x } }
    }

    /// El paso siguiente o anterior: el cuadro de al lado o, al final de la página, la otra página.
    /// `counts` dice cuántos cuadros tiene cada página ya buscada (nil si todavía no).
    public enum Step: Equatable, Sendable { case panel(page: Int, panel: Int), end, start }

    public static func step(from page: Int, panel: Int, forward: Bool, pageCount: Int, panelsOnPage: (Int) -> Int) -> Step {
        let here = panelsOnPage(page)
        if forward {
            if panel + 1 < here { return .panel(page: page, panel: panel + 1) }
            return page + 1 < pageCount ? .panel(page: page + 1, panel: 0) : .end
        }
        if panel > 0 { return .panel(page: page, panel: panel - 1) }
        guard page > 0 else { return .start }
        return .panel(page: page - 1, panel: max(0, panelsOnPage(page - 1) - 1))
    }
}

/// Guarda el plan de cada cómic junto a lo demás de la app: un JSON por libro.
public struct ComicPlanStore: Sendable {
    public let folder: URL

    public init(folder: URL) { self.folder = folder }

    func file(for key: String) -> URL {
        let safe = key.map { $0.isLetter || $0.isNumber || $0 == "-" ? $0 : "_" }
        return folder.appendingPathComponent(String(safe)).appendingPathExtension("json")
    }

    /// El plan guardado; uno nuevo si no hay o si se buscó con otra versión (pero conserva el sentido y dónde ibas).
    public func load(_ key: String) -> ComicPlan {
        guard let data = try? Data(contentsOf: file(for: key)),
              var plan = try? JSONDecoder().decode(ComicPlan.self, from: data) else { return ComicPlan() }
        if plan.version != ComicPlan.finderVersion {
            plan.pages = [:]
            plan.version = ComicPlan.finderVersion
        }
        return plan
    }

    public func save(_ plan: ComicPlan, for key: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(plan).write(to: file(for: key), options: .atomic)
    }
}
