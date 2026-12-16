import LectoraCore
import SwiftUI

/// Sistema de diseño de Gabinete (Editorial con identidad neoclásica mínima).
///
/// **Regla:** las pantallas no usan números, colores ni fuentes sueltos. Todo
/// sale de estos tokens y de los componentes de `Components.swift`; las recetas
/// están en `docs/sistema-diseno.md`. `scripts/lint-design.sh` lo verifica en CI.
enum Theme {
    // MARK: Color — cada token tiene valor claro y oscuro

    /// El papel y la tinta en cifras: los usa también la paleta del lector («Papel» es este papel con
    /// esta tinta, ronda 3 del Duo, C27: estaban copiados a mano).
    enum Paper {
        static let light: UInt32 = 0xF8F7F4
        static let dark: UInt32 = 0x161514
        static let inkLight: UInt32 = 0x1C1B19
        fileprivate static let inkDark: UInt32 = 0xECE9E2
        /// Un color de aquí como color CSS, para lo que se dibuja dentro del libro.
        static func css(_ hex: UInt32) -> String { String(format: "#%06X", hex) }
    }

    /// Fondo de todas las pantallas: un solo papel.
    static let paper = Color(light: Paper.light, dark: Paper.dark)
    /// Campos, filtro activo y botones secundarios.
    static let field = Color(light: 0xEFEDE8, dark: 0x242320)
    /// Texto principal.
    static let ink = Color(light: Paper.inkLight, dark: Paper.inkDark)
    /// Texto sobre tinta.
    static let onInk = Color(light: 0xFFFFFF, dark: 0x141413)
    /// Texto secundario.
    static let secondaryInk = Color(light: 0x6F6C65, dark: 0x9C988F)
    /// Texto terciario: folios y etiquetas pequeñas.
    static let tertiaryInk = Color(light: 0x837F78, dark: 0x7C7870)
    /// Pistas de progreso y separadores.
    static let track = Color(light: 0xE6E3DC, dark: 0x34322E)
    /// La opción elegida de un selector: siempre más clara que su riel, de día y de noche
    /// (de noche el papel salía más oscuro que el riel y la opción parecía un hueco, 8 dic 2026).
    static let chosen = Color(light: Paper.light, dark: 0x3A3834)
    /// El papel hondo de Ajustes, debajo de sus tarjetas (AJ-D): se despegan sin sombras.
    static let sunken = Color(light: 0xF2F0EB, dark: 0x121110)
    /// Una tarjeta de Ajustes sobre el papel hondo.
    static let card = Color(light: 0xFFFFFF, dark: 0x1F1E1C)
    /// Verde botella (AC-3, 26 nov 2026): el único acento. Marca solo tres cosas: dónde
    /// estás (pestaña, filtro elegido), lo que avanzas (palabras, marca de la Mesa) y lo
    /// tuyo (subrayados, cinta, pendientes). Las acciones van en tinta. Solo lo pintan las
    /// piezas del sistema, nunca una pantalla (`DesignRulesTests`).
    static let accent = Color(light: Green.light, dark: Green.dark)
    /// Lo tuyo dentro y fuera del libro (subrayados, notas, marcador, la cita): el mismo
    /// verde, con nombre propio para que todo lo que marca apunte a un solo lugar.
    static let highlight = accent
    /// Letra sobre el verde (la tarjeta para compartir, la portada del dibujo de Ajustes).
    static let onAccent = Color(light: 0xFFFFFF, dark: 0x141413)
    /// Sombras y penumbras de objeto (portada sobre el papel, lomo, hoja que se dobla): negro
    /// en los dos modos, siempre con poca fuerza (`CoverArt.shadow`, `Reader.curlShadow`…).
    static let shade = Color.black
    /// Lo que no se deshace («Borrar el estante»): el rojo del sistema, solo en el texto del botón.
    static let danger = Color.red
    /// La sombra de un objeto con su fuerza en cada modo: en oscuro tiene que ser más fuerte para verse sobre
    /// el papel casi negro (P3, 7 dic 2026; `CoverArt.shadowDark`).
    static func shade(_ light: Double, dark: Double) -> Color {
        Color(lightOpacity: light, darkOpacity: dark)
    }

    /// El verde de Gabinete, escrito una sola vez (26 nov 2026). De aquí salen `accent`,
    /// `highlight`, `action`, el color del sistema (enlaces, «Listo», alertas), las etapas
    /// de lectura y los subrayados en el libro: cambiar el acento es cambiar estas dos
    /// líneas. Ningún otro lugar escribe un verde (`testOneGreenForEverything`).
    enum Green {
        static let light: UInt32 = 0x0F4A35
        static let dark: UInt32 = 0x4FB386
        /// El mismo verde como color CSS, para lo que se dibuja dentro del libro.
        static func css(dark: Bool) -> String {
            String(format: "#%06X", dark ? Green.dark : Green.light)
        }
    }
    /// Acción principal («Seguir leyendo», «Nota nueva»): el verde hondo en los dos modos,
    /// con letra clara. En oscuro antes era un bloque verde menta que gritaba (SD-1).
    static let action = Color(light: Green.light, dark: Green.light)
    /// Letra sobre la acción principal.
    static let onAction = Color(light: 0xF3EFE6, dark: 0xECE9E2)

    /// Etapas de una sesión de lectura: del gris (interrumpida) al verde pleno (inmersa).
    /// Todas salen del mismo verde con más o menos fuerza, así nunca vuelve otro tono.
    static func stage(_ stage: ReadingStage) -> Color {
        switch stage {
        case .interrupted: track
        case .skimming: accent.opacity(Emphasis.whisper)
        case .light: accent.opacity(Emphasis.half)
        case .active: accent.opacity(Emphasis.strong)
        case .immersed: accent
        }
    }

    #if os(macOS)
    /// La letra de lo elegido en una tabla o una lista de la Mac: sobre el color de la
    /// selección, el blanco (o lo que pida el sistema), no la tinta del papel (MX-B).
    static let onSelection = Color(nsColor: .alternateSelectedControlTextColor)
    #endif

    /// La Mac como mesa de trabajo (MG-1) y de papel (MX-B, 26 nov 2026): medidas de la
    /// ventana nativa, su barra lateral, la tabla y la ficha. Los controles son los de macOS,
    /// con el papel, la tinta y las letras de Gabinete.
    enum Mac {
        /// La ventana más chica de la Mac: toda hoja cabe bajo su barra (`sheetMax`).
        static let window = CGSize(width: 1100, height: 620)
        /// Al abrirla por primera vez: cabe la tabla con sus columnas y la ficha.
        static let defaultWindow = CGSize(width: 1360, height: 820)
        static let sidebar: CGFloat = 220
        static let sidebarMin: CGFloat = 180
        static let inspector: CGFloat = 320
        static let inspectorMin: CGFloat = 280
        static let inspectorCover = CGSize(width: 84, height: 126)
        static let rowCover = CGSize(width: 16, height: 24)
        static let coverColumn: CGFloat = 24
        static let titleColumn: CGFloat = 180
        /// Lo más que crecen el autor y la serie: lo que sobra en una ventana ancha va al título
        /// (auditoría 5: con la ficha abierta el título se quedaba en 120 y cortado y la serie
        /// crecía a 436).
        static let nameColumnMax: CGFloat = 240
        /// Debajo de este ancho de tabla, Etiquetas, Avance y Agregado piden poco y el título se
        /// queda con el espacio (auditoría 6: a 1100 el título quedaba casi en su mínimo y cortado).
        static let roomyTable: CGFloat = 1000
        /// Cuánto espera la tabla a que dejes de cambiar el ancho antes de volver a repartir sus
        /// columnas (auditoría 5): antes se rearmaba a cada paso y saltaba arriba.
        static let relayoutPause: Duration = .milliseconds(350)
        static let shortColumn: CGFloat = 72
        static let column: CGFloat = 110
        /// Lo más que se encoge una columna de la tabla antes de cortar con «…».
        static let narrowColumn: CGFloat = 48
        /// Lo más que se encogen el autor y la serie: el título cede antes que ellos (auditoría 3).
        static let nameColumn: CGFloat = 88
        /// Gabinete › Ajustes… (⌘,), en pestañas: el ancho; el alto es el de cada pestaña.
        static let settings: CGFloat = 560
        /// Una página de lista o de texto (Cuaderno, Buscar, Por revisar) en una ventana ancha: centrada y
        /// a lo más así de ancha. A todo el ancho las notas corrían ~200 letras por renglón y la flecha de
        /// una fila quedaba a 1000 pt de su título (10 dic 2026).
        static let pageColumn: CGFloat = 820
        /// La portada del libro que lees en la Mesa: manda sobre las de «En la mesa» (con 132 se veía más chica
        /// que la de al lado, 10 dic 2026).
        static let deskHero: CGFloat = 200
        /// Lo menos que mide el autor: cabe un nombre común entero («Jorge Luis Borges»). Con 88, y la ficha
        /// abierta, se cortaba en «Jorge Luis B…» mientras el título tenía aire de sobra (10 dic 2026).
        static let authorColumn: CGFloat = 130
        /// Lo más ancha que es una portada de una cuadrícula en la Mac («En la mesa», repisas).
        fileprivate static let coverCell: CGFloat = 120
        /// La semana de la Mesa: siete barras juntas, no repartidas en 600 pt con hilos de barra (crítica del 10 dic 2026).
        static let weekChartWidth: CGFloat = 360
        /// «Traer de Calibre» en su ventana: cabe la hoja del selector de carpetas con su «Abrir».
        static let importWindow = CGSize(width: 960, height: 720)
        /// El alto de Reglas o de una conexión, abiertas desde una pestaña de Ajustes.
        static let settingsPage: CGFloat = 520
        /// Una nota o las portadas de internet abiertas desde la ficha.
        static let sheet = CGSize(width: 560, height: 560)
        /// El libro en la Mac va en una sola columna centrada, aunque la ventana sea ancha.
        static let readingColumns = 1
        /// La barra de avance de «Buscar datos» en lote (CB-4).
        static let batchProgress: CGFloat = 220
        /// Renombrar o fusionar un autor, una serie o una etiqueta (CB-2): su ancho; el alto es el
        /// de su contenido (con 220 fijos sobraban ~160 pt vacíos).
        static let catalogSheet: CGFloat = 420
        /// Lo más chica que puede ser la ventana de un libro.
        static let readerMin = CGSize(width: 520, height: 600)
        static let summary: CGFloat = 120
        /// La bienvenida en la Mac: su ancho; el alto es el de cada paso, hasta `sheetMax`.
        static let welcome: CGFloat = 560
        /// Lo más alta que es una hoja: cabe bajo la barra de la ventana más chica (`window`, 620).
        /// Antes la bienvenida medía 820 y salía más alta que la ventana (auditoría 2).
        static let sheetMax: CGFloat = 560
    }

    // MARK: Espacio — la escala común de interoperabilidad (SB-2): 4 · 8 · 16 · 24 · 32 · 48.
    // Sin 12 ni 6 desde el 26 nov 2026 (SD-2): el trinquete de Gabinete quedó en cero. Las
    // medidas con nombre también caen en la escala (SD-1, 26 nov 2026: 28, 10, 14 y 20 se
    // fueron al paso más cercano); lo vigilan `sistema-base.json` y `testSpacingKeepsTheHouseScale`.

    // MARK: La ventana (iPhone Duo y cualquier iPhone)

