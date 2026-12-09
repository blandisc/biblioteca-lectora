import LectoraCore
import SwiftUI

/// TB2 (4 dic 2026) · La hoja «Cómo se lee» de un PDF o un cómic: dos pestañas grandes, Página y Cómic,
/// cada una con su ícono que se mueve cuando está elegida, y adentro mosaicos vivos como los de «Pasar
/// la hoja» en un libro. La pestaña Cómic, la primera vez en un PDF, busca los cuadros con un borde
/// verde que se llena alrededor de ella (QT1); tocarla otra vez lo detiene.
enum ReadTab { case page, comic }

/// Lo que se dibuja en un mosaico.
enum LookArt {
    case pages, spread, scroll, panels, whole, leftToRight, rightToLeft, glide, fade
}

/// El progreso de un dibujo, de 0 a 1, en vuelta. Quieto (0) si no está elegido o con Reducir movimiento.
private struct LookClock<Content: View>: View {
    let active: Bool
    @ViewBuilder let content: (Double) -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()

    var body: some View {
        let moving = active && !reduceMotion
        TimelineView(.animation(paused: !moving)) { timeline in
            let elapsed = max(timeline.date.timeIntervalSince(start), 0)
            content(moving ? elapsed.truncatingRemainder(dividingBy: Theme.Reader.lookLoop) / Theme.Reader.lookLoop : 0)
        }
    }
}

/// El dibujito de una opción: hojas que pasan, dos que se abren, una tira que sube, cuadros que se acercan…
struct LookPreview: View {
    let art: LookArt
    let active: Bool

    var body: some View {
        let size = Theme.Size.lookArt
        LookClock(active: active) { p in
            Canvas { context, canvas in draw(&context, canvas, p) }
        }
        .frame(width: size.width, height: size.height)
        // El dibujo no se sale de su lugar: «cuadro por cuadro» se acerca y antes asomaba cortado.
        .clipped()
        .accessibilityHidden(true)
    }

    private func draw(_ c: inout GraphicsContext, _ s: CGSize, _ p: Double) {
        let ink = GraphicsContext.Shading.color(Theme.ink)
        let faint = GraphicsContext.Shading.color(Theme.track)
        let page = Theme.Size.lookPage
        let r = Theme.Radius.swatch
        func box(_ rect: CGRect, _ shade: GraphicsContext.Shading) {
            c.fill(Path(roundedRect: rect, cornerRadius: r), with: shade)
        }
        let top = (s.height - page.height) / 2
        switch art {
        case .pages:
            // Una hoja entra por la derecha y sale por la izquierda.
            let x = (s.width - page.width) / 2 + s.width * (Self.ease(p) - 0.5) * -1
            box(CGRect(x: x, y: top, width: page.width, height: page.height), ink)
        case .spread:
            // La hoja izquierda se abre como libro.
            let open = min(1, p * 2)
            let half = s.width / 2
            box(CGRect(x: half, y: top, width: page.width, height: page.height), ink)
            let w = page.width * open
            box(CGRect(x: half - w, y: top, width: w, height: page.height), ink)
        case .scroll:
            // Tres hojas que suben sin parar.
            let step = page.height / 2 + r
            for i in 0..<3 {
                let y = Double(i) * step - p * step
                box(CGRect(x: (s.width - page.width) / 2, y: y, width: page.width, height: page.height / 2), ink)
            }
        case .panels, .whole:
            // Cuatro cuadros; en «cuadro por cuadro» la vista se acerca al primero y regresa.
            let zoom = art == .panels ? 1 + Self.bump(p) : 1
            let gap = r
            let w = (s.width - gap) / 2, h = (s.height - gap) / 2
            c.scaleBy(x: zoom, y: zoom)
            for i in 0..<4 {
                let column = Double(i % 2), row = Double(i / 2)
                box(CGRect(x: column * (w + gap), y: row * (h + gap), width: w, height: h), ink)
            }
        case .leftToRight, .rightToLeft:
            // Tres cuadros que se encienden en el orden en que se leen.
            let gap = r, w = (s.width - 2 * gap) / 3
            // En reposo se enciende el primero que se lee, así «Manga» y «Izquierda a derecha» no se ven iguales.
            let lit = active ? Int(p * 3) : 0
            for i in 0..<3 {
                let slot = art == .leftToRight ? i : 2 - i
                box(CGRect(x: Double(slot) * (w + gap), y: top, width: w, height: page.height), i == lit ? ink : faint)
            }
        case .glide, .fade:
            // Dos cuadros; el que se lee está en tinta. «Viaja»: el marco va del primero al segundo.
            // «Se funde»: el primero se apaga mientras el segundo se enciende, sin moverse.
            let gap = r, w = (s.width - gap) / 2
            let left = CGRect(x: 0, y: top, width: w, height: page.height)
            let right = CGRect(x: w + gap, y: top, width: w, height: page.height)
            box(left, faint); box(right, faint)
            if art == .glide {
                let t = Self.ease(p < 0.5 ? p * 2 : 2 - p * 2)
                box(left.offsetBy(dx: (w + gap) * t, dy: 0), ink)
            } else {
                // Quieto se ve a medio fundir (los dos a media tinta), distinto de «Viaja».
                let t = 0.6 + 0.4 * sin(p * 2 * .pi)
                box(left, .color(Theme.ink.opacity(t)))
                box(right, .color(Theme.ink.opacity(Self.other(t))))
            }
        }
    }

