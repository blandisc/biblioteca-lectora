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

    /// Las dos mitades comparten una franja para no perder texto sobre el corte.
    public enum Adjustment: Sendable { case columns, rows, expand }

    public func adjusted(_ adjustment: Adjustment) -> [ComicPanel]? {
        let minimum = ComicPanelFinder.panelMinimumSide
        let half = 0.5 + ComicPlan.spreadOverlap / 2
        switch adjustment {
        case .columns:
            guard width >= 2 * minimum else { return nil }
            return [ComicPanel(x: x, y: y, width: width * half, height: height),
                    ComicPanel(x: x + width * (1 - half), y: y, width: width * half, height: height)]
        case .rows:
            guard height >= 2 * minimum else { return nil }
            return [ComicPanel(x: x, y: y, width: width, height: height * half),
                    ComicPanel(x: x, y: y + height * (1 - half), width: width, height: height * half)]
        case .expand:
            guard self != .wholePage else { return nil }
            let margin = 0.05
            let left = max(0, x - margin), top = max(0, y - margin)
            return [ComicPanel(x: left, y: top, width: min(1, x + width + margin) - left,
                               height: min(1, y + height + margin) - top)]
        }
    }

    fileprivate func intersectionArea(_ other: ComicPanel) -> Double {
        let w = min(x + width, other.x + other.width) - max(x, other.x)
        let h = min(y + height, other.y + other.height) - max(y, other.y)
        return max(0, w) * max(0, h)
    }

    /// Si `inner` cabe entero dentro de este cuadro.
    public func contains(_ inner: ComicPanel) -> Bool {
        let e = 1e-6
        return inner.x >= x - e && inner.y >= y - e && inner.x + inner.width <= x + width + e
            && inner.y + inner.height <= y + height + e
    }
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

    /// La misma página más chica, promediando los puntos de cada celda.
    func scaled(toWidth target: Int) -> GrayPage {
        let newHeight = max(1, height * target / width)
        var out = [UInt8](repeating: 0, count: target * newHeight)
        for y in 0..<newHeight {
            let sy0 = y * height / newHeight, sy1 = max(sy0 + 1, (y + 1) * height / newHeight)
            for x in 0..<target {
                let sx0 = x * width / target, sx1 = max(sx0 + 1, (x + 1) * width / target)
                var sum = 0
                for sy in sy0..<sy1 { for sx in sx0..<sx1 { sum += Int(pixels[sy * width + sx]) } }
                out[y * target + x] = UInt8(sum / ((sy1 - sy0) * (sx1 - sx0)))
            }
        }
        return GrayPage(width: target, height: newHeight, pixels: out)
    }
}

/// Busca los cuadros de una página (v2, 11 dic 2026). Tres ideas, sin aprendizaje automático:
///
/// 1. **El papel es el color de la orilla.** La calle no siempre es blanca: en manga y cómics oscuros es negra, en
///    escaneos viejos es amarillenta o gris. Se toma el tono más común en el borde de la página y cuenta como calle lo
///    que se le parece. Si la orilla no es pareja (dibujo a sangre), se prueban calle clara y calle oscura.
/// 2. **Corte por calles** (el corte X-Y de las páginas impresas): franjas de papel que cruzan de orilla a orilla,
///    primero en bandas, luego cada banda en columnas. Es lo que mejor lee una cuadrícula y ya da el orden.
/// 3. **Manchas de dibujo** (componentes conexos): cuando no hay calle recta (viñetas inclinadas o sueltas), cada
///    cuadro es una mancha de tinta rodeada de papel. Se usa cuando el corte no encuentra nada y dentro de un pedazo
///    grande que esconde una calle inclinada.
public enum ComicPanelFinder {
    /// El ancho de la copia en grises donde busco: grande para que una calle de 2 mm siga midiendo varios puntos
    /// (con 360, las de Little Nemo se perdían), y aún rápido (unos 4 ms por página en el iPhone, con la segunda
    /// búsqueda en chico).
    public static let sampleWidth = 600.0
    /// Sin una orilla pareja, desde qué gris un punto cuenta como papel claro, y hasta cuál como papel oscuro.
    static let paperLevel: UInt8 = 215
    static let darkPaperLevel: UInt8 = 45
    /// Qué tanto puede apartarse un punto del tono de la orilla y seguir siendo papel (papel viejo, ruido de escaneo).
    static let paperTolerance = 38
    /// Qué parte de la orilla tiene que ser de un mismo tono para tomarlo como el del papel.
    static let borderAgreement = 0.6
    /// Qué parte de una franja tiene que ser papel para ser calle (deja pasar un globo que la cruza).
    static let gutterShare = 0.97
    /// Lo mínimo que mide una calle, en fracción del lado de la página.
    static let gutterMinimum = 0.006
    /// Un pedazo más chico que esto (en fracción del área de la página) es basura, no un cuadro.
    static let panelMinimumArea = 0.012
    /// Un pedazo más angosto o más bajo que esto (en fracción de la página) tampoco es un cuadro: es la raya del borde
    /// de un escaneo o un recuadro de texto, y acercarse a él lo agrandaba diez veces.
    static let panelMinimumSide = 0.06
    /// Hasta dónde se parte: banda, columna, banda dentro de la columna…
    static let maximumDepth = 6
    /// Una calle que cruzan globos: basta con que esta parte sea papel si a cada lado tiene el borde de un cuadro.
    static let crossedGutterShare = 0.7
    /// Qué parte de una línea tiene que ser tinta para contar como el borde de un cuadro.
    static let borderShare = 0.6
    /// Una línea de borde compartido: casi toda de tinta, delgada, con menos tinta a cada lado.
    static let ruleShare = 0.85
    static let ruleMaximum = 0.02
    static let ruleNeighbors = 0.7
    static let darkRuleNeighbors = 0.5
    /// Un pedazo del corte más grande que esto (fracción de la página) se mira otra vez buscando manchas.
    static let refineArea = 0.2
    /// Una caja que queda dentro de otra en esta proporción es parte de ella (un recuadro de texto, un inserto).
    static let containedShare = 0.85

    /// Los cuadros en orden de lectura de izquierda a derecha; el manga se reordena en `ComicPlan.ordered`.
    public static func panels(in page: GrayPage) -> [ComicPanel] {
        guard page.width > 0, page.height > 0 else { return [.wholePage] }
        // En dos tamaños: el grande separa calles de un par de puntos (Little Nemo, tiras de periódico), el chico
        // junta mejor el dibujo suelto de manga y color.
        let large = panelsAtOneSize(page)
        // La chica solo si la grande no encontró cuadros: antes ganaba la que tuviera más, y la chica parte
        // cuadros en pedazos que el autor no dibujó (13 dic 2026, La Liga: 1 de cada 4 páginas).
        if large.count <= 1, page.width > Int(smallWidth) + 40 {
            let small = panelsAtOneSize(page.scaled(toWidth: Int(smallWidth)))
            if small.count > large.count { return readingColumns(small, in: page) }
        }
        return readingColumns(refining(large, in: page), in: page)
    }