    /// La forma de la ventana (`WindowLayout`): con qué medidas una pantalla es
    /// baja o tiene una franja del sistema al costado. Nunca se pregunta qué aparato es.
    /// El iPhone Duo cerrado mide 466 × 678 de pie (la hora y las pestañas en una franja al costado);
    /// abierto, 669 × 951 de pie o 951 × 669 acostado, con el pliegue a la mitad.
    enum Window {
        /// Lo más ancho de pie de un iPhone de una pantalla (440, con aire): más ancha y sin pliegue es el
        /// Duo cerrado, con la hora en el renglón de la barra (`clockInBar`).
        static let phoneWidth: CGFloat = 450
        /// Menos alto que esto, la ventana es baja (un iPhone acostado: 402 a 440; el Duo cerrado
        /// acostado: 466): encabezado de un renglón, el pie del libro delgado, portadas por alto.
        static let shortHeight: CGFloat = 500
        /// Una ventana más baja que esto no tiene alto de sobra (el Duo cerrado de pie, 678; un iPhone
        /// chico de pie, como el SE de 667, también): con la letra más grande el libro lleva el pie
        /// delgado (ronda 1) y el teclado se baja solo al terminar de buscar en el libro (ronda 5, A4).
        static let roomyHeight: CGFloat = 700
        /// Lo que el sistema ocupa de un lado más que del otro para que sea una franja al costado
        /// (la hora y las pestañas del Duo cerrado, unos 84): las muescas de un iPhone acostado, iguales
        /// a los dos lados, no cuentan.
        static let stripMin: CGFloat = 24
        /// Lo más angosta que queda una página de un pliego (o una columna junto al pliegue): con
        /// menos, todo va en una sola página.
        static let minPage: CGFloat = 280
        /// En una ventana baja (sin pliegue), lo que se lleva la primera de dos columnas lado a lado.
        static let sideBySideShare: CGFloat = 0.45
        /// Lo más angosta que es una ventana baja para poner dos partes lado a lado (`Spread`): dos
        /// páginas de `minPage`.
        static let minSideBySide: CGFloat = 2 * minPage
        /// Lo más alta que es una portada de cuadrícula, como parte del alto de la ventana: en una
        /// pantalla baja caben más columnas en vez de portadas que se comen la pantalla.
        static let coverHeightShare: CGFloat = 0.4
        /// Lo que deja iOS alrededor de dos botones de texto en una barra (sus orillas, su vidrio y
        /// el aire entre ellos). Si no cabe, iOS esconde el segundo en su «•••»: entonces baja al pie
        /// (`.sheetActions`). Medido: en un iPhone 17 Pro sobran 114 y caben; en el Duo cerrado, 94 y no.
        static let barTextSlack: CGFloat = 104
        /// Lo que ocupan la hora y el wifi cuando van en el mismo renglón que la barra (el Duo, sin isla):
        /// un panel en la página derecha o una hoja con el Duo cerrado de pie. Sin contarlo, iOS escondía
        /// «Guardar cambios» en su «•••» (ronda 6, B9).
        static let barClock: CGFloat = 120
        /// Lo más que deja al pie la raya de inicio de un iPhone (34 de pie, 21 acostado). El Duo cerrado y
        /// acostado reserva 82 sin pintar nada ahí: lo que pase de esto lo recupera la app
        /// (`.trimsDeadBottom()`, ronda 4, A4 y A8).
        static let homeBar: CGFloat = 34
        /// Lo más ancha que es una pantalla de texto en una ventana baja sin pliegue: el Duo cerrado y
        /// acostado (678) la llena; un iPhone grande acostado (956) no corre la prosa de orilla a orilla.
        /// También el ancho hasta el que una ventana sin pliegue va de orilla a orilla (una hoja con el Duo
        /// abierto de pie, 669; `columnCap`, ronda 6, B8).
        static let shortMeasure: CGFloat = 680
        /// Lo más alta que abre una hoja que deja ver lo de atrás («Aa» sobre el libro), como parte del
        /// alto de la ventana: más alta, se desplaza y se puede subir a todo lo alto. Con el Duo cerrado
        /// «Aa» tapaba el libro entero y no se veía el cambio de letra (ronda 4, A15). Con la mitad, la del cómic y PDF se cortaba (Fernando, 6 dic 2026).
        static let peekSheetShare: CGFloat = 0.9
        /// En una ventana chica (el Duo cerrado, unos 680 pt) la mitad dejaba la tarjeta «Aa» en 340 pt: casi
        /// todo se desplazaba (Fernando, 5 dic 2026). Ahí sube hasta 0,8 y el libro aún se asoma arriba.
        static let peekSheetShareSmall: CGFloat = 0.9
        /// Hasta este alto, una ventana cuenta como chica para la tarjeta.
        static let peekSheetSmallWindow: CGFloat = 760
    }

    enum Space {
        /// Medio paso, solo dentro de piezas chicas (dos renglones de una fila, un selector).
        static let xxs: CGFloat = 2 // sistema-base: ignora medio paso dentro de piezas chicas; nunca entre bloques
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let l: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
        static let xxxl: CGFloat = 48
        // Medidas con nombre para lo que se repite fuera de la escala. Nunca se suman
        // tokens en una pantalla o pieza («s + xxs»): si hace falta otra medida, va aquí.
        /// Separación mínima: entre las letras del índice A–Z.
        static let hair: CGFloat = 1 // sistema-base: ignora separación de un punto entre las letras del índice A–Z
        /// Aire arriba y abajo de una fila de lista (libro, dato, sesión, resultado).
        static let rowY: CGFloat = s
        /// Lo que el área de toque de una acción bajo un dato (`FieldAction`) se mete en su renglón: mide
        /// `tapTarget` para el dedo, pero a la vista queda tan pegada a su dato y a la raya como un dato solo.
        static let fieldActionBleed: CGFloat = s
        /// Aire arriba y abajo de una fila con portada: la portada y su sombra nunca tocan la raya de abajo
        /// («Don Quijote» en Buscar casi la pisaba, 1 dic 2026).
        static let coverRowY: CGFloat = l
        /// Entre la portada (o la raya de una cita) y su texto.
        static let rowGap: CGFloat = l
        /// Interior horizontal de un botón principal.
        static let buttonX: CGFloat = xl
        /// Lo que una lista con índice A–Z deja libre a su derecha, además del margen: la columna
        /// del índice (44) menos el margen (24), y aire. Sin esto las letras pisaban el orden y la
        /// orilla de las filas (auditoría 1, 27 nov 2026).
        static let letterIndex: CGFloat = xl
        /// Lo que algo pegado a la franja de la hora (el Duo cerrado) le deja de aire: el índice A–Z
        /// iba pegado a ella.
        static let stripAir: CGFloat = s
        /// Lo que las filas dejan libre a su derecha para el índice A–Z junto a la franja de la hora:
        /// su columna (`letterIndex`) y el aire de la franja (`stripAir`).
        static let letterIndexByStrip: CGFloat = xxl
        /// Lo mismo en la lista de un pliego, con el índice junto al lomo: su columna y la mitad del lomo
        /// (`fold / 2`). Medidas con nombre, no sumas (ronda 4, C16).
        static let letterIndexBySpine: CGFloat = xxxl
        /// Dos partes pegadas, sin aire entre ellas: las dos páginas de un pliego sin pliegue que las
        /// separe (ronda 4, C17: se usaba `Size.collapsed`, que es un tamaño, como espaciado).
        static let joined: CGFloat = 0
        /// El rótulo y la nota de una sección de formulario, desde la orilla de su tarjeta: a la orilla,
        /// como el título y los rótulos de toda la app; solo lo de dentro de la tarjeta lleva sangría
        /// (ronda 5 del Duo, A16: título, rótulo y contenido iban en tres márgenes).
        static let formEdge: CGFloat = 0
        /// El lomo de un libro abierto (el iPhone Duo abierto): lo que se deja libre a los dos lados
        /// del pliegue, en total. Nada se dibuja ahí: ni texto, ni portadas, ni hojas.
        static let fold: CGFloat = xxxl
        /// Entre las dos partes de un pliego (`Spread`) cuando van una bajo otra y se leen juntas: la
        /// pregunta y su respuesta en la bienvenida, la gráfica y sus libros en el Diario, el libro y sus
        /// datos en la ficha. Es el aire que tenían antes de ser pliego (ronda 3, C14: con 24 cambió el
        /// iPhone de pie).
        static let spreadGap: CGFloat = l
        /// En la Mesa, entre el libro que lees y tu semana: dos cosas distintas, con más aire.
        static let deskGap: CGFloat = xxl
        /// Margen lateral de toda pantalla. Igual a la izquierda y a la derecha, y el mismo
        /// del texto del libro (`Reader.textMargin`).
        static let gutter: CGFloat = xl
        /// Lo que asoma cada portada detrás de otra en una pila (tarjeta de llegada, AL1).
        static let stackPeek: CGFloat = l
        /// Del área segura superior al título de la pantalla. En la Mac no hay título en el
        /// contenido (va en la barra de la ventana, regla 8) y la barra ya deja su aire (16): el
        /// contenido empieza ahí. Con 24 la Mesa, el Cuaderno y el Diario quedaban con un hueco de
        /// 40 a 50 pt bajo la barra (27 nov 2026).
        #if os(macOS)
        static let screenTop: CGFloat = 0
        #else
        static let screenTop: CGFloat = xl
        #endif
        /// En la Mac, lo que deja la barra de la ventana y no deja una hoja (la nota abierta desde la ficha).
        static let screenTopInSheet: CGFloat = l
        /// Aire al final del contenido, antes del dock.
        static let screenBottom: CGFloat = xxl
        /// Sangría de una entrada del índice del libro: un paso por nivel, hasta `Size.indentLevels`.
        static func indent(_ depth: Int) -> CGFloat {
            l * CGFloat(min(depth, Size.indentLevels))
        }
    }

    // MARK: Radio

    enum Radius {
        /// La escala de esquinas (P3, 7 dic 2026): 4, 8, 12, 16 y 28, sobre la retícula de 4 como
        /// los espacios. Ninguna esquina se escribe fuera de ella (`testRadiiKeepTheScale`, SB-5).
        /// Esquinas de una portada (las cuatro, lomo incluido) y de lo más chico (la muestra de una leyenda).
        static let cover: CGFloat = 4
        /// Botones y campos.
        static let control: CGFloat = 8
        /// Lo que va dentro de un panel a su orilla (16): el radio del panel menos esa orilla, para que las esquinas se vean concéntricas.
        /// También la opción elegida dentro de un selector: el radio del riel (`tile`) menos su margen, así las
        /// dos esquinas corren paralelas (con 8 dentro de 16 parecía tocar las del riel, 8 dic 2026).
        static let inset: CGFloat = 12
        /// Tarjetas pequeñas (opciones de la hoja «Aa»).
        static let tile: CGFloat = 16
        /// Paneles de vidrio del lector.
        static let panel: CGFloat = 28
    }

    // MARK: Tamaño