    /// La tinta del segundo cuadro al fundirse: sube mientras la del primero baja.
    private static func other(_ t: Double) -> Double { 1.2 - t }

    private static func ease(_ t: Double) -> Double { t * t * (3 - 2 * t) }
    /// Se apaga y se vuelve a encender una vez por vuelta (de 1 a 0,2 y de regreso).
    private static func pulse(_ t: Double) -> Double { 0.2 + 0.8 * abs(1 - 2 * t) }
    /// Sube y baja una vez por vuelta (0 → 0.8 → 0).
    private static func bump(_ t: Double) -> Double { sin(t * .pi) * 0.8 }
}

/// Un mosaico con su dibujo vivo y su nombre, como los de «Pasar la hoja».
struct LookTile: View {
    let title: String
    let art: LookArt
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            // Al elegirlo, su dibujo empieza la vuelta desde cero, como en «Pasar la hoja» del libro:
            // antes entraba a medio movimiento.
            IconTile(title: title, selected: selected) { LookPreview(art: art, active: selected).id(selected) }
        }
        .buttonStyle(PressableStyle())
        .animation(Theme.Motion.select, value: selected)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// TB2 · Las dos pestañas: tarjetas con su ícono (la hoja que se voltea, los cuadros que se encienden)
/// y una frase. `searching` dibuja el borde verde que se llena mientras se buscan los cuadros.
struct ReadTabs: View {
    let tab: ReadTab
    var searching: Double?
    let choose: (ReadTab) -> Void

    var body: some View {
        HStack(spacing: Theme.Space.s) {
            card(.page, "Página", "Hoja entera")
            card(.comic, "Cómic", searching.map { _ in "Buscando cuadros…" } ?? "Cuadro a cuadro")
        }
    }

    private func card(_ kind: ReadTab, _ title: String, _ detail: String) -> some View {
        let on = kind == tab || (kind == .comic && searching != nil)
        return Button { choose(kind) } label: {
            HStack(spacing: Theme.Space.s) {
                TabIcon(kind: kind, active: on)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(.bodyStrong)
                    Text(detail).font(.caption).foregroundStyle(Theme.secondaryInk).lineLimit(Theme.Size.labelLines)
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            // El mismo aire de lado que de arriba a abajo pide una tarjeta: con 8 el ícono tocaba la orilla.
            .padding(.horizontal, Theme.Space.l)
            .padding(.vertical, Theme.Space.s)
            .frame(maxWidth: .infinity, minHeight: Theme.Size.tapTarget)
            .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous)
                    // Sin raya cuando no está elegida, como los mosaicos de abajo: dos bordes distintos en una hoja.
                    .strokeBorder(on ? Theme.ink : .clear, lineWidth: Theme.Size.quoteRule)
            }
            .overlay {
                if kind == .comic, let searching {
                    RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous)
                        .trim(from: 0, to: searching)
                        .stroke(Theme.accent, lineWidth: Theme.Size.quoteRule)
                        .animation(Theme.Motion.standard, value: searching)
                }
            }
            .foregroundStyle(Theme.ink)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(kind == .comic && searching != nil ? "Dejar de buscar cuadros" : "Leer como \(title.lowercased())")
        .accessibilityValue(detail)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// El ícono de una pestaña: una hoja con renglones que se voltea, o tres cuadros que se encienden.
private struct TabIcon: View {
    let kind: ReadTab
    let active: Bool

