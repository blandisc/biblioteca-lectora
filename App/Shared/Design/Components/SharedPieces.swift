import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

// MARK: - Piezas compartidas del iPhone y la Mac (SD-2, 26 nov 2026)

/// Algo que tarda, diciendo qué hace («Buscando portadas en internet…»): una carga siempre
/// dice qué carga (SB-1). Antes cada pantalla armaba su `ProgressView` con o sin texto.
struct LoadingLine: View {
    let text: String
    /// Sobre la página del libro, el color de su texto.
    var tone: Color = Theme.secondaryInk

    var body: some View {
        HStack(spacing: Theme.Space.s) {
            ProgressView()
            Text(text)
        }
        .font(.subheadline)
        .foregroundStyle(tone)
        .tint(tone)
        .accessibilityElement(children: .combine)
    }
}

/// La ✕ para cerrar algo (o la flecha para volver), en 44 pt y diciendo qué hace («Cerrar la
/// consulta», «Volver a «Rayuela»»): en una tarjeta, gris y sin fondo; sobre la página, en su círculo
/// de vidrio; en una barra, sin círculo, porque la barra de iOS 26 ya le pone su vidrio (con el suyo
/// quedaba vidrio sobre vidrio); dentro de una tarjeta de vidrio, en su círculo de tinta (`inGlass`).
/// Una sola pieza: el «atrás» de un pliego (`FoldBack`) y la flecha que cierra un libro, un cómic o
/// un PDF (`down`) son esta. `.panel` es la de un panel o un pliego que ocupa la ventana: el círculo de
/// vidrio a la orilla de su página, a la altura del título y en su propio renglón (encima del contenido
/// tapaba la segunda letra de «Aa»; en Ajustes iba sobre la hora, ronda 3 del Duo, B5 y C18).
struct CloseButton: View {
    enum Style { case plain, glass, inGlass, bar, panel }
    enum Mark { case close, back, down }
    let label: String
    var style: Style = .plain
    var mark: Mark = .close
    let action: () -> Void

    var body: some View {
        if style == .panel {
            CloseButton(label: label, style: .glass, mark: mark, action: action)
                .padding(.horizontal, Theme.Reader.chromeInset)
                .padding(.top, Theme.Reader.chromeInset)
                .frame(maxWidth: .infinity, alignment: .trailing)
        } else if style == .bar {
            // En una barra, un `Label` con su nombre y su símbolo: así iOS la pone en la columna del Duo y
            // usa el nombre en su «•••» (guía de Apple para el Duo: título y símbolo en cada botón de barra).
            Button(action: action) { Label(label, systemImage: symbol) }
                .labelStyle(.iconOnly)
                .tint(Theme.ink)
        } else {
            Button(action: action) {
                switch style {
                case .glass: glyph.font(.bodyStrong).foregroundStyle(Theme.ink).glassCircle()
                case .inGlass: Image(systemName: symbol).roundInGlass()
                default: glyph.font(.footnoteStrong).foregroundStyle(Theme.secondaryInk)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
        }
    }

    private var symbol: String {
        switch mark {
        case .close: "xmark"
        case .back: "chevron.backward"
        case .down: "chevron.down"
        }
    }

    private var glyph: some View {
        Image(systemName: symbol)
            .frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget)
            .contentShape(Rectangle())
    }
}

extension CloseButton {
    /// Lo que cierra un `SidePanel`, en el entorno (`closePanel`). Dos son iguales siempre: el panel solo
    /// cambia de visible a oculto, no de cierre, y así el entorno no rehace a sus hijos en cada vuelta.
    struct Action: Equatable {
        let action: () -> Void
        func callAsFunction() { action() }
        static func == (_: Action, _: Action) -> Bool { true }
    }
}

/// Una fila como la de un libro (título serif y su detalle) para lo que no es un libro de tu
/// biblioteca: uno de Readwise, uno de Calibre, un duplicado en la Mac, una fuente del lector.
struct TitleDetailRow<Trailing: View>: View {
    let title: String
    var detail: String? = nil
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: Theme.Space.rowGap) {
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                WholeWordsText(title)
                    .font(.rowTitle)
                    .foregroundStyle(Theme.ink)
                if let detail {
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryInk)
                }
            }
            Spacer(minLength: 0)
            trailing
                .font(.footnote)
                .foregroundStyle(Theme.secondaryInk)
        }
        .padding(.vertical, Theme.Space.rowY)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { Hairline() }
    }
}

extension TitleDetailRow where Trailing == EmptyView {
    init(title: String, detail: String? = nil) {
        self.init(title: title, detail: detail) { EmptyView() }
    }
}

/// La marca de lo elegido entre varios (el que se queda de unos duplicados): verde y llena
/// la elegida, gris y hueca las demás.
struct ChoiceMark: View {
    let selected: Bool
    /// Se pueden marcar varios (elegir datos, elegir libros): palomita, no punto de «uno solo» (10 dic 2026).
    var multiple = false

    var body: some View {
        Image(systemName: selected ? (multiple ? "checkmark.circle.fill" : "largecircle.fill.circle") : "circle")
            .foregroundStyle(selected ? Theme.accent : Theme.secondaryInk)
            .accessibilityHidden(true)
    }
}