    /// Qué parte de lo dibujado tienen que cubrir los cuadros para leer la página cuadro a cuadro.
    static let minimumCoverage = 0.6

    /// El tamaño chico de la segunda búsqueda.
    static let smallWidth = 360.0

    static func panelsAtOneSize(_ page: GrayPage) -> [ComicPanel] {
        guard page.width > 0, page.height > 0 else { return [.wholePage] }
        var best: [Box] = []
        for paper in papers(of: page) {
            let found = find(page, paper: paper)
            if found.count > best.count { best = found }
            if best.count >= 2 { break }
        }
        if best.count <= 1 { return [.wholePage] }
        // Si los cuadros dejan fuera buena parte de lo dibujado (una página de texto, de anuncios o de cartas con
        // dibujos sueltos), leerla cuadro a cuadro se brinca el texto: se lee entera.
        let drawn = content(in: page)
        let covered = best.reduce(0) { $0 + $1.area }
        if Double(covered) < minimumCoverage * drawn.area * Double(page.width * page.height) { return [.wholePage] }
        return normalized(best, in: page)
    }

    static func normalized(_ boxes: [Box], in page: GrayPage) -> [ComicPanel] {
        boxes.map { ComicPanel(x: Double($0.x0) / Double(page.width), y: Double($0.y0) / Double(page.height),
                                     width: Double($0.width) / Double(page.width), height: Double($0.height) / Double(page.height)) }
    }

    /// Solo reconsideramos una región con espacio para dos cuadros grandes. En los
    /// escaneos las calles pueden estar en sombra aunque el margen sea blanco.
    static func refining(_ first: [ComicPanel], in page: GrayPage) -> [ComicPanel] {
        guard let index = first.indices.max(by: { first[$0].area < first[$1].area }),
              first[index].area >= 2 * refineArea,
              let paper = papers(of: page).first, paper.low > 128 else { return first }
        let shaded = Paper(low: max(128, paper.low - paperTolerance), high: 255)
        let region = first[index]
        let boxes = find(page, paper: shaded).filter { box in
            let x = Double(box.x0 + box.x1) / (2 * Double(page.width))
            let y = Double(box.y0 + box.y1) / (2 * Double(page.height))
            return x >= region.x && x <= region.x + region.width && y >= region.y && y <= region.y + region.height
        }
        // Exigir una distribución de cuadros, no una raya aislada. Conservar
        // el orden de los demás cuadros y no sustituirlos por el segundo análisis.
        guard boxes.count >= 3 else { return first }
        let candidate = normalized(readingOrder(boxes), in: page)
        var covered = 0.0
        for (i, box) in candidate.enumerated() {
            let inside = box.intersectionArea(region)
            guard inside >= innerCoverage * box.area else { return first }
            for (j, other) in first.enumerated() where j != index {
                if box.intersectionArea(other) > (1 - innerCoverage) * min(other.area, box.area) { return first }
            }
            covered += inside
            for earlier in candidate[..<i] {
                let overlap = box.intersectionArea(earlier)
                guard overlap <= (1 - innerCoverage) * min(box.area, earlier.area) else { return first }
                covered -= overlap
            }
        }
        let required = region == .wholePage ? minimumCoverage : innerCoverage
        guard covered >= required * region.area else { return first }
        var result = first
        result.replaceSubrange(index...index, with: candidate)
        return result
    }

    /// Lo dibujado de la página sin sus márgenes de papel (con un poco de aire), para que la página completa use
    /// toda la pantalla. La página entera si casi no tiene margen o si es toda papel.
    public static func content(in page: GrayPage) -> ComicPanel {
        guard page.width > 0, page.height > 0, let paper = papers(of: page).first else { return .wholePage }
        let mask = Mask(page, paper)
        // Empieza un poco adentro (los escaneos traen sombra o una raya en la orilla) y cuenta como margen
        // un renglón casi todo de papel (motas y números de página no lo detienen).
        let edge = Int(Double(min(page.width, page.height)) * contentEdge)
        var box = Box(x0: edge, y0: edge, x1: page.width - edge, y1: page.height - edge)
        while box.y0 < box.y1, paperShare(row: box.y0, box, mask) >= contentPaperShare { box.y0 += 1 }
        while box.y1 > box.y0, paperShare(row: box.y1 - 1, box, mask) >= contentPaperShare { box.y1 -= 1 }
        while box.x0 < box.x1, paperShare(column: box.x0, box, mask) >= contentPaperShare { box.x0 += 1 }
        while box.x1 > box.x0, paperShare(column: box.x1 - 1, box, mask) >= contentPaperShare { box.x1 -= 1 }
        guard box.width > 0, box.height > 0 else { return .wholePage }
        let pad = max(1, Int(Double(min(page.width, page.height)) * contentPad))
        let padded = Box(x0: max(0, box.x0 - pad), y0: max(0, box.y0 - pad),
                         x1: min(page.width, box.x1 + pad), y1: min(page.height, box.y1 + pad))
        let share = Double(padded.area) / Double(page.width * page.height)
        guard share < contentKeepsAll, share > contentMinimum else { return .wholePage }
        return ComicPanel(x: Double(padded.x0) / Double(page.width), y: Double(padded.y0) / Double(page.height),
                          width: Double(padded.width) / Double(page.width), height: Double(padded.height) / Double(page.height))
    }

    /// El aire que se deja alrededor de lo dibujado, y desde qué tamaño se recorta (menos de esto no vale la pena,
    /// y algo diminuto es una página casi en blanco: se ve entera).
    static let contentPad = 0.012
    static let contentEdge = 0.012
    static let contentPaperShare = 0.92

    static func paperShare(row y: Int, _ box: Box, _ mask: Mask) -> Double {
        var n = 0
        for x in box.x0..<max(box.x0, box.x1) where mask.isPaper(x, y) { n += 1 }
        return Double(n) / Double(max(1, box.width))
    }

    static func paperShare(column x: Int, _ box: Box, _ mask: Mask) -> Double {
        var n = 0
        for y in box.y0..<max(box.y0, box.y1) where mask.isPaper(x, y) { n += 1 }
        return Double(n) / Double(max(1, box.height))
    }
    static let contentKeepsAll = 0.97
    static let contentMinimum = 0.15