    var body: some View {
        let size = Theme.Size.lookTabIcon
        LookClock(active: active) { p in
            Canvas { c, s in
                let line = Theme.Size.quoteRule, r = Theme.Radius.swatch
                let ink = GraphicsContext.Shading.color(Theme.ink)
                if kind == .page {
                    // Se voltea un instante al final de cada vuelta.
                    let squeeze = p > 0.75 ? 1 - sin((p - 0.75) * 4 * .pi) * 0.4 : 1
                    let w = s.width * squeeze
                    let rect = CGRect(x: (s.width - w) / 2, y: 0, width: w, height: s.height).insetBy(dx: line / 2, dy: line / 2)
                    c.stroke(Path(roundedRect: rect, cornerRadius: r), with: ink, lineWidth: line)
                    for i in 1...3 {
                        let y = s.height * Double(i) / 4.5
                        let rule = rect.insetBy(dx: line * 2, dy: 0)
                        c.fill(Path(CGRect(x: rule.minX, y: y, width: rule.width, height: line)), with: ink)
                    }
                } else {
                    let gap = line, h = (s.height - gap) / 2, w = (s.width - gap) / 2
                    let rects = [CGRect(x: 0, y: 0, width: w, height: h), CGRect(x: w + gap, y: 0, width: w, height: h),
                                 CGRect(x: 0, y: h + gap, width: s.width, height: h)]
                    let lit = active ? Int(p * 3) : -1
                    for (i, rect) in rects.enumerated() {
                        let path = Path(roundedRect: rect.insetBy(dx: line / 2, dy: line / 2), cornerRadius: r)
                        if i == lit { c.fill(path, with: ink) }
                        c.stroke(path, with: ink, lineWidth: line)
                    }
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .accessibilityHidden(true)
    }
}

/// Una sección de la hoja: su rótulo con línea y sus mosaicos en fila.
struct LookSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            SectionHeader(title)
            AdaptiveStack(spacing: Theme.Space.s) { content }
        }
    }
}

/// La hoja entera. El PDF la abre en la pestaña Página; el cómic, en la pestaña Cómic. Cambiar de
/// pestaña cambia de lector (`choose`); un CBZ solo es cómic y no lleva pestañas.
struct ReadLookSheet: View {
    let tab: ReadTab
    var showsTabs = true
    var searching: Double?
    /// QT1: no hubo cuadros; se ofrece intentarlo de todos modos.
    var noPanels = false
    let choose: (ReadTab) -> Void
    var retryComic: () -> Void = {}
    var layout: Binding<PDFLayout>?
    var paper: Binding<PDFPaper>?
    var comicView: Binding<ComicView>?
    var direction: Binding<ComicReadingDirection>?
    var motion: Binding<ComicMotion>?
    /// Modo tinta (ET1): la tarjeta del PDF y el cómic tampoco se anima.
    @AppStorage(InkMode.storageKey) private var ink = false