    enum Size {
        /// La huella para reconocer portadas iguales en otro tamaño: 9×8, ocho comparaciones por renglón.
        static let coverPrint = CGSize(width: 9, height: 8)
        /// Lo que hay que bajar el aviso de «Deshacer» para quitarlo.
        static let undoDismiss: CGFloat = 32
        /// O un jalón rápido que lo llevaría hasta aquí.
        static let undoFling: CGFloat = 64
        /// Lo que hay que llevarlo a un lado (izquierda o derecha) para quitarlo, o un jalón que lo llevaría aquí.
        static let undoSwipe: CGFloat = 96
        static let undoSwipeFling: CGFloat = 200
        /// Hasta dónde se va de lado al quitarlo: fuera de la pantalla más ancha de un iPhone.
        static let undoFlyAway: CGFloat = 560
        /// Lo más ancho que se dibuja el aviso en un iPad o la Mac: una línea que se lee, no una franja.
        static let undoWidth: CGFloat = 520
        /// La ventana sin pantalla en la que leo los datos de un libro (`MetadataExtractor`): la de un
        /// iPhone chico, para que el lector web arme sus páginas.
        static let offscreenReader = CGSize(width: 320, height: 480)
        /// Lo lejos que se pone lo que no se enseña de un `ViewThatFits` hecho a mano: fuera de la ventana.
        static let offstage: CGFloat = 10_000
        /// A cuántos puntos por punto se dibuja la tarjeta para compartir: nítida en cualquier pantalla.
        static let shareScale: CGFloat = 3
        /// La portada que saco de la primera página de un PDF: del tamaño de una portada grande.
        static let pdfCover = CGSize(width: 800, height: 1200)
        /// Área mínima de toque (HIG y SB-4).
        static let tapTarget: CGFloat = 44
        /// HR1: el ícono de cada modo en la hoja de la lectura guiada, para que los textos se alineen.
        static let icon: CGFloat = 28
        /// Lo alto de una pestaña de hoja (Índice, Buscar, Marcas): más que `tapTarget`, para el pulgar.
        static let toolTab: CGFloat = 48
        /// Lo menos que mide la barra de avance del lector en su renglón: más corta no se puede arrastrar
        /// (con la letra más grande quedaba en 40 pt, ronda 7, A9).
        static let scrubberMin: CGFloat = 120
        /// La franja bajo el pliegue donde lo que abres arriba pone sus botones con el Duo a medio abrir
        /// (R2-D7-B): la barra de abajo de iOS con sus botones de vidrio y su aire.
        static let bridgeBar: CGFloat = 56
        /// Renglones de una etiqueta que con la letra más grande ya no cabe en uno (un mosaico,
        /// una fila de libro, el libro sobre la tarjeta del lector).
        static let labelLines = 2
        /// El título de un libro en una ventana baja (ficha, Mesa): a lo más tres renglones y luego
        /// «…» tras una palabra entera, para que su botón se vea sin desplazar. Sin tope, uno de doce
        /// palabras corría ocho renglones y sacaba «Empezar a leer» de la vista (ronda 5, A3). También con
        /// la letra más grande en cualquier ventana, donde un título largo empujaba el botón igual (ronda 6).
        static let titleLinesShort = 3
        /// La sinopsis en la ficha, cerrada: estos renglones y «Ver más». Entera, una de tres párrafos
        /// llenaba la página del Duo y escondía los datos (1 dic 2026).
        static let synopsisLines = 4
        /// Desde cuántas letras la sinopsis se cierra: una corta se lee entera, sin botón.
        static let synopsisFoldChars = 200
        /// Lo que el editor de texto del sistema deja antes de la primera letra (su `lineFragmentPadding`):
        /// se le devuelve para que lo escrito empiece en el margen, con la fecha de arriba (ronda 6, A28).
        static let editorInset: CGFloat = 5
        /// Lo que se desvanece arriba de un editor de texto: al escribir abajo, lo que sube se pierde en el
        /// papel y no queda a medio renglón, como puntitos bajo la raya (ronda 8, A1).
        static let editorFade: CGFloat = 12
        /// Lo que se desvanece bajo la franja de la hora en una pantalla sin barra (`ClockFade`, 1 dic 2026).
        static let clockFade: CGFloat = 24
        /// Lo más que ocupa de la ventana el nombre de una pantalla junto al «atrás» (`ScreenHeading`).
        static let barTitleShare: CGFloat = 0.5
        /// Hasta cuántas letras mide una cifra que se queda junto a su nombre con la letra más
        /// grande (`LinkRow`: «Por revisar 4 ›», nunca «4 ›» solo en su renglón).
        static let figureLetters = 3
        /// Lo que el área de toque de un ícono (44) sobresale de su dibujo: se compensa para
        /// que el botón no empuje lo de al lado.
        static let tapBleed: CGFloat = 12
        /// Alto de una fila de ajustes o de opciones: aire de libreta, cómoda de tocar.
        static let row: CGFloat = 52
        /// El trazo verde bajo el filtro elegido.
        static let tabMark = CGSize(width: 16, height: 2)
        /// Las hojitas de muestra de Apariencia (Sistema, Claro, Oscuro).
        static let pageSwatch: CGFloat = 78
        /// Ajustes (AJ-D): el alto del dibujo de cada tarjeta y lo que va en él.
        static let settingsArt: CGFloat = 150
        static let artPage = CGSize(width: 200, height: 124)
        static let artSummary: CGFloat = 118
        /// Lo que la tarjetita del resumen sale de la hoja del dibujo de Lectura, a la derecha: así no
        /// pisa «1 248 palabras» (ronda 4, A31).
        static let artSummaryShift: CGFloat = 48
        /// Lo que se recorre la hoja del dibujo de Lectura para que hoja y resumen queden centrados juntos.
        static let artPageCentering: CGFloat = -24
        static let artBook = CGSize(width: 52, height: 78)
        static let artArrow: CGFloat = 72
        static let artSynopsis: CGFloat = 84
        static let artNode: CGFloat = 46
        static let artHub: CGFloat = 58
        /// El archivero dibujado de Tu Gabinete dentro del círculo de Conexiones: cuerpo, jaladera y esquina.
        static let cabinetBody = CGSize(width: 24, height: 30)
        static let cabinetHandle = CGSize(width: 8, height: 2)
        static let cabinetCorner: CGFloat = 3
        static let cabinetStroke: CGFloat = 1.2
        /// El mismo archivero, chico, en el árbol de Tu Gabinete (a la altura de un ícono de renglón).
        static let cabinetBodySmall = CGSize(width: 13, height: 16)
        static let cabinetHandleSmall = CGSize(width: 5, height: 1.5)
        static let cabinetCornerSmall: CGFloat = 2
        static let cabinetStrokeSmall: CGFloat = 1
        /// La mitad de un círculo de servicio: el riel de Conexiones empieza y acaba en su centro.
        static let artNodeRadius: CGFloat = 23
        /// El ícono de cada carpeta en el árbol de Tu Gabinete y dónde cuelga su guía.
        static let artTreeIcon: CGFloat = 18
        static let artTreeGuide: CGFloat = 9
        /// Los renglones de la hojita de Lectura, a lo largo de la página.
        static let artLines: [CGFloat] = [1, 1, 0.86, 1, 0.62]
        /// Renglones de esa hojita: grueso y largo de cada uno (fracción del ancho).
        static let swatchLine: CGFloat = 3
        static let swatchLines: [CGFloat] = [1, 0.8, 0.55]
        /// Punto de estado (conectado o no) y de pendiente.
        static let statusDot: CGFloat = 6
        /// El lugar del punto o del dibujo antes del nombre de una fila (`LinkRow`): dos filas lado a lado
        /// empiezan su nombre a la misma distancia, con punto o con estante (ronda 12, A9).
        static let rowMark: CGFloat = 28
        /// Renglones que puede ocupar el conteo de una lista antes de cortarse.
        static let countLines = 2
        /// Filo del punto de estado hueco.
        static let statusDotLine: CGFloat = 1
        /// El lugar de la marca (✓, ✗, número) antes de un paso en «Estado de…»: los pasos empiezan a la misma distancia.
        static let statusMark: CGFloat = 18
        /// Alto de las barras del ecualizador (audio sonando).
        static let equalizerHeight: CGFloat = 12
        /// Alto de botones; ancho de botones redondos.
        static let control: CGFloat = 46
        /// El ancho del dibujo al inicio de un campo (`IconField`): los textos de los campos empiezan a la par.
        static let iconColumn: CGFloat = 24
        /// Lo más que iOS 26 le suma de más a una hoja que abre a su alto (vio 50 pt): lo que pasa de esto es la
        /// hoja aún animándose, no un sobrante (`fitsSheet`).
        static let sheetSurplusMax: CGFloat = 64
        /// Portadas por lugar: la de la Mesa (`coverHero`), la de la ficha (`coverDetail`) y la de una fila (`coverRow`).
        static let coverHero: CGFloat = 132
        /// La portada de la Mesa en una ventana baja (un iPhone acostado, el Duo cerrado acostado).
        static let coverHeroShort: CGFloat = 88
        static let coverDetail: CGFloat = 168
        static let coverRow: CGFloat = 40
        /// DS-A: el ancho de una portada en las repisas de arriba de la Biblioteca; y cuántos libros hay
        /// que tener para que salgan (con pocos, la cuadrícula ya se ve entera).
        static let shelfStripCover: CGFloat = 104
        static let shelfStripMinimumBooks = 8
        static let shelfStripMaximum = 12
        /// Donde empieza el texto de una fila con portada: portada más su espacio (`BookRow`).
        static let coverRowText: CGFloat = coverRow + Space.rowGap
        /// La raya del paso de capítulo en continuo, llena (CB-1).
        static let chapterLine: CGFloat = 120
        /// La portada chiquita de una mención y la del editor de datos.
        static let coverMini: CGFloat = 26
        /// La portada de la tarjeta de llegada (AL1) y el ancho del nombre de cada dato a su lado.
        static let coverArrival: CGFloat = 64
        static let factLabel: CGFloat = 64
        static let coverEditor: CGFloat = 84
        /// Sugerencias de internet bajo un campo de «Editar datos»: más se volvía otra lista.
        static let fieldSuggestions = 2
        /// Portadas de internet a elegir en «Editar datos».
        static let editorWebCovers = 3
        static let editorWebCover: CGFloat = 44
        /// Alto mínimo de un campo de texto largo (sinopsis).
        static let textEditor: CGFloat = 120
        /// Columnas de la cuadrícula de portadas.
        static let gridColumns = 3
        /// Con la letra más grande: dos columnas y el título bajo la portada en hasta tres renglones.
        fileprivate static let gridColumnsLarge = 2
        /// Lo más ancha que crece una portada de la cuadrícula (con la letra más grande,
        /// `coverCellWidestLarge`). En una pantalla ancha (el iPhone Duo abierto, un iPhone
        /// acostado) caben más columnas en vez de portadas enormes; en un iPhone de pie
        /// siguen siendo tres (o dos), porque ninguna llega a esta medida.
        static let coverCellWidest: CGFloat = 150
        fileprivate static let coverCellWidestLarge: CGFloat = 240