    /// Qué cuenta como papel, en el orden en que se prueba: el tono de la orilla si es parejo; si no, claro y oscuro.
    static func papers(of page: GrayPage) -> [Paper] {
        var counts = [Int](repeating: 0, count: 256)
        var total = 0
        let ring = max(2, min(page.width, page.height) / 60)
        for y in 0..<page.height {
            let edgeRow = y < ring || y >= page.height - ring
            for x in 0..<page.width where edgeRow || x < ring || x >= page.width - ring {
                counts[Int(page.value(x, y))] += 1; total += 1
            }
        }
        // El tono más común, con su vecindad (una ventana del ancho de la tolerancia).
        var window = 0, best = 0, bestCenter = 255
        let half = paperTolerance / 2
        for level in 0..<256 {
            window += counts[level]
            if level - (2 * half + 1) >= 0 { window -= counts[level - (2 * half + 1)] }
            if window > best { best = window; bestCenter = max(0, level - half) }
        }
        let light = Paper(low: Int(paperLevel), high: 255), dark = Paper(low: 0, high: Int(darkPaperLevel))
        guard total > 0, Double(best) / Double(total) >= borderAgreement else { return [light, dark] }
        // La ventana ganadora puede acabar justo en blanco. Su centro geométrico era
        // 236 incluso con todo el margen a 255 y borraba los fondos pastel de las viñetas.
        // Usamos el tono medio de los puntos que realmente hay dentro de esa ventana.
        let range = max(0, bestCenter - half)...min(255, bestCenter + half)
        let weight = range.reduce(0) { $0 + counts[$1] }
        if weight > 0 {
            let sum = range.reduce(0) { $0 + $1 * counts[$1] }
            bestCenter = (sum + weight / 2) / weight
        }
        let found = Paper(low: max(0, bestCenter - paperTolerance), high: min(255, bestCenter + paperTolerance))
        return bestCenter >= 128 ? [found, dark] : [found, light]
    }

    struct Paper: Equatable { var low: Int; var high: Int }

    /// El tono de la orilla de lo dibujado (ya sin el margen) si es parejo: oscuro o claro. nil si no lo es.
    static func innerPaper(of page: GrayPage, in box: Box) -> Paper? {
        let ring = max(2, min(box.width, box.height) / 60)
        guard box.width > 4 * ring, box.height > 4 * ring else { return nil }
        var dark = 0, light = 0, total = 0
        for y in box.y0..<box.y1 {
            let edgeRow = y < box.y0 + ring || y >= box.y1 - ring
            for x in box.x0..<box.x1 where edgeRow || x < box.x0 + ring || x >= box.x1 - ring {
                let value = page.value(x, y)
                if value <= darkPaperLevel { dark += 1 } else if value >= paperLevel { light += 1 }
                total += 1
            }
        }
        guard total > 0 else { return nil }
        // Una calle negra se ve en casi media orilla (lo demás es dibujo a sangre); una de papel claro, en casi toda.
        if dark > light, Double(dark) / Double(total) >= innerDarkAgreement { return Paper(low: 0, high: Int(darkPaperLevel)) }
        if Double(light) / Double(total) >= innerAgreement { return Paper(low: Int(paperLevel), high: 255) }
        return nil
    }

    /// Qué parte de la orilla de lo dibujado tiene que ser de un mismo lado (oscuro o claro) para ser su papel.
    static let innerAgreement = 0.8
    static let innerDarkAgreement = 0.4
    /// Qué tan angosta (fracción de la página) es la raya de orilla que delata calles de otro tono.
    static let sliverSide = 0.1
    /// Qué parte de lo dibujado llenan los cuadros con calles de otro tono.
    static let innerCoverage = 0.85
    /// Y ninguno es una mancha chica (un brillo dentro de una ilustración a sangre).
    static let innerMinimumArea = 0.03

    /// La página como papel (1) o tinta (0), para no comparar tonos en cada vuelta.
    struct Mask {
        let width: Int, height: Int
        let paper: [UInt8]
        /// La calle es oscura (manga, cómics de calle negra).
        let darkPaper: Bool
        init(_ page: GrayPage, _ tone: Paper) {
            width = page.width; height = page.height; darkPaper = tone.high < 128
            paper = page.pixels.map { Int($0) >= tone.low && Int($0) <= tone.high ? 1 : 0 }
        }
        @inline(__always) func isPaper(_ x: Int, _ y: Int) -> Bool { paper[y * width + x] == 1 }

        /// Trazos de tinta separados por papel y densidad compatible con letras.
        func strokes(at y: Int, in span: Range<Int>) -> (runs: Int, spaced: Bool) {
            var marks = 0, runs = 0, ink = false
            for x in span {
                let dark = !isPaper(x, y)
                if dark {
                    marks += 1
                    if !ink { runs += 1 }
                }
                ink = dark
            }
            return (runs, marks * 10 > span.count && marks * 2 < span.count)
        }
    }

    static func find(_ page: GrayPage, paper: Paper) -> [Box] {
        let mask = Mask(page, paper)
        let full = Box(x0: 0, y0: 0, x1: page.width, y1: page.height)
        guard let content = full.trimmed(in: mask) else { return [] }
        // Papel dentro del papel: un escaneo con margen blanco y calles negras adentro (La Liga Extraordinaria y
        // muchos cómics oscuros). Las calles son las del tono de la orilla de lo dibujado, no las del margen: antes
        // las rayas negras de las orillas salían como cuadros y dos cuadros con calle negra entre ellos iban juntos.
        if let inner = innerPaper(of: page, in: content), (inner.low == 0) != (paper.high < 128) {
            let innerMask = Mask(page, inner)
            let outer = find(page, mask: mask, content: content)
            // Solo si la lectura con el margen no encontró cuadros o deja la señal: una raya angosta pegada a la orilla.
            let edgeSliver = outer.contains { box in
                (Double(box.width) < sliverSide * Double(page.width) && (box.x0 <= content.x0 + 2 || box.x1 >= content.x1 - 2))
                    || (Double(box.height) < sliverSide * Double(page.height) && (box.y0 <= content.y0 + 2 || box.y1 >= content.y1 - 2))
            }
            guard edgeSliver || outer.count <= 1, let trimmed = content.trimmed(in: innerMask) else { return outer }
            let found = find(page, mask: innerMask, content: trimmed)
            // Gana la lectura que cubre más de lo dibujado: un cuadro de tinta pareja no es calle negra.
            let area = { (boxes: [Box]) in boxes.reduce(0) { $0 + $1.area } }
            // Cuadros separados por calle negra llenan casi todo lo dibujado; una portada oscura o una página de
            // texto con un grabado, no.
            let tiles = Double(area(found)) >= innerCoverage * Double(content.area)
                && found.allSatisfy { Double($0.area) >= innerMinimumArea * Double(page.width * page.height) }
            return found.count >= 2 && tiles && (outer.count <= 1 || area(found) > area(outer)) ? found : outer
        }
        return find(page, mask: mask, content: content)
    }

    /// En una fila con marcos cerrados, los blancos de los globos no separan cuadros.
    /// Se busca tinta a lo largo de los cuatro lados, tolerando inclinación y esquinas redondeadas.
    static func framed(_ box: Box, mask: Mask) -> Bool {
        func edge(_ horizontal: Bool, _ end: Bool) -> Bool {
            let length = horizontal ? box.width : box.height
            let side = horizontal ? box.height : box.width
            let band = min(side, max(2, side / 25))
            var gaps = 0
            for i in 0..<length {
                var marked = false
                for j in 0..<band {
                    let offset = end ? side - 1 - j : j
                    if !mask.isPaper(box.x0 + (horizontal ? i : offset), box.y0 + (horizontal ? offset : i)) {
                        marked = true
                        break
                    }
                }
                if !marked { gaps += 1 }
                if gaps * 10 > length { return false }
            }
            return true
        }
        return edge(true, false) && edge(true, true) && edge(false, false) && edge(false, true)
    }

