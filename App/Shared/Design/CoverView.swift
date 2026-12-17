import LectoraCore
import SwiftUI

/// Portada de respaldo para libros sin imagen: color, tipografía y, a veces,
/// una ilustración a línea. Tiene lomo (sombra en el borde izquierdo) para
/// que se lea como un objeto.
/// Los colores de una portada son fijos: no cambian con el modo oscuro.
struct CoverStyle: Hashable {
    enum Illustration: Hashable {
        case none
        case windmill
        case circles
        case rings
    }

    var background: Color
    var foreground: Color
    var illustration: Illustration = .none
    /// Filo fino para portadas claras sobre fondo claro.
    var bordered = false
}

struct CoverView: View {
    let title: String
    let author: String
    /// Sin autor, la portada no dibuja «AUTOR DESCONOCIDO» cortado en «AUTOR…» (ronda 1 del iPhone, 10 dic 2026).
    private var knownAuthor: Bool { author != ShelfBook.unknownAuthor && !author.isEmpty }
    let style: CoverStyle
    var showsRibbon = false
    /// `cover.jpg` del libro; sin imagen, se dibuja la portada tipográfica.
    var image: URL? = nil
    var pendingImage: URL? = nil
    private var source: URL? { image ?? pendingImage }
    /// Portada nítida (la Mesa la pide para todo lo que muestra).
    @Environment(\.crispCovers) private var crisp
    /// Con el modo tinta (ET1), las portadas en gris y sin sombra, también en la biblioteca.
    @AppStorage(InkMode.storageKey) private var ink = false
    /// La portada descifrada fuera de la pantalla: al bajar por la biblioteca, cada portada nueva
    /// se descifraba al dibujarse y el scroll se trababa (4 dic 2026).
    /// Solo mientras se ve: al salir de la pantalla se suelta (la caché la guarda si cabe), para que
    /// mil celdas no retengan mil imágenes por fuera del tope de la caché.
    @State private var loaded: CGImage?
    /// El archivo no dio imagen: se dibuja la portada tipográfica.
    @State private var unreadable: URL?
    @State private var loadedFor: URL?
    /// La imagen sigue en iCloud y hay que esperarla: mientras, la portada dibujada con su título y la
    /// nube, no un bloque de color mudo (14 dic 2026: tardaban mucho y no se sabía si venían).
    @State private var fromCloud = false
    /// Alto en que se dibuja: la imagen se descifra a ese tamaño (por la escala), no a 600 px.
    @State private var height: CGFloat = 0
    @Environment(\.scenePhase) private var phase
    @Environment(\.displayScale) private var scale
    private var pixels: Int { CoverImaging.pixels(forHeight: height, scale: scale) }
    private var picture: CGImage? { source.flatMap { CoverImaging.cached($0, pixels: pixels) } ?? (loadedFor == source ? loaded : nil) }
    private struct Wanted: Equatable { let image: URL?; let pending: URL?; let pixels: Int; let active: Bool }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .topLeading) {
                if let picture {
                    if Self.fills(picture) {
                        Image(decorative: picture, scale: 1).resizable().scaledToFill()
                            .frame(width: width, height: proxy.size.height)
                            .clipped()
                    } else {
                        // Cuadrada o apaisada: entera, sin estirarse ni recortarse.
                        FittedCover(image: Image(decorative: picture, scale: 1))
                    }
                } else if let image, image != unreadable, !fromCloud {
                    // Mientras se lee la imagen que ya está aquí, solo el color: sin título que parpadee.
                    style.background
                } else {
                style.background
                VStack(alignment: style.illustration == .windmill ? .center : .leading, spacing: width * Theme.CoverArt.gap) {
                    if style.illustration == .windmill, knownAuthor {
                        Text(author.uppercased())
                            .font(.system(size: width * Theme.CoverArt.authorTop)) // ds-exception: portada dibujada
                            .spaced(Theme.CoverArt.authorTracking, author)
                    }
                    // Sin partir una palabra (regla 9): si la más ancha no cabe, la letra baja un paso.
                    WholeWordsText(title) { scale in
                        .system(size: width * Theme.CoverArt.title * scale, weight: .medium, design: .serif) // ds-exception: portada dibujada
                    }
                        .italic(style.illustration == .windmill)
                        .multilineTextAlignment(style.illustration == .windmill ? .center : .leading)
                        .lineLimit(Theme.CoverArt.titleLines)
                        .minimumScaleFactor(Theme.CoverArt.titleMinScale)
                    Spacer(minLength: 0)
                    illustration(width: width)
                    if style.illustration != .windmill, knownAuthor {
                        HStack(alignment: .lastTextBaseline, spacing: width * Theme.CoverArt.gap) {
                            ViewThatFits(in: .horizontal) {
                                Text(author.uppercased())
                                    .font(.system(size: width * Theme.CoverArt.author)) // ds-exception: portada dibujada
                                    .spaced(Theme.CoverArt.authorTracking, author)
                                    .lineLimit(1)
                                Color.clear.frame(height: Theme.Size.collapsed)
                            }
                            if comingFromCloud(width) { Spacer(minLength: 0); cloudMark(width) }
                        }
                    } else if comingFromCloud(width) {
                        cloudMark(width).frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    // Sin autor, un filete corto cierra la portada abajo: sin él quedaba media portada vacía.
                    if style.illustration != .windmill, !knownAuthor, width >= Theme.CoverArt.closingRuleMinWidth {
                        Rectangle().frame(width: width * Theme.CoverArt.closingRule, height: Theme.Size.hairline)
                    }
                }
                .foregroundStyle(style.foreground)
                .padding(width * Theme.CoverArt.inset)
                .padding(.trailing, showsRibbon ? width * Theme.CoverArt.ribbonClear : 0)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: style.illustration == .windmill ? .top : .topLeading)
                }

                LinearGradient(colors: [Theme.shade.opacity(Theme.CoverArt.spineShade), .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: max(Theme.CoverArt.spineMin, width * Theme.CoverArt.spine))

                if showsRibbon {
                    Ribbon()
                        .fill(Theme.accent)
                        .frame(width: max(Theme.CoverArt.ribbonMin, width * Theme.CoverArt.ribbon),
                               height: proxy.size.height + Theme.CoverArt.ribbonOverhang)
                        .offset(x: width * Theme.CoverArt.ribbonX, y: -Theme.CoverArt.ribbonRise)
                        .shadow(color: Theme.shade.opacity(Theme.CoverArt.ribbonShade), radius: Theme.CoverArt.thinLine, y: Theme.CoverArt.thinLine)
                }
            }
            .clipShape(coverShape)
            .overlay {
                if crisp {
                    coverShape
                        .strokeBorder(Theme.ink.opacity(Theme.CoverArt.crispEdge), lineWidth: Theme.Size.hairline)
                } else if style.bordered {
                    coverShape
                        .strokeBorder(Theme.shade.opacity(Theme.CoverArt.edgeLine), lineWidth: Theme.Size.hairline)
                }
            }
        }
        .aspectRatio(Theme.Size.coverAspect, contentMode: .fit)
        .grayscale(ink ? 1 : 0)
        .shadow(color: ink ? .clear : crisp ? Theme.shade(Theme.CoverArt.crispShadow, dark: Theme.CoverArt.crispShadowDark)
                                  : Theme.shade(Theme.CoverArt.shadow, dark: Theme.CoverArt.shadowDark),
                radius: crisp ? Theme.CoverArt.crispShadowRadius : Theme.CoverArt.shadowRadius,
                x: 0, y: crisp ? Theme.CoverArt.crispShadowY : Theme.CoverArt.shadowY)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), de \(author)")
        .accessibilityValue(fromCloud && picture == nil ? "La portada viene de iCloud" : "")
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        // Ilegible también se suelta al salir: «no pude leerla» era para siempre mientras la celda
        // viviera, y una portada que iCloud aún escribía se quedaba tipográfica hasta reiniciar.
        .onDisappear { loaded = nil; unreadable = nil; fromCloud = false }
        .task(id: Wanted(image: image, pending: pendingImage, pixels: pixels, active: phase == .active)) {
            // Otra portada: se suelta la de antes. Solo otro tamaño: se queda mientras llega la nueva.
            if loadedFor != source { loaded = nil; fromCloud = false }
            guard height > 0, let image = source, phase != .background else { return }
            if loaded == nil, let preview = await Task.detached(priority: .userInitiated, operation: {
                CoverImaging.localPreview(image)
            }).value {
                guard !Task.isCancelled else { return }
                loadedFor = image
                loaded = preview
            }
            if pendingImage != nil {
                guard await CoverImaging.waitForArrival(image), !Task.isCancelled else { return }
            }
            // Debajo de lo que se ve: al recorrer rápido, las portadas visibles van primero.
            // Aún no baja de iCloud (7 dic 2026: en el iPhone casi todas llegaban después y se quedaban
            // tipográficas): se pide y se espera antes de leerla, en vez de darla por ilegible.
            // Preguntarle a iCloud cuesta: fuera de la pantalla, como descifrar (con mil portadas a la vez
            // se formaban en el hilo de la interfaz).
            let pixels = pixels
            var delay = Self.retryAfter
            while !Task.isCancelled {
                let here = await Task.detached(priority: .userInitiated) { CloudFiles.isDownloaded(image) }.value
                guard !Task.isCancelled else { return }
                if !here {
                    fromCloud = true
                    guard await CloudFiles.ensureDownloaded(image, timeout: Theme.Motion.coverWait) else { continue }
                }
                guard !Task.isCancelled else { return }
                let picture = await Task.detached(priority: .userInitiated) { CoverImaging.image(at: image, pixels: pixels) }.value
                guard !Task.isCancelled else { return }
                fromCloud = false
                if let picture {
                    loaded = picture
                    loadedFor = image
                    unreadable = nil
                    CoverImaging.schedulePreview(image)
                    return
                }
                // Un JPEG parcial de iCloud no equivale a una portada ausente para siempre.
                unreadable = image
                do { try await Task.sleep(for: delay) } catch { return }
                if pendingImage == nil, delay >= .seconds(4),
                   !(await Task.detached(priority: .userInitiated) { CloudFiles.isInCloud(image) }.value) { return }
                delay = min(delay * 2, .seconds(30))
            }
        }
    }

    /// La nube de la portada que todavía baja: solo donde cabe (en las miniaturas de una lista sería una mancha).
    private func comingFromCloud(_ width: CGFloat) -> Bool {
        fromCloud && source != nil && width >= Theme.CoverArt.cloudMarkMinWidth
    }

    private func cloudMark(_ width: CGFloat) -> some View {
        Image(systemName: "icloud.and.arrow.down")
            .font(.system(size: width * Theme.CoverArt.author)) // ds-exception: portada dibujada
            .opacity(Theme.CoverArt.cloudMark)
            .accessibilityHidden(true)
    }

    /// Cuánto se espera antes de reintentar una portada que no se pudo leer.
    private static let retryAfter: Duration = .seconds(2)

    /// ¿La imagen es (casi) 2∶3? Entonces llena el marco; si no, cabe entera (UX-2e).
    static func fills(_ picture: CGImage) -> Bool {
        guard picture.height > 0 else { return true }
        let aspect = CGFloat(picture.width) / CGFloat(picture.height)
        return abs(aspect - Theme.Size.coverAspect) / Theme.Size.coverAspect <= Theme.CoverArt.fitTolerance
    }

    /// Una sola esquina de portada en toda la app (`Theme.Radius.cover`), lomo incluido.
    private var coverShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Theme.Radius.cover)
    }

    @ViewBuilder
    private func illustration(width: CGFloat) -> some View {
        switch style.illustration {
        case .none:
            EmptyView()
        case .windmill:
            Windmill()
                .stroke(style.foreground, style: StrokeStyle(lineWidth: Theme.CoverArt.line, lineCap: .round, lineJoin: .round))
                .frame(width: width * Theme.CoverArt.windmill.width, height: width * Theme.CoverArt.windmill.height)
        case .circles:
            HStack(spacing: -width * Theme.CoverArt.circlesOverlap) {
                Circle().fill(style.foreground)
                Circle().stroke(style.foreground, lineWidth: Theme.CoverArt.line)
            }
            .frame(width: width * Theme.CoverArt.circles.width, height: width * Theme.CoverArt.circles.height)
        case .rings:
            ZStack {
                Circle().stroke(style.foreground, lineWidth: Theme.CoverArt.thinLine)
                Circle().stroke(style.foreground, lineWidth: Theme.CoverArt.thinLine).padding(width * Theme.CoverArt.ringGap)
                Circle().fill(style.foreground).frame(width: width * Theme.CoverArt.ringDot)
            }
            .frame(width: width * Theme.CoverArt.rings, height: width * Theme.CoverArt.rings)
            .frame(maxWidth: .infinity)
        }
    }
}

/// Cinta de lectura con la punta en cola de golondrina.
struct Ribbon: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - rect.width * Theme.CoverArt.ribbonNotch))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// Molino de viento a línea (portada del Quijote).
struct Windmill: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 96, sy = rect.height / 104
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }
        var path = Path()
        path.move(to: p(40, 100)); path.addLine(to: p(44, 46)); path.addLine(to: p(52, 46)); path.addLine(to: p(56, 100))
        for end in [p(22, 8), p(86, 22), p(74, 82), p(10, 64)] {
            path.move(to: p(48, 44)); path.addLine(to: end)
        }
        path.move(to: p(2, 100))
        path.addCurve(to: p(94, 99), control1: p(30, 97), control2: p(66, 102))
        return path
    }
}

/// Portadas nítidas: filo fino y sombra larga y tenue en vez de la sombra de objeto (ME-1).
private struct CrispCoversKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var crispCovers: Bool {
        get { self[CrispCoversKey.self] }
        set { self[CrispCoversKey.self] = newValue }
    }
}
