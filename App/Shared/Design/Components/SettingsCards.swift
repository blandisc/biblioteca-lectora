import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

// MARK: - Ajustes en tarjetas ilustradas (AJ-D)

extension EnvironmentValues {
    /// El papel de un formulario: el de la app o, dentro de Ajustes, el hondo de sus tarjetas.
    @Entry var formPaper = Theme.paper
}

/// Un grupo de Ajustes: su rótulo en versalitas, una tarjeta sobre el papel hondo
/// con el dibujo de lo que controla arriba y sus filas abajo, y la ayuda debajo.
struct SettingsCard<Art: View, Content: View>: View {
    let title: String
    /// Una nota corta y nada más (AM2): lo largo vive dentro de su página.
    var help: String? = nil
    @ViewBuilder var art: Art
    @ViewBuilder var content: Content

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous) }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            #if os(iOS)
            // En la Mac cada tarjeta es su pestaña y la pestaña ya la nombra (MX-B).
            // A la orilla de la tarjeta y del título, como los rótulos de un formulario (`formEdge`): más
            // adentro, al entrar a Readwise el texto brincaba (ronda 10, A6).
            CapsText(text: title)
                .accessibilityAddTraits(.isHeader)
            #endif
            VStack(spacing: 0) {
                art
                VStack(spacing: 0) { content }
                    .padding(.horizontal, Theme.Space.l)
                    // La raya de la última fila no se asoma en la orilla de la tarjeta.
                    .padding(.bottom, -Theme.Size.hairline)
            }
            .background(Theme.card, in: shape)
            .clipShape(shape)
            .overlay { shape.strokeBorder(Theme.track, lineWidth: Theme.Size.hairline) }
            if let help {
                HelpText(text: help)
            }
        }
        .padding(.top, Theme.Space.xl)
    }
}

extension SettingsCard where Art == EmptyView {
    init(title: String, help: String? = nil, @ViewBuilder content: () -> Content) {
        self.init(title: title, help: help, art: { EmptyView() }, content: content)
    }
}

/// El lugar del dibujo: papel, su alto y una raya que lo separa de las filas.
struct SettingsArt<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            // Es un dibujo de medida fija: su letra crece hasta donde cabe en él (lo que dice
            // también está en las filas de abajo y en lo que lee VoiceOver).
            .dynamicTypeSize(...Theme.Letter.drawingLargest)
            .frame(maxWidth: .infinity)
            .frame(height: Theme.Size.settingsArt)
            .background(Theme.paper)
            .clipped()
            .overlay(alignment: .bottom) { Hairline() }
            .accessibilityHidden(true)
    }
}

/// Lectura: una hoja con renglones; abajo el contador de palabras y, al lado, la
/// tarjetita del resumen. Apagas uno y se va del dibujo (AJ-6).
struct ReadingArt: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let counter: Bool
    let summary: Bool

    var body: some View {
        SettingsArt {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                ForEach(Array(Theme.Size.artLines.enumerated()), id: \.offset) { _, length in
                    GeometryReader { proxy in
                        Capsule().fill(Theme.ink.opacity(Theme.Emphasis.ghost))
                            .frame(width: proxy.size.width * length)
                    }
                    .frame(height: Theme.Size.ghostLine)
                }
                Spacer(minLength: 0)
                Text("\(Text("1 248").foregroundStyle(Theme.accent).strongWeight())\(Text(" palabras"))")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(Theme.secondaryInk)
                    .opacity(counter ? Theme.Emphasis.full : 0)
            }
            .padding(Theme.Space.l)
            .frame(width: Theme.Size.artPage.width, height: Theme.Size.artPage.height, alignment: .topLeading)
            .background(Theme.card)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: Theme.Radius.control, topTrailingRadius: Theme.Radius.control))
            .overlay {
                UnevenRoundedRectangle(topLeadingRadius: Theme.Radius.control, topTrailingRadius: Theme.Radius.control)
                    .strokeBorder(Theme.track, lineWidth: Theme.Size.hairline)
            }
            .overlay(alignment: .bottomTrailing) {
                VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                    CapsText(text: "Esta sesión")
                    Text("24 min").font(.rowTitle)
                    HStack(spacing: Theme.Size.stageGap) {
                        ForEach([ReadingStage.skimming, .light, .immersed, .active], id: \.self) { stage in
                            Theme.stage(stage).frame(height: Theme.Size.stageBarThin)
                        }
                    }
                }
                .padding(Theme.Space.s)
                .frame(width: Theme.Size.artSummary, alignment: .leading)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                        .strokeBorder(Theme.track, lineWidth: Theme.Size.hairline)
                }
                // Entera dentro del dibujo y a un lado del contador: se metía bajo los interruptores y pisaba las
                // palabras (ronda 4, A31). Con su aire abajo: pegada a la orilla del dibujo, su raya de abajo
                // quedaba cortada (ronda 5, A20).
                .padding(.bottom, Theme.Space.s)
                .offset(x: Theme.Size.artSummaryShift, y: summary ? 0 : Theme.Size.artPage.height)
                .opacity(summary ? Theme.Emphasis.full : 0)
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
            // La hoja y su resumen se centran juntos: la tarjeta sobresale a la derecha y dejaba un hueco a la izquierda.
            .offset(x: Theme.Size.artPageCentering)
        }
        .animation(Theme.Motion.unlessReduced(Theme.Motion.select, reduceMotion), value: counter)
        .animation(Theme.Motion.unlessReduced(Theme.Motion.select, reduceMotion), value: summary)
    }
}