    static func find(_ page: GrayPage, mask: Mask, content: Box) -> [Box] {
        var cut: [Box] = []
        split(content, mask: mask, horizontal: true, depth: 0, into: &cut)
        let pageArea = Double(page.width * page.height)
        var result: [Box] = []
        for piece in cut {
            // Un pedazo grande puede esconder cuadros separados por una calle inclinada: se buscan sus manchas.
            if Double(piece.area) / pageArea >= refineArea {
                let inside = valid(blobs(in: piece, mask: mask), page: page)
                // Dos manchas que ocupan casi el mismo lugar dentro de una franja ya
                // separada son partes del dibujo. No repetirlas como cuadros distintos.
                if inside.count >= 2 {
                    let repeated = cut.count > 1 && inside.indices.contains { i in
                        inside[..<i].contains { inside[i].overlap($0) * 2 > min(inside[i].area, $0.area) }
                    }
                    if !repeated { result.append(contentsOf: inside); continue }
                }
            }
            result.append(piece)
        }
        return includingCaptions(valid(result, page: page, keepOrder: true), mask: mask)
    }

    /// Una columna de prosa suele quedar en fragmentos separados por renglones
    /// que la búsqueda de cuadros descartó. Reconstruirla solo si todas las
    /// columnas tienen líneas de texto repetidas y hay tinta en un hueco.
    static func readingColumns(_ panels: [ComicPanel], in page: GrayPage) -> [ComicPanel] {
        let frames = includingColumnStarts(panels, in: page)
        guard frames.count >= 4 else { return frames }
        var columns: [[ComicPanel]] = []
        for frame in frames.sorted(by: { $0.x < $1.x }) {
            if let last = columns.last?.first, frame.x < last.x + last.width {
                let span = max(last.width, frame.x + frame.width - last.x)
                guard min(last.width, frame.width) >= innerCoverage * span else { return frames }
                columns[columns.count - 1].append(frame)
            } else {
                columns.append([frame])
            }
        }
        guard columns.count >= 2, columns.allSatisfy({ $0.count >= 2 }),
              let paper = papers(of: page).first, paper.low > 128 else { return frames }
        let mask = Mask(page, paper)
        var result: [ComicPanel] = []
        var missing = false
        for column in columns {
            let sorted = column.sorted { $0.y < $1.y }
            let x = sorted.map(\.x).min() ?? 0
            let right = sorted.map { $0.x + $0.width }.max() ?? 0
            if let prior = result.last, x < prior.x + prior.width { return frames }
            let span = Int((x * Double(page.width)).rounded())..<Int((right * Double(page.width)).rounded())
            var lines = 0, inLine = false
            for (i, box) in sorted.enumerated() {
                let bottom = box.y + box.height
                let end = i + 1 < sorted.count ? sorted[i + 1].y : bottom
                guard bottom <= end + 1e-6 else { return frames }
                let gap = Int((bottom * Double(page.height)).rounded())
                let first = Int((box.y * Double(page.height)).rounded())
                var skipped = 0
                for row in first..<Int((end * Double(page.height)).rounded()) {
                    let ink = mask.strokes(at: row, in: span)
                    if ink.spaced && ink.runs >= 5 {
                        if !inLine { lines += 1 }
                        inLine = true
                        if row >= gap { skipped += 1 }
                    } else if ink.runs <= 1 { inLine = false }
                }
                if skipped >= 3 { missing = true }
                result.append(ComicPanel(x: x, y: box.y, width: right - x, height: end - box.y))
            }
            guard lines >= 6 else { return frames }
        }
        return missing ? result : frames
    }

    /// Si dos columnas contiguas empiezan a distinta altura, comprobar si falta
    /// el comienzo de una de ellas. Hacerlo al final para que ampliar el texto
    /// nunca sirva como evidencia para aceptar otra división de página.
    static func includingColumnStarts(_ panels: [ComicPanel], in page: GrayPage) -> [ComicPanel] {
        guard panels.count > 1, let top = panels.map(\.y).min() else { return panels }
        lazy var columnMask: Mask? = {
            guard let paper = papers(of: page).first, paper.low > 128 else { return nil }
            return Mask(page, paper)
        }()
        return panels.map { box in
            guard box.y - top >= panelMinimumSide,
                  panels.contains(where: { other in
                      other.y == top && other.y + other.height > box.y &&
                      min(box.width, other.width) >= innerCoverage * max(box.width, other.width)
                  }),
                  !panels.contains(where: { $0.y < box.y && $0.x < box.x + box.width && $0.x + $0.width > box.x })
            else { return box }
            guard let mask = columnMask else { return box }
            let first = Int((top * Double(page.height)).rounded())
            let end = Int((box.y * Double(page.height)).rounded())
            let x0 = Int((box.x * Double(page.width)).rounded())
            let x1 = Int(((box.x + box.width) * Double(page.width)).rounded())
            var lines = 0, inLine = false
            for y in first..<end {
                let ink = mask.strokes(at: y, in: x0..<x1)
                if ink.spaced && ink.runs >= 3 {
                    if !inLine { lines += 1 }
                    inLine = true
                } else if ink.runs == 0 { inLine = false }
            }
            guard lines >= 3 else { return box }
            return ComicPanel(x: box.x, y: top, width: box.width, height: box.height + (box.y - top))
        }
    }

    /// Entre dos filas puede quedar narración sin marco. Si varias líneas de píxeles
    /// contienen tinta repartida a lo ancho, darle un turno antes de la fila siguiente.
    static func includingCaptions(_ panels: [Box], mask: Mask) -> [Box] {
        guard panels.count > 1 else { return panels }
        var result: [Box] = []
        var bottom = panels[0].y1
        for (index, panel) in panels.enumerated() {
            if panel.y0 > bottom {
                let top = panels[index...].map(\.y0).min() ?? panel.y0
                let gap = top - bottom
                if gap >= mask.height / 40, gap <= mask.height / 10 {
                    // Un texto breve puede ocupar menos de media página. Varias
                    // letras separadas lo distinguen de un borde o una raya continua.
                    var lines = 0, brokenLines = 0
                    let minimumLines = max(3, mask.height / 150)
                    for y in bottom..<top {
                        let ink = mask.strokes(at: y, in: 0..<mask.width)
                        if ink.spaced {
                            lines += 1
                            if ink.runs >= 3 { brokenLines += 1 }
                        }
                    }
                    if lines >= minimumLines {
                        let pad = max(1, mask.height / 80)
                        let band = Box(x0: 0, y0: bottom, x1: mask.width, y1: top)
                        if let text = band.trimmed(in: mask), text.width * 2 > mask.width || brokenLines >= minimumLines {
                            // Si continúa una columna, leerlo con ella antes de pasar a la vecina.
                            if text.width * 2 <= mask.width, let column = result.lastIndex(where: {
                                $0.y1 == bottom && abs($0.x0 - text.x0) <= pad && abs($0.x1 - text.x1) <= pad
                            }) {
                                result[column].x0 = min(result[column].x0, text.x0)
                                result[column].x1 = max(result[column].x1, text.x1)
                                result[column].y1 = min(top, text.y1 + pad)
                            } else {
                                result.append(Box(x0: max(0, text.x0 - pad), y0: max(bottom, text.y0 - pad),
                                                  x1: min(mask.width, text.x1 + pad), y1: min(mask.height, text.y1 + pad)))
                            }
                        }
                    }
                }
            }
            result.append(panel)
            bottom = max(bottom, panel.y1)
        }
        return result
    }