    var body: some View {
            // Como la hoja del libro: más aire entre secciones que dentro de cada una.
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                // Empieza directo en su primera sección, como la del libro empieza en «Letra»: el título
                // «Cómo se lee» encima era un escalón de más (6 dic 2026).
                if showsTabs {
                    // El aviso habla de las pestañas: va pegado a ellas, no a la distancia de una sección.
                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        SectionHeader("Leer como")
                        ReadTabs(tab: tab, searching: searching, choose: choose)
                        if noPanels { noPanelsNote.transition(.opacity) }
                    }
                }
                if tab == .page { pageSections } else { comicSections }
                // Modo tinta, la misma preferencia que en un libro (ET1). Invertir solo donde hay noche (el
                // fondo del PDF); el escenario del cómic ya es negro.
                InkModeControls(caption: InkMode.comicCaption, invertible: paper != nil)
            }
            .foregroundStyle(Theme.ink)
            // Los márgenes de la hoja del libro; arriba ya está el título.
            .padding(.horizontal, Theme.Space.xl)
            .padding(.top, Theme.Space.xl)
            // El mismo aire de abajo que la hoja del libro: con xl sobraba un renglón vacío.
            .padding(.bottom, Theme.Space.xl)
            .animation(Theme.Motion.sheet, value: tab)
            .animation(Theme.Motion.sheet, value: noPanels)
            .tint(Theme.ink)
            .transaction { if ink { $0.animation = nil } }
            .readSheet()
        .sensoryFeedback(.selection, trigger: tab)
    }

    /// Sin cuadros: un aviso en su recuadro, con qué pasó y qué puedes hacer, en vez de texto suelto.
    private var noPanelsNote: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Label("No encontré cuadros en este PDF", systemImage: "rectangle.dashed")
                .font(.subheadlineMedium)
            Text("Parece un documento: se lee mejor como Página.")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
            TextAction(title: "Leerlo como cómic de todos modos", action: retryComic)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Theme.Space.l)
        .padding(.top, Theme.Space.s)
        .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous))
    }

    @ViewBuilder private var pageSections: some View {
        if let layout {
            LookSection(title: "Página") {
                LookTile(title: PDFLayout.pages.name, art: .pages, selected: layout.wrappedValue == .pages) { layout.wrappedValue = .pages }
                LookTile(title: PDFLayout.spread.name, art: .spread, selected: layout.wrappedValue == .spread) { layout.wrappedValue = .spread }
                LookTile(title: PDFLayout.scroll.name, art: .scroll, selected: layout.wrappedValue == .scroll) { layout.wrappedValue = .scroll }
            }
            .sensoryFeedback(.selection, trigger: layout.wrappedValue)
        }
        if let paper {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                SectionHeader("Fondo")
                AdaptiveStack(rowAlignment: .top) {
                    ForEach(PDFPaper.allCases) { item in
                        Button { paper.wrappedValue = item } label: {
                            VStack(spacing: Theme.Space.s) {
                                Text("Aa")
                                    .font(.bodyStrong)
                                    .foregroundStyle(item == .night ? Theme.Reader.pdfWhite : Theme.ink)
                                    .dynamicTypeSize(...Theme.Letter.fixedShapeLargest)
                                    .frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget)
                                    .background(item.swatch, in: Circle())
                                    // Cada círculo con su propio color, también con la hoja en Noche: «Papel» salía oscuro.
                                    .environment(\.colorScheme, item == .night ? .dark : .light)
                                    .overlay {
                                        Circle().strokeBorder(item == paper.wrappedValue ? Theme.ink : Theme.track,
                                                              lineWidth: item == paper.wrappedValue ? Theme.Size.quoteRule : Theme.Size.hairline)
                                    }
                                Text(item.name).font(.caption)
                                    .foregroundStyle(item == paper.wrappedValue ? Theme.ink : Theme.secondaryInk)
                                    .lineLimit(Theme.Size.labelLines)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Fondo \(item.name)")
                        .accessibilityAddTraits(item == paper.wrappedValue ? .isSelected : [])
                    }
                }
            }
            .sensoryFeedback(.selection, trigger: paper.wrappedValue)
        }
    }

    @ViewBuilder private var comicSections: some View {
        if let comicView {
            LookSection(title: "Cómo avanzas") {
                LookTile(title: ComicView.panels.name, art: .panels, selected: comicView.wrappedValue == .panels) { comicView.wrappedValue = .panels }
                LookTile(title: ComicView.page.name, art: .whole, selected: comicView.wrappedValue == .page) { comicView.wrappedValue = .page }
                LookTile(title: ComicView.scroll.name, art: .scroll, selected: comicView.wrappedValue == .scroll) { comicView.wrappedValue = .scroll }
            }
            .sensoryFeedback(.selection, trigger: comicView.wrappedValue)
        }
        if let direction {
            LookSection(title: "Orden") {
                LookTile(title: "Izquierda a derecha", art: .leftToRight, selected: direction.wrappedValue == .leftToRight) { direction.wrappedValue = .leftToRight }
                LookTile(title: "Manga", art: .rightToLeft, selected: direction.wrappedValue == .rightToLeft) { direction.wrappedValue = .rightToLeft }
            }
            .sensoryFeedback(.selection, trigger: direction.wrappedValue)
        }
        if let motion, comicView?.wrappedValue != .scroll {
            LookSection(title: "Al pasar de cuadro") {
                LookTile(title: "Viaja al cuadro", art: .glide, selected: motion.wrappedValue == .glide) { motion.wrappedValue = .glide }
                LookTile(title: "Se funde", art: .fade, selected: motion.wrappedValue == .fade) { motion.wrappedValue = .fade }
            }
            .transition(.opacity)
            .sensoryFeedback(.selection, trigger: motion.wrappedValue)
        }
    }
}