        /// Columnas de la cuadrícula de portadas para un ancho: al menos las de siempre
        /// (`gridColumns`, o `gridColumnsLarge` con la letra más grande) y las que hagan falta para
        /// que ninguna portada pase de `coverCellWidest` de ancho ni de `Window.coverHeightShare` del
        /// alto de la ventana (`height`, 0 si no se sabe), con `Space.l` entre ellas (`CoverColumns`).
        /// En la Mac, como siempre: las que quepan de `coverCellWidest`.
        static func gridColumns(fitting width: CGFloat, height: CGFloat = 0, large: Bool) -> Int {
            let fewest = large ? Size.gridColumnsLarge : Size.gridColumns
            let widest = large ? Size.coverCellWidestLarge : Size.coverCellWidest
            #if os(macOS)
            guard width > 0 else { return fewest }
            // En la Mac, la repisa de portadas más chicas: con 150 y pocos libros, una sola se veía de póster (10 dic 2026).
            let macWidest = large ? widest : Mac.coverCell
            return max(fewest, Int((width + Space.l) / (macWidest + Space.l)))
            #else
            return CoverColumns.count(width: width, height: height, fewest: fewest, widest: widest, gap: Space.l,
                                      heightShare: Window.coverHeightShare, aspect: coverAspect)
            #endif
        }
        /// Renglones del nombre bajo una portada: tres, para que un título de cuatro o cinco palabras
        /// («Don Quijote de la Mancha») no termine en «…» con el Duo cerrado (1 dic 2026); con la letra
        /// más grande, cuatro. Los mosaicos de una fila igual miden lo mismo: la cuadrícula toma el más alto.
        static let coverCaptionLines = 2
        static let coverCaptionLinesLarge = 3
        /// «Para hoy» (EX-B): la portada un poco más grande que las de las repisas, y su título hasta 3 renglones.
        static let todayCover: CGFloat = 120
        /// El alto de esa portada: «Otro» se queda a su pie aunque el título sea corto.
        static let todayCoverHeight: CGFloat = todayCover * 3 / 2
        static let todayTitleLines = 3
        /// Columnas de las letras en «Aa» (una sola con la letra más grande).
        static let fontColumns = 2
        /// La línea finísima que separa secciones; el grueso de la barra de avance y de la raya de una cita.
        static let hairline: CGFloat = 0.5
        /// El asa de una tarjeta dibujada por la app (como la de las hojas de iOS).
        static let grabber = CGSize(width: 36, height: 5)
        static let progress: CGFloat = 2
        static let quoteRule: CGFloat = 2
        /// Área de toque del botón de acento («+» de la Biblioteca).
        static let accentButton: CGFloat = 44
        /// Borde de la opción elegida (portada en la cuadrícula).
        static let selection: CGFloat = 2
        /// Cinta del marcador en el lector.
        static let ribbon = CGSize(width: 12, height: 64)
        /// Alto de la hoja «Aa» mientras se mide (luego mide lo que su contenido).
        static let appearanceSheet: CGFloat = 584
        /// Desde este ancho, «Aa» en un panel extiende su columna: las cuatro letras en un renglón (A-1).
        static let appearanceWide: CGFloat = 600
        static let appearanceStacked: CGFloat = 390
        /// La hoja chiquita que enseña cada estilo de pasar la hoja en «Aa».
        static let turnPreview = CGSize(width: 18, height: 24)
        /// TB2 · el ícono de las pestañas Página y Cómic.
        static let lookTabIcon = CGSize(width: 22, height: 28)
        /// Barra de etapas de una sesión.
        static let stageBar: CGFloat = 8
        /// La barra de etapas fina, en la tarjeta de la sesión del lector: del grueso de una línea, no de un bloque.
        static let stageBarThin: CGFloat = 4
        /// Muestra del pie en el panel del lector: un recorte de la parte de abajo de la página.
        static let footerPreview: CGFloat = 64
        /// El trazo verde con que acaba la línea del encabezado de la Mesa.
        static let deskMark = CGSize(width: 16, height: 4)
        /// Ancho del globo que sale al tocar el pie: dos muestras por renglón.
        static let footerPicker: CGFloat = 320
        /// Renglón fantasma de esa muestra.
        static let ghostLine: CGFloat = 3
        /// Perilla de la barra de avance del lector.
        static let scrubberKnob: CGFloat = 16
        /// Alto de la barra de avance: la perilla cómoda de arrastrar sin dejar un hueco.
        static let scrubberHeight: CGFloat = 32
        /// Lo que el área de toque de la barra sobresale de su alto (32 + 2 × 6 = 44).
        static let scrubberReach: CGFloat = 6
        /// La rayita de cada marcador sobre la barra de avance (BA1): fina y un poco más alta que el riel.
        static let scrubberTick = CGSize(width: 2, height: 10)
        /// Al buscar en notas: letras de contexto antes y después de lo encontrado.
        static let excerptReach = 60
        /// Lo que se mueve el dedo antes de saber si arrastra la barra (de lado) o sube el panel.
        static let dragSlop: CGFloat = 6
        /// Alto de una fila de la gráfica de etapas, y de su marca.
        fileprivate static let stageRow: CGFloat = 26
        /// La gráfica de etapas entera: una fila por etapa.
        static func stageChart(rows: Int) -> CGFloat { Size.stageRow * CGFloat(rows) }
        /// El lugar de la marca de color junto a cada etapa.
        static let stageMark: CGFloat = 16
        /// Muestra de color en la leyenda de etapas.
        static let legendSwatch: CGFloat = 8
        /// Separación entre las etapas de la barra.
        static let stageGap: CGFloat = 1
        /// Botón de reproducir del mini reproductor, con su anillo de avance.
        static let playRing: CGFloat = 38
        /// Barras del ecualizador (audio sonando): su grueso y el alto de cada una.
        static let equalizerBar: CGFloat = 2
        static let equalizerBars: [CGFloat] = [0.5, 1, 0.7]
        /// Dónde empieza un anillo de avance: arriba, como las manecillas.
        static let ringStart = Angle.degrees(-90)
        /// Lo mínimo que enseña el anillo de una bajada recién pedida, para que se vea que empezó.
        /// El estante del dibujo de la biblioteca vacía.
        static let shelfArt: CGFloat = 128
        /// CL1: portadas grises mientras baja la biblioteca, y lo que ocupa el tramo que recorre la línea.
        static let sweepShare: CGFloat = 0.3
        static let sweepTravel: CGFloat = 0.7
        static let ringMinimum: Double = 0.03
        /// Hasta dónde avanza solo el anillo de bajada mientras iCloud no avisa.
        static let downloadCreepTo: Double = 0.9
        /// El anillo de bajada sobre una portada.
        static let coverRing: CGFloat = 16
        /// El anillo de «Siguiente capítulo» que se llena al jalar en continuo.
        static let pullRing: CGFloat = 22
        /// Alto de las barras de la semana y del año en el diario.
        static let weekChart: CGFloat = 112
        static let yearChart: CGFloat = 80
        /// Cuántas horas marca el eje de una sesión: más se encimaban en el iPhone.
        static let chartTimeMarks = 3
        /// Ancho de una barra de la semana.
        static let weekBar: CGFloat = 18
        /// Día del calendario del mes.
        static let dayCell: CGFloat = 34
        /// Tarjeta para compartir una sesión.
        static let shareCard = CGSize(width: 300, height: 375)
        /// Ventana mínima del lector en el Mac.
        static let macReader = CGSize(width: 720, height: 820)
        /// Lo más ancho que corre un renglón del libro (unas 66 letras): en una ventana ancha
        /// el texto se queda en esta medida, centrado, y no se estira de orilla a orilla (MX-B).
        static let readingMeasure: CGFloat = 640
        /// Lo más ancha que es una tarjeta de vidrio del lector: la columna del libro con el aire
        /// de adentro de la tarjeta. En la Mac la tarjeta ya no cruza toda la ventana (auditoría).
        static let readingPanel: CGFloat = readingMeasure + 2 * Reader.panelInset
        /// Un renglón cómodo de pantalla (ficha, nota, Cuaderno, Diario, Ajustes…) se mide en letras,
        /// no en puntos: unas 68 letras del texto normal (7,4 pt cada una en promedio con el tamaño de
        /// siempre); crece con el tamaño de texto de iOS (`ReadingColumn`). En el Duo abierto de pie el
        /// renglón ya no corre 100 letras; ningún iPhone de pie llega a esta medida.
        static let readingLine: CGFloat = 504
        /// Lo más ancha que es una pantalla de texto en el iPhone (`ReadingColumn`): el renglón cómodo
        /// con el margen de pantalla a cada lado, centrado; crece con la letra. Solo la alcanzan el Duo
        /// abierto y un iPhone acostado.
        static let screenMeasure: CGFloat = readingLine + 2 * Space.gutter
        /// Lo más ancho que es un aviso en la página de un pliego (`pageAlert`): como el del sistema.
        static let pageCard: CGFloat = 320
        /// Lo que mide algo que está pero no se ve (el título del centro de una hoja que lo pone abajo).
        static let collapsed: CGFloat = 0
        /// Renglones de un resumen bajo un título (la vista previa de una nota, el detalle de un libro
        /// encontrado).
        static let summaryLines = 2
        /// Renglones de la sinopsis en la tarjeta de un libro de internet antes de «Leer más».
        static let offerSummaryLines = 6
        /// Letras a partir de las cuales esa sinopsis se corta (más corta, se lee entera).
        static let offerSummaryShort = 320
        /// Renglones del pasaje de un resultado de buscar en el libro.
        static let resultLines = 3
        /// Renglones de la cita en la tarjeta para compartir.
        static let shareQuoteLines = 4
        /// Proporción de toda portada: ancho entre alto (2 : 3).
        static let coverAspect: CGFloat = 2.0 / 3.0
        /// Niveles de sangría del índice del libro; más hondo ya no se mete.
        fileprivate static let indentLevels = 3
    }

    // MARK: Portada tipográfica (proporciones del ancho de la portada)

    /// La portada dibujada para libros sin imagen se escala con su ancho: cada
    /// medida es una fracción de ese ancho, así se ve igual en la fila y en la ficha.
    enum CoverArt {
        /// Hasta dónde sube la cola de golondrina de la cinta de lectura (`Ribbon`), por su ancho.
        static let ribbonNotch: CGFloat = 0.9
        /// Margen, aire entre título y autor, letra del título y del autor, y lo más que se achica el título: fracciones del ancho.
        static let inset: CGFloat = 0.09
        /// El filete que cierra abajo una portada sin autor, por su ancho.
        static let closingRule: CGFloat = 0.18
        /// Más angosta que esto (miniaturas de listas), la portada sin autor no lleva filete: se veía como un guion suelto.
        static let closingRuleMinWidth: CGFloat = 90
        /// La nube de una portada que todavía baja de iCloud: tenue, para no competir con el título,
        /// y solo en portadas de este ancho o más (como el filete).
        static let cloudMark: Double = 0.7
        static let cloudMarkMinWidth: CGFloat = closingRuleMinWidth
        static let gap: CGFloat = 0.05
        static let title: CGFloat = 0.14
        static let author: CGFloat = 0.07
        static let authorTop: CGFloat = 0.06
        static let authorTracking: CGFloat = 0.6
        static let titleMinScale: CGFloat = 0.7
        /// Renglones del título dibujado en la portada.
        static let titleLines = 4
        /// Los pasos de la letra del título dibujado cuando su palabra más ancha no cabe (`WholeWordsText`).
        static let titleScales: [CGFloat] = [1, 0.9, 0.8, 0.7]
        /// Lomo: sombra del borde izquierdo, nunca menor que `spineMin` puntos.
        static let spine: CGFloat = 0.05
        static let spineMin: CGFloat = 3
        static let spineShade = 0.28
        /// Las portadas de atrás de una pila de serie, cada una un poco más en sombra.
        static let stackNear = -0.05
        static let stackFar = -0.1
        /// Cinta de «estás leyendo»: ancho, de dónde cuelga y cuánto sobresale.
        static let ribbon: CGFloat = 0.065
        static let ribbonMin: CGFloat = 5
        static let ribbonX: CGFloat = 0.88
        static let ribbonRise: CGFloat = 3
        static let ribbonOverhang: CGFloat = 22
        static let ribbonClear: CGFloat = 0.1
        static let ribbonShade = 0.2
        /// Esquinas: lomo casi recto, canto un poco redondeado.
        static let edgeLine = 0.12
        static let line: CGFloat = 1.2
        static let thinLine: CGFloat = 1
        /// Sombra de la portada como objeto sobre el papel.
        static let shadow = 0.28
        /// La misma en modo oscuro: sobre el papel casi negro una sombra de 0,28 no se ve, y la portada
        /// quedaba pegada al fondo (P3, 7 dic 2026). Más fuerte para que se despegue igual.
        static let shadowDark = 0.6
        static let shadowRadius: CGFloat = 7
        static let shadowY: CGFloat = 6
        /// Portada nítida (Mesa, ME-1): un filo de media línea que la recorta del papel y una
        /// sombra larga y tenue que apenas la despega, sin efecto de objeto.
        static let crispEdge = 0.14
        static let crispShadow = 0.16
        /// La sombra nítida en modo oscuro (ver `shadowDark`).
        static let crispShadowDark = 0.45
        static let crispShadowRadius: CGFloat = 16
        static let crispShadowY: CGFloat = 14
        /// Los dibujos geométricos de las portadas generadas (molino, círculos, anillos), por el ancho.
        static let windmill = CGSize(width: 0.55, height: 0.6)
        static let circles = CGSize(width: 0.6, height: 0.3)
        static let circlesOverlap: CGFloat = 0.12
        static let rings: CGFloat = 0.5
        static let ringGap: CGFloat = 0.1
        static let ringDot: CGFloat = 0.07
        /// Una portada que no es 2∶3 (cuadrada, apaisada) cabe entera en el marco, sin estirarse
        /// ni recortarse, sobre ella misma desenfocada (UX-2e). Hasta `fitTolerance` de diferencia
        /// llena el marco, como siempre; el desenfoque es esta fracción del ancho.
        static let fitTolerance: CGFloat = 0.08
        static let fitBlur: CGFloat = 0.12
    }