    /// Las cajas que pueden ser cuadros: ni muy chicas ni metidas dentro de otra.
    static func valid(_ boxes: [Box], page: GrayPage, keepOrder: Bool = false) -> [Box] {
        let total = Double(page.width * page.height)
        let sized = boxes.filter { Double($0.area) / total >= panelMinimumArea
            && Double($0.width) / Double(page.width) >= panelMinimumSide
            && Double($0.height) / Double(page.height) >= panelMinimumSide }
        let kept = sized.enumerated().filter { index, box in
            !sized.enumerated().contains { other, outer in
                other != index && outer.area >= box.area && Double(box.overlap(outer)) >= containedShare * Double(box.area)
                    && (outer.area > box.area || other < index)
            }
        }.map(\.element)
        return keepOrder ? kept : readingOrder(kept)
    }

    /// De arriba abajo por renglones (dos cajas comparten renglón si se enciman más de la mitad de la más baja) y,
    /// en cada renglón, de izquierda a derecha.
    static func readingOrder(_ boxes: [Box]) -> [Box] {
        var rows: [[Box]] = []
        for box in boxes.sorted(by: { $0.y0 < $1.y0 }) {
            if let index = rows.firstIndex(where: { row in row.contains { shared($0, box) } }) {
                rows[index].append(box)
            } else {
                rows.append([box])
            }
        }
        // Una caja alta puede reunir en la misma fila varias cajas apiladas.
        // Leer cada columna de arriba abajo aunque sus bordes no estén alineados.
        return rows.flatMap { row -> [Box] in
            var columns: [[Box]] = []
            for box in row.sorted(by: { $0.x0 < $1.x0 }) {
                if let column = columns.last, column.allSatisfy({ other in
                    let common = min(other.x1, box.x1) - max(other.x0, box.x0)
                    return common * 2 > min(other.width, box.width) && !shared(other, box)
                }) {
                    columns[columns.count - 1].append(box)
                } else {
                    columns.append([box])
                }
            }
            return columns.flatMap { $0.sorted { $0.y0 < $1.y0 } }
        }
    }

    private static func shared(_ a: Box, _ b: Box) -> Bool {
        let overlap = min(a.y1, b.y1) - max(a.y0, b.y0)
        return Double(overlap) > 0.5 * Double(min(a.height, b.height))
    }

    /// Las manchas de tinta dentro de una caja (vecinos de cuatro lados), como cajas.
    static func blobs(in box: Box, mask: Mask) -> [Box] {
        let width = box.width, height = box.height
        var seen = [Bool](repeating: false, count: width * height)
        var stack: [Int] = []
        var found: [Box] = []
        for start in 0..<(width * height) where !seen[start] {
            let sx = box.x0 + start % width, sy = box.y0 + start / width
            seen[start] = true
            guard !mask.isPaper(sx, sy) else { continue }
            var b = Box(x0: sx, y0: sy, x1: sx + 1, y1: sy + 1)
            stack.append(start)
            while let index = stack.popLast() {
                let lx = index % width, ly = index / width
                let x = box.x0 + lx, y = box.y0 + ly
                b.x0 = min(b.x0, x); b.y0 = min(b.y0, y); b.x1 = max(b.x1, x + 1); b.y1 = max(b.y1, y + 1)
                for (nx, ny) in [(lx - 1, ly), (lx + 1, ly), (lx, ly - 1), (lx, ly + 1)]
                    where nx >= 0 && ny >= 0 && nx < width && ny < height {
                    let next = ny * width + nx
                    if seen[next] { continue }
                    seen[next] = true
                    if !mask.isPaper(box.x0 + nx, box.y0 + ny) { stack.append(next) }
                }
            }
            found.append(b)
        }
        return found
    }

    struct Box: Equatable {
        var x0, y0, x1, y1: Int
        var width: Int { x1 - x0 }
        var height: Int { y1 - y0 }
        var area: Int { width * height }

        func overlap(_ other: Box) -> Int {
            max(0, min(x1, other.x1) - max(x0, other.x0)) * max(0, min(y1, other.y1) - max(y0, other.y0))
        }

        /// La caja sin sus orillas de papel; nil si es toda papel.
        func trimmed(in mask: Mask) -> Box? {
            var b = self
            while b.y0 < b.y1, ComicPanelFinder.isPaper(row: b.y0, from: b.x0, to: b.x1, mask: mask) { b.y0 += 1 }
            while b.y1 > b.y0, ComicPanelFinder.isPaper(row: b.y1 - 1, from: b.x0, to: b.x1, mask: mask) { b.y1 -= 1 }
            while b.x0 < b.x1, ComicPanelFinder.isPaper(column: b.x0, from: b.y0, to: b.y1, mask: mask) { b.x0 += 1 }
            while b.x1 > b.x0, ComicPanelFinder.isPaper(column: b.x1 - 1, from: b.y0, to: b.y1, mask: mask) { b.x1 -= 1 }
            return b.width > 0 && b.height > 0 ? b : nil
        }
    }

    static func isPaper(row y: Int, from x0: Int, to x1: Int, mask: Mask) -> Bool {
        guard x1 > x0 else { return true }
        var light = 0
        for x in x0..<x1 where mask.isPaper(x, y) { light += 1 }
        return Double(light) / Double(x1 - x0) >= gutterShare
    }

    static func isPaper(column x: Int, from y0: Int, to y1: Int, mask: Mask) -> Bool {
        guard y1 > y0 else { return true }
        var light = 0
        for y in y0..<y1 where mask.isPaper(x, y) { light += 1 }
        return Double(light) / Double(y1 - y0) >= gutterShare
    }

    /// Parte la caja por sus calles en un sentido; cada pedazo se parte en el otro.
    static func split(_ box: Box, mask: Mask, horizontal: Bool, depth: Int, into found: inout [Box]) {
        found.append(contentsOf: split(box, mask: mask, horizontal: horizontal, depth: depth))
    }