/// Lo que dice un vacío que existe en las dos plataformas: las mismas palabras en el iPhone
/// (`EmptyState`, en la página o en la Mac).
enum EmptyCopy {
    static let noBooks = (title: "Todavía no hay libros",
                          message: "Añade EPUB, PDF, MOBI o cómics. Leo sus datos, les busco portada y los guardo ordenados en una carpeta que Calibre también puede abrir.")
    /// El registro de tu biblioteca sigue en iCloud (p. ej. el primer arranque en un aparato nuevo):
    /// no es una biblioteca vacía (auditoría 3).
    static let stillDownloading = (title: "Trayendo tu biblioteca de iCloud",
                                   message: "Ya le pedí a iCloud tu biblioteca. Tus libros aparecen aquí en cuanto baje; deja la app abierta y con conexión.")
    /// Esperé a iCloud y tu biblioteca no llegó (auditoría 4): ya no digo que estoy bajando para
    /// siempre; te dejo añadir libros o volver a la bienvenida.
    static let cloudGaveUp = (title: "Tu biblioteca no ha bajado",
                              message: "Le pedí a iCloud tu biblioteca y todavía no llega. Si ya tenías libros en otro aparato, aparecen aquí en cuanto baje; si es tu primer Gabinete, añade libros o vuelve a la bienvenida.")
    /// Por qué no añado ni traigo libros mientras bajo la tuya (auditorías 5 y 6), por ningún lado:
    /// el «+», la bienvenida, Ajustes, Traer de Calibre, arrastrar y la biblioteca misma.
    /// «Ordenar» mientras bajo tu biblioteca de iCloud (auditoría 9, B5): lo digo, no un informe vacío.
    static let tidyWhileDownloading = "Estoy bajando tu biblioteca de iCloud. No ordené nada: vuelve a intentarlo cuando termine."
    /// Traer de Calibre cuando iCloud no bajó todo (auditoría 9, B10): se puede, pero aviso antes.
    static let calibreWhileCloudIncomplete = "Parte de tu biblioteca no ha bajado de iCloud; podría traer libros que ya tienes. Luego los juntas en Duplicados."
    static let addWhileDownloading = "Sincronizando tu biblioteca con iCloud. Espera a que termine para añadir libros."
    /// Por qué no muevo tu Gabinete ni cambio de carpeta mientras bajo tu biblioteca (auditoría 8):
    /// la copia saldría a medias. Lo dicen Ajustes y el aviso si algo lo pide.
    static let cabinetWhileDownloading = "Estoy bajando tu biblioteca de iCloud. Espera a que termine para mover tu Gabinete, cambiar de carpeta, ordenar la biblioteca o traer los libros de Calibre."
    /// El título del aviso cuando tocaste algo que añade libros mientras bajo la tuya.
    static let addWhileDownloadingTitle = "Todavía no puedo añadir libros"
    /// Volver a la bienvenida desde una biblioteca que no bajó.
    static let openWelcome = "Volver a la bienvenida"
    /// Un filtro de la Biblioteca sin libros: el de su estado si lo tiene (A37), si no el general.
    static func noMatch(_ filter: LibraryFilter) -> (title: String, message: String) {
        if case .state(let state) = filter { return state.emptyShelf }
        return noMatch(filter.title)
    }
    static func noMatch(_ what: String) -> (title: String, message: String) {
        ("Ningún libro aquí", "Ningún libro coincide con «\(what.isolated)».")
    }
    /// La salida de un filtro que no deja nada: volver a todos los libros, sin buscar dónde.
    static let showAll = "Ver todos los libros"
    static let noDuplicates = (title: "Sin libros repetidos",
                               message: "No encontré dos libros con el mismo título y un autor parecido, ni con el mismo ISBN.")
    static let chooseBook = (title: "Elige un libro",
                             message: "Haz clic en uno de la tabla para ver y cambiar sus datos.")
}

/// Cómo está una biblioteca sin libros respecto de iCloud (auditoría 4): bajando, ya no la
/// espero, o de verdad vacía. Todo vacío de «no hay libros» sale de aquí, en el iPhone y la Mac.
enum LibraryEmptyKind: Equatable {
    /// Tu biblioteca sigue en iCloud: no es una vacía, y añadir libros los duplicaría.
    case downloading
    /// Esperé y no bajó: puedes añadir libros o volver a la bienvenida.
    case cloudGaveUp
    case noBooks

    init(waitingForCloud: Bool, cloudGaveUp: Bool) {
        self = waitingForCloud ? .downloading : cloudGaveUp ? .cloudGaveUp : .noBooks
    }

    var copy: (title: String, message: String) {
        switch self {
        case .downloading: EmptyCopy.stillDownloading
        case .cloudGaveUp: EmptyCopy.cloudGaveUp
        case .noBooks: EmptyCopy.noBooks
        }
    }

    /// Solo se ofrece añadir libros cuando no estoy bajando la tuya.
    var offersAdd: Bool { self != .downloading }
}