/// Datos de los libros: un libro sin datos, la flecha de la fuente y el mismo
/// libro con portada y sinopsis.
struct BookDataArt: View {
    let source: String

    var body: some View {
        SettingsArt {
            HStack(spacing: Theme.Space.s) {
                // El libro tal como llega: solo su título, sin portada.
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Capsule().fill(Theme.ink.opacity(Theme.Emphasis.ghost)).frame(height: Theme.Size.ghostLine)
                    Capsule().fill(Theme.ink.opacity(Theme.Emphasis.ghost)).frame(height: Theme.Size.ghostLine)
                        .padding(.trailing, Theme.Space.l)
                }
                .padding(Theme.Space.s)
                .frame(width: Theme.Size.artBook.width, height: Theme.Size.artBook.height, alignment: .bottom)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.cover))
                VStack(spacing: Theme.Space.xs) {
                    Image(systemName: "arrow.right")
                        .font(.caption)
                        .foregroundStyle(Theme.accent)
                    CapsText(text: source, lines: Theme.Size.labelLines)
                        .multilineTextAlignment(.center)
                }
                .frame(width: Theme.Size.artArrow)
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Capsule().fill(Theme.onAccent.opacity(Theme.Emphasis.muted)).frame(height: Theme.Size.ghostLine)
                    Capsule().fill(Theme.onAccent.opacity(Theme.Emphasis.muted)).frame(height: Theme.Size.ghostLine)
                        .padding(.trailing, Theme.Space.l)
                }
                .padding(Theme.Space.s)
                .frame(width: Theme.Size.artBook.width, height: Theme.Size.artBook.height, alignment: .top)
                .background(Theme.accent, in: RoundedRectangle(cornerRadius: Theme.Radius.cover))
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    ForEach(Array(Theme.Size.swatchLines.enumerated()), id: \.offset) { _, length in
                        GeometryReader { proxy in
                            Capsule().fill(Theme.ink.opacity(Theme.Emphasis.ghost)).frame(width: proxy.size.width * length)
                        }
                        .frame(height: Theme.Size.ghostLine)
                    }
                    Text("Portada, sinopsis y año")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(width: Theme.Size.artSynopsis)
            }
        }
    }
}