    static func split(_ box: Box, mask: Mask, horizontal: Bool, depth: Int) -> [Box] {
        let pieces = cut(box, mask: mask, horizontal: horizontal)
        // Una calle casi vacía puede atravesar el marco fino de un cartucho.
        // Preferir las calles sin tinta cuando delimitan cuadros completos.
        if pieces.count >= 2 {
            guard depth < maximumDepth else { return pieces }
            let intact = cut(box, mask: mask, horizontal: horizontal, strict: true)
            if intact.count >= 2, intact.allSatisfy({ panelSized($0, mask: mask) }),
               intact.contains(where: { framed($0, mask: mask) }) {
                return joined(box, intact, mask: mask, horizontal: !horizontal, depth: depth + 1)
            }
            return joined(box, pieces, mask: mask, horizontal: !horizontal, depth: depth + 1)
        }
        guard depth < maximumDepth else { return [box] }
        // Sin calle en este sentido: pruebo el otro una vez antes de darlo por cuadro.
        let other = cut(box, mask: mask, horizontal: !horizontal)
        if other.count >= 2 { return joined(box, other, mask: mask, horizontal: horizontal, depth: depth + 1) }
        // Y si no, las calles que cruzan globos (entre dos bordes de cuadro), y luego los cuadros que comparten un
        // solo borde, sin calle (Little Nemo, tiras de periódico; en calle negra, una raya negra delgada), en los
        // dos sentidos.
        for finder in [crossedCut, ruleCut, darkRuleCut] {
            let first = finder(box, mask, horizontal)
            if first.count >= 2 { return joined(box, first, mask: mask, horizontal: !horizontal, depth: depth + 1) }
            let second = finder(box, mask, !horizontal)
            if second.count >= 2 { return joined(box, second, mask: mask, horizontal: horizontal, depth: depth + 1) }
        }
        return [box]
    }

    /// Parte cada pedazo y junta lo que salió, salvo que el corte deshaga un cuadro: si un pedazo del tamaño de un
    /// cuadro, o uno metido entre otros dos, se deshace en migajas (ninguna del tamaño de un cuadro), la calle era
    /// cielo o papel dentro del dibujo, y la caja va entera (13 dic 2026, La Liga p2: un cielo sin borde partía la
    /// fila de arriba y el último cuadro).
    static func joined(_ box: Box, _ pieces: [Box], mask: Mask, horizontal: Bool, depth: Int) -> [Box] {
        // Un corte pequeño dentro de un marco cerrado suele aislar el globo de su dibujo.
        if Double(box.area) <= 0.24 * Double(mask.width * mask.height),
           pieces.contains(where: { $0.width * 8 < mask.width || $0.height * 8 < mask.height }),
           panelSized(box, mask: mask), framed(box, mask: mask) { return [box] }
        let parts = pieces.map { split($0, mask: mask, horizontal: horizontal, depth: depth) }
        // Un texto también se deshace en migajas (sus renglones), pero en muchas y delgadas: eso no es un cuadro.
        // (`horizontal` es el sentido en que se parten los pedazos: el corte de la caja fue en el otro.)
        let crumbs = parts.indices.filter { !parts[$0].contains { panelSized($0, mask: mask) } }
        let shattered = crumbs.contains { parts[$0].count > maximumCrumbPieces }
        if panelSized(box, mask: mask), crumbs.count <= maximumCrumbs, crumbs.count < parts.count, !shattered, crumbs.contains(where: { index in
            panelSized(pieces[index], mask: mask) || (index > 0 && index < parts.count - 1
                && Double(horizontal ? pieces[index].width : pieces[index].height)
                    >= crumbMinimum * Double(horizontal ? mask.width : mask.height))
        }) { return [box] }
        return parts.flatMap { $0 }
    }

    /// Cuántos pedazos deshechos en migajas aguanta un corte antes de leerse como texto y no como cuadro.
    static let maximumCrumbs = 2
    /// Y en cuántas migajas se deshace a lo más un pedazo de dibujo (una columna de texto se deshace en decenas).
    static let maximumCrumbPieces = 8
    /// Lo mínimo que mide de grueso una migaja metida entre dos pedazos para delatar un cuadro partido (un renglón
    /// de texto mide menos).
    static let crumbMinimum = 0.015

    /// Si una caja mide lo que un cuadro (los mismos mínimos que `valid`).
    static func panelSized(_ box: Box, mask: Mask) -> Bool {
        Double(box.area) / Double(mask.width * mask.height) >= panelMinimumArea
            && Double(box.width) / Double(mask.width) >= panelMinimumSide
            && Double(box.height) / Double(mask.height) >= panelMinimumSide
    }