    // MARK: Lector

    enum Reader {
        /// PD1: lo que se ve del verde bajo un subrayado en un PDF.
        static let pdfHighlight: CGFloat = 0.3
        /// VP1 · «Noche» en un PDF: invierte la hoja y regresa los colores a su tono.
        /// Noche en un PDF: la hoja con la luz baja (tinta y fotos con sus colores, sin negativo).
        static let pdfNightDim = Color(light: 0x7A7670, dark: 0x7A7670)
        /// VP1 · Los fondos de un PDF: la hoja en blanco y la noche (la hoja invertida).
        /// Cuánto se puede acercar un PDF, contando desde la hoja completa.
        static let pdfMaxZoom: CGFloat = 5
        /// «Siguiente capítulo» ya se lee entero a media jalada.
        static let pullFadeIn: Double = 2
        /// Diferencia de zoom que no cuenta como cambio (redondeos de PDFKit).
        static let pdfZoomSlack: CGFloat = 0.001
        /// El aire entre las rayitas del dibujo del interlineado (Junto, Normal, Amplio): crece como el renglón.
        static let lineGlyphTight: CGFloat = 2
        static let lineGlyphNormal: CGFloat = 4
        static let lineGlyphWide: CGFloat = 7
        static let pdfWhite = Color(light: 0xFFFFFF, dark: 0xFFFFFF)
        static let pdfNight = Color(light: 0x000000, dark: 0x000000)
        /// Las letras de la página que guarda un marcador de PDF.
        static let pdfBookmarkExcerpt = 120
        /// La prueba de velocidad: cuántas páginas pasa y cada cuánto.
        static let benchTurns = 20
        static let benchStep: Duration = .milliseconds(900)
        static let benchWait: Duration = .seconds(90)
        /// Una sesión larga: desde 20 minutos seguidos. La Mesa la nombra («tu sesión más larga de la
        /// semana») y un día con menos en el Diario es de hojear (ronda 7, C14).
        static let longSession: TimeInterval = 20 * 60
        /// Toques en la página: izquierda (atrás) y derecha (adelante) son
        /// franjas iguales; el centro muestra los controles.
        static let edgeZone = 0.28
        /// Desde dónde un toque pasa a la página siguiente: la franja de la derecha, igual a la de la izquierda.
        static let nextZone = 1 - edgeZone
        /// Cuántas veces sigo al libro que cambió de carpeta mientras bajaba de iCloud, antes de abrirlo.
        static let followAttempts = 3
        /// Lo que espera a la primera página de un libro ya bajado antes de decir que no abre y
        /// ofrecer «Intentar de nuevo» (P1: 30 s parecían trabados).
        static let openWait: Duration = .seconds(15)
        /// Lo que espera al lector web en algo que siempre contesta rápido (pasar la hoja, quitar la
        /// foto de encima): si su proceso murió, sigue sin él en vez de trabarse (P1).
        static let webAnswerWait: Duration = .seconds(3)
        /// La hendidura arma un capítulo entero: espera más, pero no para siempre.
        static let slitWait: Duration = .seconds(10)
        /// La hoja de prueba con que se calienta la vuelta de página al abrir el libro (un recorte chico
        /// y la vuelta a la mitad), para que la primera vuelta no tropiece.
        static let curlWarmup = CGSize(width: 32, height: 48)
        static let curlWarmupTime: CGFloat = 0.5
        /// Margen de los controles de vidrio, igual arriba y abajo, izquierda y derecha.
        static let selectionCell: CGFloat = 78
        static let selectionWideWidth: CGFloat = 450
        static let selectionRow: CGFloat = 56
        static let chromeInset: CGFloat = 16
        /// Los botones de arriba suben esto hacia la isla, sin tocarla.
        static let chromeLift: CGFloat = 8
        static let clockLift: CGFloat = pageMarginTop - chromeEdge
        static let clockRowMinimum: CGFloat = chromeEdge + chromeLift + clockLift
        static let clockGap: CGFloat = 12
        /// Donde no hay isla ni hora arriba (el iPhone Duo cerrado lleva la hora al costado),
        /// los botones de arriba no suben: quedan a esto de la orilla de la pantalla, sin
        /// salirse (`ReaderView.chromeTop`). El mismo aire que a los lados: con 4 pt casi tocaban la orilla
        /// con el Duo abierto, donde el lector esconde la hora (1 dic 2026).
        static let chromeEdge: CGFloat = 16
        /// Pasar la hoja: la fuerza del resorte (`TurnMotion`) que la lleva hasta el
        /// final o de regreso; con 15, una vuelta desde quieta tarda unos 0,55 s y,
        /// al soltar, sigue con la velocidad del dedo (nunca más de `turnSpeedLimit`
        /// anchos por segundo). Se da por terminada a `turnRest` del final.
        static let turnSpring = 15.0
        static let turnSpeedLimit: CGFloat = 4
        static let turnRest: CGFloat = 0.004
        /// Si un cuadro llega tarde, el resorte avanza a lo más esto: la hoja sigue
        /// desde donde iba, sin brincar al final.
        static let turnFrameCap: TimeInterval = 0.034
        /// Deslizar: un resorte con más fuerza que la hoja; sin ella, los últimos
        /// milímetros llegaban casi quietos. Igual en las dos direcciones.
        static let slideSpring = 19.0
        /// Con el dedo, la vuelta completa es lo que hay del toque a la orilla contraria,
        /// pero nunca menos de esta fracción del ancho (si tocas cerca del lomo).
        static let turnReach: CGFloat = 0.5
        /// Buscar en el libro: empieza sola cuando dejas de escribir esto, desde estas letras.
        static let searchPause: TimeInterval = 0.5
        static let searchMinLetters = 3
        /// BU-A: la tarjeta de buscar sube a media pantalla, con el libro arriba a la vista.
        static let searchCardShare: CGFloat = 0.5
        /// BU-A: con el teclado arriba, la tarjeta baja a esta parte de la ventana y el libro sigue a la vista.
        static let searchCardTypingShare: CGFloat = 0.3
        /// BU-A: la raya verde junto al resultado que estás viendo.
        static let searchCurrentBar: CGFloat = 3
        /// Cuántas búsquedas recientes se guardan por libro.
        static let recentSearches = 5
        /// Pestaña Buscar: libros abiertos hace poco, subrayados antes de «Ver los N»,
        /// y la pausa tras la que lo que escribiste queda entre las recientes.
        static let recentBooks = 3
        /// Atajos de autores en Buscar antes de escribir (BS-B).
        static let authorShortcuts = 3
        static let foundHighlights = 3
        /// Libros que Buscar enseña antes de «Ver los N libros».
        static let foundBooks = 30
        static let searchRemember: TimeInterval = 1.2
        /// Se busca cuando dejas de teclear un instante, no con cada letra.
        static let searchSettle: TimeInterval = 0.15
        /// Internet busca solo cuando dejas de escribir un rato (cada búsqueda pregunta a varias fuentes)…
        static let onlineSettle: TimeInterval = 0.8
        /// …y con al menos tres letras: con menos, las fuentes contestan cualquier cosa.
        static let onlineMinLetters = 3
        /// El texto del libro a esta distancia de las orillas, en páginas y en continuo y
        /// en todo iPhone.
        static let textMargin: CGFloat = 24
        /// El renglón del libro, en letras de la letra que elegiste (unas 68: 32 veces su alto), en
        /// el iPhone y el Duo; con más ancho, aire a los lados o dos páginas, nunca renglones de 100.
        static let lineEms = 32.0
        /// Lo más angosta que queda una columna del libro (unas 35 letras): si dos páginas no caben
        /// así (la letra más grande), el libro va en una sola página.
        static let minLineEms = 16.0
        /// Desde qué ancho se justifica el texto del libro, en veces el alto de su letra (unas 42
        /// letras): más angosto, justificado abría ríos blancos (el Duo cerrado de pie, ronda 3, A16).
        static let justifyMinEms = 20.0
        /// Los tamaños de la letra del libro en «Aa»: de 0,8 a 1,6 de la de siempre, en nueve niveles
        /// de `fontScaleStep` (estaban sueltos en «Aa», ronda 3, C24).
        static let fontScales = 0.8...1.6
        static let fontScaleStep = 0.1
        /// La letra del libro antes de tu tamaño: la de la página web (16 px), que «Aa» escala.
        static let pageEm: CGFloat = 16
        /// Lo de adentro de la tarjeta de abajo, a esto del vidrio, por los cuatro lados (paso 16 del
        /// sistema base). Antes era 8 para empezar en la línea del texto del libro y la tarjeta se veía
        /// apretada: el título, la barra y los botones casi tocaban el vidrio (3 dic 2026).
        static let panelInset: CGFloat = Space.l
        /// La posición se da por asentada cuando el libro lleva esto quieto (para guardarla). Es a propósito
        /// más corta que `Motion.macTableSettle`: guardar dónde vas no debe perderse si cierras rápido; la
        /// tabla de la Mac puede esperar más. Son dos esperas distintas, no la misma medida.
        static let saveSettle: Duration = .milliseconds(1500)
        /// La barra de avance con VoiceOver: cuánto mueve cada deslizar (1 %).
        static let scrubStep = 0.01
        /// El texto normal de iOS con el tamaño de siempre: lo que crezca sobre esto
        /// (Ajustes › Pantalla › Tamaño del texto) crece también la letra del libro.
        static let textBase: CGFloat = 17
        /// En una página baja (a medio abrir, acostado) la letra del libro crece con la de iOS hasta esto:
        /// con la más grande (unas 3 veces) arriba del pliegue cabía solo «Capítulo primero» (ronda 6, B3).
        static let shortTextScale = 1.6
        /// La tarjeta de un subrayado muestra hasta estas líneas de la cita.
        static let highlightLines = 4
        /// El resumen de Wikipedia en la tarjeta «Consultar».
        static let lookupLines = 5
        /// Fundido: el mismo resorte que la hoja (con menos fuerza duraría más el
        /// momento sin texto a mitad del relevo). Es un relevo: el texto de antes
        /// se va en la primera `fadeSpan` de la vuelta y el nuevo llega en la última,
        /// cada uno corrido `fadeDrift` puntos hacia donde vas.
        static let fadeSpring = 15.0
        static let fadeSpan = 0.6
        /// Al cambiar entre páginas y continuo, relevo: la página de antes se va en
        /// `flowOut` y, ya acomodada, la nueva llega en `flowIn` subiendo `flowRise` puntos.
        static let flowOut: TimeInterval = 0.24
        static let flowIn: TimeInterval = 0.45
        static let flowRise: CGFloat = 6
        /// La nueva empieza a llegar a este tiempo, cuando la de antes ya casi se fue.
        static let flowHandoff: TimeInterval = 0.16
        /// Lo más que se espera a que el lector acomode el libro al cambiar de forma
        /// (si avisa antes, no se espera de más).
        static let flowSettle: TimeInterval = 0.7
        static let fadeDrift: CGFloat = 8
        /// La hoja de muestra en «Aa»: pausa entre vueltas (s) y sus renglones. La
        /// primera vuelta se adelanta `previewLead` (sale a 0,15 s de elegirla).
        static let previewPause: TimeInterval = 1
        /// TB2 · una vuelta de los dibujos de «Cómo se lee».
        static let lookLoop: TimeInterval = 2.4
        static let previewLead: TimeInterval = 0.85
        /// La muestra se mueve con la curva de la real pero más despacio (`previewPace`
        /// de su fuerza): en un mosaico chico, a la velocidad real no se alcanza a ver.
        /// `previewTurn` es el tiempo que le toca a cada vuelta.
        static let previewPace = 0.6
        static let previewTurn: TimeInterval = 1.2
        static let previewLines = 5
        static let previewLastLine = 4
        /// La sombra de la hoja de muestra (la doblada y la que se desliza).
        static let previewShadow = 0.35
        /// Con el dedo: pasa si soltaste después de esta fracción del ancho…
        static let turnCommit = 0.3
        /// …o si la aventaste más rápido que esto (puntos por segundo).
        static let turnFling: CGFloat = 450
        /// Hoja mate: el radio del doblez (fracción del ancho), la inclinación de
        /// la esquina (radianes), la fuerza de la sombra y lo que se transparenta
        /// del texto en el revés.
        static let curlRadius: CGFloat = 0.16
        static let curlTilt = 0.1
        static let curlShadow: Float = 0.42
        static let curlShowThrough: CGFloat = 0.22
        /// Cuánto crece la máscara de la hoja doblada (píxeles): tapa el filo brillante.
        static let curlMaskGrow = 1.5
        /// Lo que se abre la tinta del revés (píxeles de la foto, a 2×).
        static let curlShowThroughBlur = 0.9
        /// Resolución del dibujo de la hoja mientras se dobla (2×: fluido y nítido).
        static let curlScale: CGFloat = 2
        /// Deslizar: la sombra de la hoja que se mueve.
        static let slideShadow: Float = 0.18
        static let slideShadowRadius: CGFloat = 14
        /// La página de abajo empieza con esta sombra y se aclara mientras la de
        /// arriba se va (la hoja es opaca: nunca se leen dos textos a la vez).
        static let slideDim = 0.08
        /// El revés de la hoja que se dobla: el mismo papel con esta fracción de su
        /// luz (más oscuro, como papel a contraluz; UIKit le suma su propio brillo).
        static let pageBack: CGFloat = 0.93
        /// La vibración al pasar a la página siguiente: muy ligera (0 a 1).
        static let turnHaptic: CGFloat = 0.45
        /// Aire arriba del texto en páginas, bajo la orilla segura: el primer renglón queda
        /// debajo de los botones de arriba (cerrar y marcador, que bajan `tapTarget` −
        /// `chromeLift` de la orilla), nunca tapado por ellos (UX-1a; antes 16). Sin isla (el Duo abierto)
        /// bajan `tapTarget` + `chromeEdge`: con 48 el primer renglón quedaba a su altura; 64, el paso de la escala (1 dic 2026).
        static let pageMarginTop: CGFloat = 64
        /// Abajo más aire: el pie y el contador van ahí, sobre la orilla del iPhone.
        static let pageMarginBottom: CGFloat = 64
        /// En continuo, el papel es sólido hasta la orilla del folio y después se
        /// desvanece hacia el texto en este alto, con una
        /// curva de `folioFadeSteps` tramos (se aclara pronto: la letra se sigue viendo).
        static let folioFade: CGFloat = 56
        static let folioFadeSteps = 6
        /// En continuo, cuánto más abajo empieza el desvanecido del pie: el papel sólido
        /// llega justo arriba del pie y deja más texto a la vista (25 nov 2026). Con 24 el sólido
        /// empezaba debajo del primer renglón del pie y el texto corría detrás de «2 min para
        /// terminar el capítulo» (ronda 5, A13): el pie va centrado en `pageMarginBottom` (64), así que
        /// el sólido tiene que empezar antes de su mitad menos el alto del pie.
        static let folioFadeDrop: CGFloat = 8
        /// En continuo el texto corre hasta la orilla de la pantalla y se desvanece
        /// desde ahí hasta esto por debajo de la orilla segura (la isla).
        static let topFade: CGFloat = 24
        /// En continuo, el marcador cae estos renglones debajo del desvanecido de
        /// arriba: así el hilo y la cinta se ven enteros, no medio borrados (26 nov 2026).
        static let bookmarkLinesBelowFade = 2
        /// En continuo, el largo de la rayita bajo el pie que se llena con el capítulo.
        static let chapterLine: CGFloat = 64
        /// Lectura guiada (LG-B): en continuo, a qué altura de la pantalla se queda
        /// la guía; y qué tanto se apaga lo que no es el renglón.
        static let guideAnchor = 0.38
        static let guideShade = 0.72
        /// Lectura guiada (LG-A, 9 dic 2026): lo demás apenas se aclara, y una raya verde fina bajo
        /// el renglón que se desliza al siguiente.
        static let guideSoften = 0.28
        static let guideLine: CGFloat = 1.5
        static let guideLineGap: CGFloat = 2
        /// MK-A: «Mover / Quitar» a la izquierda de la cinta de continuo, sin taparla (su toque y el aire).
        static let markMenuTrailing: CGFloat = 60
        /// Cómics cuadro por cuadro (CU-1): el fondo alrededor de la página y la penumbra sobre lo que
        /// no es el cuadro (A1, al `guideShade`, como la guía del renglón); qué tanto del ancho o del
        /// alto ocupa el cuadro; lo que hay que deslizar o pellizcar para pasar de cuadro o salir a la
        /// página completa (S1); y a cuántas veces la pantalla se dibuja la página para que el cuadro
        /// grande no se vea borroso.
        static let comicNight = Color.black
        /// El fondo de la página completa de un cómic: el color de su papel, medido en la orilla de la página.
        static func comicPaper(red: Double, green: Double, blue: Double) -> Color { Color(red: red, green: green, blue: blue) }
        /// La tarjeta «Aa» del cómic: papel de noche sobre el escenario negro.
        static let comicSheet = Color(light: 0x1C1C1E, dark: 0x1C1C1E)
        static let comicFit = 0.94
        static let comicSwipe: CGFloat = 32
        static let comicPinchOut = 0.85
        static let comicPinchIn = 1.15
        /// Abajo de este zoom el cuadro regresa rebotando a su tamaño (nadie quiere 1,1×).
        static let comicZoomSnap: CGFloat = 1.15
        /// Qué tan fina se dibuja la página contra el ancho de la pantalla: un cuadro se ve 2 a 3 veces más grande que la
        /// página, y con 3 se veía borroso al acercarse (La Liga, 11 dic 2026). `comicLongestSide` sigue de tope.
        static let comicSharpness: CGFloat = 6
        /// El lado más largo de una página dibujada, en píxeles: más grande se acababa la memoria al
        /// pasar de cuadro a página completa con el Duo abierto (4 dic 2026).
        static let comicLongestSide: CGFloat = 3000
        /// Cuántas miniaturas se guardan a la vez; las más lejanas se sueltan.
        static let comicThumbsKept = 60
        /// «Seguido»: lo fino que se dibuja cada página al deslizar (menos que un cuadro, se ve entera).
        static let comicScrollSharpness: CGFloat = 2
        /// CM1: las miniaturas de la tira de abajo y de «Todas las páginas» (EX1).
        static let comicGridThumb: CGFloat = 96
        static let comicGridPage = CGSize(width: 96, height: 139)
        /// La miniatura que sale sobre el dedo al arrastrar la barra de abajo.
        static let scrubThumb = CGSize(width: 72, height: 104)
        /// Cuánto sube el centro de esa miniatura sobre la barra: la mitad de su alto con su número, y aire.
        static let scrubThumbLift: CGFloat = 84
        /// Lo fino que se dibuja una miniatura (el ancho de la grande, por la nitidez de la pantalla).
        static let comicThumbDrawn: CGFloat = 288
        /// Lo oscuro que queda detrás de la guía de la primera vez.
        static let coachEdgeInset = Space.l + Space.s / 2
        static let coachCenterShare = (nextZone - edgeZone) / 2
        static let comicCoachShade = 0.85
        /// CC-1: desde qué tan ancho (ancho entre alto) un cuadro se ve chico con el teléfono parado y se sugiere girar,
        /// y cuántas veces se sugiere antes de callarse.
        static let comicTurnAspect = 1.8
        static let comicTurnHintTimes = 5
        /// Lo más que se achica un título largo antes de cortarse (85 %).
        static let titleShrink: CGFloat = 0.85
        /// La hendidura: el aire arriba y abajo del pedazo que se lee, y cuántos
        /// pedazos se asoman antes y después mientras corre (CX1: uno de cada lado).
        static let slitPadding: CGFloat = 16
        /// Alto de lo que se lee en la hendidura: un renglón de `.bookTitle` con aire, por frase o por palabra.
        static let slitHeight: CGFloat = 64
        static let slitContext = 1
        /// Lo que mide la ranura entera, filos incluidos: fijo para que la palabra nunca se mueva.
        static let slitBand: CGFloat = slitHeight + 2 * slitPadding + 2 * Size.hairline
        /// Desde dónde empieza la ranura en un alto dado, para que su centro quede a 38 % (PU1: a 40 % dejaba un
        /// tercio vacío arriba; a 32 % se leía muy arriba en el iPhone, 8 dic 2026).
        static func slitTop(in height: CGFloat, share: CGFloat = slitShare) -> CGFloat { max(Size.collapsed, height * share - slitBand / 2) }
        /// Dónde va la ranura en su escenario: a 38 % del alto.
        static let slitShare: CGFloat = 0.38
        /// En el Duo abierto y de pie el escenario es solo la mitad de arriba: a 38 % la palabra quedaba
        /// pegada arriba; a 62 % baja hacia el centro de la pantalla, sin llegar al doblez (8 dic 2026).
        static let slitShareAboveFold: CGFloat = 0.62
        /// Palabras a cada lado de la elegida en la ranura en pausa (RP2).
        static let slitPausedReach = 4
        /// Por palabra, dónde cae la letra de enfoque: un poco antes del centro, para que la palabra se vea
        /// centrada (la letra cae en su primer tercio; con 50 % la palabra se cargaba a la derecha, LR-C).
        static let slitFocusAnchor: CGFloat = 0.46
        static func slitFocusLead(in width: CGFloat, letter: CGFloat) -> CGFloat { max(0, width * slitFocusAnchor - letter / 2) }
        /// Cuánto se corren las muescas desde el centro de la ranura para quedar sobre la letra de enfoque.
        static func slitFocusShift(in width: CGFloat) -> CGFloat { width * (slitFocusAnchor - 0.5) }
        /// En pausa, lo que mide cada lado de la palabra elegida para que ella quede al centro (LR-C).
        static func slitPausedSide(in width: CGFloat, word: CGFloat) -> CGFloat { max(0, (width - word) / 2 - Space.xs) }
        /// Lo más que se achica una frase o una palabra larga antes de cortarse (OR1; con letra grande, 70 %).
        static let slitPhraseShrink: CGFloat = 0.8
        static let slitLongShrink: CGFloat = 0.7
        /// La columna de palabras en pausa (TX1): el alto de un renglón y el aire entre dos oraciones.
        static let slitColumnRow: CGFloat = 44
        static let slitSentenceGap: CGFloat = 12
        /// Por palabra, dos muescas en los filos marcan dónde cae la letra de enfoque (8 dic 2026).
        static let slitNotch = CGSize(width: 2, height: 8)
        /// La columna se desvanece en el 15 % de arriba y de abajo: nunca se corta en seco.
        static let slitColumnMask: [(at: CGFloat, opacity: Double)] = [(0, 0), (0.15, 1), (0.85, 1), (1, 0)]
        /// El filo verde pleno de la banda elegida (VC1).
        static let slitMarkEdge: CGFloat = 1
        /// Las palabras de la columna se achican hasta esto en sus orillas.
        static let slitColumnEdgeScale: CGFloat = 0.75
        /// Alrededor de − y +: tocar aquí cerca no pausa la lectura.
        static let slitTapMargin: CGFloat = 8
        /// Empezar y pausar la lectura rápida: un círculo de filo fino, grande y quieto en el mismo lugar,
        /// entre la ✕ y la ranura (Fer, 13 dic 2026: «más elegante, más grande, más centrado, más sutil»).
        static let slitMark: CGFloat = 76
        /// Lo que hay que deslizar el dedo para regresar o adelantar un pedazo.
        static let slitSwipe: CGFloat = 24
        /// Lo que hay que sostener el dedo antes de deslizar para brincar una oración entera (SA1).
        static let slitHold: TimeInterval = 0.4
        /// Lo que se ve marcada en la página la oración donde empieza, antes de taparla (AR2).
        static let slitMarkHold: Duration = .milliseconds(700)
        /// El lomo del libro: sombra en la orilla izquierda de la hoja, su ancho y
        /// qué tan oscura empieza en papel claro y en papel oscuro.
        static let spineWidth: CGFloat = 26
        static let spineShadeLight: CGFloat = 0.07
        static let spineShadeDark: CGFloat = 0.3
    }