/// Conexiones: tu Gabinete al centro y un hilo a cada servicio; conectado, el hilo
/// se vuelve verde y su punto se llena.
struct ConnectionsArt: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    struct Service: Identifiable {
        let letter: String
        let name: String
        let connected: Bool
        var id: String { name }
    }
    let services: [Service]

    var body: some View {
        SettingsArt {
            // Tu Gabinete arriba y los servicios colgando de un riel: queda en medio con cualquier
            // número de servicios (con tres, en fila, se veía chueco). Las letras son las filas de abajo.
            VStack(spacing: 0) {
                hub
                wire(services.contains(where: \.connected))
                HStack(spacing: Theme.Space.xl) {
                    ForEach(services) { service in
                        VStack(spacing: 0) {
                            wire(service.connected)
                            node(service)
                        }
                    }
                }
                // El riel va del centro del primero al del último.
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(Theme.secondaryInk.opacity(Theme.Emphasis.muted))
                        .frame(height: Theme.Size.hairline)
                        .padding(.horizontal, Theme.Size.artNodeRadius)
                }
            }
        }
        .animation(Theme.Motion.unlessReduced(Theme.Motion.select, reduceMotion), value: services.map(\.connected))
    }

    /// Tu Gabinete al centro, con su dibujo y no una letra: con Google al lado, una «G» eran dos.
    /// Un archivero de verdad (tres cajones), no la caja de archivo genérica; el cajón de arriba con su
    /// jaladera en verde, como el trazo de la Mesa.
    private var hub: some View {
        CabinetMark()
            .frame(width: Theme.Size.artHub, height: Theme.Size.artHub)
            .background(Theme.paper, in: Circle())
            .overlay { Circle().strokeBorder(Theme.ink, lineWidth: Theme.Size.hairline) }
    }

    private func wire(_ on: Bool) -> some View {
        Rectangle()
            .fill(on ? Theme.accent : Theme.secondaryInk.opacity(Theme.Emphasis.muted))
            .frame(width: Theme.Size.hairline, height: Theme.Space.s)
    }

    private func node(_ service: Service) -> some View {
        Text(service.letter)
            .font(.rowTitle)
            .frame(width: Theme.Size.artNode, height: Theme.Size.artNode)
            .background(Theme.paper, in: Circle())
            .overlay { Circle().strokeBorder(Theme.track, lineWidth: Theme.Size.hairline) }
            .overlay(alignment: .topTrailing) { StatusDot(on: service.connected) }
    }
}

/// El archivero de Gabinete: tres cajones con su jaladera; la de arriba, en verde.
struct CabinetMark: View {
    /// Chico, para el renglón «Gabinete» del árbol de carpetas.
    var small = false

    var body: some View {
        let body = small ? Theme.Size.cabinetBodySmall : Theme.Size.cabinetBody
        let handle = small ? Theme.Size.cabinetHandleSmall : Theme.Size.cabinetHandle
        VStack(spacing: 0) {
            ForEach(0..<3, id: \.self) { drawer in
                ZStack {
                    if drawer > 0 { VStack { Rectangle().fill(Theme.ink).frame(height: Theme.Size.hairline); Spacer(minLength: 0) } }
                    Capsule()
                        .fill(drawer == 0 ? Theme.accent : Theme.ink)
                        .frame(width: handle.width, height: handle.height)
                }
                .frame(maxHeight: .infinity)
            }
        }
        .frame(width: body.width, height: body.height)
        .overlay {
            RoundedRectangle(cornerRadius: small ? Theme.Size.cabinetCornerSmall : Theme.Size.cabinetCorner, style: .continuous)
                .strokeBorder(Theme.ink, lineWidth: small ? Theme.Size.cabinetStrokeSmall : Theme.Size.cabinetStroke)
        }
        .accessibilityHidden(true)
    }
}

extension DeviceKind {
    /// El dispositivo donde corre la app ahora.
    static var current: DeviceKind {
        #if os(macOS)
        .mac
        #else
        UIDevice.current.userInterfaceIdiom == .pad ? .iPad : .iPhone
        #endif
    }
}

