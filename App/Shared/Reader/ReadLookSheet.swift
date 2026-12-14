import LectoraCore
import SwiftUI

/// TB2 (4 dic 2026) · La hoja «Cómo se lee» de un PDF o un cómic: dos pestañas grandes, Página y Cómic,
/// cada una con su ícono que se mueve cuando está elegida, y adentro las mismas barras con íconos que la
/// hoja del libro, con «Más ajustes ›» al pie (PM-A, 9 dic 2026). La pestaña Cómic, la primera vez en un PDF, busca los cuadros con un borde
/// verde que se llena alrededor de ella (QT1); tocarla otra vez lo detiene.
enum ReadTab { case page, comic }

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
            // Sin raya cuando no está elegida, como los mosaicos de abajo: dos bordes distintos en una hoja.
            .tileSurface(selected: on)
            .overlay {
                if kind == .comic, let searching {
                    RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous) // ds-exception: forma del lector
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
                let line = Theme.Size.quoteRule, r = Theme.Radius.cover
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
    /// CC-2 y CC-1: ver la página entera antes de sus cuadros, y la sugerencia de girar en cuadros anchos.
    var pageFirst: Binding<Bool>?
    var turnHint: Binding<Bool>?
    /// Modo tinta (ET1): la tarjeta del PDF y el cómic tampoco se anima.
    @AppStorage(InkMode.storageKey) private var ink = false
    /// PM-A: «Orden» y «Al pasar de cuadro» viven en «Más ajustes», como Justificar en el libro.
    @State private var showsMore = false
    private var hasMore: Bool { tab == .comic && (direction != nil || motion != nil) }

    var body: some View {
            // Como la hoja del libro: más aire entre secciones que dentro de cada una.
            VStack(alignment: .leading, spacing: Theme.Space.l) {
              if showsMore, hasMore {
                MoreSettingsHeader { withAnimation(Theme.Motion.sheet) { showsMore = false } }
                comicMore
              } else {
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
                // Como la hoja del libro: una línea fina y «Más ajustes ›» al pie (PM-A).
                VStack(alignment: .leading, spacing: Theme.Space.s) {
                    InkModeControls(caption: InkMode.comicCaption, invertible: paper != nil)
                    if hasMore {
                        Hairline()
                        MoreSettingsRow(hint: "Orden de lectura, cómo se pasa de un cuadro al siguiente y la página antes de sus cuadros.") {
                            withAnimation(Theme.Motion.sheet) { showsMore = true }
                        }
                    }
                }
              }
            }
            .foregroundStyle(Theme.ink)
            // Los márgenes de la hoja del libro; arriba ya está el título.
            .padding(.horizontal, Theme.Space.xl)
            .padding(.top, Theme.Space.xl)
            // El mismo aire de abajo que la hoja del libro: con xl sobraba un renglón vacío.
            .padding(.bottom, Theme.Space.xl)
            .animation(Theme.Motion.sheet, value: tab)
            .animation(Theme.Motion.sheet, value: noPanels)
            .onChange(of: tab) { _, _ in showsMore = false }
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
        .tileSurface()
    }

    @ViewBuilder private var pageSections: some View {
        if let layout {
            // PM-A: la misma barra con íconos que «Página» del libro.
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                SectionHeader("Página")
                SegmentedChoice(options: PDFLayout.allCases, selection: layout) { item in
                    Label(item == .pages ? "Una" : item == .spread ? "Dos" : "Continuo", systemImage: item.symbol)
                        .accessibilityLabel(item.name)
                }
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

    /// PM-A (Fer, 9 dic 2026): «Cómo avanzas» en la misma barra con íconos que «Página» del libro.
    @ViewBuilder private var comicSections: some View {
        if let comicView {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                SectionHeader("Cómo avanzas")
                SegmentedChoice(options: ComicView.allCases, selection: comicView) { item in
                    Label(item.short, systemImage: item.symbol)
                        .accessibilityLabel(item.name)
                }
            }
            .sensoryFeedback(.selection, trigger: comicView.wrappedValue)
        }
    }

    /// Lo que se cambia una vez por libro: el orden (manga) y cómo se pasa de cuadro.
    @ViewBuilder private var comicMore: some View {
        if let direction {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                SectionHeader("Orden")
                SegmentedChoice(options: ComicReadingDirection.allCases, selection: direction) { item in
                    Label(item == .leftToRight ? "Izq. a der." : "Manga",
                          systemImage: item == .leftToRight ? "arrow.right" : "arrow.left")
                        .accessibilityLabel(item.name)
                }
            }
            .sensoryFeedback(.selection, trigger: direction.wrappedValue)
        }
        if let motion, comicView?.wrappedValue != .scroll {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                SectionHeader("Al pasar de cuadro")
                SegmentedChoice(options: ComicMotion.allCases, selection: motion) { item in
                    Label(item == .glide ? "Viaja" : "Se funde", systemImage: item.symbol)
                        .accessibilityLabel(item.name)
                }
            }
            .transition(.opacity)
            .sensoryFeedback(.selection, trigger: motion.wrappedValue)
        }
        if comicView?.wrappedValue == .panels, pageFirst != nil || turnHint != nil {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                SectionHeader("Cuadro por cuadro")
                if let pageFirst {
                    comicSwitch("Ver la página antes de sus cuadros", isOn: pageFirst,
                                note: "Al llegar a una página la ves entera; el siguiente toque va al primer cuadro.")
                }
                #if os(iOS)
                if let turnHint {
                    comicSwitch("Sugerir girar en cuadros anchos", isOn: turnHint,
                                note: "De lado, un cuadro ancho llena la pantalla.")
                }
                #endif
            }
            .transition(.opacity)
        }
    }

    private func comicSwitch(_ title: String, isOn: Binding<Bool>, note: String) -> some View {
        ReaderSwitch(title: title, isOn: isOn, note: note).sensoryFeedback(.selection, trigger: isOn.wrappedValue)
    }
}