    /// Los pedazos que quedan entre calles; arriba abajo (horizontal) o izquierda a derecha.
    static func cut(_ box: Box, mask: Mask, horizontal: Bool, strict: Bool = false) -> [Box] {
        let length = horizontal ? box.height : box.width
        let minimum = max(1, Int((Double(horizontal ? mask.height : mask.width) * gutterMinimum).rounded()))
        var pieces: [Box] = []
        var start: Int? = nil
        var paperRun = 0
        for i in 0..<length {
            let paper = paperShare(box, i, mask: mask, horizontal: horizontal) >= (strict ? 1 : gutterShare)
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
        return pieces.compactMap { $0.trimmed(in: mask) }
    }

    /// Qué parte de una línea de la caja es papel.
    static func paperShare(_ box: Box, _ i: Int, mask: Mask, horizontal: Bool) -> Double {
        var light = 0
        if horizontal {
            let y = box.y0 + i
            for x in box.x0..<box.x1 where mask.isPaper(x, y) { light += 1 }
            return Double(light) / Double(max(1, box.width))
        }
        let x = box.x0 + i
        for y in box.y0..<box.y1 where mask.isPaper(x, y) { light += 1 }
        return Double(light) / Double(max(1, box.height))
    }

    /// Las calles que cruza un globo o una cola: la franja es papel en buena parte (no toda) y tiene a cada lado,
    /// a pocos puntos, una línea casi toda de tinta: el borde de los dos cuadros. Un cielo blanco dentro de un
    /// dibujo no tiene esos dos bordes, así que no se corta.
    static func crossedCut(_ box: Box, mask: Mask, horizontal: Bool) -> [Box] {
        let length = horizontal ? box.height : box.width
        guard length > 4 else { return [] }
        let minimum = max(1, Int((Double(horizontal ? mask.height : mask.width) * gutterMinimum).rounded()))
        let shares = (0..<length).map { paperShare(box, $0, mask: mask, horizontal: horizontal) }
        let reach = max(2, minimum)
        // En escaneos estrechos bastan dos líneas si hay papel claro entre ambos
        // bordes y queda espacio para un cuadro a cada lado.
        let margin = Int(Double(horizontal ? mask.height : mask.width) * panelMinimumSide)
        func border(_ range: some Sequence<Int>) -> Bool {
            range.contains { $0 >= 0 && $0 < length && 1 - shares[$0] >= borderShare }
        }
        var cuts: [(Int, Int)] = []
        var i = 0
        while i < length {
            guard shares[i] >= crossedGutterShare else { i += 1; continue }
            var j = i
            while j < length, shares[j] >= crossedGutterShare { j += 1 }
            let thin = j - i >= 2 && i - (cuts.last?.1 ?? 0) >= margin && length - j >= margin
                && shares[i..<j].contains { $0 >= 0.80 }
            if j - i >= minimum || thin, i > 0, j < length, border((i - reach)..<i), border(j..<(j + reach)) { cuts.append((i, j)) }
            i = j
        }
        guard !cuts.isEmpty else { return [] }
        var pieces: [Box] = []
        var start = 0
        for (from, to) in cuts { pieces.append(piece(box, start, from, horizontal)); start = to }
        pieces.append(piece(box, start, length, horizontal))
        return pieces.compactMap { $0.trimmed(in: mask) }
    }

    /// Corta por las líneas de borde que cruzan la caja de orilla a orilla: delgadas (un cielo negro relleno es
    /// grueso y no cuenta), con menos tinta a cada lado y lejos de las orillas de la caja (esas son su marco).
    static func ruleCut(_ box: Box, mask: Mask, horizontal: Bool) -> [Box] {
        ruleCut(box, mask: mask, horizontal: horizontal, paperLine: false)
    }

    /// En calle negra, el borde compartido es una raya negra delgada (del color de la calle) entre dos dibujos: un
    /// cuadro metido en otro sin calle (13 dic 2026, La Liga p20). Solo en calle oscura: en papel claro, una raya
    /// blanca es casi siempre parte del dibujo.
    static func darkRuleCut(_ box: Box, mask: Mask, horizontal: Bool) -> [Box] {
        // Solo en una caja grande (en un cuadro chico, una raya negra es un poste o una sombra) y con mucho menos
        // negro a cada lado.
        guard mask.darkPaper, Double(box.area) >= refineArea * Double(mask.width * mask.height) else { return [] }
        return ruleCut(box, mask: mask, horizontal: horizontal, paperLine: true)
    }

    static func ruleCut(_ box: Box, mask: Mask, horizontal: Bool, paperLine: Bool) -> [Box] {
        let length = horizontal ? box.height : box.width
        let side = Int(Double(horizontal ? mask.height : mask.width) * panelMinimumSide)
        guard length > 2 * side else { return [] }
        let ink = (0..<length).map {
            let paper = paperShare(box, $0, mask: mask, horizontal: horizontal)
            return paperLine ? paper : 1 - paper
        }
        let thickest = max(2, Int(Double(length) * ruleMaximum))
        var cuts: [(Int, Int)] = []
        var i = side
        while i < length - side {
            guard ink[i] >= ruleShare else { i += 1; continue }
            var j = i
            while j < length, ink[j] >= ruleShare { j += 1 }
            let before = (max(0, i - 4)..<i).map { ink[$0] }.min() ?? 1
            let after = (j..<min(length, j + 4)).map { ink[$0] }.min() ?? 1
            let neighbors = paperLine ? darkRuleNeighbors : ruleNeighbors
            if j - i <= thickest, j < length - side, before < neighbors, after < neighbors,
               (paperLine || reachesBothEnds(box, i, j, mask: mask, horizontal: horizontal)) {
                cuts.append((i, j))
            }
            i = j
        }
        guard !cuts.isEmpty else { return [] }
        var pieces: [Box] = []
        var start = 0
        for (from, to) in cuts { pieces.append(piece(box, start, from, horizontal)); start = to }
        pieces.append(piece(box, start, length, horizontal))
        return pieces.compactMap { $0.trimmed(in: mask) }
    }

    /// Un borde compartido llega a las dos orillas de la caja; el de un recuadro dentro de un cuadro, no.
    static func reachesBothEnds(_ box: Box, _ from: Int, _ to: Int, mask: Mask, horizontal: Bool) -> Bool {
        let span = horizontal ? box.width : box.height
        let edge = max(2, span / 12)
        func inked(_ range: Range<Int>) -> Bool {
            var ink = 0, count = 0
            for along in range { for across in from..<to {
                let x = horizontal ? box.x0 + along : box.x0 + across
                let y = horizontal ? box.y0 + across : box.y0 + along
                count += 1; if !mask.isPaper(x, y) { ink += 1 }
            } }
            return count > 0 && Double(ink) / Double(count) >= ruleShare
        }
        return inked(0..<edge) && inked((span - edge)..<span)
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
    public static let finderVersion = 14

    public var version = ComicPlan.finderVersion
    public var direction: ComicReadingDirection = .leftToRight
    public var pages: [Int: [ComicPanel]] = [:]
    public var page = 0
    public var panel = 0
    /// Lo que salió al mirar si el PDF tiene cuadros: así no se vuelve a buscar (nil: no se ha mirado).
    public var hasPanels: Bool?
    /// Elegiste el sentido a mano: ya no lo cambia lo que diga la ficha del cómic.
    public var directionChosen: Bool?
    /// CC-5: las páginas que corregiste a mano (cuadros unidos o «Leer esta página entera»). Mandan sobre lo
    /// que encontró el buscador y no se borran al subir `finderVersion`: son tuyas.
    public var corrected: [Int: [ComicPanel]]?

    /// El sondeo del PDF puede guardar el plan actualizado antes de abrir el lector.
    /// Se conserva solo el encuadre pendiente, nunca toda la caché anterior.
    fileprivate var previousFocus: ComicPanel?

    /// Se llama al recibir una imagen válida. Si el índice cambió, recuperar el
    /// mismo dibujo por área común. En un empate manda el orden de lectura.
    public mutating func resumeIndex(on target: Int, requested: Int, in ordered: [ComicPanel]) -> Int {
        defer { previousFocus = nil }
        let fallback = min(max(0, requested), max(0, ordered.count - 1))
        guard page == target, panel == requested, let old = previousFocus else { return fallback }
        var best = fallback, score = 0.0
        for (index, box) in ordered.enumerated() {
            let common = old.intersectionArea(box)
            guard common > 0 else { continue }
            let overlap = common / (old.area + box.area - common)
            if overlap > score { best = index; score = overlap }
        }
        return best
    }

    public init() {}

    /// Para analizar la página sin aplicar todavía el sentido de lectura. Ordenar dos veces
    /// en manga puede cambiar de fila un cuadro junto a una columna alta.
    public func unorderedPanels(on page: Int) -> [ComicPanel]? { corrected?[page] ?? pages[page] }

    /// Cuántos cuadros tiene una página ya buscada (nil si todavía no).
    public func count(on page: Int) -> Int? { unorderedPanels(on: page)?.count }

    /// Si la página tiene una corrección tuya.
    public func isCorrected(_ page: Int) -> Bool { corrected?[page] != nil }

    /// El índice visible es de lectura. Guardar las mitades en el orden original
    /// para que al cambiar de sentido el manga no se invierta dos veces.
    public func adjusting(page: Int, panel: Int, adjustment: ComicPanel.Adjustment) -> (plan: Self, focus: ComicPanel)? {
        guard var base = unorderedPanels(on: page), base.indices.contains(panel) else { return nil }
        let current = Self.ordered(base, direction: direction)[panel]
        guard let index = base.firstIndex(of: current), let parts = current.adjusted(adjustment) else { return nil }
        base.replaceSubrange(index...index, with: parts)
        var plan = self
        plan.corrected = (corrected ?? [:]).merging([page: base]) { _, new in new }
        return (plan, Self.ordered(parts, direction: direction)[0])
    }

    /// CC-5 · Une el cuadro `panel` (en el orden de lectura) con el que sigue en uno solo: el rectángulo
    /// que cubre a los dos, para que ninguno se parta. Devuelve nil si no hay siguiente.
    public func joining(page: Int, panel: Int) -> ComicPlan? {
        guard let base = unorderedPanels(on: page) else { return nil }
        let reading = Self.ordered(base, direction: direction)
        guard reading.indices.contains(panel), reading.indices.contains(panel + 1) else { return nil }
        let a = reading[panel], b = reading[panel + 1]
        let x0 = min(a.x, b.x), y0 = min(a.y, b.y)
        let union = ComicPanel(x: x0, y: y0, width: max(a.x + a.width, b.x + b.width) - x0,
                               height: max(a.y + a.height, b.y + b.height) - y0)
        var joined = base
        guard let first = joined.firstIndex(of: a) else { return nil }
        joined[first] = union
        if let second = joined.indices.first(where: { $0 != first && joined[$0] == b }) { joined.remove(at: second) }
        // Un cuadro que ya quedaba dentro del unido sobra: se vería dos veces.
        joined = joined.enumerated().filter { $0.element == union || !union.contains($0.element) }.map(\.element)
        var plan = self
        plan.corrected = (corrected ?? [:]).merging([page: joined]) { _, new in new }
        return plan
    }

    /// CC-5 · Dónde te quedas tras corregir: el cuadro que contiene al que veías, si no el que tiene su centro,
    /// si no el de centro más cercano.
    public static func nearest(to seen: ComicPanel, in panels: [ComicPanel]) -> Int {
        if let whole = panels.firstIndex(where: { $0 != .wholePage && $0.contains(seen) }) { return whole }
        let cx = seen.x + seen.width / 2, cy = seen.y + seen.height / 2
        func holds(_ p: ComicPanel) -> Bool { cx >= p.x && cx <= p.x + p.width && cy >= p.y && cy <= p.y + p.height }
        if let inside = panels.firstIndex(where: { $0 != .wholePage && holds($0) }) { return inside }
        func gap(_ p: ComicPanel) -> Double { hypot(p.x + p.width / 2 - cx, p.y + p.height / 2 - cy) }
        return panels.indices.min { gap(panels[$0]) < gap(panels[$1]) } ?? 0
    }

    /// CC-5 · «Leer esta página entera»: sin cuadros.
    public func wholePage(_ page: Int) -> ComicPlan {
        var plan = self
        plan.corrected = (corrected ?? [:]).merging([page: [.wholePage]]) { _, new in new }
        return plan
    }

    /// CC-5 · «Volver a los cuadros detectados».
    public func undoingCorrection(_ page: Int) -> ComicPlan {
        var plan = self
        plan.corrected?[page] = nil
        if plan.corrected?.isEmpty == true { plan.corrected = nil }
        return plan
    }

    /// Los cuadros de una página en el orden de este libro. Se guardan de izquierda a derecha; para
    /// manga se reordena cada banda (los cuadros que comparten renglón) de derecha a izquierda.
    public func panels(on page: Int) -> [ComicPanel]? {
        guard let stored = unorderedPanels(on: page) else { return nil }
        return Self.ordered(stored, direction: direction)
    }

    /// Ordena cuadros guardados de izquierda a derecha según hacia dónde se lee: por bandas de arriba
    /// abajo (un cuadro empieza banda nueva si queda debajo de la mitad del anterior), y dentro de cada
    /// banda de izquierda a derecha o al revés.
    /// Una doble página (más ancha que alta) en una pantalla parada se lee en dos mitades, en el sentido de
    /// lectura; si no, se ve lo dibujado completo. `content` es lo dibujado sin márgenes.
    public static func wholePageSteps(content: ComicPanel, pageAspect: Double, screenAspect: Double,
                                      direction: ComicReadingDirection) -> [ComicPanel] {
        guard pageAspect > 0, screenAspect > 0, screenAspect < 1,
              content.width * pageAspect / content.height >= spreadAspect else { return [content] }
        let half = content.width * (0.5 + spreadOverlap / 2)
        let left = ComicPanel(x: content.x, y: content.y, width: half, height: content.height)
        let right = ComicPanel(x: content.x + content.width - half, y: content.y, width: half, height: content.height)
        return direction == .rightToLeft ? [right, left] : [left, right]
    }

    /// Desde qué tan ancha (ancho entre alto) una página es doble, y cuánto se enciman sus mitades.
    static let spreadAspect = 1.2
    static let spreadOverlap = 0.04

    public static func ordered(_ panels: [ComicPanel], direction: ComicReadingDirection) -> [ComicPanel] {
        guard direction == .rightToLeft else { return panels }
        // En prosa se invierten columnas completas, conservando los fragmentos
        // contiguos de cada columna de arriba abajo.
        if panels.count >= 4, let first = panels.first {
            var columns = [[first]]
            for box in panels.dropFirst() {
                guard let previous = columns.last?.last else { break }
                if box.x == previous.x, box.width == previous.width,
                   abs(box.y - previous.y - previous.height) < 1e-6 {
                    columns[columns.count - 1].append(box)
                } else if box.x >= previous.x + previous.width, box.y < previous.y {
                    columns.append([box])
                } else {
                    return byBands(panels)
                }
            }
            if columns.count > 1, columns.allSatisfy({ $0.count >= 2 }) {
                return columns.reversed().flatMap { $0 }
            }
        }
        return byBands(panels)
    }

    fileprivate static func byBands(_ panels: [ComicPanel]) -> [ComicPanel] {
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
    public func load(_ key: String, resuming position: (page: Int, panel: Int)? = nil) -> ComicPlan {
        var plan = ComicPlan()
        if let data = try? Data(contentsOf: file(for: key)),
           let stored = try? JSONDecoder().decode(ComicPlan.self, from: data) { plan = stored }
        // La posición sincronizada puede ir por delante del último plan local.
        if let position, position.page != plan.page || position.panel != plan.panel {
            plan.page = position.page
            plan.panel = position.panel
            plan.previousFocus = nil
        }
        if plan.version != ComicPlan.finderVersion {
            if !plan.isCorrected(plan.page), let stored = plan.pages[plan.page] {
                // El índice de la versión anterior de manga se guardó por bandas.
                let old = plan.direction == .rightToLeft && plan.version < 14
                    ? ComicPlan.byBands(stored) : ComicPlan.ordered(stored, direction: plan.direction)
                if old.indices.contains(plan.panel), old[plan.panel] != .wholePage {
                    plan.previousFocus = old[plan.panel]
                }
            }
            plan.pages = [:]
            plan.hasPanels = nil
            plan.version = ComicPlan.finderVersion
        }
        return plan
    }

    public func save(_ plan: ComicPlan, for key: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(plan).write(to: file(for: key), options: .atomic)
    }
}