/// Tu Gabinete (TG-1): la carpeta por dentro, como en el Finder. Arriba dónde vive;
/// adentro, Biblioteca (forma de Calibre) y Notas (Markdown), cada una con su cifra.
/// Cambia sola cuando la mueves a iCloud Drive o a otra carpeta.
struct CabinetArt: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Dónde vive la carpeta.
    enum Place: Equatable {
        /// En el dispositivo: el iPhone, el iPad o la Mac.
        case device(DeviceKind)
        /// En iCloud Drive; `path` son las carpetas de en medio («Libros › Lectura»), si las hay.
        case iCloud(path: String?)
        /// En otra carpeta (un disco, Dropbox…): su nombre.
        case folder(String)

        var title: String {
            switch self {
            case .device(let kind): kind.here
            case .iCloud(let path): path.map { "iCloud Drive › \($0)" } ?? "iCloud Drive"
            case .folder(let name): "En «\(name.isolated)»"
            }
        }

        var symbol: String {
            switch self {
            case .device(let kind): kind.symbol
            case .iCloud: "icloud"
            case .folder: "externaldrive"
            }
        }
    }

    let place: Place
    /// El nombre de la carpeta del Gabinete («Gabinete» si no la renombraste).
    let folder: String
    let books: Int
    let notes: Int
    var moving = false

    var body: some View {
        SettingsArt {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                node(symbol: place.symbol, title: place.title, tint: Theme.ink, busy: moving)
                VStack(alignment: .leading, spacing: Theme.Space.s) {
                    // La carpeta de Gabinete con su archivero (el mismo de Conexiones), no una carpeta más.
                    node(symbol: nil, title: folder, tint: Theme.accent)
                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        node(symbol: "folder", title: "Biblioteca", note: "forma de Calibre", figure: books.counted("libro", "libros"))
                        node(symbol: "folder", title: "Notas", note: "también para Obsidian", figure: notes.counted("nota", "notas"))
                    }
                    .branch()
                }
                .branch()
            }
            .padding(.horizontal, Theme.Space.l)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tu Gabinete \(place.title.lowercased()): \(books.counted("libro", "libros")) y \(notes.counted("nota", "notas"))")
        .animation(Theme.Motion.unlessReduced(Theme.Motion.select, reduceMotion), value: place)
    }

    private func node(symbol: String?, title: String, tint: Color = Theme.secondaryInk, note: String? = nil,
                      figure: String? = nil, busy: Bool = false) -> some View {
        HStack(spacing: Theme.Space.s) {
            Group {
                if busy { ProgressView().controlSize(.mini) }
                else if let symbol { Image(systemName: symbol) }
                else { CabinetMark(small: true) }
            }
            .font(.footnote)
            .foregroundStyle(tint)
            .frame(width: Theme.Size.artTreeIcon)
            // Si la nota no cabe junto al nombre, baja entera a su renglón: antes se cortaba
            // («forma de Ca…», «también para Obsi…», iPhone Duo cerrado).
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Space.s) { nodeTitle(title); nodeNote(note) }
                VStack(alignment: .leading, spacing: Theme.Space.xxs) { nodeTitle(title); nodeNote(note) }
            }
            .layoutPriority(1)
            Spacer(minLength: Theme.Space.s)
            if let figure {
                Text(figure)
                    .font(.footnoteMedium)
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                    .fixedSize()
            }
        }
    }
}

private extension CabinetArt {
    func nodeTitle(_ title: String) -> some View {
        Text(title)
            .font(.subheadlineMedium)
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
            .truncationMode(.middle)
    }