    // MARK: Cuántos se enseñan

    /// Cuántas cosas cabe enseñar de una lista antes de «Ver todo» o de cortar con «…».
    enum Lists {
        /// La pila de la Mesa: lo fijado y lo último que abriste, sin el libro que lees.
        static let desk = 4
        /// Libros editados de una vez que se ponen al día uno por uno en el estante (AU-2); con más,
        /// se rehace entero (cuesta lo mismo).
        static let incrementalShelf = 64
        /// Nombres en un aviso o un informe («Sin archivo: a, b, c…»).
        static let preview = 5
        /// Portadas apiladas en la tarjeta de llegada cuando añades varios (AL1).
        static let arrivalStack = 3
        /// Cambios que se ven, antes → después, en cada libro de «Lo que completé solo».
        static let filledChanges = 3
        /// Las sesiones más recientes en la ficha de un libro.
        static let detailSessions = 5
        /// Las sesiones más largas del periodo en el Diario.
        static let longestSessions = 2
        /// Libros para enlazar a una nota: sin buscar, los primeros de la biblioteca; al buscar, los que se proponen.
        static let linkShelf = 20
        static let linkSuggestions = 4
        /// Libros encontrados de los que se piden portadas, y portadas para elegir.
        static let coverSources = 3
        static let coverOptions = 12
        /// Cuántas se bajan como mucho para llegar a `coverOptions` distintas (auditoría 9, B2).
        static let coverDownloads = 24
        /// La sinopsis recortada en lo que se completó solo.
        static let summaryLetters = 140
        /// Subrayados y notas de un libro en la ficha de la Mac, antes de «Leer» para ver el resto.
        static let inspectorItems = 3
        /// Tus subrayados del capítulo en la página de margen del libro (Duo abierto, en continuo).
        static let marginNotes = 3
        /// Filtros que van en fila con la letra más grande; con más, el elegido y su menú (`FilterBar`).
        static let filtersInline = 3
    }