#if os(macOS)
/// Una celda de la tabla de la Mac (MX-B): un renglón que se corta con «…» en vez de partirse
/// o salirse (regla 9). El título del libro en New York, lo demás en la letra de la interfaz;
/// en tinta o en secundario sobre el papel, y en la letra de la selección cuando la fila está elegida.
/// Sus cifras miden lo mismo (regla 4).
struct MacCell: View {
    /// `quiet`: lo que casi todas las filas repiten («Por leer»), en tinta tenue para que se vea lo que cambia.
    enum Role { case title, plain, secondary, quiet }
    let text: String
    var role: Role = .plain
    @Environment(\.backgroundProminence) private var prominence

    var body: some View {
        Text(text)
            .font(role == .title ? .rowTitle : .body)
            .monospacedDigit()
            .lineLimit(1)
            .truncationMode(.tail)
            .foregroundStyle(prominence == .increased ? Theme.onSelection : role == .quiet ? Theme.tertiaryInk : role == .secondary ? Theme.secondaryInk : Theme.ink)
            .help(text)
    }
}
extension View {
    /// Un control de la barra de la ventana en la Mac, en tinta (regla 1): el menú de filtros salía
    /// verde sin ningún filtro puesto. En verde solo cuando hay uno puesto: es «dónde estás» (auditoría 4).
    func macToolbarInk(active: Bool = false) -> some View {
        tint(active ? Theme.accent : Theme.ink)
            .foregroundStyle(active ? Theme.accent : Theme.ink)
    }

    /// La acción principal en la Mac: el botón del sistema en el verde hondo de la acción, el
    /// mismo de `PrimaryButton` en los dos modos (regla 6), una por ventana.
    func macMainAction() -> some View {
        buttonStyle(.borderedProminent).tint(Theme.action)
    }

    /// Una tabla o una lista de la Mac sobre el papel de Gabinete (MX-B): sin el blanco ni las
    /// franjas del sistema; los controles siguen siendo los de macOS.
    func macPaper() -> some View {
        scrollContentBackground(.hidden)
            .alternatingRowBackgrounds(.disabled)
            .background(Theme.paper)
    }

    /// La barra lateral de la Mac: el papel hondo (`sunken`), un poco más oscuro que el de la
    /// tabla, como el de Ajustes; así se separa sin una caja.
    func macSidebarPaper() -> some View {
        scrollContentBackground(.hidden)
            .background(Theme.sunken)
    }

    /// La barra de una ventana de la Mac en papel: el título y la búsqueda sobre el mismo
    /// papel que el contenido, en claro y en oscuro.
    func macWindowPaper() -> some View {
        toolbarBackground(Theme.paper, for: .windowToolbar)
            .toolbarBackground(.visible, for: .windowToolbar)
    }
}

#endif

/// Los formatos de un libro en su ficha, en el iPhone y en la Mac: cada uno con su tamaño, la marca
/// en el que se abre y, al tocar otro, ese pasa a ser el de leer («Leer en PDF»). El que Gabinete no
/// abre se ve, apagado, y dice por qué.
struct FormatList: View {
    let options: [BookFormatOption]
    /// La carpeta del libro, para leer el tamaño de cada archivo.
    let folder: URL?
    let choose: (String) -> Void
    /// Quitar uno que no es con el que lees (mantén presionado).
    var remove: ((String) -> Void)? = nil

    var body: some View {
        VStack(spacing: 0) {
            ForEach(options) { option in
                let selected = option.opensWhenReading
                let name = options.filter { $0.name == option.name }.count > 1 ? option.fileName : option.name
                Button {
                    if !selected { choose(option.fileName) }
                } label: {
                    HStack(spacing: Theme.Space.rowGap) {
                        AdaptiveStack(spacing: Theme.Space.s) {
                            WholeWordsText(name)
                                .font(selected ? .rowTitleStrong : .rowTitle)
                                .foregroundStyle(selected ? Theme.accent : Theme.secondaryInk)
                            if let size = size(of: option.fileName) {
                                Text(size).font(.footnote).foregroundStyle(Theme.secondaryInk)
                            }
                        }
                        Spacer(minLength: 0)
                        if option.canOpen {
                            ChoiceMark(selected: selected)
                        } else {
                            Text(BookFormat.cannotOpen).font(.footnote).foregroundStyle(Theme.secondaryInk)
                        }
                    }
                    .frame(minHeight: Theme.Size.tapTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!option.canOpen)
                .accessibilityLabel(name)
                .accessibilityValue(selected ? "Con este lees" : option.canOpen ? "Disponible" : BookFormat.cannotOpen)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .contextMenu {
                    if let remove, !selected {
                        Button(role: .destructive) { remove(option.fileName) } label: {
                            Label("Quitar el \(option.name)", systemImage: "trash")
                        }
                    }
                }
                if option.id != options.last?.id { Hairline() }
            }
        }
        .transaction { $0.animation = nil }
    }

    /// «1,2 MB»; nada si el archivo sigue en iCloud sin bajar.
    private func size(of fileName: String) -> String? {
        guard let url = folder?.appending(path: fileName, directoryHint: .notDirectory),
              let bytes = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize else { return nil }
        return ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }
}