    @ViewBuilder
    func nodeNote(_ note: String?) -> some View {
        if let note {
            Text(note)
                .font(.caption)
                .foregroundStyle(Theme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private extension View {
    /// Un nivel del árbol: un paso adentro y la guía fina que lo cuelga de su carpeta.
    func branch() -> some View {
        padding(.leading, Theme.Space.l)
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(Theme.track)
                    .frame(width: Theme.Size.hairline)
                    .padding(.leading, Theme.Size.artTreeGuide)
            }
    }
}

/// El colofón al final de Ajustes (AJ-3): la firma, una línea corta y la versión.
struct Colophon: View {
    let version: String

    var body: some View {
        VStack(spacing: Theme.Space.l) {
            BrandMark()
            Hairline().frame(width: Theme.Space.xxxl)
            VStack(spacing: Theme.Space.xs) {
                CapsText(text: "Versión \(version)")
                CapsText(text: "Tus libros viven en tu carpeta")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Space.xxxl)
        .accessibilityElement(children: .combine)
    }
}

/// La cinta del marcador colgando de la esquina de la hoja, en verde (lo tuyo).
struct BookmarkRibbon: View {
    var body: some View {
        Ribbon()
            .fill(Theme.highlight)
            .frame(width: Theme.Size.ribbon.width, height: Theme.Size.ribbon.height)
    }
}

/// «Más ajustes ›» al pie de una hoja «Aa» (la del libro y la del PDF o cómic, PM-A): abre su segunda página.
struct MoreSettingsRow: View {
    let hint: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Space.s) {
                Text("Más ajustes").font(.subheadline)
                Spacer(minLength: Theme.Space.s)
                Image(systemName: "chevron.right").font(.captionMedium).foregroundStyle(Theme.secondaryInk)
            }
            .frame(minHeight: Theme.Size.tapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Más ajustes")
        .accessibilityHint(hint)
    }
}

/// El encabezado de «Más ajustes»: un solo título, centrado como el de una barra de iOS, y la flecha para
/// volver a «Aa» a la izquierda.
struct MoreSettingsHeader: View {
    let back: () -> Void

    var body: some View {
        ZStack {
            Text("Más ajustes").font(.rowTitleMedium)
                .accessibilityAddTraits(.isHeader)
            HStack {
                Button(action: back) {
                    Image(systemName: "chevron.backward").font(.subheadlineMedium).sizeTarget()
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Volver a Aa")
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// MK-A (Fer, 9 dic 2026): lo que sale al tocar la cinta del marcador en continuo, junto a ella. Dos
/// íconos, mover y quitar; mientras «Mover» espera tu renglón, lo dice y se puede cancelar.
struct BookmarkMenu: View {
    let moving: Bool
    let move: () -> Void
    let remove: () -> Void
    let cancel: () -> Void

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            if moving {
                Text("Toca el renglón")
                    .font(.footnote)
                    .padding(.leading, Theme.Space.l)
                Button(action: cancel) { Image(systemName: "xmark").frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget) }
                    .accessibilityLabel("No mover el marcador")
            } else {
                Button(action: move) {
                    Image(systemName: "arrow.up.and.down").frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget)
                }
                .accessibilityLabel("Mover el marcador")
                Button(action: remove) {
                    Image(systemName: "trash").frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget)
                }
                .accessibilityLabel("Quitar el marcador")
            }
        }
        .font(.bodyStrong)
        .foregroundStyle(Theme.ink)
        .buttonStyle(.plain)
        .glassPanel(cornerRadius: Theme.Radius.panel)
    }
}

/// El ícono del marcador en su área de toque: relleno y en verde si la página está marcada.
struct BookmarkGlyph: View {
    let on: Bool

    var body: some View {
        Image(systemName: on ? "bookmark.fill" : "bookmark")
            .font(.bodyStrong)
            .foregroundStyle(on ? Theme.highlight : Theme.ink)
            .frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget)
            .contentTransition(.symbolEffect(.replace))
    }
}

/// Estrellas de una valoración: lo tuyo, en verde. Tocar la misma estrella la quita.
struct RatingPicker: View {
    @Binding var rating: Double?

    var body: some View {
        HStack(spacing: 0) {
            ForEach(1...5, id: \.self) { star in
                Button {
                    rating = rating == Double(star) ? nil : Double(star)
                } label: {
                    Image(systemName: Double(star) <= (rating ?? 0) ? "star.fill" : "star")
                        .foregroundStyle(Theme.accent)
                        .frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(star.counted("estrella", "estrellas"))
            }
        }
    }
}

/// El idioma de un libro por su nombre («Español», no «es»), igual en el iPhone y en la Mac.
/// `none` es la opción vacía: «Sin indicar», o «Sin cambiar» con varios libros elegidos.
struct LanguagePicker: View {
    @Binding var code: String
    var none = "Sin indicar"

    var body: some View {
        Picker("Idioma", selection: $code) {
            Text(none).tag("")
            ForEach(BookFields.languages, id: \.self) { Text(BookFields.languageName($0)).tag($0) }
            if !code.isEmpty, !BookFields.languages.contains(code) {
                Text(BookFields.languageName(code)).tag(code)
            }
        }
    }
}

/// El estado de un libro, con los nombres de `ReadingState`, igual en los dos formularios.
struct StatusPicker: View {
    @Binding var status: ReadingStatus?
    /// Con varios libros, la opción de no tocarlo.
    var keeps: String? = nil

    var body: some View {
        Picker("Estado", selection: $status) {
            if let keeps { Text(keeps).tag(ReadingStatus?.none) }
            ForEach(ReadingState.allCases, id: \.self) { Text($0.name).tag(Optional($0.status)) }
        }
    }
}

/// Un libro encontrado en internet: portada, título, autor, año y editorial,
/// y en palabras qué tan probable es que sea el tuyo y por qué.
struct CandidateRow: View {
    let candidate: MetadataCandidate

    private var verdictLine: Text {
        let sure = candidate.confidence >= MetadataMatcher.autoApplyThreshold
        let verdict = Text(candidate.verdict).foregroundStyle(sure ? Theme.ink : Theme.secondaryInk)
        guard !candidate.reasons.isEmpty else { return verdict }
        return Text("\(verdict)\u{00A0}· \(Text(candidate.reasons))").foregroundStyle(Theme.tertiaryInk)
    }

    private var detail: String {
        [candidate.authors.first.map(TextMatch.readableAuthor), candidate.year, candidate.publisher]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.rowGap) {
            CandidateCover(candidate: candidate, width: Theme.Size.coverRow)
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                WholeWordsText(candidate.title)
                    .font(.rowTitle)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(Theme.Size.labelLines)
                if !detail.isEmpty {
                    WordTailText(detail, lines: Theme.Size.summaryLines).font(.footnote).foregroundStyle(Theme.secondaryInk)
                }
                verdictLine.font(.caption)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnoteStrong)
                .foregroundStyle(Theme.tertiaryInk)
        }
        .padding(.vertical, Theme.Space.coverRowY)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { Hairline() }
        .accessibilityElement(children: .combine)
    }
}

/// Una imagen de portada en su marco: entera, sin estirarse ni recortarse, sobre sí misma
/// desenfocada (UX-2e). Una cuadrada o apaisada se ve completa; una 2∶3 llena el marco igual
/// que antes. Toda portada que llega de fuera (internet, Fotos, un archivo) pasa por aquí.
struct FittedCover: View {
    let image: Image

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                image.resizable().scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipped()
                    .blur(radius: proxy.size.width * Theme.CoverArt.fitBlur, opaque: true)
                image.resizable().scaledToFit()
                    .frame(width: proxy.size.width, height: proxy.size.height)
            }
        }
        .clipped()
    }
}

