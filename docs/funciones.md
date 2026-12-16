# Funciones de Gabinete

Cómo se comporta cada parte. Los principios que todas cumplen viven en
[sistema-diseno.md § Principios](sistema-diseno.md#principios); las medidas, en `Theme` con su
comentario. Cuándo y por qué se decidió cada cosa, en [historial.md](historial.md).

## El lector

- **Pasar la hoja** (se elige en «Aa», en páginas): Hoja (mate, se dobla con el dedo y el texto se
  transparenta en el revés), Deslizar, Fundido y Sin animación. La hoja va bajo el dedo desde que tocas,
  al soltar sigue con la velocidad del dedo y no espera a que el lector pinte la página; con un toque sí
  la espera, para no destapar papel liso. Al cambiar entre páginas y continuo, relevo: la de antes se va y
  la nueva llega. Al abrir un libro no se ve nada hasta que deja de acomodarse.
- **El pie y la tarjeta de abajo:** tocando el centro, arriba quedan cerrar y el marcador, y abajo sale
  la tarjeta (el capítulo, que abre el índice; buscar, «Aa» y «Guiada»; la barra de avance; la página y
  las palabras). Tras saltar con la barra, «Volver a la pág. N». Qué dice el pie se elige tocándolo
  (`FooterPreview`). Tocando el contador sale la tarjeta «Esta sesión», nunca dos tarjetas encimadas.
- **Los marcadores:** caben muchos en un libro, compartidos entre páginas y continuo y en todos tus
  aparatos. En páginas, la cinta de la esquina; en continuo, un hilo entre renglones que se dobla en una
  cinta chica en el margen y viaja con el texto, una por marcador. El botón de arriba suma uno en el
  renglón que lees; si ya hay uno a la vista se ve relleno y lo quita. En continuo cada cinta se toma con
  el dedo y se arrastra arriba o abajo: al soltar, el marcador pasa al renglón donde quedó, con un toque
  ligero. Mantener el dedo quieto sobre una cinta (o sobre la de la esquina, en páginas) la quita: vibra,
  la cinta cae (sin caer con Reducir movimiento o modo tinta) y abajo queda «Quité el marcador · Deshacer»
  unos segundos, que lo devuelve igual. Cada marcador deja una rayita verde en la barra de avance, y el
  índice los lista en «Marcadores» con su texto y su avance. Con VoiceOver: «Quitar marcador», «Subir el
  marcador» y «Bajar el marcador» (7 y 8 dic 2026).
- **Al seleccionar texto:** barra de vidrio abajo (Subrayar, Nota, A una nota, Copiar, Marcar aquí), sin el menú
  negro del sistema. **Al tocar un subrayado:** tarjeta de vidrio con la cita y cuatro acciones.
- **Buscar en el libro:** empieza sola al dejar de escribir; los resultados llegan por capítulo
  (`SearchChapterHeading`), «Aquí vas» (`HereMark`) marca dónde lees y, al ir a uno, `SearchStepper`
  lleva al anterior o al siguiente. Antes de escribir, tus búsquedas recientes de ese libro
  (`RecentSearchRow`), guardadas solo en el dispositivo.
- **Pestaña Buscar:** títulos, autores y series, tus subrayados y tus notas, en secciones; lo buscado va
  en verde (`Found`). Vacía, tus búsquedas recientes y los libros que abriste hace poco.
- **«Aa»:** sin muestra; la página de atrás cambia en vivo y la hoja toma el tema elegido. El tamaño
  tiene nueve niveles con su marca.
  Bajo el tamaño, a lo ancho de su barra, el interlineado: Junto · Normal · Amplio (IL1), cada palabra con
  tres rayitas que se abren como el renglón; VoiceOver dice «Renglones juntos/normales/amplios». Bajo los
  fondos, el interruptor «Modo tinta» (ET1) a la vista; prendido dice qué cambió, que tu fondo vuelve al
  apagarlo y ofrece «De noche, invertir». Al final, «Más ajustes ›» abre una segunda página dentro de la
  misma hoja, con un solo título centrado y la flecha para volver (AJ-B), en dos grupos: Texto (Justificar
  Automático · A la izquierda, JU1, ninguna justifica una columna angosta ni la letra de accesibilidad;
  Ancho del texto Angosto · Normal, AN1, solo en la Mac y el Duo abierto; «Respetar el diseño del libro»,
  ES1: su letra y su aire, el fondo y el color de la letra, los de Gabinete) y Pantalla («Noche cálida al
  atardecer», que dice «Solo con el fondo Auto» cuando no aplica, y «Vibrar al pasar de página»). La
  página principal abre entera: la tarjeta llega hasta `Window.peekSheetShare` (0,9) de la ventana. El modo tinta es una capa encima de lo tuyo: blanco y negro puros
  (con «De noche, invertir», negro con letra blanca), la página cambia al instante, sin vidrio ni
  sombras en los controles del lector, portadas en gris (también en la biblioteca), letra un poco más
  gruesa y, en lectura rápida, palabras sin fundido y línea de avance sólida; al apagarlo vuelve tu
  tema y tu forma de pasar la hoja. En la tarjeta del PDF y el cómic solo quita las animaciones de la
  tarjeta (el papel del PDF sigue siendo el que eliges). Aumentar contraste de iOS pone la letra del
  libro en negro o blanco puro; Reducir movimiento funde la hoja en vez de doblarla. Lógica en
  `ReaderLook.swift` (LectoraCore).
- Una parte del libro («PRIMERA PARTE…») nunca se presenta como capítulo (`ChapterHeading.split`,
  `isPart`). La tarjeta «Aa» es una sola para libro, PDF y cómic (`readSheet`). El paso de capítulo es una
  línea que se llena sobre el papel. Un libro nunca se queda en «Abriendo…»: si no llega la primera
  página, lo dice; al bajar de iCloud se ve el porcentaje.

## Lectura guiada (LG-B, AV-1, HE-A y HE-B, EN-1)

«Guiada», el tercer botón junto a buscar y «Aa» en la tarjeta de abajo, abre un menú:

- **Renglón (LG-B):** lo demás en penumbra (`GuideShade`). Tocar baja un renglón; tocar en la orilla izquierda (`Reader.edgeZone`) lo regresa. En páginas la guía baja por la página y al pasar del último renglón la hoja da vuelta sola; en continuo la guía se queda a `Reader.guideAnchor` (38 %) de la pantalla y lo que sube es el texto. El círculo de vidrio con ✕ arriba a la izquierda la quita: todo lo del lector se cierra ahí, como el libro y la hendidura (antes la guía se cerraba abajo a la derecha y la hendidura arriba a la izquierda).
- **Hendidura (HE-B por frase, HE-A por palabra):** `SlitScreen`, el capítulo entero pasa por una ranura entre dos `Hairline`, siempre en un renglón y siempre en el mismo lugar: a 40 % del alto (`Reader.slitTop`), corriendo y en pausa; lo demás aparece y se va alrededor (PU1, AL1, 8 dic 2026). Por palabra, la letra de enfoque queda fija un poco antes del centro (`Reader.slitFocusAnchor`, 46 %), para que la palabra entera se vea centrada, y las muescas van sobre ella; por frase (hasta 4 palabras), la frase va centrada en la ranura, igual que lo que se asoma antes y después, y se achica hasta 80 % antes de cortarse (OR1; con letra grande, 70 %; LR-C, 14 dic 2026: antes empezaba en una guía a 12 % y se veía cargada a la izquierda). En pausa, la palabra elegida queda al centro de la ranura, en línea con la banda de la columna; al pausar, la columna se vuelve a colocar cuando los controles cambian de alto (antes la banda marcaba la palabra siguiente). Bajo la ranura solo hay texto: ni hilo ni barra de ritmo (LR-B), y no hay preguntas de comprensión. Corriendo se asoma un pedazo de cada lado a `Emphasis.slitContext` (25 %, CX1). Por palabra nunca hay fundido; por frase solo abajo de 400 palabras/min, y nunca con Reducir movimiento ni en modo tinta (FU1). Abajo, en una sola fila, frase o palabra (`FilterBar`) y el ritmo, de 200 a 1000 palabras/min de 20 en 20 (empieza en 260). El ritmo es real: los respiros de cada oración (1,5 veces lo de una palabra; 0,5 en una coma) y lo extra de las palabras largas salen del mismo presupuesto (`Slit.pacing`), así que un capítulo dura sus palabras entre el ritmo; antes, a 1000 se leía a menos de 400. Entre bloques (el título y su primera frase, dos párrafos) hay un salto (UX-8b). Empieza en la palabra elegida o en la primera oración completa de la página (LR1, IN1); antes de tapar la página esa oración se marca un momento (AR2) y se regresa hasta el principio del capítulo (RE1). Tocar pausa; sostener sin moverse no (VB1). Empezar y pausar tienen además su botón, siempre en el mismo lugar entre la ✕ y la ranura: un círculo de filo fino de 76 pt con ▶ (en pausa, a media tinta) o ‖ (leyendo, casi transparente) (`Reader.slitMark`, 13 dic 2026; antes era una pausa chica abajo). Corriendo, deslizar hacia arriba adelanta un pedazo y hacia abajo regresa (vibra una selección); sostener y deslizar brinca una oración (un golpe ligero, SA1); «↺ Oración» regresa una. En pausa, bajo la palabra, la columna de las palabras del capítulo, una por renglón, como el selector de la hora: la banda del centro, marcada en verde tenue (MK1), elige; las de las orillas se apagan y se achican; entre oraciones hay un poco de aire; se desliza con inercia y se detiene justo en una palabra, la grande cambia con ella y vibra en cada una; tocar una palabra la centra (TX1, en lugar del párrafo de antes). En la Mac el trackpad mueve la columna y las flechas dan pasos; con Reducir movimiento no hay inercia y el dedo da pasos. Abajo, la línea de avance y «Faltan X min del capítulo» (o «Menos de 1 min», AV1); corriendo, todo el bloque a `Emphasis.slitFaint` (45 %) con una sola opacidad, y el ritmo cambia sin pausar (RI1); − y + miden 44 con 8 de margen, y un toque cerca no pausa. El aviso: la primera vez «Toca para empezar · desliza arriba o abajo para moverte», después «Toca para seguir»; en la Mac «Espacio para empezar · ↑ ↓ para moverte». Notas al pie, apartes e imágenes dejan una seña ✦ en verde tenue; en pausa dice «✦ nota omitida» (NP1). Al acabar: «Terminaste el capítulo», los minutos y el ritmo, «Siguiente capítulo» y «Volver al libro» (FN1). El iPhone acostado lee como el Duo: la ranura a un lado y los controles al otro. Con VoiceOver, la ranura y la columna se ajustan con arriba y abajo, más «Oración siguiente/anterior» y «Más rápido/despacio»; con teclado, ↑/→ adelantan y ↓/← regresan, con ⌥ una oración, espacio pausa y +/− el ritmo. Al cerrar, el libro queda donde ibas. El corte y los tiempos viven en `LectoraCore/Guided/Slit.swift`, con sus pruebas (`SlitTests`).

## Un PDF se maneja como un libro (PM1, VP1, CQ1)

Arriba, la flecha que cierra y el marcador (`BookmarkGlyph`, cfi `pdf:<página>`). Abajo, el mismo panel
de vidrio que un libro (`Reader.panelInset`, `Size.readingPanel`): el capítulo del índice del PDF (toca y
abre índice y marcadores), lupa, «Aa», `ScrubberBar` y «Pág. x de y». Tocar la hoja esconde o enseña los
controles. «Aa» abre «Cómo se ve el PDF»: Vista (`PDFLayout`: Hoja por hoja, Dos hojas, Seguido; con la
ventana ancha van dos hojas solas), Fondo (`PDFPaper`: Papel, Blanco `Reader.pdfWhite`, Noche: la hoja
invertida con `Reader.pdfNightHue`) y «Leer como cómic». Al final, el mismo «Modo tinta» que en los libros
(una sola preferencia): la hoja del PDF va en blanco puro (con «De noche, invertir» y el fondo Noche, negro
con letra blanca), «Hoja por hoja» cambia al instante sin el carrusel de iOS (deslizar sigue pasando la
hoja) y los controles van planos. En el cómic, el cuadro y la página cambian sin viajar ni fundirse y los
controles van planos; los dibujos conservan su color. Se recuerda por PDF (`PDFLook`). El cómic se
comprueba una vez en `PDFKind.panelSamplePages` (12 hojas), con avance y para cancelar; sin cuadros,
avisa y ofrece «Intentar de todos modos». Lo vigila `PDFReadsLikeABookTests`.

## «Cómo se lee» de un PDF o un cómic (TB2, QT1)

Una sola hoja para los dos (`ReadLookSheet`). Arriba, dos pestañas grandes (`ReadTabs`): Página («Hoja
entera») y Cómic («Cuadro a cuadro»), cada una con su ícono que se mueve cuando está elegida (la hoja que
se voltea, los cuadros que se encienden). Cambiar de pestaña cambia de lector. Adentro, mosaicos vivos
(`LookTile` con `LookPreview`, del tamaño `Size.lookArt`, una vuelta cada `Reader.lookLoop`), quietos con
Reducir movimiento. Página: Vista y Fondo. Cómic: Cómo avanzas, Orden y Al pasar de cuadro. La primera vez
que eliges Cómic en un PDF, un borde verde se llena alrededor de la pestaña mientras se buscan los cuadros
(QT1); tocarla otra vez lo detiene. Un CBZ no lleva pestañas.

## Cómics cuadro por cuadro (CU-1 con E1, A1, M1, S1 y O1)

**Regla: un cuadro se ve siempre entero.** Nunca se parte en pedazos que el autor no dibujó: ni un cuadro
ancho o alto en varios pasos (antes, `readingSteps` partía en dos o tres cualquiera más de 2,4 veces
más ancho que la pantalla), ni por una segunda búsqueda en chico que gane por dar más cuadros (la chica
solo cuenta si la grande no encontró ninguno). Lo vigila `testFoundPanelsAreNeverSplitFurther`
(13 dic 2026, La Liga Extraordinaria: «lo rompe en 2 paneles ficticios»; con el arreglo, las páginas 14, 18 y 52
quedaron bien). El 14 dic se arreglaron la 2 (un cielo sin borde partía la fila de arriba y el último cuadro: un
corte que deshace en migajas un pedazo de dibujo no cuenta) y la 20 (dos cuadros metidos en uno grande, separados
solo por una raya negra, iban juntos); los vigilan `testOpenSkyDoesNotSplitAPanel` y
`testInsetPanelsSharingADarkRule`. La 49 ya salía bien en esta versión. Siguen sin leerse bien la portadilla
(p1, mejor que antes) y las páginas de anuncios (p26, p30 a p35).

**El texto tiene su turno de lectura.** Los globos se quedan con su dibujo. Una narración entre
filas puede recibir su propio paso. La muestra que clasifica el PDF no decide el encuadre de lectura.
Se intenta recorrer los cuadros incluso si un globo cruza una calle estrecha. Se comprueba con
`ComicPanelsHardTests` y con páginas de otros títulos reservadas antes de modificar el detector.
La versión 12 revisa las calles en sombra de las regiones grandes cuando varias cajas separadas cubren el dibujo.
La versión 13 reconoce también líneas breves por los trazos separados, mantiene juntas las viñetas apiladas
junto a una alta y recupera el dibujo guardado por solapamiento cuando se renueva la detección.
La versión 14 recupera la prosa que queda entre recortes de una columna. Cuando hay renglones
repetidos en cada columna y tinta en un hueco, la lectura completa una columna antes de pasar a
la siguiente. En manga se invierten las columnas y se conserva el orden vertical.
Las comparaciones de las versiones 11 a 14 están en [la auditoría](auditorias/gabinete-2026-12-15/Cuadros.md).

Un PDF o un CBZ se abre en su propio lector (`BookReader` elige; el lector web no lee PDF) y empieza
ya en el primer cuadro (E1). Lo demás de la página queda en penumbra, `Reader.comicNight` al
`Reader.guideShade`, como la guía del renglón (A1); el cuadro ocupa `Reader.comicFit` de la pantalla.
En lectura occidental la derecha avanza y la izquierda regresa. En manga se invierten.
El centro muestra u oculta los controles. Deslizar más de `Reader.comicSwipe` cambia de cuadro. La vista viaja de cuadro a cuadro con
`Motion.comicGlide`; con Reducir movimiento se funde (`Motion.comic(_:)`, M1). Desde un cuadro, cerrar dos dedos muestra la página temporalmente.
Un toque vuelve al cuadro. «Página completa» cambia el modo de lectura (S1). La ✕ de vidrio arriba a la izquierda cierra, como en todo el lector.
El orden (izquierda a derecha o «Derecha a izquierda (manga)») se elige en el botón de las flechas y
cada cómic lo recuerda (O1). Al volver de la hoja siguiente o reabrir el libro, la misma viñeta
muestra el mismo dibujo, también en manga (`testReturnAndReopenKeepThirdDrawing`). VoiceOver lo lee como un control ajustable: «Página 3 de 218 · cuadro 2
de 6», deslizar arriba o abajo cambia de cuadro. Los cuadros se buscan en el aparato cortando la página
por sus calles claras y se guardan por página: `LectoraCore/Comics` (`ComicPanelFinder`, `ComicPlan`,
`ComicArchive`), con sus pruebas (`ComicPanelsTests`). Una página sin calles (portada, ilustración
grande, cuadros pegados sin blanco) se lee entera.

**Ajustes del 14 dic (CC-1, CC-5, CC-2; investigación en `docs/investigacion/cuadro-a-cuadro-2026-12-14.md`):**

- **CC-1 · Girar para los cuadros anchos.** En el iPhone parado, si el cuadro es más ancho que
  `Reader.comicTurnAspect` (1,8 veces su alto), arriba al centro, entre cerrar y el marcador (fuera del dibujo), aparece un ícono de girar en vidrio, sin texto. De lado el
  cuadro llena la pantalla, entero. Sale solo en cuadros anchos, se calla tras `Reader.comicTurnHintTimes` veces
  (5), al tocarlo, o con «Aa › Más ajustes › Sugerir girar en cuadros anchos». En el iPad y la Mac no sale.
- **Consultar sin perder el cuadro.** Cierra dos dedos desde el cuadro sin zoom o mantén presionado y elige
  «Ver página sin perder el cuadro». Un toque en la página vuelve al mismo cuadro. El primer gesto de
  avance o retroceso sin zoom también vuelve al cuadro. La consulta conserva el progreso y el modo de lectura.
- **CC-5 · Corregir una página a mano.** Mantener presionado la página, o el botón del cuadro punteado junto a «Aa»,
  ofrece «Unir con el siguiente cuadro» (un solo cuadro que cubre a los dos enteros; si otro queda dentro, sobra),
  dividir manualmente en dos mitades con una pequeña zona compartida, ampliar el encuadre para incluir texto,
  «Leer esta página entera» y «Volver a los cuadros detectados» (te deja en el cuadro que tiene lo que veías). Se guarda por cómic y página en su plan
  (`ComicPlan.corrected`), en el aparato: el plan de cuadros no viaja por iCloud (solo dónde vas). Lo corregido no
  se borra al subir `finderVersion`. Pruebas: `ComicCorrectionsTests`.
- **CC-2 · Ver la página antes de sus cuadros.** Encendido de fábrica: al llegar a una página nueva se ve entera
  y el siguiente toque va al primer cuadro. Se apaga en «Aa › Más ajustes › Ver la página antes de sus cuadros»;
  apagado, entra directo al primer cuadro. «Al terminar la página» no se hizo.

## La Mac

En la Mac, Gabinete es una app de Mac: la mesa de trabajo de tu biblioteca. Vive en
`App/Shared/Mac/` y usa los controles de macOS (tabla, ficha a la derecha, búsqueda en la barra,
menús), porque es lo que se espera ahí. Desde MX-B (26 nov 2026) es **toda de papel, como el
iPhone**: los mismos controles, vestidos con el papel, la tinta y las letras de Gabinete, en claro y
en oscuro:

- **Papel:** la tabla, las listas y la ficha sobre `paper`, sin las franjas ni el blanco del sistema
  (`.macPaper()`); la barra lateral sobre el papel hondo (`sunken`, `.macSidebarPaper()`); la barra
  de la ventana y la de Ajustes en `paper` (`.macWindowPaper()`). El aviso de «Buscando datos» abajo,
  también en papel con su `Hairline`.
- **Letras:** el título del libro en New York (`rowTitle`) en la tabla, la ficha y los duplicados; lo
  demás en la letra de la interfaz, en tinta o `secondaryInk` (`MacCell`). Lo largo se corta con «…»
  en un renglón (la ficha: el título en dos, principio 5); al pasar el puntero se lee completo.
- **El nombre una vez (principio 8):** el nombre de la sección va solo en la barra de la ventana. La
  Mesa, el Cuaderno y Buscar son las pantallas del iPhone sin su encabezado grande (`ScreenHeading` y
  `DeskHeader` no lo dibujan en la Mac; sus acciones, como «Nota nueva», suben a la barra). Sin
  engrane: Ajustes es Gabinete › Ajustes… (⌘,).
- **Ajustes en pestañas:** Apariencia, Lectura, Gabinete, Datos y Conexiones, cada una con su
  tarjeta de siempre (`SettingsCard`, sin su rótulo: la pestaña ya lo dice) sobre el papel hondo. La
  ventana mide `Theme.Mac.settings` de ancho y toma el alto de cada pestaña; Reglas y las conexiones
  abren en una hoja de `Theme.Mac.settingsPage` de alto, con «Volver a Ajustes» (empujadas dentro de
  la pestaña, su flecha se metía entre las pestañas y marcaba otra). Sin «Listo»: se cierra con ⌘W.
- **Hojas que caben:** ninguna hoja pasa de `Mac.sheetMax` (560) de alto, que cabe bajo la barra de
  la ventana más chica (`Mac.window`, 620). La bienvenida mide `Mac.welcome` de ancho y el alto de su
  paso, con «Volver al paso anterior» e «Ir a la biblioteca» al pie (`QuietButton`); antes medía
  820 en una ventana de 672 y su barra de abajo quedaba fuera, sin cómo saltarla (auditoría 2).
- **Leer cómodo:** en una ventana ancha el libro va en una columna centrada de
  `Size.readingMeasure` (640 pt, unas 66 letras); el renglón ya no se estira de orilla a orilla
  (`Mac.readingColumns`, una). La tarjeta de abajo, la barra de lo elegido y la del subrayado miden
  lo que esa columna (`Size.readingPanel`), centradas: antes cruzaban toda la ventana.

| Parte | Qué es | Archivo |
|---|---|---|
| Barra lateral | Leer (Mesa, Cuaderno), la biblioteca por estado (todos, leyendo, por leer, leídos, por revisar, sin portada) con su cuenta, y Explorar por autor, serie, etiqueta o idioma | `MacLibraryWindow` |
| Por revisar | La misma pantalla del iPhone (UX-5, 27 nov 2026): cada libro abre «Elige los datos»; «Completar los N muy probables» y «Elegir varios» › «Mantener los datos de N libros» resuelven en lote, con confirmación y «Deshacer». Antes solo se veía la lista en la tabla, sin manera de resolverla | `ReviewScreen` |
| Tabla | `Table` nativa: ordenar por columna, elegir columnas (clic derecho en el encabezado; idioma, valoración, editorial, publicado e ISBN empiezan escondidas), selección múltiple, doble clic abre el libro, arrastrar archivos importa | `MacBookTable`, `MacBookRow` |
| Búsqueda | En la barra de la ventana, «Buscar en la biblioteca», con filtros como Calibre: `autor:` `serie:` `etiqueta:` (o `género:`) `idioma:` `editorial:` `estado:` `isbn:` `título:` (`LibraryQuery`, con sus pruebas). Los filtros tienen su menú con nombre junto a la búsqueda («Por autor», «Por género»…), que los escribe; la pista ya no los enseña crudos | `MacBookTable` |
| Ficha | `inspector` a la derecha: con un libro, su portada con «Seguir leyendo» (o «Empezar a leer», el mismo botón que el doble clic) y «Portada» (una imagen de tu Mac o una de internet, como en el iPhone), sus primeros subrayados y notas (`Lists.inspectorItems`; un clic abre el subrayado en su página o la nota en su hoja) y todos sus datos; con varios, lo que escribas se aplica a todos y lo que dejes en blanco no cambia (`BulkEdit`, con sus pruebas) | `MacBookInspector` |
| Libro abierto | Cada libro en su propia ventana, con su nombre en la barra: lees con la biblioteca al lado y puedes tener varios abiertos. ⌘W lo cierra | `MacReaderWindow` |
| Menús | Archivo › Añadir libros… (⌘O), Buscar libros… (⇧⌘O; [buscar-libros.md](buscar-libros.md)) y Gabinete › Ajustes… (⌘,), como en toda app de Mac | `LectoraApp` |
| Ordenar autores, series y etiquetas | Clic derecho en la barra lateral › «Renombrar o juntar…»: la hoja dice «Renombrar o juntar «Nombre»», el campo empieza vacío con el nombre de ahora de pista y la hoja mide lo que su contenido (`Mac.catalogSheet` es solo su ancho); escribir un nombre que ya existe es juntar, y los parecidos («Cortázar, Julio», «J. Cortázar») vienen marcados. En series, «Renumerar tomos 1, 2, 3…». ⌘Z deshace. Con autores y etiquetas queda la regla para lo que importes después (CB-2) | `MacCatalogSheet`, `CatalogRename` |
| Género | En la Biblioteca del iPhone y el iPad, el menú «Género» junto al orden (solo con dos géneros o más): «Todos los géneros» y los que hay, del que más libros tiene al que menos. Se suma al filtro de arriba («Leyendo» de «Fantasía»); con un género elegido no salen las repisas de «Todos». Los géneros son los del libro (Editar › Géneros, o los que trae la búsqueda en internet), sin los estantes a mano. En la Mac, `género:` en la búsqueda | `GenreChoice`, `FiltroGeneroTests` |
| Estantes | Búsquedas guardadas que se llenan solas (CB-1). En la Mac, «Guardar como estante» en la barra de la tabla y la sección Estantes en la barra lateral (clic derecho: renombrar o borrar). En el iPhone, «Guardar estos libros como estante» en Buscar, y cada estante como renglón en la Biblioteca. Viven en la carpeta (`.lectora/estantes.json`) | `SavedShelf`, `SavedShelfScreen` |
| Buscar datos en lote | Clic derecho en «Todos los libros» › «Buscar datos de N libros incompletos» (los que no tienen portada, sinopsis, ISBN, editorial o año), o en cualquier vista para todos sus libros; también el botón de la barra con varios elegidos. Uno tras otro con pausa (`BatchLookup.pause`); lo seguro se completa, lo dudoso va a Por revisar. Abajo, «Buscando datos · 7 de 14» con «Detener búsqueda» y al final el resumen (CB-4) | `MacBatchBar`, `BatchLookup` |
| Posibles duplicados | En la Mac, «Posibles duplicados» en la barra lateral (solo si hay): mismo título con autor parecido, o el mismo ISBN. Cada grupo con sus libros (autor, formatos, subrayados, avance, fecha); se queda por omisión el que tiene subrayados o avance, luego el EPUB. «Juntar en uno…» pide confirmación y dice qué pasa: el que se queda gana los formatos que no tenía en su misma carpeta, sus datos se completan, subrayados y marcadores pasan a él, y lo repetido va a la Papelera. «No son el mismo» no lo vuelve a proponer (`.lectora/no-duplicados.json`). La tabla muestra todos los formatos («EPUB · PDF») (CB-3) | `MacDuplicatesView`, `DuplicateFinder` |
| Buscar en todo | En la barra lateral (Leer): la misma pantalla Buscar del iPhone, con libros, subrayados y notas (SG-3). La búsqueda de la barra de la tabla sigue siendo solo de libros | `MacLibraryWindow`, `SearchScreen` |

Aquí no aplican las recetas del iPhone (`FilterBar`, `SearchField`, `PrimaryButton`): en la Mac
mandan la búsqueda de la barra, el botón del sistema (con el acento) y los formularios agrupados.
Sí aplican los tokens, los colores y las letras: las medidas de la ventana están en `Theme.Mac` y
`scripts/lint-design.sh` revisa también estos archivos. Mesa, Cuaderno y Buscar son las mismas
pantallas del iPhone, sin su encabezado. Lo elegido en la tabla y la barra lateral va en el verde de
Gabinete, con su letra (`Theme.onSelection`): el color `AccentColor` del catálogo
(`ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME`) tiene exactamente los valores de `Theme.Green`, y
`testOneGreenForEverything` falla si cambia o si aparece otro verde en el catálogo (27 nov 2026; antes
salía el azul del sistema). Si en Ajustes del Sistema eliges un color de acento propio, manda el tuyo.
Todo formulario de la Mac va agrupado, como la ficha (`.formScreen()`).

## iPhone Duo

El Duo es el iPhone que se dobla (sus medidas, en `Theme.Window`). Gabinete no
pregunta qué aparato es: cada pantalla lee la forma de la ventana (`WindowLayout`, en el paquete y con sus
pruebas) y usa las mismas piezas, así un iPhone de pie no cambia y un iPhone acostado gana lo mismo que el Duo.

- **La forma de la ventana** (`WindowLayout`, la mide `.measuresWindow()` en la raíz): hay **pliegue** donde iOS
  dice que la pantalla se divide (`ReservedRegion` de tipo `.division`, iOS 27.1; doblada si está activa); es
  **baja** con menos de `Window.shortHeight` (500) de alto; tiene **franja** si el sistema ocupa `Window.stripMin`
  más de un lado que del otro. La bisagra no se deduce del tamaño: la da Apple (E-1B, 1 dic 2026).
- **Las piezas:** `ReadingColumn` (el renglón cómodo, ~68 letras, nunca sobre el pliegue), `Spread` (Mesa, ficha,
  bienvenida y Diario: una bajo otra, lado a lado si es baja, una por página con pliegue, una por mitad abierto de pie, siempre: aunque lo de arriba no quepa entero o la letra sea la más grande, cada mitad se desplaza sola y nada cae en el pliegue, ronda 7, B6, B7, B9), `NativeSplit` (Biblioteca, Cuaderno,
  Buscar y Ajustes: la lista | detalle de Apple, D-9B y D-10C), `.sidePanel` (las hojas, en una página con pliegue; las herramientas del libro, como «Aa», y el resumen de la sesión (`beside`), en una ventana baja sin pliegue van en la mitad derecha junto a lo que las abrió, `sideBySide`: como hoja iOS las abría casi a todo lo alto, ronda 5, A6 y A15),
  `CoverColumns` (las portadas por ancho y por alto), el encabezado compacto (en una ventana baja, el título de
  pantalla más chico y con menos aire: `Letter.screenTitleShort`), `LargeSheetTitle`, `DotLine` y, en el
  lector, `ReaderSpread` (cuántas páginas, sus márgenes y el lomo) y el pie delgado de un renglón.
- **El libro:** acostado y abierto, dos páginas centradas en el pliegue, con lomo de verdad (`2 × Reader.textMargin`)
  aunque haya franja; cerrado de pie, los márgenes de cada lado son los suyos (con márgenes iguales la columna
  quedaba angosta), y el lado sin cámara solo guarda lo que el libro necesita: los dos márgenes casi iguales y
  la columna centrada (ronda 3). Una columna de menos de `Reader.justifyMinEms` (20 veces su letra, unas 42
  letras) va alineada a la izquierda, no justificada: justificado abría ríos blancos entre palabras
  (`ReaderSpread.justifies`). En continuo con pliegue, el texto va en la página izquierda y la derecha es su margen (el
  título, el capítulo y, como en un libro anotado, tus subrayados de ese capítulo: tocar uno te lleva a él); de pie y abierto, el renglón cómodo del libro (`Reader.lineEms`: 32 veces el alto de la letra, unas 68 letras,
  como `ReadingColumn`) que cruza el pliegue de lado a lado, que ahí no corta renglones. La lectura guiada sombrea por página.
  Las herramientas y «Aa» se abren en la página derecha y el libro sigue a la vista; en una ventana baja sin
  pliegue, las tres herramientas (Índice, Buscar, Marcas) igual, junto al libro (ronda 6, A6). En una ventana baja (y, con la letra más grande, en una de menos de `Window.roomyHeight`), el
  pie es una línea delgada (capítulo, barra, página y herramientas).
- **Las dos páginas** (ronda 1, 27 nov 2026; R2-D2-B, 30 nov 2026): en el libro miden lo mismo (con la
  hora a un costado, el otro deja ese ancho, `WindowLayout.page(_:even:)`, la única cuenta del ancho de una
  página); en las pestañas también (sin columna propia desde T-1). Los títulos de las dos quedan a la misma altura (la acción de un
  `SectionHeader` no lo empuja hacia abajo). La página derecha de lista | detalle no se queda vacía: al llegar
  trae la ficha del libro que lees o tu nota más reciente (`NativeSplit(opens:)`); lo empujado ahí trae su «atrás»
  arriba a la izquierda de su página (`FoldBack`, con `CloseButton(mark: .back)`; la raíz de esa página no trae «atrás», tampoco la nota que llega sola: quien esconde el «atrás» lo hace antes de su receta, `testBackHidingGoesBeforeTheRecipe`, ronda 7, B16; y el de las demás dice a dónde vuelve: «Volver a «Rayuela»»). Ajustes es su propio pliego: los ajustes a la
  izquierda y Tu Gabinete, o lo que abres, a la derecha. Abierto de pie también, nunca una hoja sobre el pliegue: Tu Gabinete, o lo que abres, arriba y los ajustes abajo (ronda 7, B4). Abierto y de pie, «Aa» (libro, PDF y cómic) es la hoja de iOS, la
  misma del iPhone (`readSheet`): con su asa, de la altura de lo que trae (`WindowLayout.peekSheet`), con todos sus controles a la vista y el libro arriba cambiando en vivo; si no cabe bajo el pliegue, sube sobre él antes que cortar un control (Fernando, 7 dic 2026: la tarjeta en la mitad de abajo se sentía «una partición rara»). Las demás herramientas, Buscar incluido, de pie son hojas de iOS, y la hendidura lee en la mitad de
  arriba. Lo que se acomoda según su lugar se mide en puntos enteros (`windowFrame`): con decimales, la Mesa
  con la letra más grande se volvía a medir sin parar y salía en blanco.
- **El rediseño de la ronda 2** (Fernando, 30 nov 2026: R2-D1-B · R2-D2-B · R2-D3-C · R2-D4-B · R2-D5-B ·
  R2-D6-B). Una sola idea: lo que miras arriba o a la derecha, lo que tocas abajo o a la izquierda, al pulgar.
  - **Cerrado** (R2-D1-B): pestañas abajo y hora arriba, como en tu iPhone; las portadas usan todo el ancho.
  - **Abierto y acostado**: la página izquierda navega y la derecha lee. Las pestañas son la barra de iOS
    abajo, como en todos los modos (T-1, 1 dic 2026, reemplaza R2-D2-B y R2-D10-A: Fernando pidió una sola
    pieza nativa; iOS no deja ponerla a la derecha en el iPhone, así que va abajo al centro y cruza el
    pliegue, como cruzaría la de cualquier app). El libro va siempre en dos páginas, como un libro abierto:
    Continuo vuelve al doblarlo o girarlo, sin perder lo que elegiste (`ReaderFlow.spreadOnly`, L-1).
  - **Abierto de pie** (R2-D3-C): en Biblioteca, Cuaderno, Buscar y Ajustes, la lista y lo que abres lado a lado,
    como en las apps de Apple (`NativeSplit`, D-9B y D-10C; antes, lo abierto arriba y la lista abajo); la ficha, el Diario y el libro ya ponían lo que miras arriba.
    El libro abierto de pie es una sola página alta que cruza el pliegue, sin partirla (R2-D8-A, Fernando,
    30 nov 2026). Los controles del libro flotan sobre la página y se van al tocar, como en Libros de
    Apple; la página no se acorta ni se mueve mientras se ven: al esconderlos se esconde la hora y, sin isla, la página subía y se volvía a paginar; empieza siempre donde baja la hora en esa forma de ventana, medida con los controles a la vista; una forma nueva con los controles escondidos toma el mayor de las de su mismo tipo (de pie o acostada, baja o alta) (`pageTop`, R2-D9-A; ronda 7, B3; ronda 9, C1 y C3). Por eso, con los controles a la vista, la barra puede quedar junto al último renglón o encima: es a propósito (ronda 12, A7). La barra dice el capítulo, no el libro (el libro está en la ficha y en el índice): el capítulo entero; si no cabe, solo lo que lo distingue («primero», «12», sin «Capítulo», que es igual en todos), y si ni eso, el dibujo del índice; VoiceOver lee siempre el capítulo entero (ronda 5, C8; ronda 12, A1 y A7).
  - **A medio abrir sobre la mesa** (R2-D4-B, `WindowLayout.tabletop`): el libro solo en la mitad de arriba,
    de frente, y sus controles, la lista y los avisos abajo; nada cae en la arista.
    Biblioteca, Cuaderno, Buscar y Ajustes van lista | detalle lado a lado (`NativeSplit`, D-10C); la franja
    bajo el pliegue de R2-D7-B (`Size.bridgeBar`, `bridgeBelow`, `BridgeGap`) ya no la pide ninguna pestaña. A medio abrir como libro
    en la mano (el pliegue de arriba abajo), igual que abierto y acostado.
  - **La Mesa** (M-1, 1 dic 2026, reemplaza R2-D5-B): abierta es solo Mesa en las dos páginas, el libro que
    lees a la izquierda y tu semana y la mesa a la derecha; el Diario se abre desde «Esta semana · Diario ›»,
    como en el iPhone. Abierta de pie es una sola hoja que se desplaza, no dos mitades pegadas (`Spread(halves:)`, M-2).
  - **Buscar cerrado** (R2-D6-B): el campo abajo, sobre las pestañas (`BottomBar`); abierto, bajo el título. Buscar en el libro igual: cerrado y de pie, su campo va abajo (ronda 7, A18); acostado, junto al libro, arriba: abajo dejaba un solo resultado (ronda 8, A5).
- **Lo que se desplaza pasa bajo las pestañas**, como en todo iPhone: al abrir una pantalla, lo último de
  su lista (un botón al final, la fila de hoy del mes) puede asomar bajo la barra y se alcanza deslizando;
  lo fijo al pie (`BottomBar`, el pie de un `Spread`) nunca queda tras ella. Con una hoja abierta en el Duo
  cerrado, iOS pone la hora al costado sobre lo de atrás, que va atenuado (ronda 7, A1, A4 a A6, A8).
- **Cerrar una hoja**: lo que solo cierra va a la derecha, con la ✕ («Volver al libro» en «Aa» y en las herramientas: la misma ✕ a la derecha, ronda 9, A9 y B19; en su barra, también «Aa» en su página, que es igual a la de las herramientas; como hoja a media altura «Aa» no tiene barra y la lleva en el renglón de su primer rótulo, ronda 12, C9 y A4); lo que descarta lo que cambiaste, a la izquierda («Dejar como está»), con guardar a la derecha, como en iOS (ronda 7, A22); «Cerrar la importación» de Calibre y «Cerrar la vista previa» también a la derecha (ronda 8, A16); solo «Cerrar la nota» va a la izquierda, porque la derecha es de la nota («Editar»). Una nota no tiene «Dejar como está»: se guarda sola al salir, al doblar o al girar, como en Notas de Apple, y «Guardar la nota» solo termina de escribir; un descarte se perdía al rehacerse la pantalla al doblar (ronda 9, A10 y B14; ronda 10, C1 a C3). Sobre el libro, lo que lo cierra a él o a un modo suyo (el «⌄», la ✕ de la guía y de la hendidura) va arriba a la izquierda, siempre en el mismo lugar (ronda 8, A17).
- **La pestaña elegida** va en verde, ícono y nombre, en la barra de iOS: lo que dice «aquí estás» no cambia
  al girar (ronda 7, A3).
- **Con un panel abierto en una página, la barra de pestañas se hace a un lado**, como con una hoja de iOS
  (#6, 1 dic 2026, `testTabBarStepsAsideForPanels`).
- **Al doblar o desdoblar** la app no se rearma: sigues en la misma pantalla y en la misma página (lo mismo
  que al girar; se revisa con `-screenshot.turn landscape -screenshot.turnAfter 8`).
- **Las otras opciones** viven en `enum Duo` (`LaunchOptions.swift`), apagadas; cada una se prueba en Debug con
  su argumento: `-duo.book page` (acostado y
  abierto, una sola página grande), `-duo.margin left` (en continuo, el texto a la derecha y el margen a la
  izquierda), `-duo.tall top` (de pie y abierto, el libro en la mitad de arriba), `-duo.tools sheet` (herramientas como hoja) y `-duo.footer card` (la
  tarjeta de siempre también en una ventana baja). De la ronda 1: `-duo.settings page` (D1-C, Ajustes en la
  página derecha), `-duo.right ask` (D2-A, la página derecha pide que elijas), `-duo.half sheet` (D4-A, Índice,
  Marcas y «Aa» de pie como hoja alta; Buscar sigue arriba con el teclado abajo)
  y `-duo.back system` (D13-A, el «atrás» de iOS en la franja).
- **Simulador:** «Gabinete Duo» (iPhone Duo, iOS 27.2). `xcrun simctl` no dobla el aparato, pero
  `scripts/duo/duopose.m` sí: llama al servicio de pruebas de SpringBoard que mueve la bisagra
  (`xcrun simctl spawn <udid> duopose -position=open|closed -deviceOrientation=… -duration=0 -wait`) y fija
  también la orientación de verdad. La pantalla de afuera es `--display=primary` y la de adentro,
  `--display=primary-1`. `scripts/duo-estudio.sh todos comparar` toma cada pantalla en los cuatro modos y en
  un iPhone normal, con la hoja de contactos en `/tmp/gabinete-duo-estudio/ronda-N/index.html`.

## Memoria de lectura

- En la ficha, «Tu lectura» precede a los datos editoriales. La posición y el último fragmento disponible
  permiten retomar el libro aunque aún no haya sesiones. El historial se cuenta desde la primera sesión
  registrada. La gráfica muestra siete días hasta hoy o, si pasó más de una semana, hasta la última sesión.
  El ritmo y las últimas cinco sesiones se consultan al desplegar el detalle.
- En EPUB, el pie de tiempo de capítulo también muestra el de libro si cabe. Se prioriza el texto pendiente
  y el ritmo habitual. Si falta el total de palabras, se estima por las sesiones con avance positivo.
  Las sesiones nuevas con saltos quedan fuera de esa extrapolación. Los registros anteriores no distinguen saltos.
- El resumen cuenta los subrayados del libro creados durante la sesión. Solo destaca la más larga si supera
  otra de la misma semana, sin empates. Los tramos describen continuidad, sin inferir atención.
- Mes y año agrupan el tiempo por hora local de inicio de sesión. Mañana de 6 a 12, tarde de 12 a 19 y
  noche el resto. La comparación de duración media exige tres días distintos en al menos dos franjas
  y un minuto de diferencia con las demás. Los totales corresponden a las sesiones registradas en EPUB.