    // MARK: Énfasis

    enum Emphasis {
        /// La escala de opacidades: un nombre por valor (`testEveryTokenIsUsed`). Lo que pinta cada paso
        /// se dice aquí; la pantalla elige el paso, no inventa uno.
        /// Oculto del todo (lo que entra o sale fundiéndose).
        static let gone: Double = 0
        /// Un velo de la tinta del libro: la ranura de la hendidura como tarjeta (HP2) y su banda elegida.
        static let veil = 0.06
        /// Fondo de un botón redondo dentro del vidrio (buscar y letra en la tarjeta del lector).
        static let tint = 0.1
        /// Casi invisible: renglones insinuados, filo de la muestra del pie y la página de al lado
        /// mientras un panel ocupa la otra (`SidePanel`).
        static let ghost = 0.12
        /// Filo finísimo de la acción principal: la despega del papel oscuro.
        static let edge = 0.16
        /// Apenas: la etapa de hojeo y la pista de «toca aquí para parar» de la hendidura.
        static let whisper = 0.22
        /// Tenue pero visible sobre el vidrio: el riel de la barra de avance y lo de antes y después en la
        /// hendidura corriendo (CX1).
        static let faint = 0.25
        /// A media voz: la etapa de lectura ligera y los controles de la hendidura corriendo.
        static let half = 0.45
        /// El pie de una muestra que aún no tiene dato: más apagado que el folio.
        static let muted = 0.55
        /// Las palabras no elegidas de la columna en pausa, también en sus orillas (TX1).
        static let soft = 0.6
        /// Lo que se asoma alrededor de lo que lees: callado, pero se lee (con 0,3 no pasaba el contraste
        /// mínimo de los grises sobre el papel, A29).
        static let aside = 0.62
        /// La etapa de lectura activa.
        fileprivate static let strong = 0.72
        /// Folio del lector (capítulo y porcentaje): el color del texto del libro, un poco apagado, para
        /// que se lea sobre cualquier fondo sin competir.
        static let folio = 0.74
        /// Texto secundario sobre la marca (tarjeta para compartir).
        static let secondary = 0.75
        /// Texto callado sobre el vidrio del lector: el gris fijo se pierde ahí.
        static let glass = 0.8
        /// Al tocar: se apaga apenas, sin cambiar de color.
        static let pressed = 0.85
        /// En reposo: opacidad y tamaño completos.
        static let full: Double = 1
    }

    /// Tamaños relativos (`scaleEffect`, `minimumScaleFactor`): el 1 de reposo es `Emphasis.full`.
    enum Scale {
        /// Al tocar: se hunde un poco.
        static let pressed = 0.97
        /// La perilla de la barra de avance crece así al arrastrarla.
        static let knobGrow = 1.4
        /// Lo más bajo que llega una barra del ecualizador al moverse.
        static let equalizerLow = 0.4
        /// Una etiqueta corta se achica hasta este tamaño antes de cortarse.
        static let labelMin: CGFloat = 0.8
    }

    // MARK: Movimiento

    enum Motion {
        /// «Conectado» a la vista antes de cerrar el panel de Google Books y buscar otra vez.
        static let confirmLinger: Duration = .milliseconds(1200)
        /// Lo que dura «Deshacer» tras borrar un libro (B2): después sigue en «Borrados recientemente».
        static let undoWindow: Duration = .seconds(10)
        /// Lo que dura «Deshacer» mientras lees (un marcador, un subrayado): corto, para no tapar la página
        /// (8 dic 2026: 10 s se sentía eterno).
        static let readingUndoWindow: Duration = .seconds(4)
        /// Un aviso que se va solo dura al menos lo que tardas en leerlo: un momento para verlo más lo de
        /// cada letra (un texto largo, «Agregué «…» con portada y datos.», no se va a media lectura).
        static func noticeTime(_ text: String, atLeast: Duration) -> Duration {
            let glance = Duration.milliseconds(1500), perLetter = Duration.milliseconds(60)
            return max(atLeast, glance + perLetter * text.count)
        }
        /// Spotlight se pone al día cuando la biblioteca y las notas llevan esto quietas.
        static let spotlightSettle: Duration = .seconds(2)
        /// En la Mac, el avance de un libro se pone al día en la tabla cuando dejas de pasar páginas esto: más
        /// que `Reader.saveSettle` (guardar), porque repintar la tabla en cada vuelta de página cuesta.
        static let macTableSettle: Duration = .seconds(2)
        /// Los JSON de `.lectora/` se escriben cuando la ráfaga de cambios lleva esto quieta (AU-2):
        /// «Por revisar» de un lote de cien libros es una escritura, no cien. En segundos (`CoalescingWriter`).
        static let sideFileSettle: TimeInterval = 0.5
        /// Cambios de estado (`standard`) y la respuesta al tocar (`press`).
        static let standard = Animation.snappy(duration: 0.25)
        static let press = Animation.easeOut(duration: 0.15)
        /// CL1: el tramo de la línea fina va y viene mientras baja la biblioteca.
        static let sweep = Animation.easeInOut(duration: 1.1).repeatCount(sweepCycles * 2 + 1, autoreverses: true)
        /// Cuántas vueltas da la espera antes de quedarse quieta (nada se anima para siempre).
        static let sweepCycles = 12
        /// Los tres libros de la espera entran fundiéndose, uno por uno.
        static let fade = Animation.easeInOut(duration: 0.4)
        /// Cómics (M1): la vista viaja de un cuadro al siguiente en un tercio de segundo; con Reducir
        /// movimiento, en vez de viajar se funde con `standard`.
        /// Cada parada del libro que viaja en el dibujo de iCloud (`CloudTripArt`).
        static let artStep: Duration = .seconds(0.7)
        fileprivate static let comicGlide = Animation.smooth(duration: 0.33)
        static func comic(_ reduceMotion: Bool) -> Animation { reduceMotion ? Motion.standard : Motion.comicGlide }
        /// Elegir una opción: un resorte corto, con un rebote apenas visible.
        static let select = Animation.spring(response: 0.35, dampingFraction: 0.7)
        /// El anillo se llena sin saltos entre un aviso de iCloud y el siguiente.
        static let ringFill = Animation.smooth(duration: 0.3)
        /// El anillo de bajada avanza solo: rápido al principio, cada vez más lento.
        static let downloadCreep = Animation.timingCurve(0.1, 0.7, 0.3, 1, duration: 12)
        /// RM-B: el fundido que toma el lugar de todo movimiento del lector con Reducir movimiento.
        static let fadeInPlace = Animation.easeInOut(duration: 0.2)
        /// Lo que una portada espera a bajar de iCloud antes de quedarse tipográfica.
        static let coverWait: TimeInterval = 60
        /// Lo que entra deslizándose; con Reducir movimiento, se funde en su lugar (RM-B).
        static func slide(_ transition: AnyTransition) -> AnyTransition {
            #if os(iOS)
            UIAccessibility.isReduceMotionEnabled ? .opacity : transition
            #else
            NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? .opacity : transition
            #endif
        }
        /// La animación, o ninguna con Reducir movimiento.
        static func unlessReduced(_ animation: Animation, _ reduceMotion: Bool) -> Animation? { reduceMotion ? nil : animation }
        /// Como `unlessReduced`, pero con «Reducir movimiento» se funde en su lugar en vez de cortar en seco (el aviso de «Deshacer»).
        static func unlessReducedFades(_ animation: Animation, _ reduceMotion: Bool) -> Animation { reduceMotion ? fadeInPlace : animation }
        /// Entre un elemento y el siguiente cuando entran en cascada (los mosaicos del pie).
        fileprivate static let stagger: Double = 0.04
        /// Una hoja que cambia de alto: despacio y sin rebote.
        static let sheet = Animation.smooth(duration: 0.35)
        /// Cuántas veces se mueve una pista que enseña un gesto (el aparato de la bienvenida) antes de quedarse quieta.
        static let hintRepeats = 3
        /// Lo que se deja a una hoja para terminar de cambiar de alto.
        static let sheetSettle: Double = 0.6
        /// Lo que se va: rápido y antes de que lo demás se acomode, para que nada
        /// se cruce con algo que todavía se está desvaneciendo.
        static let exit = Animation.easeOut(duration: exitDuration)
        static let exitDuration: Double = 0.12
        /// Lo que entra espera a que se abra su lugar, y queda quieto en `enterSettle`
        /// (lo que sigue, como la muestra de la hoja, empieza a moverse después).
        fileprivate static let enterDelay: Double = 0.1
        static let enterSettle: Double = 0.55
        /// Cuándo entra el elemento `index` de una cascada: después de abrirse su lugar, uno tras otro.
        static func cascade(_ index: Int) -> Double { Motion.enterDelay + Motion.stagger * Double(index) }
        /// Barras de audio sonando: cada una a su ritmo según su alto.
        static func equalizer(_ height: Double) -> Animation {
            .easeInOut(duration: 0.45 + height * 0.2)
        }
    }
}

// MARK: Tipografía — New York para lo que es del libro, SF para la interfaz,
// Cinzel (mayúsculas romanas) solo para la marca y los rótulos de sección