/// Portada de un candidato (de internet) con la tipográfica mientras carga o si no hay.
struct CandidateCover: View {
    let candidate: MetadataCandidate
    let width: CGFloat

    var body: some View {
        AsyncImage(url: candidate.coverURL) { image in
            FittedCover(image: image)
        } placeholder: {
            CoverView(title: candidate.title, author: candidate.authors.first.map(TextMatch.readableAuthor) ?? "",
                      style: .generated(for: candidate.title))
        }
        .frame(width: width, height: width / Theme.Size.coverAspect)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.cover, style: .continuous))
    }
}

/// Dato propuesto frente al que tienes: el nuevo a la derecha y, si cambia,
/// el tuyo debajo («Antes: …»). Para la vista previa de un candidato.
struct CompareRow: View {
    let label: String
    let new: String?
    let old: String?
    /// Con acción, un botón «Deshacer» bajo el valor (revisión de lo completado).
    var undo: (() -> Void)? = nil
    /// Con elección (vista previa de internet): una marca a la izquierda; sin marcar, se queda lo tuyo.
    var chosen: Binding<Bool>? = nil

    private var taken: Bool { chosen?.wrappedValue ?? true }

    private var shown: String {
        if !taken { return (old ?? "").isEmpty ? "—" : old! }
        if let new, !new.isEmpty { return new }
        return old ?? "—"
    }

    private var changes: Bool {
        guard taken, let new, !new.isEmpty else { return false }
        return new != (old ?? "")
    }

