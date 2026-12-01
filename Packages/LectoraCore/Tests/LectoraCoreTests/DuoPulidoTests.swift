import Foundation
import XCTest

/// El pulido de la Mesa y el lector en el iPhone Duo usándolo a mano (1 dic 2026): lo que Fernando vio al
/// abrir la app y las capturas fijas no mostraban. Cada prueba falla si la decisión se deshace.
final class DuoPulidoTests: XCTestCase {
    private func source(_ name: String) -> String {
        DesignRulesTests.sources("App/Shared").first { $0.path.hasSuffix("/" + name) }?.text ?? ""
    }

    private func flat(_ text: String) -> String { text.filter { !$0.isWhitespace } }

    /// M-1: abierta, la Mesa es solo Mesa en las dos páginas; el Diario se abre desde «Esta semana».
    func testDeskIsOnlyDeskWhenOpen() {
        let desk = source("MesaScreen.swift")
        XCTAssertFalse(desk.contains("FoldSplit("), "La Mesa ya no reparte el pliego con el Diario")
        XCTAssertTrue(desk.contains("NavigationStack(path: $path)"))
    }

    /// M-3: arriba, bajo la hora, el papel se desvanece en lugar de cortar lo que pasa por debajo.
    func testClockFadesIntoPaper() {
        XCTAssertTrue(source("Components.swift").contains(".modifier(ClockFade(shown: !inFoldList))"))
        XCTAssertTrue(DesignRulesTests.piece("PaperFade").contains("toward"), "Un solo fundido de papel para la app y el lector")
    }

    /// L-1: abierto y acostado el libro va en dos páginas; Continuo vuelve al doblarlo o girarlo, sin perder
    /// lo que elegiste. L-2: en continuo, el pie y su fundido salen solo con los controles.
    func testOpenBookIsAlwaysTwoPages() {
        let appearance = flat(source("ReaderAppearance.swift"))
        XCTAssertTrue(appearance.contains(flat("static func spreadOnly(in window: WindowLayout) -> Bool { window.fold?.axis == .vertical }")))
        let reader = source("ReaderView.swift")
        XCTAssertTrue(reader.contains("ReaderFlow.shown(chosenFlow, in: window)"), "Lo elegido se guarda; lo que se ve depende de la ventana")
        XCTAssertTrue(reader.contains("flow != .scrolled"), "L-2: en continuo, sin pie fijo")
    }

    /// A-1: «Aa» es una sola columna; ancha, se extiende (las letras en un renglón, la muestra sobre el
    /// nombre) en vez de partirse en dos. La ✕ va en el renglón de «Letra», sin barra vacía arriba.
    func testAppearanceOpensWhole() {
        let appearance = source("ReaderAppearance.swift")
        XCTAssertTrue(appearance.contains("panelWidth >= Theme.Size.appearanceWide"))
        XCTAssertFalse(appearance.contains("HStack(alignment: .top, spacing: Theme.Space.xl)"), "Dos columnas otra vez")
        XCTAssertFalse(appearance.contains("NavigationStack"), "Una barra vacía sobre «Letra»")
    }

    /// Abierto, nada reserva el ancho de la columna de iOS en la página de la izquierda, y la lista llega
    /// hasta el pliegue (iOS le daba 84 pt de margen de su columna).
    func testOpenPagesReachTheFold() {
        let layout = source("Layout.swift")
        XCTAssertFalse(layout.contains("evenInset"))
        XCTAssertTrue(layout.contains(".ignoresSafeArea(.container, edges: split ? .trailing : [])"))
    }

    /// Regla: el nombre de un mosaico nunca termina en «…» (va en dos renglones) y los mosaicos de una fila
    /// miden lo mismo, con el ícono a la misma altura («Sin anim…», A-1).
    func testTileNamesNeverTruncate() {
        let tile = DesignRulesTests.piece("IconTile")
        XCTAssertTrue(tile.contains(".lineLimit(Theme.Size.labelLines)"))
        XCTAssertFalse(tile.contains(": 1)"), "Un renglón con «…» otra vez")
        XCTAssertTrue(tile.contains("maxHeight: .infinity"), "Llena el alto de su fila")
        XCTAssertTrue(DesignRulesTests.piece("AdaptiveStack").contains(".fixedSize(horizontal: false, vertical: true)"),
                      "La fila mide lo que su mosaico más alto")
    }

    /// Regla: mientras un panel tapa una página, la barra de pestañas se hace a un lado, como con una hoja
    /// de iOS. Media barra quedaba en la página atenuada, cortada por el pliegue (#6).
    func testTabBarStepsAsideForPanels() {
        let components = flat(source("Components.swift"))
        XCTAssertTrue(components.contains(flat(".toolbar(covered || host?.shown != nil ? .hidden : .automatic, for: .tabBar)")))
        XCTAssertTrue(source("Layout.swift").contains(".transformPreference(PanelCoversKey.self)"))
    }

    /// Regla: una fila con portada deja aire para la portada y su sombra; con el de una fila de texto la
    /// portada de «Don Quijote» casi pisaba la raya en Buscar (1 dic 2026).
    func testCoverRowsBreathe() {
        let components = source("Components.swift")
        for row in components.components(separatedBy: "\nstruct ").dropFirst()
        where (row.contains("CoverView(") || row.contains("CandidateCover(")) && row.contains("Hairline()") {
            XCTAssertFalse(row.contains("Space.rowY)"), "\(row.prefix(30)): una fila con portada usa coverRowY")
            XCTAssertTrue(row.contains("Space.coverRowY"), "\(row.prefix(30))")
        }
    }

    /// Regla (guía de Apple para el Duo): salir de algo desde una barra es la ✕ o la flecha con su nombre,
    /// nunca solo texto; un botón de solo texto no pasa a la columna de iOS.
    func testBarExitsCarryASymbol() {
        XCTAssertTrue(DesignRulesTests.piece("CloseButton").contains("Label(label, systemImage: symbol)"))
        for file in DesignRulesTests.sources("App/Shared") {
            for exit in ["BarButton(\"Cerrar", "BarButton(\"Volver", "BarButton(\"Dejar"] {
                XCTAssertFalse(file.text.contains(exit), "\(file.path): \(exit)…» va como CloseButton(style: .bar)")
            }
        }
    }

    /// D-9B: la Biblioteca usa la lista | detalle de Apple (`NavigationSplitView`), no nuestras dos pilas. La
    /// lista llega a su página (al pliegue), sin el botón de esconderla, y en una columna (un iPhone, el Duo
    /// cerrado) es la pila de siempre: al volver de un libro se ve la lista, nunca el aviso «Elige un libro».
    func testLibraryUsesAppleSplit() {
        let library = source("LibraryScreen.swift")
        XCTAssertTrue(library.contains("NativeSplit("), "La Biblioteca va con la pieza de Apple")
        XCTAssertFalse(library.contains("FoldSplit("), "La Biblioteca volvió a nuestras dos pilas")
        let layout = source("Layout.swift")
        let split = layout.components(separatedBy: "struct NativeSplit").dropFirst().first?
            .components(separatedBy: "\nstruct ").first ?? ""
        XCTAssertTrue(split.contains("NavigationSplitView("))
        XCTAssertTrue(split.contains(".navigationSplitViewColumnWidth(Self.listWidth(window))"), "La lista mide su página")
        XCTAssertTrue(split.contains(".toolbar(removing: .sidebarToggle)"), "Sin el botón de esconder la lista")
        XCTAssertTrue(split.contains("if split {"), "En una columna, la pila de siempre")
    }
}