extension Theme {
    /// Tamaños de letra con nombre (lo demás sigue los estilos de iOS).
    enum Letter {
        /// El título de pantalla con el tamaño de texto de siempre; crece con él (`.largeTitle`).
        static let screenTitle: CGFloat = 30
        /// El título de pantalla en una ventana baja: crece con el texto (`.title2`).
        static let screenTitleShort: CGFloat = 22
        /// Hasta dónde crece la letra dentro de una forma de medida fija (los dibujos de Ajustes,
        /// los círculos de 44 del lector): más grande ya no cabría en ella.
        static let fixedShapeLargest: DynamicTypeSize = .xxxLarge
        /// Los dibujos de Ajustes (`SettingsArt`) no crecen: son ilustraciones de medida fija
        /// y lo que dicen está también en sus filas y en lo que lee VoiceOver.
        static let drawingLargest: DynamicTypeSize = .large
        /// Hasta dónde crece la letra de lo que flota sobre el libro (la tarjeta de abajo, la barra
        /// de lo elegido, la tarjeta del subrayado) o queda fijo al pie de una lista (`BottomBar`):
        /// con AX5 la tarjeta tapaba casi media página y la barra de «Por revisar», media lista.
        static let readerChromeLargest: DynamicTypeSize = .accessibility1
        /// Hasta dónde crece la letra de un campo de un renglón (Buscar): con AX5 lo que escribías se
        /// cortaba en «Cortá…» (ronda 3 del Duo, A31).
        static let fieldLargest: DynamicTypeSize = .accessibility2
        /// Hasta dónde crece el encabezado de la Mesa (la marca y la fecha): con AX5 la marca se achicaba
        /// para caber y la fecha quedaba más grande que «GABINETE»; entre las dos se comían un tercio de
        /// la pantalla (ronda 5, A5).
        static let headerLargest: DynamicTypeSize = .accessibility1
        /// Tope de la marca en Cinzel («GABINETE» fuera del encabezado, la tarjeta para compartir): las
        /// romanas a más de AX2 ya no caben en un renglón y se achicaban hasta verse menos que la fecha (P3).
        static let brandLargest: DynamicTypeSize = .accessibility2
    }
}

extension Font {
    /// Título de un libro protagonista (Mesa, ficha). Los de abajo siguen el
    /// tamaño de texto de iOS (28, 17 y 16 pt con el tamaño de siempre).
    static let bookTitle = Font.system(.title, design: .serif, weight: .medium)
    /// El mismo en una ventana baja (el Duo cerrado acostado): con el de siempre, un título largo junto a la
    /// portada cabía en tres palabras y se cortaba (ronda 8, A13).
    static let bookTitleShort = Font.system(.title2, design: .serif, weight: .medium)
    /// Título en filas y citas.
    static let rowTitle = Font.system(.body, design: .serif)
    /// Citas y «Donde lo dejaste».
    static let quote = Font.system(.body, design: .serif).italic()
    /// Sinopsis y textos largos del libro.
    static let prose = Font.system(.callout, design: .serif)
    /// Un bloque de código de una nota: de ancho fijo y con sus renglones (auditoría 6).
    static let code = Font.system(.callout, design: .monospaced)
    /// «GABINETE» arriba de la Mesa, como una inscripción.
    static let brandMark = Font.custom("Cinzel", size: 16, relativeTo: .footnote)
    /// Rótulo de sección en mayúsculas romanas («EN LA MESA»).
    static let sectionLabel = Font.custom("Cinzel", size: 12, relativeTo: .caption).weight(.medium)
    /// Las cifras de un rótulo romano («Nº 1»): en Cinzel el 1 se leía «I» (ronda 3, A50).
    static let sectionFigures = Font.caption.weight(.medium).monospacedDigit()
    /// La «G» de Gabinete al centro del dibujo de Conexiones: la marca, no un rótulo.
    /// La franja de estado al pie de una ventana de la Mac («Buscando datos · 3 de 20»).
    static let statusLine = Font.subheadline
    /// La pista bajo un campo que no se entiende («Escribe un número, como 2 o 2.5»).
    static let fieldHint = Font.footnote
    /// Íconos de acción (encabezados, botones redondos, opciones).
    static let icon = Font.title3
    /// Un ícono con su aro, del tamaño de un toque (la pausa de la lectura rápida).
    /// El ▶ y la ‖ de la lectura rápida, dentro de su círculo.
    static let slitMark = Font.system(size: Theme.Reader.slitMark, weight: .ultraLight)
    /// La «A» grande del tamaño de letra en «Aa».
    static let largeGlyph = Font.title2
    /// Los aparatos y la nube de los dibujos que explican (`CloudTripArt`).
    static let artGlyph = Font.largeTitle.weight(.light)
    /// Íconos chicos sobre otra cosa (la nube de iCloud, la palomita, la flecha de un orden).
    /// Mide 12, como todo lo escrito (SB-3; antes era `caption2`, 11).
    static let badge = Font.caption.weight(.semibold)
    /// La letra de la interfaz con peso: seminegrita (`…Strong`) para lo que manda en su renglón (un
    /// botón, un título chico, la acción para quedarse) y medio (`…Medium`) para lo que se distingue
    /// sin mandar (el pie del libro, una cifra al lado). Ninguna pantalla le pone peso a mano.
    static let bodyStrong = Font.body.weight(.semibold)
    static let bodyMedium = Font.body.weight(.medium)
    static let subheadlineStrong = Font.subheadline.weight(.semibold)
    static let subheadlineMedium = Font.subheadline.weight(.medium)
    static let footnoteStrong = Font.footnote.weight(.semibold)
    static let footnoteMedium = Font.footnote.weight(.medium)
    static let captionStrong = Font.caption.weight(.semibold)
    static let captionMedium = Font.caption.weight(.medium)
    /// La letra de un título de fila (New York) con peso: el primero de una lista que manda, un valor.
    static let rowTitleMedium = rowTitle.weight(.medium)
    static let rowTitleStrong = rowTitle.weight(.semibold)
    /// El nombre de un libro bajo su portada: New York medio, un paso más chico que una fila (LB-A, 10 dic 2026),
    /// para que en dos renglones quepa y una cuadrícula angosta no se vea pesada.
    static let coverTitle = Font.system(.subheadline, design: .serif, weight: .medium)
    /// Un ícono de control con un poco más de trazo (saltar 30 s en el reproductor).
    static let iconMedium = icon.weight(.medium)
}

extension View {
    /// Peso dentro de un texto que se arma de piezas («1 248» en verde y seminegrita + « palabras») o de
    /// un botón que hereda su letra: con nombre, como las fuentes; nunca `.fontWeight(…)` a mano.
    func strongWeight() -> some View { fontWeight(.semibold) }
    /// Seminegrita solo si `strong` (lo que confirma en una hoja; lo callado no).
    func strongWeight(_ strong: Bool) -> some View { fontWeight(strong ? .semibold : nil) }
    func mediumWeight() -> some View { fontWeight(.medium) }
}

extension Text {
    func strongWeight() -> Text { fontWeight(.semibold) }
    func mediumWeight() -> Text { fontWeight(.medium) }
}

#if os(iOS)
extension UIFont {
    /// Los títulos grandes del sistema (Ajustes, formularios) iguales a `Font.screenTitle`,
    /// y que crecen con el tamaño de texto.
    static var screenTitle: UIFont {
        let base = UIFont.systemFont(ofSize: Theme.Letter.screenTitle, weight: .medium)
        let serif = base.fontDescriptor.withDesign(.serif).map { UIFont(descriptor: $0, size: Theme.Letter.screenTitle) } ?? base
        return UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: serif)
    }
}
#endif

extension Theme {
    /// Espaciado de letras de la marca y los rótulos romanos (proporción del tamaño).
    enum Tracking {
        static let brandMark: CGFloat = 6.7
        static let sectionLabel: CGFloat = 2.9
        /// Versalitas de texto (la fecha de la Mesa, «DONDE LO DEJASTE»).
        static let caps: CGFloat = 1.6
        /// Sin espaciar: las cifras y el «Nº» de un rótulo («Nº 11», nunca «N º 1 1»).
        static let none: CGFloat = 0
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    /// Color que cambia solo con el modo claro u oscuro.
    init(light: UInt32, dark: UInt32) {
        #if os(iOS)
        self.init(uiColor: UIColor { traits in
            UIColor(Color(hex: traits.userInterfaceStyle == .dark ? dark : light))
        })
        #else
        self.init(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(Color(hex: isDark ? dark : light))
        })
        #endif
    }
}

extension Color {
    /// Negro con una fuerza distinta en cada modo (`Theme.shade(_:dark:)`).
    fileprivate init(lightOpacity: Double, darkOpacity: Double) {
        #if os(iOS)
        self.init(uiColor: UIColor { traits in
            UIColor.black.withAlphaComponent(traits.userInterfaceStyle == .dark ? darkOpacity : lightOpacity)
        })
        #else
        self.init(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor.black.withAlphaComponent(isDark ? darkOpacity : lightOpacity)
        })
        #endif
    }
}

extension View {
    /// Botón redondo dentro del vidrio: ícono o «Aa» en un círculo apenas marcado, de 44 pt.
    func roundInGlass() -> some View {
        self.font(.body.weight(.semibold))
            // El círculo mide 44: con la letra más grande, «Aa» se volvía «…».
            .dynamicTypeSize(...Theme.Letter.fixedShapeLargest)
            .frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget)
            .background(Theme.ink.opacity(Theme.Emphasis.tint), in: Circle())
            .contentShape(Circle())
    }

    /// Botón redondo de vidrio: Liquid Glass en iOS/macOS 26, material en versiones anteriores.
    @ViewBuilder
    func glassCircle() -> some View {
        dynamicTypeSize(...Theme.Letter.fixedShapeLargest).glassCircleSurface()
    }

    private func glassCircleSurface() -> some View {
        modifier(PlainOrGlass(shape: AnyShape(Circle())) { $0.glassCircleMaterial() })
    }

    @ViewBuilder
    fileprivate func glassCircleMaterial() -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, macOS 26.0, *) {
            self.glassEffect(.regular.interactive(), in: .circle)
        } else {
            self.background(.ultraThinMaterial, in: Circle())
        }
        #else
        self.background(.ultraThinMaterial, in: Circle())
        #endif
    }

    /// `clipped`: lo de adentro se recorta a la forma del vidrio (un panel que crece
    /// no deja ver su contenido nuevo fuera de él mientras se anima).
    @ViewBuilder
    func glassPanel(cornerRadius: CGFloat, clipped: Bool) -> some View {
        if clipped {
            clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)).glassPanel(cornerRadius: cornerRadius)
        } else {
            glassPanel(cornerRadius: cornerRadius)
        }
    }

    /// Lo que va encima de una portada (la nube, el anillo de bajada): material que se lee sobre
    /// cualquier imagen, separado de la orilla. No es un control, así que no lleva Liquid Glass.
    func coverBadge<S: Shape>(in shape: S) -> some View {
        background(.regularMaterial, in: shape).padding(Theme.Space.xs)
    }

    /// Papel opaco para que las líneas del libro no atraviesen los controles al leer.
    func readingCardSurface() -> some View {
        background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.panel, style: .continuous))
            .glassPanel(cornerRadius: Theme.Radius.panel)
    }

    /// Superficie de vidrio con esquinas redondeadas para barras flotantes.
    func glassPanel(cornerRadius: CGFloat) -> some View {
        modifier(PlainOrGlass(shape: AnyShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))) {
            $0.glassPanelMaterial(cornerRadius: cornerRadius)
        })
    }

    @ViewBuilder
    fileprivate func glassPanelMaterial(cornerRadius: CGFloat) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, macOS 26.0, *) {
            self.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            self.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
        #else
        self.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        #endif
    }
}

/// Con el modo tinta (ET1) las superficies de vidrio son papel liso con un filo fino: nada
/// translúcido ni con brillo, que en una pantalla de tinta se ve sucio.
private struct PlainOrGlass: ViewModifier {
    let shape: AnyShape
    let glass: (AnyView) -> AnyView
    @Environment(\.plainSurfaces) private var plain

    init<G: View>(shape: AnyShape, glass: @escaping (AnyView) -> G) {
        self.shape = shape
        self.glass = { AnyView(glass($0)) }
    }

    func body(content: Content) -> some View {
        if plain {
            content
                .background(Theme.paper, in: shape)
                .overlay { shape.stroke(Theme.ink, lineWidth: Theme.Size.hairline) }
        } else {
            glass(AnyView(content))
        }
    }
}