    var body: some View {
        if let chosen {
            Button { chosen.wrappedValue.toggle() } label: { row.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityValue(chosen.wrappedValue ? "Se usa el de internet" : "Se queda el tuyo")
                .accessibilityAddTraits(chosen.wrappedValue ? .isSelected : [])
        } else {
            row
        }
    }

    private var row: some View {
        HStack(alignment: .firstTextBaseline) {
            if chosen != nil { ChoiceMark(selected: taken, multiple: true) }
            Text(label).foregroundStyle(Theme.secondaryInk)
            Spacer(minLength: Theme.Space.l)
            VStack(alignment: .trailing, spacing: Theme.Space.xxs) {
                if chosen != nil, !taken, let new, !new.isEmpty {
                    Text("Se queda el tuyo").font(.caption).foregroundStyle(Theme.tertiaryInk)
                }
                Text(shown)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(Theme.ink)
                if changes, let old, !old.isEmpty {
                    Text("Antes: \(old)")
                        .font(.caption)
                        .foregroundStyle(Theme.tertiaryInk)
                        .multilineTextAlignment(.trailing)
                } else if changes {
                    Text("Nuevo").font(.caption).foregroundStyle(Theme.accent)
                }
                if let undo {
                    Button("Deshacer", action: undo)
                        .font(.captionMedium)
                        .foregroundStyle(Theme.accent)
                        .buttonStyle(.plain)
                        .frame(minHeight: Theme.Size.tapTarget)
                }
            }
        }
        .font(.subheadline)
        .padding(.vertical, Theme.Space.rowY)
        .overlay(alignment: .bottom) { Hairline() }
    }
}

/// Portadas para elegir, en una fila que se desliza: la actual (si hay) y las
/// de internet. La elegida lleva un borde de tinta.
struct CoverChoiceRow: View {
    enum Option: Hashable {
        case current(URL)
        case remote(URL)
    }

    /// «Google · grande», «Open Library 2»: dos portadas de internet ya no se llaman igual (10 dic 2026).
    static func label(_ option: Option, in options: [Option]) -> String {
        guard case .remote(let url) = option else { return "La actual" }
        // La tuya en más grande: lo que importa es eso, no de dónde viene.
        if let mine = options.lazy.compactMap({ if case .current(let u) = $0 { return u }; return nil }).first,
           CoverImaging.same(url, as: mine) { return "La tuya, más grande" }
        let source = sourceName(url)
        let same = options.filter { if case .remote(let other) = $0 { return sourceName(other) == source }; return false }
        var name = source
        if same.count > 1, let index = same.firstIndex(of: option) { name += " \(index + 1)" }
        if let height = CoverImaging.pixelHeight(url) {
            name += height >= CoverCheck.goodHeight ? " · grande" : " · chica"
        }
        return name
    }

    static func sourceName(_ url: URL) -> String {
        let host = url.host ?? ""
        if host.contains("openlibrary") { return "Open Library" }
        if host.contains("google") { return "Google" }
        if host.contains("amazon") { return "Amazon" }
        return "Internet"
    }

    let options: [Option]
    @Binding var selection: Option?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: Theme.Space.l) {
                ForEach(options, id: \.self) { option in
                    CoverChoiceCell(option: option, selection: $selection, label: Self.label(option, in: options))
                }
            }
            .padding(.vertical, Theme.Space.xs)
        }
    }
}

/// Una portada para elegir (en `CoverChoiceRow` o en una `CoverGrid`).
struct CoverChoiceCell: View {
    let option: CoverChoiceRow.Option
    @Binding var selection: CoverChoiceRow.Option?
    var label: String? = nil
    var width: CGFloat = Theme.Size.coverEditor
    /// Sin el pie: en una fila chica «Open Library · grande» se partía en dos renglones y no decía nada nuevo.
    var showsLabel = true

    private var selected: Bool { selection == option }

    var body: some View {
        Button { selection = option } label: {
            VStack(spacing: Theme.Space.xs) {
                image
                    .frame(width: width, height: width / Theme.Size.coverAspect)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.cover, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: Theme.Radius.cover, style: .continuous)
                            .stroke(selected ? Theme.ink : .clear, lineWidth: Theme.Size.selection)
                    }
                if showsLabel {
                    Text(shownLabel)
                        .font(.caption)
                        .foregroundStyle(selected ? Theme.ink : Theme.tertiaryInk)
                }
            }
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(shownLabel)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder private var image: some View {
        switch option {
        case .current(let url):
            if let picture = CoverImaging.image(at: url) {
                FittedCover(image: Image(decorative: picture, scale: 1))
            } else {
                Theme.field
            }
        case .remote(let url):
            // La que ya bajó la cuadrícula se dibuja con sus bytes, sin bajarla otra vez (auditoría 9, B2).
            if let picture = CoverImaging.rememberedImage(url) {
                FittedCover(image: Image(decorative: picture, scale: 1))
            } else {
                AsyncImage(url: url) { image in
                    FittedCover(image: image)
                } placeholder: {
                    Theme.field.overlay { ProgressView() }
                }
            }
        }
    }

    private var shownLabel: String { label ?? CoverChoiceRow.label(option, in: [option]) }
}
