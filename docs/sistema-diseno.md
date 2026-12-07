# Sistema de diseño de Gabinete: la libreta del futuro

Cómo se vería una libreta fina en el futuro: la misma elegancia, con minimalismo tecnológico.
Precisión en vez de materiales: líneas finísimas, mucho aire, versalitas, cifras exactas y un
solo verde. Nada de cuero, hendidos ni costuras (decisión del 25 nov 2026; sistema elegido el
26 nov 2026 con AC-3, SD-1 a SD-8 y AJ-B).

Todo valor visual es un **token**; toda pieza repetida es un **componente**; toda pantalla
sigue una **receta**; toda regla tiene una **prueba** que falla si alguien la rompe. Lo nuevo
se arma con lo que ya hay: si falta algo, se agrega aquí primero.

## Las nueve reglas de la libreta

Cada regla dice lo que nota quien usa la app; la medida exacta vive en `Theme` con su nombre.

| # | Regla | Lo que notas | La cuida |
|---|---|---|---|
| 1 | **Un solo verde, y poco** | El verde botella marca solo dónde estás (pestaña, filtro elegido y, en la Mac, lo elegido en la tabla y la barra lateral), lo que avanzas (palabras, la marca de la Mesa) y lo tuyo (subrayados, cinta, pendientes). Las acciones van en tinta, también las de un formulario o una hoja («Elegir de Fotos», «Elegir archivo») y los controles de la barra de la ventana en la Mac (el menú de filtros salía verde sin ningún filtro puesto: verde solo con uno puesto, auditoría 4): las recetas no las tiñen y solo un interruptor prendido va en verde (`AccentSwitchStyle`, auditoría de medios). Es el mismo verde en todos lados | `testOnlyPiecesPaintTheAccent`, `testOneGreenForEverything` |
| 2 | **Líneas finas en vez de cajas** | Las secciones se separan con una línea finísima y aire, no con tarjetas grises. La excepción es Ajustes: tarjetas blancas con su dibujo sobre un papel más hondo (AJ-D, 26 nov 2026) | `testScreensUseCatalogPieces` (sin formas a mano), `SectionHeader`, `SettingsCard`, `ScreenHeading` |
| 3 | **Rótulos en versalitas** | Toda sección se anuncia igual en el iPhone: mayúsculas chicas, espaciadas, con su línea a la derecha y, si hay, su acción al final; en un formulario (Editar datos, Reglas, Conexiones), su rótulo es `CapsText`, no el gris del sistema (auditoría de medios). Las romanas (Cinzel) quedan para la marca, el «Nº» y el capítulo, y sus cifras van en la letra de la interfaz (`FigureRuns`, `.sectionFigures`): en Cinzel el 1 es una raya y «Nº 1» se leía «Nº I» (ronda 3, `testRomanLabelsKeepTheirFiguresReadable`). Un nombre en árabe, hebreo u otra escritura que une sus letras va sin espaciar, como se escribe (UX-1c) | `testCapsComeFromThePieces`, `testSectionsUseTheirHeader` |
| 4 | **Cifras exactas** | Cantidades, fechas y porcentajes no bailan: todas las cifras miden lo mismo. Y se dicen bien en español: «1 libro», «1 día de 7», «noviembre de 2026» en minúscula; un conteo cuenta lo que ves (con un filtro, los libros de ese filtro) | `testFiguresAreExact`, `testDatesAndNumbersInSpanish`, `testCountsAgreeWithTheirNumber` |
| 5 | **Aire en una sola escala** | Todo espacio sale de 4 · 8 · 16 · 24 · 32 · 48, la escala común de la casa | `testSpacingKeepsTheHouseScale`, `tools/sistema-base` (SB-2) |
| 6 | **Botón principal oscuro en los dos modos** | «Seguir leyendo» y «Nota nueva» en verde fichero con letra clara, también en oscuro, con un filo finísimo | `testMainActionIsDarkInBothModes`, `testOneMainActionPerScreen` |
| 7 | **Te hablo de tú y digo qué pasó** | Los avisos dicen qué pasó en primera persona («No pude abrir el libro», nunca «No se pudo» ni «Aviso»), y su botón a dónde vuelves («Volver a la ficha»). Los botones dicen qué hacen: nunca «Cancelar», «OK» ni «Listo» a secas; salir sin cambiar es «Dejar como está», y toda pregunta trae su botón para quedarse (`role: .cancel`, «Conservar la nota», «Seguir conectado»), nunca el «Cancelar» del sistema, y siempre a la vista: la pregunta es un aviso al centro (`.question`, `.pageAlert`; con el Duo abierto y acostado, al centro de la página de quien pregunta, nunca sobre el pliegue), nunca un globo que lo esconde (auditoría 8). Lo que hago lo digo yo: «Borro tu llave», «Copio tus libros», «Anoto cada sesión», nunca «Se borra», «Se copian» ni «Se anota» (auditoría de medios y 3). Mientras algo tarda, digo qué estoy haciendo; y un vacío dice lo que de verdad pasa: mientras bajo tu biblioteca de iCloud no digo «Todavía no hay libros» ni ofrezco añadirlos (te llevaba a importarlos dos veces) en ninguna pantalla, y si dejé de esperar te lo digo y te dejo añadir o volver a la bienvenida (`LibraryEmptyKind`, auditoría 4). Mientras bajo tu biblioteca de iCloud no traigo ni añado libros por ningún lado, ni muevo, ni cambio de carpeta, ni ordeno tu Gabinete: ninguna entrada lo ofrece (el «+», la barra y el menú de la Mac, arrastrar, la bienvenida, Ajustes, «Mover a iCloud Drive u otra carpeta», «Volver a la carpeta de este dispositivo» y Traer de Calibre se ven apagados y dicen por qué), la biblioteca misma se niega aunque algo se lo pida, y no digo «0 libros» (auditorías 5, 6 y 8); cada aviso trae su propio título y lo que no se puede tocar se ve apagado, también un botón (`PrimaryButton`, `SecondaryButton`, `TextAction`: «Elige los libros» seguía en tinta, auditoría 8) y uno de solo dibujo (`IconButton`, `AccentIconButton`: el «+» seguía verde mientras bajaba iCloud, ronda 3 del Duo, `testIconButtonsLookOff`), y un botón apagado de un formulario dice debajo qué falta (`ReasonLine`: «Agregar regla», «Conectar Readwise»). Lo que ya hiciste no se ofrece otra vez: una búsqueda guardada como estante dice dónde quedó. Y toda salida cierra la pantalla: el botón que dice que te lleva a otro lado te lleva, aunque ya hubieras pasado por ahí (auditoría 5: «Volver a la bienvenida» te dejaba atrapado). Lo que no entiende la app tampoco sale crudo: un error del lector web se dice en español («No pude leer el archivo de este libro», nunca «Load failed»), y una ventana de un libro que ya no está no se vuelve a abrir sola: se cierra y abre la biblioteca (auditoría 7); pero el libro que lees no se cierra porque cambie de carpeta (lo identificas, cambias su autor, ordenas o mueves el Gabinete) ni porque su archivo siga en iCloud: lo bajo y sigues leyendo (auditoría 8) | `testNoticesSayWhatHappened`, `testReaderErrorsInSpanish`, `testRestoredReaderOfAMissingBookCloses`, `testReaderStaysOpenWhenItsFolderMoves`, `testCabinetStaysPutWhileDownloading`, `testButtonsSayWhatTheyDo`, `testWaitingSaysWhat`, `testEveryWelcomeExitClosesIt`, `testAddingBooksWaitsForICloudEverywhere`, `testNothingComesInWhileDownloading` |
| 8 | **Lo mismo se llama igual en el iPhone y la Mac** | Un libro está «Leyendo», «Por leer» o «Leído» por la misma regla en las dos; añadir libros, buscar datos, lo que haces con el texto elegido y los datos de un libro tienen un solo nombre y un solo ícono, y un ícono dice una sola cosa en toda la app: el de un estado del libro («Leyendo», «Por leer», «Leído», «Abandonado») solo vive en LectoraCore y no se usa para otra acción, ni el de una acción («Buscar datos», la varita) para otra (ronda 11, C3; ronda 12, C1, C2 y C5; `testReviewBulkActionsLookLikeActions`); los autores se separan con « & »; un idioma se dice por su nombre («Español», nunca «es») y Buscar se llama igual en la pestaña, el título y su campo («Buscar en…»). Y cada cosa se dice una vez: en la Mac el nombre de la pantalla va en la barra de la ventana, no repetido en el contenido, y lo que se abre dentro (el Diario desde la Mesa) pone el suyo; Ajustes se abre con ⌘, en pestañas, sin engrane dentro de una pantalla (MX-B). Y cada dispositivo se llama por su nombre: lo que se ve en los tres dice «En este iPhone», «En este iPad» o «En esta Mac» según dónde estás, con su dibujo, nunca «iPhone» fijo (`DeviceKind`, auditoría 2). En la Mac, «Todos los libros» se llama igual en la barra lateral y en la de la ventana. Y dos textos nunca se pegan: lo que tecleas no se suma a un nombre ya escrito (el campo empieza vacío y lo propuesto o el nombre de ahora va de pista, también al renombrar en la Mac) y el título del capítulo no se junta con su primera frase (UX-7, UX-8b). Y se habla en palabras, no en lo que entiende la máquina: nunca una ruta («Notas/x.md»), la búsqueda cruda de un estante («autor:asimov» → «de Asimov», `SavedShelf.describe`) ni el marcado de una nota («# Ideas» en un pasaje encontrado) ni el nombre de su formato («Markdown»: son notas que abre también Obsidian, auditoría 3), ni cómo se escribe un enlace o un filtro («[[», «autor:») ni el nombre de un archivo («metadata.db»): se dice en palabras (auditoría 8). Un nombre tuyo en hebreo o árabe junto a cifras o a «·» no revuelve su renglón: va aislado (`.isolated`, auditoría 8); en la Mac los filtros de la búsqueda tienen su menú con nombre (auditoría de medios) | `testSameWordsOnBothPlatforms`, `ReadingStateTests`, `testMacSaysTheNameOnce`, `testTextsNeverRunTogether`, `testPeopleReadWordsNotSyntax` |
| 9 | **Cabe con la letra más grande y se toca con el dedo** | Con la letra más grande de iOS (AX5) nada se sale de la pantalla ni se parte a media palabra con guion («Wake-/field», auditoría 8): un título que no cabe va primero en dos renglones, luego un poco más chico (`WholeWordsText`: hasta tres pasos y, con la letra grande, nunca menos que la normal) y al final termina en «…», nunca a media palabra con guion; un pasaje que se corta (la vista previa de una nota, lo encontrado al buscar) termina tras una palabra entera y no repite el título que ya va arriba (`WordTailText`, `String.excerpt`, ronda 3 del Duo: «el nar…», `testPreviewsEndAfterAWholeWord`), y una cifra junto a su nombre («Por revisar 4 ›») nunca baja sola a su renglón; un renglón de código corre de lado y el pie de una portada pone el estado y el autor uno bajo otro antes que dejar «Nuevo ·…»; los títulos crecen, lo que va lado a lado se pone uno bajo otro y los nombres usan dos renglones en vez de cortarse o achicarse, y las muestras que se comparan («Aa» en cada letra) miden lo mismo; si sus nombres no caben junto a la muestra, en todas la muestra va arriba y el nombre debajo (ronda 6, A39); un texto que no cabe ni en dos dice su versión corta (el pie del lector: «3 min para el capítulo», luego «3 min»; la pista de Buscar: «Buscar»); lo que flota sobre el libro (su tarjeta, la barra de lo elegido) o queda fijo al pie de una lista (`BottomBar`) tiene tope de letra (`Letter.readerChromeLargest`) y no tapa media página, y la muestra «Aa» de cada fondo cabe en su círculo, todos a la misma altura; un conteo deja su aire bajo los filtros, y el punto de una fila va a la altura de su primer renglón; una hoja con dos botones de texto lleva su título debajo de ellos, donde sí cabe, y con la letra más grande el segundo («Guardar cambios») baja entero al pie en vez de esconderse en el «•••» de iOS (`.sheetActions`, auditoría 3); el botón de un paso de la bienvenida y su «Ir a la biblioteca» (en tinta, nunca gris: parecía apagado) van fijos al pie de la respuesta, siempre en el mismo lugar, y las tarjetas dicen todo lo suyo en los renglones que necesiten (`Spread(footer:)`, ronda 3: «Usar esta carpeta» no se veía sin desplazar y «readwise.io/access_token» se cortaba); dos botones lado a lado miden lo mismo y van en un renglón, o uno bajo otro (`ButtonPair`); un conteo nunca separa una cifra de su palabra ni un renglón deja el «·» colgando: todo dato unido con « · » va en `DotLine`, que baja cada dato entero (en la Mesa, el Diario y cada sesión quedaba «34,8 mil palabras ·», ronda 3, `testDotsNeverHang`); la marca «GABINETE» nunca se corta: si no cabe junto a la fecha, la fecha baja (`DeskHeader`, ronda 3); una hoja que abre a media pantalla se desplaza y crece a todo lo alto, así sus botones de abajo siempre se alcanzan (con la letra más grande abre ya a todo lo alto), y en la Mac ninguna hoja es más alta que la ventana más chica (`Mac.sheetMax`) y cada una mide su contenido, sin quedar medio vacía: lo de abajo, como «Ir a la biblioteca» en la bienvenida, queda a la vista (auditoría 2). Los filtros que no caben en un renglón se vuelven el elegido con su menú, nunca dos renglones (ronda 4 del Duo, A37); lo que flota sobre una lista (el índice A–Z) le deja su lugar y no tapa nada: empieza debajo del orden, las filas le dejan su columna (el conteo y su orden no: van a la orilla de las acciones de arriba, ronda 6, A14) y con la letra más grande no sale; una portada de otra forma cabe entera en su marco. Todo lo que se toca responde en 44 × 44 aunque se dibuje chico (SB-4); en el lector, ningún botón tapa el primer renglón ni se sale por arriba, aunque la pantalla no tenga isla (el iPhone Duo cerrado lleva la hora al costado). Cabe en cualquier pantalla del iPhone, acostado y en el Duo cerrado o abierto, sin preguntar qué aparato es (lo dice la forma de la ventana, `WindowLayout`): nada cruza el pliegue (el texto se queda en un renglón cómodo de unas 68 letras, `ReadingColumn`, y lo que va en dos partes pone cada una en su página, `Spread`, `NativeSplit`, `.sidePanel`, y lo que se abre encima, un aviso o un globo, en la página de quien lo abre, `.pageAlert`, `.pagePopover`); doblar o desdoblar no cambia nada de lo tuyo: lo que escribías sigue escrito y la lista sigue donde ibas (`keepsDraft`, `keepsScroll`), y lo abierto pasa a su página sin animar, sin dejar la lista a medio regresar (ronda 6, B1); en una pantalla baja el encabezado es de un renglón y se ve al menos un libro entero (las portadas ponen más columnas en vez de crecer, por ancho y por alto: `CoverColumns`); lo que va pegado a la franja del sistema le deja su aire, y una hoja enseña su título aunque iOS ponga la hora al costado (`LargeSheetTitle`); Lista | detalle va en dos columnas solo con el Duo acostado (una en cada página); de pie, una sola a todo lo largo, y Buscar siempre en una (DU1, `testTwoColumnsOnlyLyingDown`); Ajustes es de una sola columna, se llega con el mismo engrane arriba a la derecha de las cuatro pestañas (`SettingsButton`) y se abre con `settingsSheet`: la hoja de iOS, o una página con el Duo abierto (2 dic 2026: a lo ancho de las dos páginas, con dos columnas adentro, no dejaba entrar a nada y daba el destello gris); las barras de iOS van nativas, como en Al Día, y solo el libro apaga la columna lateral (`bookBars()`, 1 dic 2026). En la Mac, lo largo de la tabla y de la ficha (también lo escrito en sus campos) se corta con «…» en vez de partirse o salirse: las columnas se encogen hasta `Mac.narrowColumn` antes que correr de lado bajo la ficha, con la ficha abierta solo van las de más peso y el título cede antes que el autor y la serie (`Mac.nameColumn`); en la ficha lo escrito va en tinta y su pista, más callada (`.fieldPrompt`), y la tarjeta del libro mide lo que su columna (`Size.readingPanel`), centrada (MX-B, UX-3b, auditoría de medios); en la tabla ancha el título se queda con lo que sobra y las columnas de a lado tienen tope, una columna sin dato dice «—» y, angosta, la fecha va en cifras («26/11/26»). Nada se lee a medias: en la ficha, título y autor van enteros también acostado (cortados en tres renglones y uno, con la otra columna vacía, no se sabía de qué libro era, ronda 3), hasta `Size.titleLinesShort` renglones junto a la portada en una ventana baja, y uno más largo termina en «…» tras una palabra entera para que «Empezar a leer» siga a la vista (ronda 5, A3); con la letra más grande la ficha y la Mesa ponen la portada chica (junto al título o al final) y el botón de leer va antes que lo demás o fijo al pie, nunca bajo las pestañas (ronda 6, A1, A2 y A3); un texto cortado siempre termina en «…», entre palabras (la vista previa de una nota se cortaba a media palabra), y la razón de un botón apagado siempre se lee completa, en los renglones que haga falta (`ReasonLine`; en Ajustes de la Mac se cortaba en uno, auditoría 7) | `testFitsLargeTextAndFingers`, `testSettingsIsOneColumnInAppleSheet` |

### Las reglas de la casa (interoperabilidad)

Gabinete cumple el sistema base común a todas las apps de Fernando
(`~/code/interoperabilidad/sistema-base`, copia en `tools/sistema-base/`, corre en CI):

| Regla | Qué exige | La cuida |
|---|---|---|
| SB-1 | Botones y avisos que dicen qué hacen («Crear nota», no «Crear» u «OK»). El botón para quedarse de un aviso o pregunta sale de `StayWords` (LectoraCore): «Conservar…», «Dejar…», «Volver a…», «Seguir…», «Descartar…» o «Ahora no»; nunca «Cancelar» ni un «Volver» suelto (P3) | `tools/sistema-base/revisar.py`, `testStayButtonsUseTheTable` |
| SB-3 | Ninguna letra de menos de 12; `.caption2` (11) tampoco en íconos (P3) | `revisar.py` (cuenta lo que mide cada estilo), `testNoTextUnderTwelve` |
| SB-5 | Esquinas en la escala 4 · 8 · 12 · 16 · 28 (P3) | `revisar.py`, `testRadiiKeepTheScale` |
| SB-2 | Solo la escala 4 · 8 · 16 · 24 · 32 · 48 · 64. Desde el 26 nov 2026 Gabinete no arrastra nada heredado: se fueron el 12 y el 6 | `revisar.py`, `testSpacingKeepsTheHouseScale` |
| SB-4 | Todo lo que se toca responde en 44 × 44 | `revisar.py`, `testFitsLargeTextAndFingers` (regla 9) |
| D2-B | La negrita solo en el título más grande y en cifras; lo demás en seminegrita | `testBoldOnlyForTitlesAndFigures` |
| C4 · P2 | Ningún vacío de las pestañas te deja sin salida: trae su siguiente paso («Borrar la búsqueda», «Seguir leyendo»), o dice arriba con `vacío-sin-paso:` por qué no lo necesita (6 dic 2026) | `testScreensUseCatalogPieces` |
| B12 | Con Reducir movimiento, nada se desliza ni rebota en las pestañas: el trazo de los filtros, portadas/lista y fijar en la Mesa cambian quietos (`Theme.Motion.unlessReduced`); el hundirse al tocar se queda (6 dic 2026). En el lector, en cambio, todo se funde en su lugar (`calmMotion`, `Theme.Motion.slide`; RM-B) | `testTabsRespectReduceMotion`, `testReaderFadesWithReduceMotion` |

## Regla

1. **Nada de la app usa números, colores, fuentes, esperas ni animaciones sueltos**: ni las
   pantallas, ni las piezas, ni el lector, ni la Mac. Usan `Theme.*`, las fuentes de `Font` de
   abajo y los componentes de `Design/Components/`. Desde SD-1 (26 nov 2026) la prueba y
   `scripts/lint-design.sh` leen la misma lista: todo `App/Shared` menos lo que diga
   `scripts/design-sources.txt` con su porqué (solo `Theme.swift`, donde nacen los tokens), y los
   mismos patrones de `scripts/design-patterns.txt`. `reader.js` también: sus letras y sus
   márgenes siguen la escala.
2. Si falta un token o un componente, **se agrega al sistema** (Theme / Components) con
   su nombre y su uso, y se documenta aquí. No se resuelve en la pantalla.
3. **Se comprueba solo**, en cada push: `DesignRulesTests` (en `swift test` de LectoraCore)
   lee el código de la app y falla si una pantalla usa un valor o una forma a mano, si
   una pieza no está en este catálogo, si un token sobra, o si se rompe una decisión de
   diseño (abajo, «Cómo se cuida»). `scripts/lint-design.sh` es la versión rápida local.
   Excepción puntual: `// ds-exception: <motivo>` en la línea, con el motivo en la tabla
   «Excepciones». Antes de agregar una, intenta un token o una pieza nueva.
4. Simetría: todo lo que tiene margen lo tiene igual a ambos lados (ver abajo).

Vidrio y material solo salen de `Theme`: `glassCircle()` (botón redondo), `glassPanel(cornerRadius:)` (barra o tarjeta flotante), `roundInGlass()` (círculo de tinta dentro del vidrio) y `coverBadge(in:)` (lo que va encima de una portada, en material: no es un control). Ninguna pantalla ni pieza escribe `.regularMaterial` ni `.glassEffect` (6 dic 2026, `design-patterns.txt`).

## Tokens (`Design/Theme.swift`)

### Color (claro / oscuro)

| Token | Claro | Oscuro | Uso |
|---|---|---|---|
| `paper` | `#F8F7F4` | `#161514` | Fondo de todas las pantallas |
| `field` | `#EFEDE8` | `#242320` | Campos, filtro activo, botón secundario |
| `ink` | `#1C1B19` | `#ECE9E2` | Texto |
| `onInk` | `#FFFFFF` | `#141413` | Texto sobre tinta |
| `action` | = `Green.light` | = `Green.light` | La acción principal (`PrimaryButton`): el verde hondo en los dos modos (regla 6) |
| `onAction` | `#F3EFE6` | `#ECE9E2` | Letra sobre la acción principal |
| `secondaryInk` | `#6F6C65` | `#9C988F` | Texto secundario (contraste ≥ 4,5 sobre `paper`) |
| `tertiaryInk` | `#837F78` | `#7C7870` | Folios y etiquetas pequeñas (contraste ≥ 3 sobre `paper`) |
| `track` | `#E6E3DC` | `#34322E` | Pistas y separadores |
| `sunken` | `#F2F0EB` | `#121110` | El papel hondo de Ajustes, debajo de sus tarjetas (AJ-D, AJ-8) |
| `card` | `#FFFFFF` | `#1F1E1C` | Una tarjeta de Ajustes |
| `accent` | `#0F4A35` | `#4FB386` | Verde botella (AC-3, 26 nov 2026), el único acento: dónde estás, lo que avanzas y lo tuyo (regla 1). Solo lo pintan las piezas. Sale de `Theme.Green`, la única fuente del verde (26 nov 2026). También es el color del sistema (enlaces, «Listo», alertas), la tarjeta para compartir y la acción principal: **para cambiar el acento se cambian las dos líneas de `Theme.Green` y nada más** |
| `onAccent` | `#FFFFFF` | `#141413` | Letra sobre el verde: la tarjeta para compartir, la portada del dibujo de Ajustes |
| `highlight` | = `accent` | = `accent` | Lo tuyo: subrayados, marcadores, citas y enlaces de notas, en la app y dentro del libro (`reader.js` lo recibe de `Theme.Green.css`, nunca escribe un color). Todo apunta aquí |
| `onSelection` | del sistema | del sistema | Solo en la Mac: la letra de una fila elegida en la tabla, sobre el verde de la selección (`MacCell`, MX-B); blanca, 4,7 : 1 sobre el verde en oscuro |

**Etapas de lectura** (`Theme.stage(_:)`): del gris al verde del acento, el mismo verde
a distinta intensidad (`Emphasis.stageSkim` 0,22 · `stageLight` 0,45 · `stageActive` 0,72 ·
inmersa, entero), así no queda ningún verde aparte (26 nov 2026):

| Etapa | Color |
|---|---|
| Interrumpida | `track` |
| Hojeo | `accent` al 22 % |
| Ligera | `accent` al 45 % |
| Activa | `accent` al 72 % |
| Inmersa | `accent` |

Los fondos del lector (Papel, Blanco, Noche cálida, Negro) viven en `ReaderPalette`.

### Espacio (`Theme.Space`, la escala común de la casa)

`xs 4 · s 8 · l 16 · xl 24 · xxl 32 · xxxl 48`, más `xxs 2`: medio paso solo dentro de piezas
chicas y solo dentro de `Design/` (una pantalla usa `xs` o más; lo mismo `hair`, `design-patterns.txt`, P3). Sin 12 ni 6 desde el 26 nov 2026 (SD-2): cada uso pasó a 16 o a 8. Desde SD-1 (26 nov 2026)
también los espacios con nombre (`gutter`, `rowY`… y los márgenes del lector) están en la escala, y
`sistema-base.json` los revisa por su nombre. Desde P3 (7 dic 2026) cada medida con nombre se escribe
como su paso (`gutter = xl`, `rowY = s`, `fold = xxxl`), nunca como un número nuevo (`testSpaceAliasesNameTheScale`).

| Token | Valor | Uso |
|---|---|---|
| `gutter` | 24 | Margen lateral de toda pantalla, igual a ambos lados (era 28, fuera de la escala) |
| `screenTop` | 24 (Mac 0) | Del área segura al título de pantalla. En la Mac no hay título en el contenido y la barra de la ventana ya deja su aire: el contenido empieza ahí (con 24 quedaba un hueco de 40 a 50 pt) |
| `screenTopInSheet` | 16 | En la Mac, el aire de arriba de una hoja con scroll (la nota abierta desde la ficha), donde no hay barra que lo deje |
| `screenBottom` | 32 | Aire antes del dock |
| `hair` | 1 | Entre las letras del índice A–Z |
| `letterIndex` | 24 | Lo que la lista deja libre a su derecha para el índice A–Z (su columna de 44 menos el margen, y aire) |
| `rowY` | 8 | Aire arriba y abajo de una fila de lista |
| `coverRowY` | 16 | Aire arriba y abajo de una fila con portada: la portada y su sombra nunca tocan la raya (1 dic 2026) |
| `Reader.panelInset` | 16 | Aire adentro de una tarjeta de vidrio con texto (la de abajo del lector), parejo por los cuatro lados; antes 8 y se veía apretada (3 dic 2026, prueba `testGlassCardsBreathe`) |
| `rowGap` | 16 | Entre la portada (o la raya de una cita) y su texto |
| `buttonX` | 24 | Interior horizontal del botón principal |
| `indent(n)` | 16 × n | Sangría de un nivel del índice del libro |

**Nunca se suman tokens** («`s + xxs`», «`xl + xs`»): cada suma era un valor nuevo sin
nombre, y la misma separación salía distinta en cada pieza. Si hace falta otra medida,
se nombra aquí y en `Theme` (lo vigila `testNoArithmeticBetweenTokens`).

### Radio (`Theme.Radius`)

`cover 4 · control 8 · inset 12 · tile 16 · panel 28`, más `swatch = cover`. La escala de esquinas va en la retícula de 4,
como los espacios (P3, 7 dic 2026: eran 2, 3, 10, 14 y `segment` repetía `control`). Una portada tiene una sola esquina,
lomo incluido. Lo vigilan `testRadiiKeepTheScale` y el revisor de la casa (SB-5). inset: lo que va dentro de un panel, concéntrico.

### Tamaño (`Theme.Size`)

`tapTarget 44 (`.sizeTarget()` lo da a lo que se ve chico) · scrubberMin 120 (lo menos que mide la barra de avance del lector en su renglón; si no cabe, la página dice «1/300», ronda 7, A9) · labelLines 2 (renglones de una etiqueta con la letra más grande) · titleLinesShort 3 (el título de un libro en una ventana baja) · editorInset 5 (lo que el editor de texto del sistema deja antes de la primera letra: cada `TextEditor` se lo devuelve y lo escrito empieza en la orilla de lo de arriba, ronda 6, A28) · editorFade 12 (lo que se desvanece arriba de un editor, con `.fadesUnderTop()`: lo que sube al escribir se pierde en el papel y no queda a medio renglón, ronda 8, A1) · barTitleShare 0,5 (lo más que ocupa de la ventana el nombre junto al «atrás» en una ventana baja; de ahí, «…», con `IdealWidthUpTo`) · figureLetters 3 (una cifra que con la letra más grande se queda junto a su nombre: «Por revisar 4 ›», nunca «4 ›» sola en su renglón) · tapBleed 12 (lo que el toque de un ícono sobresale de su dibujo) · row 52 (fila de libreta) · toolTab 48 (pestaña de hoja) · bridgeBar 56 (la franja bajo el pliegue) · tabMark 16 × 2 (la raya de la pestaña elegida en `FoldRail`; en un filtro, su grueso) · pageSwatch 78, swatchLine 3, swatchLines (las hojitas de Apariencia) · statusDot 6, statusDotLine 1 · rowMark 28 (el lugar del punto o del dibujo antes del nombre de una fila: lado a lado, «Por revisar» y un estante empiezan su nombre igual, ronda 12, A9) · equalizerHeight 12 · control 46 · coverHero 132 · coverDetail 168 · coverEditor 84 · coverRow 40 ·
coverMini 26 · gridColumns 3 (con la letra más grande, `gridColumnsLarge` 2 y el título en `coverCaptionLinesLarge` 4 renglones; son las de menos: en una pantalla ancha caben las que quepan sin que una portada pase de `coverCellWidest` 150, o `coverCellWidestLarge` 240) · fontColumns 2 (las letras de «Aa») · hairline 0.5 · progress 2 · quoteRule 2 · selection 2 · accentButton 44 ·
stageBar 8 · stageBarThin 4 · footerPreview 64 · footerPicker 320 (el globo del pie) · deskMark 16 × 4 (el trazo verde del encabezado de la Mesa) · ghostLine 3 · scrubberKnob 14 · scrubberHeight 32 · scrubberReach 6 · excerptReach 60 (letras de contexto al encontrar algo en una nota) · dragSlop 6 · stageRow 26 · stageMark 16 · stageGap 1 · legendSwatch 8 · playRing 38 · equalizerBar 2 ·
textEditor 120 · ribbon 12×64 · appearanceSheet 584 (solo mientras se mide; luego la hoja mide su contenido) · appearanceWide 600 (desde este ancho, «Aa» en un panel sigue en una columna pero extendida: las cuatro letras en un renglón, A-1) · clockFade 24 (el fundido bajo la hora, `ClockFade`) · turnPreview 18×24 · macReader 720×820 (solo la ventana del libro, nunca una hoja) · readingMeasure 640 (lo más ancho que corre un renglón del libro en la Mac, unas 66 letras, centrado; MX-B) · readingPanel (esa columna con el aire de adentro de una tarjeta de vidrio: lo más ancha que es la tarjeta del lector) · screenMeasure (esa columna con el margen de pantalla a cada lado: lo más ancha que es una pantalla de texto en el iPhone, centrada; solo la alcanza el Duo abierto o un iPhone acostado) · weekChart 112 · yearChart 80 · chartTimeMarks 3 (las horas que marca el eje de una sesión) · weekBar 18 · dayCell 34 · shareCard 300×375 ·
coverAspect 2∶3 (toda portada) · indentLevels 3 (sangrías del índice)`

`Theme.CoverArt.fitTolerance` (0,08) cuánto puede apartarse una imagen de 2∶3 y todavía llenar el marco; `fitBlur` (0,12 del ancho) el desenfoque detrás de una portada que cabe entera (UX-2e).

`Theme.Emphasis`: `secondary` (0,75) texto secundario sobre la marca (tarjeta para compartir); `glassText` (0,8) texto callado sobre el vidrio del lector (subió de 0,72: en Noche cálida quedaba justo en el mínimo de contraste); `scrubberTrack` (0,25) riel de la barra de avance;
`pressed` (0,85) y `pressedScale` (0,97) al tocar, `rest` (1) en reposo; `labelMinScale` (0,8) lo más que se achica una etiqueta corta; `ghost` (0,12) renglones y filo de la muestra del pie; `inGlass` (0,1) el círculo de un botón dentro del vidrio (`roundInGlass`: buscar y «Aa» en la tarjeta del lector); `actionEdge` (0,16) el filo de la acción principal; `folioMuted` (0,55) su pie sin dato; `aside` (0,62) lo que se asoma antes y después de la hendidura, callado pero con el contraste mínimo de un gris de texto (`testAsideTextIsReadable`, ronda 4, A29); `knobGrow` (1,4) la perilla de la barra al arrastrar. Con controles, en páginas no hay franja detrás de los botones de arriba (arriba hay papel liso y el vidrio basta); en continuo, donde el texto corre por debajo, va la misma franja de papel que se desvanece del capítulo (decisión D3-B, 24 nov 2026).

`Theme.shade` (negro) es la única sombra: oscurece portadas, la vuelta de la hoja y el lomo; nunca `.black` suelto.

`Theme.Lists`: cuántos se enseñan antes de «Ver todos»: `desk` 6, `preview` 5, `detailSessions` 5, `longestSessions` 2,
`linkShelf` 20, `linkSuggestions` 4, `coverSources` 3, `coverOptions` 12 y `summaryLetters` 140 (letras de una sinopsis corta) e `inspectorItems` 3 (subrayados y notas de un libro en la ficha de la Mac) `marginNotes` 3 (tus subrayados del capítulo en la página de margen del libro) y `filtersInline` 3 (con la letra más grande, más filtros que estos van en un menú con el elegido a la vista: la fila partida tapaba los libros, D6-B).

### El pliegue y las medidas del Duo

Lo que el iPhone Duo pide tiene nombre, como todo (auditoría del Duo, 29 nov 2026):

- `Space.fold` 48: el lomo, lo que el pliegue deja libre entre las dos páginas; siempre `2 × gutter`, así cada página deja junto a él su margen de siempre (`WindowLayout.spineHalf` es su mitad, y el libro usa el mismo lomo). `Space.spreadGap` 16: entre las dos partes de un `Spread` una bajo otra, el aire que tenían la bienvenida, el Diario y la ficha antes de ser pliego; `Space.deskGap` 32, el de la Mesa entre el libro que lees y tu semana (ronda 3, C14: con un solo 24 cambió todo iPhone de pie). `Space.stripAir` 8: el aire del índice A–Z junto a la franja del sistema; `Space.letterIndexByStrip` 32 y `Space.letterIndexBySpine` 48, lo que las filas le dejan al índice cuando no está en la orilla (junto a la franja; en el pliego, junto al lomo): su columna y ese aire, con nombre y no sumados (los cuadra `testNoArithmeticBetweenTokens`). `Space.joined` 0: dos partes pegadas, sin aire (las dos páginas de un pliego sin pliegue). `Space.formEdge` 0: el rótulo y la nota de una sección de formulario van a la orilla de su tarjeta (`.formEdge()`). `Space.fold` se escribe 48 y no `2 * gutter` porque el lint no deja sumar tokens; lo que lo ata al margen es la prueba.
- `Window.minPage` 280: lo más angosta que queda una página de un pliego (o una columna junto al pliegue); con menos, todo va en una sola página; `Window.minSideBySide` (`2 × minPage`): lo que necesita un `Spread` para ir lado a lado. `Window.barTextSlack` 104: lo que iOS deja alrededor de dos botones de texto en una barra; si no caben, el segundo baja al pie (`.sheetActions`). `Window.barClock` 120: lo que ocupan la hora y el wifi cuando van en el renglón de la barra (un panel de una página arriba, una hoja del Duo cerrado de pie; no el panel de la mitad de abajo, `panelBelowClock`, ronda 7, C7); se resta antes de decidir si caben (ronda 6, B9). `Window.peekSheetShare` 0,7 (0,9 en una ventana chica, `peekSheetShareSmall`: con el Duo cerrado «Aa» cabe entera sin desplazarse, 6 dic 2026): lo más alta que abre una hoja que deja ver lo de atrás («Aa» sobre el libro), como parte de la ventana que la abrió (`openerHeight`); más alta, se desplaza y se puede subir a todo lo alto (con el Duo cerrado tapaba el libro entero, ronda 4, A15; con 0,6 de pie se veía un renglón, ronda 5, A6). `Window.roomyHeight` 700: una ventana más baja no tiene alto de sobra (el Duo cerrado de pie, 678, y un iPhone chico de pie, como el SE): con la letra más grande el libro lleva el pie delgado, al terminar de buscar en el libro, el teclado se baja solo; al abrir solo sube si no hay nada buscado (tapaba todos los resultados, ronda 5, A4). `Window.phoneWidth` 450: lo más ancho de pie de un iPhone de una pantalla; más ancha y sin pliegue es el Duo cerrado, con la hora en el renglón de la barra (`ScreenAction`). `Window.homeBar` 34: lo más que deja al pie la raya de inicio de un iPhone; lo que el sistema reserve de más sin pintar nada vuelve a la app (`.trimsDeadBottom()`).
- `Theme.Paper`: las cifras del papel y la tinta, que usan `Theme.paper`, `Theme.ink` y el fondo «Papel» del lector (estaban copiadas a mano, ronda 3, C27).
- `Size.screenMeasure`: el renglón cómodo con sus márgenes (`readingLine + 2 × gutter`), lo más ancho que va una pantalla de texto. `Size.pageCard` 320: el aviso de una página. `Size.collapsed` 0: lo que no ocupa lugar (nunca un `0` suelto en un `frame`). `Size.coverHeroShort` 88: la portada de la Mesa en una ventana baja. Lo que no se ve pero se mide (ronda 4, C18: ningún número suelto en un `CGRect`, `CGSize`, `CGPoint`, `scale:` ni `time:`, lo vigila el lint): `Size.offscreenReader` 320 × 480, la ventana sin pantalla en la que leo los datos de un libro; `Size.pdfCover` 800 × 1200, la portada que saco de un PDF; `Size.offstage` 10 000, a dónde va lo que un `ViewThatFits` hecho a mano no enseña; `Size.shareScale` 3, la nitidez de la tarjeta para compartir; `Reader.curlWarmup` 32 × 48 y `Reader.curlWarmupTime` 0,5, la hoja de prueba con que se calienta la vuelta de página; `CoverArt.ribbonNotch` 0,9, hasta dónde sube la cola de la cinta de lectura. Renglones con nombre: `summaryLines` 2, `resultLines` 3, `shareQuoteLines` 4, `coverCaptionLines` 3 (un título de cuatro o cinco palabras no termina en «…» con el Duo cerrado), `CoverArt.titleLines` 4, `Reader.slitContextLines` 2.
- `Emphasis.panelShade` (0,12): el velo de la otra página cuando un panel ocupa una, siempre sobre `Theme.shade`.
- `Reader.minLineEms` 16: lo más angosta que queda una columna del libro (unas 35 letras); `Reader.pageEm` 16: la letra del libro antes de tu tamaño (16 px de la página web), que «Aa» escala; `Reader.justifyMinEms` 20: desde qué ancho de columna se justifica el libro; `Reader.fontScales` 0,8…1,6 y `Reader.fontScaleStep` 0,1: los tamaños de la letra en «Aa»; `Reader.followAttempts` 3: cuántas veces sigo al libro que cambió de carpeta mientras bajaba de iCloud, antes de abrirlo; `Reader.nextZone` (`1 − edgeZone`): desde dónde tocar pasa la hoja.
- `Lists.coverDownloads` 24: cuántas portadas se bajan como mucho para llegar a `coverOptions` distintas.
- `Motion.cascade(_:)`: el retraso de la fila `n` al entrar (`enterDelay + stagger × n`), la única cuenta de una cascada.
- Pesos de letra con nombre (`.bodyStrong`, `.bodyMedium`, `.subheadlineStrong`, `.footnoteStrong`, `.captionStrong`… y sus `Medium`): nunca `.footnote.weight(…)` en una pantalla.

### Portada tipográfica (`Theme.CoverArt`)

La portada que se dibuja para un libro sin imagen se escala con su ancho: cada medida
es una fracción de ese ancho (`inset` 0,09 · `title` 0,14 · `author` 0,07 · `spine` 0,05 ·
`ribbon` 0,065 …), así se ve igual en una fila de 40 pt y en la ficha de 168 pt. Si la palabra más larga del título no cabe, su letra baja por `titleScales` (1 · 0,9 · 0,8 · 0,7) antes que partirse. Sus
esquinas son `Radius.cover` (4), las cuatro iguales. Su sombra es más fuerte en modo oscuro (`shadowDark`, `crispShadowDark`,
con `Theme.shade(_:dark:)`): sobre el papel casi negro la de siempre no se veía.
En la Mesa las portadas son nítidas (`crispCovers`, ME-1): un filo de media línea (`crispEdge`) y una sombra larga y tenue (`crispShadow`, `crispShadowRadius`, `crispShadowY`) en vez de la sombra de objeto.

### Identidad

Neoclásico mínimo: del mundo grecorromano solo las mayúsculas romanas, el
interpunto «·» y el aire. El gabinete (el portaetiquetas de latón de un cajón)
vive en el ícono; en la app solo queda su color. Verde con mesura: la acción
principal oscura y, como mucho, **un** ícono de acción en verde por pantalla (`AccentIconButton`).
El modo oscuro se queda neutro; solo cambia el verde.
Ícono en `App/Resources/Assets.xcassets/AppIcon.appiconset`: verde fichero
(claro), tinta (oscuro) y tintado; los PNG se generan desde el diseño del lienzo.

### Tipografía (`Font`)

| Token | Fuente | Uso |
|---|---|---|
| `.screenTitle` | New York `Letter.screenTitle` (30) medium, crece con el tamaño de texto (`.screenTitleFont()`, y `UIFont.screenTitle` en los títulos grandes del sistema) | Título de pantalla |
| `Letter.fixedShapeLargest` | Hasta `.xxxLarge` | Tope de la letra dentro de una forma de 44: `roundInGlass`, `glassCircle`, `IconButton`, `AccentIconButton` |
| `Letter.drawingLargest` | `.large` | Los dibujos de Ajustes (`SettingsArt`) no crecen: lo que dicen está en sus filas y en VoiceOver |
| `Letter.readerChromeLargest` | `.accessibility1` | Tope de lo que flota sobre el libro (tarjeta de abajo, barra de lo elegido, tarjeta del subrayado) y de lo fijo al pie de una lista (`BottomBar`): con AX5 tapaba casi media página |
| `Letter.fieldLargest` | `.accessibility2` | Tope de la letra de un campo de un renglón (`SearchField`): con AX5 lo escrito se leía «Cortá…» (ronda 3 del Duo, A31) |
| `Letter.headerLargest` | `.accessibility1` | Tope de los rótulos y controles de una lista (`CapsText`, `SectionLabel`, `FilterBar`, `SortMenu`, `LetterJumpMenu`) y del encabezado de la Mesa: con AX5 llenaban la pantalla y no se veía ningún libro, y la fecha salía más grande que «GABINETE». Con letra AX, la Mesa pone el título y su botón antes que la portada (ronda 5, A5) |
| `.bookTitle` | New York 28 medium | Libro protagonista (Mesa, ficha), el tiempo de una sesión («28 min de lectura»), títulos de estado vacío |
| `.bookTitleShort` | New York 22 medium | Lo mismo en una ventana baja (ficha, Mesa, «Sesión terminada» y las cifras de `StatTrio` del Duo cerrado acostado; ronda 10, A21): con 28, un título largo junto a la portada se cortaba en tres palabras (ronda 8, A13) |
| `.rowTitle` | New York 17 | Títulos en filas, citas |
| `.quote` | New York 17 itálica | «Donde lo dejaste» |
| `.prose` | New York 16 | Sinopsis |
| `.code` | SF Mono 16 | Bloques de código de una nota (`NoteBody`), con sus renglones |
| `.brandMark` | Cinzel 16, espaciado `Tracking.brandMark`, hasta `Letter.brandLargest` (AX2) | «GABINETE» en la Mesa y en la tarjeta para compartir |
| `Tracking.caps` | 1,6 de espaciado en versalitas de texto | La fecha de la Mesa, «DONDE LO DEJASTE» |
| `Tracking.none` | Sin espaciado: las cifras y el «Nº» dentro de un rótulo en versalitas (`SectionLabel`), que con el espaciado del rótulo se leían sueltas (ronda 6) | «Nº 3» en el rótulo de una serie |
| `.sectionLabel` | Cinzel 12 medium, mayúsculas, `Tracking.sectionLabel` | Rótulos de sección |
| `.statusLine`, `.fieldHint` | SF 15 y SF 13 | La franja de estado al pie de una ventana de la Mac y la pista bajo un campo: la Mac no escribe `.font(.subheadline)` a mano (P3) |
| `.sectionFigures` | SF 12 medium, cifras del mismo ancho | Las cifras dentro de un rótulo romano (`SectionLabel`): «Nº 12» |
| Sistema | SF (`.body`, `.subheadline`, `.footnote`, `.caption`) | Toda la interfaz |
| `.icon`, `.largeGlyph`, `.badge`, `.hubLetter` | SF para íconos: de botón, grande, insignia chica (12 desde P3; antes `caption2`, 11) y la letra del centro de Apariencia | Íconos |
| `.rowTitleMedium`, `.rowTitleStrong`, `.iconMedium` | New York 17 con peso; ícono con trazo medio | Un valor o la primera fila que manda; saltar 30 s en el reproductor |
| `strongWeight()`, `strongWeight(_:)`, `mediumWeight()` | El peso dentro de un texto armado de piezas o de un botón que hereda su letra; lo que confirma una hoja («Guardar cambios», «Usar esta portada») va en seminegrita y salir no (ronda 6, A42) | «1 248» en la muestra del pie, «Guardar la nota», «Guardar cambios». Nunca `.fontWeight(…)` ni `.rowTitle.weight(…)` a mano (ronda 3 del Duo, C23: el patrón no los veía) |

Regla de oro: **New York para lo que es del libro, SF para la interfaz, Cinzel
solo para la marca y los rótulos** (nunca para títulos de pantalla ni texto
largo). Cinzel (OFL) va en `App/Resources/Fonts`.

### Movimiento (`Theme.Motion`)

`standard` (snappy 0.25 s) para cambios de estado; `press` (0.15 s) al tocar; `select` (resorte corto) al elegir una opción;
`sheet` (0.35 s) cuando una hoja cambia de alto; `hintRepeats` (3): las veces que se mueve una pista que enseña un gesto; `exit` (0.12 s): lo que se va, se va rápido y antes de que lo demás
se acomode; lo que entra espera `enterDelay` a que se abra su lugar, en cascada (`stagger`), y queda quieto en `enterSettle`;
`equalizer(alto)` para las barras de audio sonando (cada una a su ritmo).

## Componentes (`Design/Components/`)

| Componente | Qué es | Dónde |
|---|---|---|
| `.screen()` | Receta de pantalla raíz: papel, sin barra de navegación, destinos de libro y serie | Mesa, Biblioteca, Cuaderno |
| `.formScreen()` | Receta de formulario: el papel de la app de fondo (`formPaper`: dentro de Ajustes, su papel hondo, también en el lomo y la franja a medio abrir; ronda 11, C6 y C14), no el gris del sistema; las tarjetas en el margen de toda la app (`gutter`), no en el de iOS, y fuera de las franjas del sistema a cada lado (`FormMargins`: en la página derecha del Duo abierto la tarjeta de Readwise quedaba bajo la ✕ y la columna de la hora, D-10C), así el título de la hoja, sus botones y sus tarjetas tienen una sola orilla y nada brinca al entrar de Ajustes a una conexión (ronda 8, A18, A19, A30); el rótulo y la nota de cada sección con `.formEdge()`, a la orilla de su tarjeta, alineados con el título (solo lo de dentro de la tarjeta lleva sangría: un formulario tiene dos márgenes, no tres; ronda 5 del Duo, A16; antes de iOS 26 `.formEdge()` no cambia nada y quedan con la sangría de iOS); botones en tinta (regla 1) y los interruptores prendidos en verde (`AccentSwitchStyle`) | Conexiones, Reglas, Editar datos, Buscar con otros datos |
| `.pushedScreen(título)` | Receta de pantalla empujada u hoja: papel, título en línea, controles del contenido en tinta (interruptores en verde, `AccentSwitchStyle`); los botones de la barra de vidrio, en tinta como en iOS 26. `bar: false`: una hoja sin barra que se cierra con la ✕ de su encabezado (Ajustes, UX-6b) | Ficha, serie, nota, Diario, Por revisar, Lector › herramientas, Sesión, Llevar a una nota, Traer de Calibre, Bienvenida |
| `.inlineTitle(título)` | Título de la barra, siempre a la izquierda y en la serif de los títulos (`inlineLarge`, que iOS pone en su renglón bajo la barra); sin título, la barra de un renglón, sin guardar el lugar del grande (ronda 7, A7 y A13): centrado, iOS lo ponía al centro acostado y a la izquierda de pie (ronda 5, A18; ronda 6, A21, B13), y dentro de un botón de la barra lo cortaba en «Do…» (ronda 6, A5). Lo usan `.pushedScreen`, los formularios empujados y las herramientas del libro | Lo empujado con `.pushedScreen(título)` (Diario, una sesión), herramientas del libro |
| `.sheetTitle(título)` | Título de una hoja con dos botones de texto en la barra: va debajo de ellos, en grande, porque en medio no cabe (UX-3a). En `.pushedScreen` es `sheet: true` | Editar datos, Buscar con otros datos, Portada |
| `.question(título)` | Toda pregunta antes de hacer algo: un aviso al centro con la acción y su botón para quedarse a la vista (regla 7). `confirmationDialog` no: en iOS 26 sale como globo y esconde ese botón (auditoría 8) | Borrar una nota o un estante, desconectar, ordenar, mover el Gabinete, lotes de Por revisar |
| `.screenContent()` | Margen `gutter`, aire `screenTop`/`screenBottom` (en una ventana baja, `Space.l` arriba), tinta; el texto en el renglón cómodo (`ReadingColumn`; `wide: true` en Mesa, Biblioteca y cada página de un `Spread`, donde mandan las portadas o la página ya mide lo suyo) | Todo contenido con scroll |
| `WindowLayout` · `.measuresWindow()` | La forma de la ventana (del paquete, con su prueba): el pliegue (la división que da iOS, `ReservedRegion` `.division`: Apple dice dónde está la bisagra), si es baja (`Window.shortHeight`) y si el sistema ocupa una franja a un costado. La miden la raíz de las pestañas, el libro y la bienvenida; ninguna pantalla pregunta qué aparato es y si la bisagra está a medio abrir (`halfOpen`, la división activa; con el pliegue de lado a lado es `tabletop`: arriba se ve, abajo se toca, R2-D4-B) | Duo cerrado y abierto, iPhone acostado |
| `Spread` | El pliego: lo principal y su acompañante, separados por `Space.spreadGap` (o `gap: Space.deskGap` en la Mesa), una bajo otra en un iPhone de pie (como siempre), lado a lado en una ventana baja (`Window.sideBySideShare`) y cada una en su página con el Duo abierto y acostado, nunca sobre el lomo; con el Duo abierto y de pie, una bajo otra en un solo desplazamiento, como en el iPhone: en dos mitades eran dos pantallas pegadas y lo de arriba se cortaba en el pliegue (la Mesa, M-2; la ficha junto a la lista tapaba su título y su autor, 1 dic 2026); solo a medio abrir lo principal va arriba del pliegue y su acompañante abajo, al pulgar, cada mitad con su desplazamiento (`WindowLayout.halves`, ronda 7, B6, B7, B9), y ahí la ficha pone la portada chica junto al título, como la Mesa, para que título, autor y «Seguir leyendo» quepan arriba del pliegue. Lo que se lee de un vistazo va así: en la bienvenida la pregunta y su respuesta (acostado, el botón se ve sin desplazar; abierto de pie, el primer paso lleva sus dos frases con el título y no deja un título solo arriba, ronda 6, B17), en el Diario la gráfica y sus libros. Con `footer:`, lo que se queda fijo al pie de la respuesta (`BottomBar`): al pie de la pantalla si van una bajo otra, al pie de la segunda parte si no. La Mesa lo usa de pie; abierta y acostada, Mesa en las dos páginas (M-1) | Mesa de pie, ficha, bienvenida, Diario |
| `ReadingColumn` · `.readingColumn(prose:)` | El renglón cómodo: unas 68 letras del texto normal (`Size.readingLine`), que crecen con el tamaño de texto de iOS, pegado al margen izquierdo; si cruzaría el pliegue, se queda en la página izquierda. La prosa (`prose: true`, también `.screenContent(prose:)`: una nota) se queda siempre en él, también acostada (ronda 7, A16). En una ventana baja sin pliegue, o una sin pliegue que no pasa de 680 de ancho (una hoja con el Duo abierto de pie dejaba 100 pt vacíos a la derecha, ronda 6, B8), llega hasta `Window.shortMeasure` (680): el Duo cerrado acostado va de orilla a orilla y el encabezado tiene una sola orilla derecha (ronda 4, A18), pero la prosa de un iPhone grande acostado no corre 800 pt (ronda 5, C2). Lo mismo con el pliegue de lado a lado (el Duo abierto de pie o a medio abrir): todas las pantallas llegan a la misma orilla derecha (ronda 5, B14). En la Mac no cambia nada | `.screenContent()`, `.formScreen()`, nota |
| `.sidePanel(isPresented:)` · `.sidePanel(item:)` · `SheetDismiss` · `PanelClose` · `PanelIdealHeight` | Una hoja que, con el Duo abierto y acostado, se abre en una página (la otra a la vista, atenuada; tocarla cierra) y nunca sobre el pliegue; abierto de pie (y a medio abrir sobre la mesa), en una mitad con la otra atenuada: lo que se escribe («Editar datos», «Llevar a una nota», buscar en el libro, Readwise, los paneles de Por revisar: `typing:`) en la de arriba, con el teclado abajo como una laptop, y lo demás («Portada», «Aa», las herramientas, «Sesión terminada») en la de abajo, al pulgar; si su contenido no cabe en esa mitad, dice su alto (`PanelIdealHeight`) y sube sobre el pliegue lo necesario en vez de desplazarse («Aa», 1 dic 2026) (ronda 7, B8: cruzaban el pliegue como hoja; ronda 8, C1 y C3: en la de abajo el teclado tapaba lo que escribías); Ajustes ocupa la ventana como su propio pliego (B4). A medio abrir, lo que se escribe va arriba con sus botones («Guardar cambios», «Buscar con estos datos»): abajo va el teclado, como en una laptop, y la franja de R2-D7-B quedaría bajo él (ronda 9, C5). Quien lo abre no tiene que cruzar el pliegue: abierto desde la lista de abajo o desde «Sesión terminada», el panel sube a la raíz y va en su mitad (ronda 9, C1 y C2). Cada panel con un campo lo dice con `typing:` (`testEveryPanelWithAFieldSaysTyping`). Lo decide `PanelPlacement` (del paquete, con su prueba, `PanelPlacementTests`); en lo demás, la hoja de siempre. Abierto desde una pantalla empujada (la ficha en lista | detalle), sube a la raíz (`PanelHost`): encima de la ficha iOS regresaba a la lista. Lo de adentro se cierra con `SheetDismiss`, no con `dismiss`. Lo que sube lleva el ambiente de quien lo abrió y se actualiza mientras está abierto; para VoiceOver es modal, toma el foco y se cierra con el gesto de escape; el velo es `Theme.shade` a `Emphasis.panelShade`; con `paper:` conserva el papel del libro («Aa»). Una hoja es otra ventana (`.sheetWindow()`, `WindowLayout.ownWindow`): no hereda el pliego ni la mitad de quien la abrió (Ajustes de pie como hoja se partía en dos, ronda 4) | «Aa», herramientas, Resumen, Editar datos, Portada, Ajustes |
| `bridgeBelow` · `panelCovers` · `BridgeGap` · `.pinnedFooter` · `SpreadFooter` | A medio abrir sobre la mesa (R2-D7-B), lo que abres arriba baja sus botones («atrás», la acción, el pie de un `Spread`) a la barra de abajo de su pila, que el pliego pone en una franja de `Size.bridgeBar` bajo el pliegue; `BridgeGap` (en las tres recetas) deja libre el lomo sobre esa franja, y también el alto de la franja si la pantalla no trae botones abajo (ronda 7, C4); Ahí van también «Empezar a leer» de la ficha y la ✕ de Ajustes (ronda 7, C3 y C5). `BridgeGap` usa relleno y no margen seguro: lo que se desplaza pasaba bajo el margen y se veía sobre el pliegue y bajo la franja (ronda 8, B1 a B3). La Mesa no tiene franja (su mitad de abajo es tu semana): a medio abrir, su «Empezar a leer» va primero en la mitad de abajo, sobre «Esta semana» (ronda 8, B9; ronda 9, C14). Una hoja o un panel, subido a la raíz o en su página, no lo heredan (ronda 6, C1, C19; ronda 7, C6). Mientras un panel tapa a quien lo abrió, la franja no ofrece sus botones (`panelCovers`, que cada botón de la franja lee): ofrecía «Editar» de una ficha que no se veía (ronda 9, B2 y B9; con `.toolbar(.hidden)` seguían asomando, ronda 10, B3 y B9). Un botón fijo al pie de una pantalla va con `.pinnedFooter`, que a medio abrir lo baja a la franja como el de un `Spread` (ronda 9, B5). Una pantalla de toda la ventana (el Diario) deja el «atrás» de iOS arriba: abajo van las pestañas y ahí no se veía (ronda 9, B3; ronda 10, B4). Lo que se empuja con `navigationDestination(isPresented:)` suma su lugar en `foldDepth`, o en un pliego se cree la primera y no trae «atrás» (ronda 9, B4) El «atrás» que baja a la franja va a su izquierda, nunca solo al centro (ronda 12, B7); Por revisar pone ahí todas las acciones de su lista, no solo «Mantener» (ronda 12, B6). | A medio abrir: ficha, nota, Ajustes, Diario, Por revisar |
| `PanelPaper` · `PanelCloseBar` · `CarriedEnvironment` · `CarriesEnvironment` · `CardShade` | El papel de un panel que no es el de la app («Aa» en Noche); la ✕ de un panel, a la orilla de su página dentro del área segura (en Ajustes, también en Reglas o una conexión abiertas en la página derecha, que no tienen «atrás»: `settingsPages(closing:)`, ronda 6, B6); lo único que lleva del entorno de quien lo abrió lo que sube a la raíz: su letra y su idioma (`CarriesEnvironment` lo aplica; `CardShade` es el velo bajo un aviso o un globo en su página, en `Layout+Alerts.swift` desde P3) (con el entorno entero se llevaba su `dismiss` y su modo de color) | «Aa», Editar datos |
| `.pageAlert` · `.pagePopover` | El aviso o el globo de una página: en un iPhone, el del sistema; con el Duo abierto y acostado, al centro de la página de quien lo abre (`AlertCard`, `Size.pageCard`), nunca sobre el pliegue. Un `.sheet`, `.alert`, `.confirmationDialog` o `.popover` suelto lo prueba `testFitsLargeTextAndFingers` | Nota del pasaje, guardar y renombrar estante, elegir el pie |
| `.keepsDraft(_:as:)` · `PanelDraft` | Lo que escribes en una hoja vive fuera de ella: al doblar o desdoblar la hoja se vuelve a armar y lo recupera | Editar datos, Ligar nota, herramientas del libro |
| `.keepsScroll()` · `ScrollMemory` | La lista recuerda dónde ibas cuando el pliego la vuelve a armar (al doblar o desdoblar) | Biblioteca, Cuaderno, Buscar, Ajustes, cada página de un `Spread` |
| `NativeSplit` · `.openedPage()` · `InsideFold` · `FoldPlaceholder` · `FoldListPlace` · `FoldLink` · `FoldPicker` | La lista | detalle de Apple (`NavigationSplitView`) para la raíz de Biblioteca, Cuaderno, Buscar y Ajustes (D-9B y D-10C, 1 dic 2026: dejamos nuestra pieza, `FoldSplit`, y se quitó con su regla). iOS decide cuándo van dos columnas (`horizontalSizeClass` ancho: el Duo abierto, acostado, de pie o a medio abrir) y en una columna (un iPhone, el Duo cerrado) es la pila de siempre: con la pieza de Apple plegada, volver de un libro dejaba el aviso «Elige un libro». La lista mide su página (hasta el pliegue, o la mitad si no hay pliegue de arriba abajo: `listWidth`) y la derecha acepta medir `Window.minPage` (si no, iOS encogía la lista a 320 pt o la ponía encima de la ficha, atenuándola). La lista va en su propia pila que nunca crece: lo que se toca en ella reemplaza la derecha, y si ya estaba abierto ahí no se queda también en la lista (la nota salía en las dos páginas, D-10C). Todo lo que se abre a la derecha lleva `.id(...)` y `.openedPage()`: cambia de verdad al tocar otra nota o ajuste y no trae el botón de esconder la lista (`testOpenedPagesChangeAndHideTheListButton`). `opens:` (la ficha del libro que lees o tu nota más reciente al llegar), `listing:` (la derecha vuelve a su aviso si cambia el filtro), `FoldBack` y las barras de iOS. Lo que depende del pliego se lee adentro con `InsideFold`; el aviso de la derecha dice dónde está la lista (`FoldListPlace`). Abierto de pie, la lista y lo abierto van lado a lado, no arriba y abajo como antes (`testListsUseAppleSplit`, `testListReachesTheFold`). Las filas de la lista abren con `FoldLink` (que usa `FoldPicker`), no con `NavigationLink`: con el Duo abierto, la lista empujaba lo tocado un instante y se veía una pantalla gris a la izquierda (1 dic 2026, `testFoldListsNeverPushThemselves`) | Biblioteca, Cuaderno, Buscar, Ajustes |
| `FoldKeep` · `Kept` | Lo que una pantalla empujada tiene abierto (una hoja) y lo que escribe en ella (`.sidePanel(keep:)`) vive en el pliego, no en la pantalla: al doblar, la ficha se rehace y «Editar datos» sigue abierto y escrito. Sin nada empujado, se olvida | Ficha (Editar datos, Portada), Encontrados |
| `FoldTrail` · `FoldBack` | El «atrás» de lo empujado dice a dónde vuelve: cada pantalla anota su nombre en su lugar de la pila, también fuera del pliego, así al pasar de una pila a la otra no dice «la pantalla anterior» | Página derecha de un pliego |
| `LargeSheetTitle` | El título grande de una hoja: siempre bajo la barra, en el margen de la app (`gutter`) y en la letra de los títulos, en todas las ventanas. Con una franja del sistema al costado (Duo cerrado) iOS escondía el suyo; donde sí lo dibujaba, iba en su propio margen, antes que el contenido: dos orillas (ronda 6, A25, A27). En la página derecha del pliego abierto baja a la altura del título de la lista, y pinta el papel de quien la abre (ronda 12, B2, B3) | Editar datos, Elegir portada, Traer de Calibre |
| `DotLine` | Partes unidas con « · » en un renglón; si no caben, una bajo otra y sin el punto (nunca un «Fundación ·» colgando) | Serie de la ficha |
| `GuideBand` | El renglón de la lectura guiada con su página: con dos páginas, la penumbra cubre también la otra | Lector |
| `.bookBars()` · `.tabPage()` · `TabItem` · `PanelCoversKey` | Las barras del iPhone Duo (1 dic 2026, como Al Día; reemplaza T-1): las pestañas son la `TabView` de iOS sin modificar. Abierto y acostado, iOS 27.1 las pone en su columna a la derecha con la hora; de pie, abajo. Nada las apaga salvo el libro (`bookBars()`, L-3): ahí la columna vaciaba la página derecha, y abierto el libro va sin hora para no recorrerse al tocar. Ninguna página reserva el ancho de esa columna, y la lista partida llega al pliegue. `.tabPage()` esconde la barra mientras un panel tapa una página (`PanelCoversKey`). Cada salida de una barra es la ✕ o la flecha con su nombre (`CloseButton(style: .bar)`, un `Label`): un botón de solo texto no pasa a la columna | Las cuatro pestañas y el lector |
| `ScreenHeading` | Título serif + acciones a la derecha y una línea finísima debajo (SD-3); sus acciones son `IconButton` o `AccentIconButton` (en una hoja, su `CloseButton`), y con la letra más grande bajan bajo el título (SD-4). En su renglón y en el margen de la lista, también en una pantalla empujada: como título de la barra iOS no lo ponía junto al «atrás» sino en un renglón grande propio (ronda 7, A24); en una ventana baja (el Duo cerrado acostado, a medio abrir), una pantalla empujada lo lleva junto al «atrás», como texto sin cápsula, y sus acciones en su renglón: el «atrás» y el título en dos renglones dejaban una o dos filas (ronda 8, A4; no con la letra más grande), entero hasta la mitad de la ventana (`barTitleShare`) y de ahí con «…» (`IdealWidthUpTo`: iOS le ofrecía casi nada y quedaba «P…», ronda 8, C7; no mira lo que ofrece la barra porque a su lado solo va la flecha del «atrás», sin nombre, y sus acciones van en su renglón); Buscar con el campo al pie no lo lleva en una ventana baja ni con la letra más grande: el campo dice «Buscar» (A11); con la letra más grande, además, su enlace al estante va después de los libros, que si no quedaban fuera de la pantalla (ronda 9, A1; ronda 10, C13). Sin título (solo su ✕, la derecha de Ajustes) VoiceOver no lo anuncia (ronda 6, C11) | Biblioteca, Cuaderno, Buscar, Ajustes |
| `AdaptiveStack` | Lo que va lado a lado y, con la letra de accesibilidad de iOS (AX1–AX5), uno bajo otro; con el tamaño de siempre y en la Mac es el `HStack` de antes (SD-4) | Encabezados, conteo y orden, nombre y campo, opciones en fila, tarjeta y barras del lector |
| `SwipeRowAction` y `.swipeableRows()` | Lo que aparece al deslizar una fila de una lista con papel (iOS 27, `swipeActionsContainer()` de Apple): borrar en el rojo del sistema y pregunta antes; lo demás en el gris de los campos, con el dibujo en tinta. Repite lo que ya ofrece la fila o su pantalla (toque largo, «Editar»), nunca algo que solo exista ahí | Notas y subrayados del Cuaderno |
| `IconButton` | Ícono de acción en tinta que se toca en 44 aunque se dibuje chico (`.sizeTarget()`) | Engrane del Cuaderno, lista o portadas de la Biblioteca |
| `PrimaryButton` | Acción principal en `action`, oscura en los dos modos, con filo finísimo (una por pantalla) | «Seguir leyendo», «Leer», estado vacío |
| `TextAction` | Acción de texto en tinta, que se toca en 44 (las acciones no van en verde); con `systemImage:` cuando va sola sobre una lista, donde sin dibujo se leía como un rótulo («Elegir varios», «Completar los muy probables»; ronda 10, A25) | «Darlos por buenos», «Ver los N subrayados», «Borrar recientes», «Crear nota» |
| `BottomBar` | Lo que se queda fijo abajo de una lista mientras eliges, sobre el papel con su línea finísima arriba (`safeAreaInset`): al final de una lista larga no se veía. Su letra tiene tope (`Letter.readerChromeLargest`): con AX5 llenaba media lista. Lleva más aire abajo (`l`) que arriba (`s`): el botón quedaba a 8 pt de las pestañas (ronda 6, A18). En una página junto a otra (`inPage`), su línea va de margen a margen de la columna, no de orilla a orilla de la página (ronda 5, A9; ronda 6, A19) | «Mantener los datos de N libros» en Por revisar › Elegir varios; el campo de Buscar con el Duo cerrado (R2-D6-B) |
| `BarButton` | Botón de texto de la barra («Dejar como está», «Guardar cambios»), en tinta: iOS los pintaba de verde | Toda barra con texto |
| `.fitsSheet(content:)` · `.measuresSheet(_:)` | Una hoja que no va a todo lo alto abre a la altura de su contenido (más su barra), sin espacio muerto abajo, y se puede subir a todo lo alto; con la letra más grande abre a todo lo alto. Ninguna hoja abre a media pantalla fija: «Sesión terminada» dejaba un tercio vacío bajo sus botones (ronda 7). En su página (un panel), la hoja no mide su contenido: sus botones van al pie, en `BottomBar` (ronda 8, A10). «Aa» tiene la suya, que además crece animada Sin sumar la raya de inicio: a media altura iOS 26 deja la hoja flotando sobre ella, y sumarla dejaba 100 pt vacíos bajo los botones del resumen (ronda 12, A2). | «Sesión terminada», «Llevar a una nota» |
| `SheetActions` · `.sheetActions(leave:confirm:)` · `SheetAction` | Las dos salidas de texto de una hoja: con la letra de siempre en la barra; con la de accesibilidad la de salir se queda arriba y la otra baja entera a `BottomBar` (`PrimaryButton`), porque iOS la guardaba en su «•••» (auditoría 3). Desde iOS 26, la que confirma va en la cápsula llena del color de la acción (`Theme.action` con la letra `Theme.onAction`, la de `PrimaryButton`; `.glassProminent`, como el «listo» de iOS 26) y la de salir en la clara; antes, en negrita: con la misma cápsula solo las distinguía la letra (ronda 8, A20). Ninguna hoja pone dos botones de texto en su barra a mano | Editar datos, Buscar con otros datos, Portada |
| `ButtonPair` | Botones de texto lado a lado del mismo ancho y en un renglón; si alguno no cabe entero en su parte, uno bajo otro (nunca uno partido en dos junto a otro de un renglón, auditoría 3) | Sesión terminada |
| `ScreenAction` | La acción de una pantalla en su barra («Editar», «Guardar la nota», compartir): a la derecha; en el Duo cerrado de pie, junto al «atrás», porque iOS pone ahí la hora en el mismo renglón (`clockInBar`, ronda 5, A7). Ninguna pantalla usa `.primaryAction` por su cuenta. A medio abrir baja a la franja bajo el pliegue, salvo mientras escribes (`typing:`, la nota: abajo va el teclado) y salvo que un panel tape la pantalla (`panelCovers`) (ronda 10, C3; ronda 11, C13) | Ficha, nota, estante, sesión |
| `BarMenu` | El menú de la barra de una pantalla («Editar»), en tinta: iOS lo pintaba de verde | Ficha, nota, estante |
| `AccentSwitchStyle` | El interruptor prendido en verde (lo tuyo) dentro de una pantalla en tinta; lo ponen las recetas | `.formScreen()`, `.pushedScreen()` |
| `UndoNotice` | Lo que acabo de hacer en lote, en una línea, con «Deshacer» a la derecha (abajo con la letra más grande) y una línea finísima debajo (UX-5). `floating` (y `.undoNotice(_:)`): flota abajo en vidrio unos segundos (`Theme.Motion.undoWindow`) tras borrar un libro o quitar un subrayado (B2) | Por revisar, borrar un libro, quitar un subrayado |
| `CapsText` | Versalitas de interfaz: mayúsculas chicas, espaciadas (`Tracking.caps`) y con cifras exactas. Toda versalita sale de aquí | Fecha de la Mesa, conteos, rótulos |
| `SectionHeader` | Rótulo de sección: `CapsText` y una línea finísima hasta la orilla; a la derecha, opcional, una acción de texto o un ✕ (`CloseButton`), que nunca se parte en renglones: si no cabe, baja a su propio renglón (`testFitsLargeTextAndFingers`). El único rótulo de sección de la app (regla 3) | «Donde lo dejaste», secciones de la ficha y de Por revisar, vacíos, Sesión |
| `CountLine` | El conteo de una lista en versalitas y, a la derecha, cómo se ordena; con la letra más grande deja su aire bajo los filtros. Todo conteo de una lista sale de aquí | Biblioteca, Cuaderno, serie, estante |
| `SortMenu` | Menú para elegir el orden, en versalitas de tinta con su flecha | Biblioteca, Cuaderno › Subrayados |
| `ToggleRow` | Interruptor en una fila de libreta (`Size.row`), en verde | Ajustes › Lectura |
| `FieldRow` | Campo de texto en una fila: nombre a la izquierda, lo escrito a la derecha en tinta, sobre su fondo de campo (`Theme.field`): sin él la pista se leía como el valor de una fila (ronda 6, A49) | Ajustes › Clave de Google Books |
| `LabeledField` | Campo de un formulario con su nombre arriba aunque ya tenga valor, y la pista adentro (UX-3a); en la Mac, con su borde (sin él se leía como texto fijo) | Editar datos (iPhone), Reglas |
| `.oneLine()` | Un renglón que termina en «…» si no cabe (regla 9): todo campo de la ficha de la Mac | Ficha de la Mac, juntar en la Mac |
| `.spaced(_:_:)` | Letras espaciadas solo si la escritura lo aguanta (`String.isSpaceable`): el árabe y el hebreo van juntos (UX-1c). Todo espaciado sale de aquí | `CapsText`, `SectionLabel`, `BrandMark`, portada tipográfica |
| `HelpText` | Ayuda de una línea bajo una sección; lo largo detrás de «Más» (AJ-2) | Ajustes |
| `StatusDot` | Punto lleno en verde (conectado, pendiente) o hueco en gris | `LinkRow` |
| `PageSwatchPicker`, `PageTone` | Elegir entre hojitas de papel que se ven como el resultado; la elegida con filo verde (AJ-1) | Ajustes › Apariencia |
| `SettingsCard` · `formPaper` | Ajustes (AJ-D): rótulo en `CapsText`, tarjeta `card` con borde `track` sobre el papel hondo (`sunken`), su dibujo arriba y sus filas abajo; la ayuda (`HelpText`) debajo; el rótulo y la ayuda a la orilla de la tarjeta, como los de un formulario (ronda 10, A6). Sus páginas (Readwise, Reglas, Traer de Calibre) van sobre el mismo papel hondo (`formPaper`, ronda 10, A7); también bajo su título (las recetas de pantalla, el título grande de una hoja y `BottomBar` pintan `formPaper`; ronda 12, A6 y B2), el lomo del pliego (`NativeSplit` pinta `formPaper`) y los paneles que se abren en una página (`SidePanel` hereda `formPaper` cuando no trae su papel; ronda 11, B2 y B8) | Ajustes |
| `SettingsArt` | El lugar del dibujo de una tarjeta: `Size.settingsArt` (150) de alto, en papel, con una raya abajo | Ajustes |
| `ReadingArt` | Lectura: una hoja con renglones (`Size.artPage` 200 × 124, `artLines`), el contador de palabras y la tarjetita del resumen (`Size.artSummary` 118 de ancho, corrida `artSummaryShift` 48 a la derecha de la hoja, entera dentro del dibujo y sin pisar el contador, ronda 4); apagas uno y se va del dibujo (AJ-6) | Ajustes › Lectura |
| `BookDataArt` | Datos de los libros: libro sin datos → la fuente → el libro con portada y sinopsis | Ajustes › Datos de los libros |
| `CabinetArt` | Tu Gabinete (TG-1): la carpeta por dentro como en el Finder; arriba dónde vive (este iPhone, iCloud Drive con sus carpetas, otra carpeta) y adentro Biblioteca y Notas con sus cifras | Ajustes › Tu Gabinete |
| `CloudTripArt` | IC1: este aparato, iCloud y el otro; un libro viaja de uno a otro una sola vez al aparecer (quieto en la nube con Reducir movimiento) | Bienvenida › ¿Dónde vive tu Gabinete? |
| `EmptyShelfArt` | Un estante con el hueco de tu libro, que entra una vez (quieto con Reducir movimiento) | Biblioteca vacía |
| `CloudShelfWaiting` | CL1: tres libros que aparecen uno por uno, una barra que avanza debajo y la frase de lo que pasa, mientras baja tu biblioteca de iCloud (quieta con Reducir movimiento) | Mesa y Biblioteca mientras baja |
| `FirstDownloadArt` | La nube, una flecha que baja tres veces hacia tu aparato (quieta con Reducir movimiento) y lo que pesa | Lector y cómic, al bajar de iCloud |
| `ConnectionsArt` | Conexiones: tu Gabinete al centro y un hilo a cada servicio, verde al conectarlo | Ajustes › Conexiones |
| `Colophon` | La firma al final: «GABINETE», una línea corta y la versión (AJ-3) | Ajustes |
| `BookmarkRibbon` | La cinta verde del marcador colgando de la esquina de la hoja | Lector, en páginas |
| `BookmarkGlyph` | El ícono del marcador en 44: relleno y en verde si la página está marcada | Lector, arriba a la derecha |
| `RatingPicker` | Cinco estrellas en verde (lo tuyo); tocar la misma la quita; cada una se toca en 44 | Editar datos |
| `RoundIconButton` | Botón redondo secundario | Audiolibro |
| `FilterBar` | Opciones en texto; como pestañas de una hoja (`large`: Índice, Buscar y Marcas del libro) van en letra de cuerpo y miden `Size.toolTab` (48) de alto; la elegida en tinta con un trazo verde debajo, del ancho de su palabra y del grueso de `Size.tabMark`, que se desliza (corto quedaba bajo la primera letra con la letra grande, ronda 4); sin píldoras (SD-3). Van en un renglón; si no caben, el elegido con su menú: nunca se cortan en la orilla (UX-2b) ni se parten en dos renglones, donde el que bajaba solo («Posibles duplicados» con el Duo cerrado) parecía un subtítulo (ronda 4, A37); con la letra más grande y más de `Lists.filtersInline` opciones, también el menú, para que se vean los libros (D6-B) | Filtros de Biblioteca, partes del Cuaderno, Diario |
| `ShelfCover` / `CoverView` | Portada real o tipográfica, con lomo; una imagen que no es 2∶3 (más de `CoverArt.fitTolerance`) va en `FittedCover` | Toda portada |
| `CoverStyle` · `Ribbon` · `Windmill` | El dibujo de una portada tipográfica (su color y su figura) y sus formas | Portada tipográfica |
| `BookOpening` | El nombre compartido de la portada que se abre en el libro (la animación de abrir) | Abrir un libro desde su portada |
| `FittedCover` | Una imagen de portada entera en el marco 2∶3, sin estirarse ni recortarse, sobre sí misma desenfocada (`CoverArt.fitBlur`); toda portada que llega de fuera pasa por aquí (UX-2e) | Portadas cuadradas o apaisadas, candidatos de internet, elegir portada, Editar datos |
| `DuplicateMark` | «Posible duplicado» con su ícono (`Duplicates`, los mismos de la Mac) bajo un libro que parece estar dos veces (UX-2d); si no cabe, «¿Duplicado?», y si tampoco, solo su ícono: nunca cortado (ronda 10, B20) | Biblioteca (portadas y lista) |
| `SeriesStack` | Pila de portadas de una serie | Biblioteca |
| `CoverCell` + `CoverGrid` | Celda y cuadrícula de 3 columnas (2 con la letra más grande), y más si sobra: las que quepan sin que una portada pase de `Size.coverCellWidest` ni de `Window.coverHeightShare` del alto de la ventana (`CoverColumns`, redondea hacia arriba): en una ventana baja se ve un libro entero | Biblioteca, Mesa, Elegir portada |
| `BookRow` | Portada pequeña + título serif + detalle + extra | Lista, serie, Buscar, Cuaderno |
| `WholeWordsText` | Un título que nunca se parte a media palabra: si su palabra más ancha no cabe a lo ancho, la letra baja un paso (el tamaño de iOS, o `CoverArt.titleScales` en la portada dibujada) hasta que cabe entera, como mucho `maxSteps` pasos y nunca por debajo de `.large` desde una letra de accesibilidad; en ese piso, un renglón que termina en «…». Mide las palabras con sus marcas (la negrita de lo buscado) (auditorías 8 y 9) | Todo título de libro o de nota: portadas, filas, la ficha, la Mesa, las notas |
| `WordTailText` | Un texto con tope de renglones que, si no cabe, termina en «…» después de una palabra entera («Don Quijote de la…», nunca «…de la Manc…»): prueba el texto entero y luego con una palabra menos cada vez; `WholeWordsText` lo usa con el tope de quien lo pone y en su piso. Las copias que esconde para medir nunca deciden el renglón: la fila alineada por renglón toma el del texto que se ve (`explicitAlignment`; los resultados de buscar en el libro salían en blanco, ronda 4, A26, `testHiddenCopiesNeverSetTheBaseline`) | Filas de libro y de sesión, portada dibujada, ficha y Mesa en una ventana baja |
| `QuoteBlock` | Cita con raya de lápiz, etiqueta y nota; `hanging`: sin raya, rótulo en versalitas con línea fina y la comilla de apertura colgada en verde (ME-2) | «Donde lo dejaste» (hanging), subrayados |
| `TurnPreview` | Hoja chiquita (`Size.turnPreview`) que pasa con su estilo en bucle y la misma curva que la real (`TurnMotion`); las dos hojas se turnan, sin salto más despacio que la real (`Reader.previewPace`); la Hoja es una esquina que se dobla (`Reader.previewPause`, `previewLead`, `previewTurn`, `previewShadow`, `previewLines`) | Estilos de la hoja en «Aa» |
| `SegmentedChoice` | Opciones lado a lado; la elegida en papel sobre el carril (`Radius.control`), la marca se desliza | Páginas o Continuo en «Aa» |
| `SessionLine` | La sesión en una línea verde que abre su tarjeta | Panel del lector |
| `ScrubberBar` | Barra de avance del lector: riel fino, lo leído en tinta, perilla chica que crece al arrastrar; se toca en 44 pt de alto | Panel del lector |
| `GuideShade` | Lectura guiada, el renglón (LG-B): el papel del libro al `Reader.guideShade` (72 %) sobre todo menos el renglón que lees (solo su texto: las orillas de `Reader.textMargin` siguen en penumbra para que no asome la sombra de la página); la guía viaja con `Motion.select` | Lector |
| `LookupCard` | «Consultar» (SG-4): al elegir texto, la palabra en serif, su traducción al español con el traductor de Apple (sola si los idiomas ya están descargados; si no, botón «Traducir»), el primer párrafo de Wikipedia en el idioma del libro (`Reader.lookupLines` 5) y el diccionario del sistema; vidrio como la tarjeta del subrayado | Lector, barra de selección |
| `SlitText` | La hendidura: el pedazo que se lee en `.bookTitle`; palabra por palabra (HE-A) con su letra de enfoque en `highlight`, fija al centro; por frase (HE-B), centrado. El título del capítulo pasa solo, con su respiro, antes de la primera frase (UX-8b) | Hendidura |
| `ChapterLine` | En continuo, bajo el pie: rayita corta (`Reader.chapterLine` 64) con la tinta del libro que se llena con lo leído del capítulo; quieta (SC-C) | Pie del lector |
| `FooterPreview` | Muestra del pie: recorte chico de la parte de abajo de la página (papel, dos renglones fantasma y el pie tal cual, con su letra), sin nombre debajo (lo lee VoiceOver); filo de tinta y palomita si está elegido | Tarjeta del lector |
| `IconTile` | Mosaico chico: ícono arriba, nombre abajo (nunca pegado a la orilla: `Space.s` de cada lado); borde si está elegido; en tinta si es la acción principal. Su nombre nunca termina en «…»: va en dos renglones (`labelLines`), y los de una fila (`AdaptiveStack`) miden lo mismo con el ícono a la misma altura («Sin anim…», A-1) | Estilo de la hoja, tarjeta de un subrayado, barra de selección |
| `PaperFade` · `ClockFade` | El papel que se desvanece en una orilla: el mismo para el pie del libro (`Reader.folioFade`) y para la franja de la hora en las pantallas raíz (`Size.clockFade` 24, M-3, 1 dic 2026): lo que pasa bajo la hora se va en el papel en lugar de cortarse en seco | Lector, Mesa, Biblioteca, Cuaderno, Buscar |
| `FactRow` | Etiqueta / valor con línea fina y cifras exactas | Ficha del libro |
| `EmptyState` | `SectionHeader` con lo que falta, explicación y acción opcional con su ícono; los textos que se repiten salen de `EmptyCopy`. El vacío de un filtro dice que nada coincide (no que no hay libros) y ofrece «Ver todos los libros» (`testScreensUseCatalogPieces`) | Toda lista vacía |
| `LibraryEmptyState`, `LibraryEmptyKind` | El vacío de una biblioteca sin libros, que sigue a iCloud (auditoría 4): «Bajando tu biblioteca» sin botón mientras bajo la tuya; «Tu biblioteca no ha bajado» con «Añadir libros» y «Volver a la bienvenida» si dejé de esperar; «Todavía no hay libros» con «Añadir libros» si de verdad está vacía. En la Mac, `MacEmptyState(library:)` con la misma regla | Mesa, Biblioteca y la tabla de la Mac |
| `MacEmptyState`, `.macMainAction()`, `.macToolbarInk()` | En la Mac: el vacío con las mismas palabras (`EmptyCopy`) y el botón principal en `action`; el vacío de una sección lleva «Ver todos los libros»; los controles de la barra de la ventana van en tinta (`.macToolbarInk`), en verde solo con un filtro puesto | Tabla, ficha y duplicados de la Mac |
| `MacCell` | Una celda de la tabla de la Mac (MX-B): un renglón que se corta con «…», el título del libro en New York y lo demás en la letra de la interfaz, en tinta o secundario; en la letra de la selección (`Theme.onSelection`) cuando la fila está elegida | Tabla de la Mac |
| `.macPaper()`, `.macSidebarPaper()`, `.macWindowPaper()` | La Mac de papel (MX-B): la tabla y las listas sobre `paper` sin franjas, la barra lateral sobre `sunken` y la barra de la ventana en `paper`; los controles siguen siendo los de macOS | Ventana de la biblioteca, duplicados, Ajustes |
| `LoadingLine` | Mientras algo tarda: la ruedita chica y qué estoy haciendo, en tinta secundaria («Buscando en internet…») | Ficha, Por revisar, Ajustes, Bienvenida, Conexiones, Calibre, Lector |
| `CloseButton` | El ✕ que cierra, en 44 y con su nombre para VoiceOver («Cerrar la tarjeta»); `.plain`, `.glass`, `.inGlass` (dentro de una tarjeta de vidrio, como la ✕ del buscador del PDF) o `.bar` (en una barra, que ya pone su vidrio: nunca vidrio sobre vidrio). Con `mark: .down` es la flecha que cierra un libro, un cómic o un PDF (6 dic 2026: estaba armada tres veces). Con `mark: .back` es el «atrás» de lo empujado en la página derecha de un pliego (`FoldBack`, D13-B), de una sola pieza | Consultar, tarjeta del subrayado, lectura guiada, Sesión, Hendidura, ficha, nota, serie con el Duo abierto y acostado |
| `TitleDetailRow` | Título en tinta y su detalle en gris debajo, en una fila de libreta | Calibre, Readwise, Por revisar, Apariencia |
| `ChoiceMark` | La palomita verde de lo elegido (o el círculo vacío) | Duplicados de la Mac, opciones |
| `FormatList` | Los formatos de un libro (EPUB, PDF, AZW3…) con su tamaño: la marca en el que se abre, tocar otro lo vuelve el de leer; el que Gabinete no abre se ve apagado y dice por qué (`BookFormat.cannotOpen`) | Ficha del libro en el iPhone y la Mac (7 dic 2026) |
| `LanguagePicker`, `StatusPicker` | Elegir idioma (con su nombre: «Español») y estado de lectura (`ReadingState`) iguales en el iPhone y la Mac | Editar datos, ficha de la Mac |
| `SaveShelfAlert`, `RenameShelfAlert`, `DeleteShelfConfirmation` | Guardar, renombrar y borrar una estantería: las mismas palabras en el iPhone y la Mac. El campo del nombre empieza vacío con el nombre propuesto (o el de ahora) de pista; vacío, se queda ese (UX-7) | Biblioteca, estantería, barra lateral de la Mac |
| `.errorAlert`, `.noticeAlert` | Aviso de un solo botón: el título dice qué pasó en primera persona («No pude abrir el libro»), el botón a dónde vuelves («Volver a la ficha») | Todo aviso de error o de algo que terminó |
| `LinkRow` | Fila de libreta (`Size.row`): título, valor, flecha y línea finísima debajo; con `marked` o `status`, su punto; con `symbol`, su dibujo, que se quita con la letra más grande para que el nombre no se parta a media palabra (ronda 5, B7) | «Por revisar», Ajustes |
| `ReasonLine` | Por qué algo está apagado, en gris y entero: baja a los renglones que haga falta, también dentro de un formulario de la Mac (auditoría 7) | Ajustes, Reglas, la bienvenida, Traer de Calibre, la tabla y la ficha de la Mac |
| `ThinProgress`, `Hairline`, `LetterIndex` | Progreso, separador, índice A–Z (en tinta; la columna entera se toca y se recorre con el dedo en 44 de ancho, como en Contactos; su letra tiene tope y, si no caben las 27, enseña una de cada dos o tres, pero VoiceOver lo ajusta letra por letra por las 27; empieza debajo del conteo, la lista le deja `Space.letterIndex` y con la letra más grande no sale, `LetterIndex.shows`) | — |
| `LetterJumpMenu` | «Ir a la letra…» junto al orden: con la letra más grande el índice A–Z no cabe y este menú salta a cualquier letra con libros | Biblioteca › lista por título |
| `MiniPlayer` | Reproductor sobre el dock; escondido hasta que haya audio (`Features.audiobook`, UX-8a) | Raíz (apagado) |
| `BrandMark` | «GABINETE» en Cinzel, centrado (o a la izquierda) | Bienvenida, dentro de `DeskHeader` |
| `DeskHeader` | Encabezado de la Mesa: «GABINETE» a la izquierda, la fecha de hoy en versalitas a la derecha y una línea finísima que acaba en un trazo verde (`Size.deskMark`); MT-F, 25 nov 2026 | Arriba de la Mesa |
| `SectionLabel` | Mayúsculas romanas pequeñas (Cinzel, `Font.sectionLabel`), solo para el número y el capítulo; las secciones van con `SectionHeader` | «Nº 7» en la ficha, el capítulo sobre la tarjeta del lector |
| `AccentIconButton` | Ícono de acción en `accent` (verde botella, se distingue de la tinta), sin fondo: el único acento verde de una pantalla | «+» de la Biblioteca y del Cuaderno |
| `SecondaryButton`, `LinkRow` | Acción secundaria a lo ancho; fila que lleva a otra pantalla | «Por revisar» |
| `QuietButton` | Salida discreta, solo texto, bajo opciones que importan más | «Empezar sin libros» en la bienvenida |
| `FormButton` | La acción de un formulario: su dibujo y su nombre en tinta, como toda acción (regla 1; ronda 5, C1); apagada sigue viéndose botón (su dibujo en gris), nunca como la pista de un campo (ronda 4, A28), con `ReasonLine` debajo; la raya de su fila empieza donde las de las otras filas, no tras el dibujo (ronda 5, A19) | «Agregar regla», «Conectar Readwise» |
| `CandidateRow`, `CandidateCover` | Libro encontrado en internet: probabilidad y razones en palabras | Elegir los datos |
| `CompareRow` | Dato nuevo frente al tuyo («Antes: …»), con «Deshacer» opcional | Vista previa, lo completado |
| `NoteRow` | Nota: título serif, dos líneas sin su marcado (también el pasaje encontrado al buscar), fecha y libros enlazados en `accent` | Cuaderno › Notas, ficha › Notas, «Llevar a una nota» |
| `NoteBody` | Nota leída: título, párrafos `.prose`, citas con raya `accent`; `[[Libro]]` y «ir al pasaje» como enlaces | Nota |
| `PressableStyle`, `TrailingIconLabelStyle` | Respuesta al toque; etiqueta con el ícono después («Recientes ⇅») | Todo botón del sistema; órdenes |
| `ReaderPillButton` | Botón en cápsula del panel del lector; el destacado en tinta | «Escuchar» (apagado hasta el audiolibro; la lectura guiada va junto a «Aa») |
| `PlayRingButton`, `EqualizerBars` | Reproducir con el avance en anillo; barras de audio sonando | Mini reproductor (apagado) |
| `StatTrio` | Tres cifras en serif, centradas, con su leyenda en versalitas, que baja a un segundo renglón si no cabe («LIBROS TERMINADOS», UX-4c); con la letra más grande, una cifra bajo otra, a la izquierda; en una ventana baja, en `.bookTitleShort` (ronda 10, A21) | Sesión actual, resumen, ficha › Lectura, Diario |
| `StageBar`, `StageLegend` | La sesión como barra de etapas; leyenda con minutos | Resumen al cerrar, ficha, Diario |
| `StageChart` | Etapas en el tiempo, una fila por etapa (Swift Charts) | Sesión actual, una sesión pasada |
| `WordCounter` | Contador de palabras de la sesión, en verde | Lector, abajo a la izquierda |
| `FlowRow` | Fila que baja a otra línea si no cabe | Leyendas |
| `WeekBars` | Una barra por día (lunes a domingo), partida en etapas; hoy en tinta. Una semana sin lectura no la lleva: lo dice en un renglón («No leíste esta semana»; siete rayitas vacías dejaban un hueco, ronda 5, A10) | Mesa › Esta semana, Diario › Semana |
| `MonthCalendar` | El mes como calendario, con el renglón L M M J V S D arriba (del lunes al domingo, UX-4b): más oscuro cuanto más leíste; hoy con anillo. Huecos y días salen de `MonthGrid` (LectoraCore), cada celda con su identidad: el día 1 no desaparece aunque el mes empiece en domingo | Diario › Mes |
| `YearBars` | Una barra por mes; el actual en verde | Diario › Año |
| `SessionRow` | Una sesión en una lista: cuándo, palabras, avance y duración; si la lista mezcla libros, cuándo va chico en un renglón arriba y el libro abajo (lado a lado, la fecha se partía y el «·» quedaba pegado al título, ronda 3) | Diario, ficha › Lectura |
| `OptionRow` | Opción para elegir: ícono, título, explicación; la elegida con borde y marca verdes | Bienvenida |
| `ContentsRow` | Entrada del índice del libro, con sangría por nivel y punto verde donde vas | Lector › Índice |
| `SearchResultRow` | Resultado de buscar en el libro: texto alrededor, lo buscado en verde y negritas, su página a la derecha. Cada capítulo de la lista tiene su propio nombre, distinto del de sus resultados: con el mismo, el primer resultado de cada capítulo salía en blanco (ronda 4, A26) | Lector › Buscar |
| `SearchChapterHeading` | Capítulo en los resultados de buscar, con cuántas veces aparece | Lector › Buscar |
| `HereMark` | Raya verde «Aquí vas · pág. N» entre resultados | Lector › Buscar |
| `RecentSearchRow` | Búsqueda reciente: tocarla la repite; a la derecha cuántos resultados tuvo | Lector › Buscar |
| `SearchStepper` | Barrita de vidrio «‹ 4 de 23 · «palabra» ›» sobre la página, con ✕ | Lector |
| `SearchField` | Campo de búsqueda sobre `field`, con lupa y borrar; nunca `.searchable` (en Buscar quedaba escondido); con la letra más grande, su pista corta («Buscar») | Buscar, Lector › Buscar |
| `PaperFieldStyle` | Un campo suelto (el de un aviso que pide un nombre) sobre `field`, como el buscador; nunca `.roundedBorder`, que era otro campo | Aviso «Nuevo estante» en una página |
| `ReadingFormat` | Cómo se escriben los números de una sesión (tiempo y palabras) | Sesión, Diario |
| `ShareCard`, `ShareSessionButton` | Tarjeta verde fichero de una sesión, para compartir como imagen | Resumen al cerrar, una sesión pasada |
| `CoverChoiceRow`, `CoverChoiceCell` | Portadas para elegir (fila o cuadrícula); la elegida con borde `selection` | Vista previa, ficha › Elegir portada |

## Recetas

Toda pantalla nueva se arma con una de estas recetas y solo con piezas del catálogo. Si algo
no sale con ellas, se agrega una pieza o un token aquí primero; nunca se resuelve en la pantalla.

**Pestaña (Biblioteca, Cuaderno, Buscar)**
```swift
NavigationStack {
    ScrollView {
        VStack(alignment: .leading, spacing: 0) {
            ScreenHeading(title: "…") { /* acciones; el AccentIconButton, al final */ }
            FilterBar(…).padding(.top, Theme.Space.s)            // si hay partes
            CountLine(text: "32 libros · …") { SortMenu(…) }     // si es una lista
            /* contenido */.padding(.top, Theme.Space.l)
        }
        .screenContent()
    }
    .screen()
}
```

**Lista de libros:** `LazyVStack(spacing: 0) { ForEach { NavigationLink(value: book) { BookRow(book: book) }.buttonStyle(.plain) } }`

**Cuadrícula:** `CoverGrid { ForEach { NavigationLink(value: book) { CoverCell(book: book) }.buttonStyle(PressableStyle()) } }`

**Ajustes en tarjetas ilustradas (AJ-D, 26 nov 2026):**
```swift
NavigationStack {
    ScrollView {
        VStack(alignment: .leading, spacing: 0) {
            ScreenHeading(title: "Ajustes")
            SettingsCard(title: "Lectura", help: "Una línea.", more: "Lo largo.") {
                ReadingArt(…)                                      // el dibujo de lo que controla
            } content: {
                ToggleRow(…) · LinkRow(…) · FieldRow(…)            // filas de Size.row con su línea
            }
            Colophon(version: …)                                   // si es la última hoja
        }
        .screenContent()
    }
    .background(Theme.sunken.ignoresSafeArea())                    // el papel hondo
    .pushedScreen(bar: false)                                      // sin barra: la ✕ va en el encabezado
}
```
La ✕ para cerrar va en el encabezado, junto al título (`ScreenHeading { CloseButton(label: "Cerrar Ajustes", style: .glass) }`),
y se va con él al deslizar (en su pliego va en el renglón del título de la página derecha, a su orilla: las dos páginas empiezan a la misma altura y la ✕ no cae bajo la hora, ronda 5, B6; a medio abrir sobre la mesa baja a la franja bajo el pliegue, ronda 7, C5): en la barra, la cápsula «Cerrar Ajustes» flotaba sobre las tarjetas
y apretaba el título (UX-6b, 27 nov 2026).

**Pantalla empujada u hoja (ficha, serie, herramientas del lector):**
```swift
ScrollView { VStack(alignment: .leading, spacing: Theme.Space.xl) { … }.screenContent() }
    .pushedScreen("Título")          // papel y título en línea; «Listo» en tinta, como iOS
    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Listo") { dismiss() } } }
```
Una hoja lleva además `.presentationDetents([.medium, .large])` o `[.large]`.
A media altura, iOS 26 la deja flotar separada de las orillas y con las esquinas más redondas que la hoja entera; al subirla a lo alto vuelve a pegarse a las orillas. Es la hoja del sistema y así se queda (ronda 11, A1 y A2): no se imita ni se corrige a mano.

**Formulario del sistema (Conexiones, Editar datos):** `Form { Section("…") { … } }.formScreen()`,
y `.inlineTitle("…")` si es empujado. Nunca otro fondo ni otro color de botones. Para opciones
propias de Gabinete, mejor la hoja de libreta.

**Vacío:** siempre `EmptyState` con qué falta y cómo resolverlo; con acción si existe.

**Antes de dar por terminada una pantalla nueva**
1. ¿Sale de una receta y solo de piezas del catálogo?
2. ¿El verde marca solo dónde estás, lo que avanzas o lo tuyo? Las acciones, en tinta.
3. ¿Cada sección tiene su `SectionHeader` y se separa con línea y aire, no con cajas?
4. ¿Las cifras salen de una pieza con cifras exactas?
5. ¿Todo espacio es un token de la escala; todo lo que se toca, 44?
6. ¿Una sola acción principal, oscura?
7. `swift test --filter DesignRulesTests`, `scripts/lint-design.sh` y `tools/sistema-base/revisar.py` en verde.

## La Mac (MG-1 y MX-B, 26 nov 2026)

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
  en un renglón (la ficha: el título en dos, regla 9); al pasar el puntero se lee completo.
- **El nombre una vez (regla 8):** el nombre de la sección va solo en la barra de la ventana. La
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

| Parte | Qué es | Archivo |
|---|---|---|
| Barra lateral | Leer (Mesa, Cuaderno), la biblioteca por estado (todos, leyendo, por leer, leídos, por revisar, sin portada) con su cuenta, y Explorar por autor, serie, etiqueta o idioma | `MacLibraryWindow` |
| Por revisar | La misma pantalla del iPhone (UX-5, 27 nov 2026): cada libro abre «Elige los datos»; «Completar los N muy probables» y «Elegir varios» › «Mantener los datos de N libros» resuelven en lote, con confirmación y «Deshacer». Antes solo se veía la lista en la tabla, sin manera de resolverla | `ReviewScreen` |
| Tabla | `Table` nativa: ordenar por columna, elegir columnas (clic derecho en el encabezado; idioma, valoración, editorial, publicado e ISBN empiezan escondidas), selección múltiple, doble clic abre el libro, arrastrar archivos importa | `MacBookTable`, `MacBookRow` |
| Búsqueda | En la barra de la ventana, «Buscar en la biblioteca», con filtros como Calibre: `autor:` `serie:` `etiqueta:` `idioma:` `editorial:` `estado:` `isbn:` `título:` (`LibraryQuery`, con sus pruebas). Los filtros tienen su menú con nombre junto a la búsqueda («Por autor», «Por serie»…), que los escribe; la pista ya no los enseña crudos | `MacBookTable` |
| Ficha | `inspector` a la derecha: con un libro, su portada con «Seguir leyendo» (o «Empezar a leer», el mismo botón que el doble clic) y «Portada» (una imagen de tu Mac o una de internet, como en el iPhone), sus primeros subrayados y notas (`Lists.inspectorItems`; un clic abre el subrayado en su página o la nota en su hoja) y todos sus datos; con varios, lo que escribas se aplica a todos y lo que dejes en blanco no cambia (`BulkEdit`, con sus pruebas) | `MacBookInspector` |
| Libro abierto | Cada libro en su propia ventana, con su nombre en la barra: lees con la biblioteca al lado y puedes tener varios abiertos. ⌘W lo cierra | `MacReaderWindow` |
| Menús | Archivo › Añadir libros… (⌘O) y Gabinete › Ajustes… (⌘,), como en toda app de Mac | `LectoraApp` |
| Ordenar autores, series y etiquetas | Clic derecho en la barra lateral › «Renombrar o juntar…»: la hoja dice «Renombrar o juntar «Nombre»», el campo empieza vacío con el nombre de ahora de pista y la hoja mide lo que su contenido (`Mac.catalogSheet` es solo su ancho); escribir un nombre que ya existe es juntar, y los parecidos («Cortázar, Julio», «J. Cortázar») vienen marcados. En series, «Renumerar tomos 1, 2, 3…». ⌘Z deshace. Con autores y etiquetas queda la regla para lo que importes después (CB-2) | `MacCatalogSheet`, `CatalogRename` |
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

## iPhone Duo (27 nov 2026)

El Duo es el iPhone que se dobla. Cerrado, su pantalla de afuera mide 466 × 678 de pie (678 × 466 acostada) y
iOS pone las pestañas y la hora en una franja al costado. Abierto, la de adentro mide 669 × 951 de pie o
951 × 669 acostada, con el pliegue a la mitad (de lado a lado de pie, de arriba abajo acostada). Gabinete no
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
  izquierda y Tu Gabinete, o lo que abres, a la derecha. Abierto de pie también, nunca una hoja sobre el pliegue: Tu Gabinete, o lo que abres, arriba y los ajustes abajo (ronda 7, B4). Abierto y de pie, las herramientas del libro y «Aa» se
  abren en la mitad de abajo, con el libro arriba (`.sidePanel(lowerHalf:)`); Buscar no: el teclado tapaba la mitad de abajo entera y no se veía ni un resultado, así que va en la de arriba con el teclado abajo (ronda 1; ronda 7, B2; ronda 8, C3), y la hendidura lee en la mitad de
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

## Simetría

Medida en las capturas del simulador (píxeles → puntos) y en el código:

- Margen lateral: 24 pt a ambos lados en todas las pantallas (`gutter`). Las filas de
  opciones (`FilterBar`) alinean su primer texto con el margen; si no caben en un renglón, el elegido con su menú.
- Título de pantalla: misma altura en Biblioteca, Cuaderno y Buscar (antes Buscar usaba
  el título del sistema, 35 pt más abajo y con 16–20 pt de margen).
- Lector: los botones de arriba suben `Reader.chromeLift` (8 pt) hacia la isla, nunca más de lo que hay de orilla segura; sin isla (el iPhone Duo cerrado, un iPhone acostado) quedan a `Reader.chromeEdge` (4 pt) de la orilla (`ReaderView.chromeTop`). Los controles de vidrio tienen el mismo margen (`Reader.chromeInset`, 16 pt)
  arriba y abajo; las zonas de toque izquierda y derecha son franjas iguales
  (`Reader.edgeZone`, 28 %). El revés de la hoja es el mismo papel con `Reader.pageBack` (93 %, papel y no cartón) de su luz. El lomo del libro es
  una sombra de `Reader.spineWidth` (26 pt) en la orilla izquierda, `Reader.spineShadeLight`
  (7 %) en papel claro y `Reader.spineShadeDark` (30 %) en oscuro; al pasar a la página
  siguiente, una vibración de `Reader.turnHaptic` (0,45), que se apaga en «Aa».
  Las dos páginas de un pliego empiezan a la misma altura: un título que abre el archivo sin ser el de
  capítulo no lleva el margen de WebKit (`reader.js`, ronda 6, B16).
  Una sesión larga es desde `Reader.longSession` (20 min): la Mesa la nombra y un día con menos en el Diario es de hojear (ronda 7, C14).
  En una página baja (a medio abrir, acostado) la letra del libro crece con iOS hasta `Reader.shortTextScale` (1,6): con la más
  grande arriba del pliegue cabía solo el título del capítulo (ronda 6, B3).
  La letra del libro sigue el tamaño de texto de iOS (`Reader.textBase`) además de lo que elijas en «Aa»; los títulos de libro, filas, citas y textos del libro también lo siguen, y las muestras del pie crecen con él. El texto va a `Reader.textMargin` (24 pt) de las orillas en páginas y en continuo y en todo iPhone, con 1,45 de aire entre renglones que el estilo del libro no cambia (D1-B y D2-B, 24 nov 2026): todos los renglones a la misma distancia, aunque el libro traiga su propio aire en sus clases, letras de otra fuente o llamadas de nota (25 nov 2026, `testLinesAreEvenlySpaced`); el contenido de la tarjeta de abajo empieza en esa misma línea. En páginas, el texto deja `Reader.pageMarginTop` (48 pt) arriba, debajo de los botones de cerrar y del marcador (antes 16: el primer renglón quedaba bajo ellos, UX-1a; lo cuida `testFitsLargeTextAndFingers`), y `Reader.pageMarginBottom` (64 pt) abajo, (abajo hasta la orilla de la pantalla);
  el capítulo y el pie van centrados en ese margen, y el contador de palabras en el mismo
  renglón que el pie; en continuo, una franja de papel sólido
  es sólido hasta la orilla del folio (el texto nunca se asoma detrás) y se desvanece en `Reader.folioFade` (56 pt) ya fuera de él con una curva (`Reader.folioFadeSteps`); abajo empieza `Reader.folioFadeDrop` (8 pt) más abajo, con el sólido justo arriba del pie (25 nov 2026; con 24 el texto corría detrás del pie, ronda 5, A13): la letra se sigue leyendo mientras se va. Arriba ya no va el capítulo (25 nov 2026): solo el papel que se desvanece desde la orilla de la pantalla; en continuo el texto corre hasta arriba y se va en ese desvanecido (hasta `Reader.topFade` bajo la isla; el marcador cae `Reader.bookmarkLinesBelowFade` (2) renglones más abajo para que el desvanecido no lo borre, 26 nov 2026); sin la barra de desplazamiento del sistema y sin punto: bajo el pie, una rayita fina se llena con lo leído del capítulo (SC-C, 26 nov 2026), y el principio de cada capítulo empieza debajo de la isla. El folio
  usa la tinta del libro a `Emphasis.folio` (74 %). El marcador: en páginas marca la hoja con la cinta de la esquina; en continuo marca el renglón que lees arriba y se ve como un hilo en el aire entre renglones, casi invisible a la izquierda y verde al llegar al margen, donde se dobla en una cinta chica que viaja con el texto (MC-E1, 25 nov 2026; al marcar, la cinta cae y el hilo se dibuja; al quitarlo, el hilo se recoge hacia la cinta y la cinta sube). Tocando el centro, arriba quedan solo cerrar y el marcador, cada uno en su círculo de vidrio, y abajo sale la tarjeta, que ya no se sube (26 nov 2026) (el capítulo, con buscar, «Aa» y «Guiada» a su derecha; completo con su número encima en `SectionLabel`, que abre el índice, y a su derecha buscar y «Aa» (BB-C, 25 nov 2026); la barra, que se toca en 44 pt de alto aunque se vea fina (`Size.scrubberReach`); la página y las palabras en gris, sin íconos; tras saltar con la barra, en lugar de las palabras, «Volver a la pág. N» para regresar a donde ibas);
  Qué dice el pie se elige solo tocando el pie mientras lees: sale un globo «Abajo de la página» con cuatro `FooterPreview` chicos (como se leerá). Tocando el
  contador, la tarjeta de abajo se desvanece en su lugar (`Motion.exit`) y, ya ida, «Esta sesión» crece apenas desde abajo (nunca dos tarjetas encimadas); sale la tarjeta «Esta sesión» (números, etapas y «Escribir sobre ella»), no una hoja.
- Pasar la hoja (se elige en «Aa», en páginas): Hoja (mate, se dobla con el dedo; radio
  `Reader.curlRadius` 16 % del ancho, esquina inclinada `Reader.curlTilt`, sombra
  `Reader.curlShadow`, el texto se transparenta en el revés como a contraluz, `Reader.curlShowThrough` 22 % y apenas suave (`Reader.curlShowThroughBlur`); sin filo blanco (`Reader.curlMaskGrow`), dibujada a
  `Reader.curlScale` 2×), Deslizar (sombra `Reader.slideShadow` y `Reader.slideShadowRadius`),
  Fundido y Sin animación. La hoja se mueve con un resorte sin rebote (`TurnMotion`, fuerza
  `Reader.turnSpring`, unos 0,45 s desde quieta; el fundido, `Reader.fadeSpring`; deslizar, `Reader.slideSpring`, más firme, igual en las dos direcciones; un cuadro tarde avanza a lo más `Reader.turnFrameCap`, sin brinco): al soltar sigue
  con la velocidad del dedo (hasta `Reader.turnSpeedLimit`); con el dedo pasa después de
  `Reader.turnCommit` (30 % de lo que hay del toque a la orilla, al menos `Reader.turnReach` del ancho; la hoja va bajo el dedo desde que tocas, en las dos direcciones, y no espera a que el lector pinte la página; con un toque sí la espera, para no destapar papel liso) o al aventarla más rápido que `Reader.turnFling`.
  Nunca se leen dos textos encimados: al deslizar, la hoja es opaca y la de abajo sale de la
  sombra (`Reader.slideDim`); el fundido es un relevo (el texto de antes se va en la primera
  `Reader.fadeSpan` y el nuevo llega en la última, corridos `Reader.fadeDrift`).
  Antes de animar se espera a que WebKit pinte la página nueva. Al cambiar entre páginas y continuo,
  relevo: la página de antes se va (`Reader.flowOut`) y la nueva llega subiendo apenas (`Reader.flowIn`, `Reader.flowRise`), con un traslape corto (`Reader.flowHandoff`) cuando el lector avisa que ya acomodó el libro (o a lo más `Reader.flowSettle`). Al abrir un libro no se ven la página, los controles ni un número hasta que el libro deja de acomodarse (`Reader.openSettle` sin cambiar de página); luego la página entra con un fundido corto.
- Al seleccionar texto: barra de vidrio abajo (Subrayar en tinta, Nota, A una nota, Copiar), sin el
  menú negro del sistema.
- Buscar en el libro: empieza sola al dejar de escribir (`Reader.searchPause`, desde `Reader.searchMinLetters` letras); mientras busca dice cuánto lleva y los resultados aparecen abajo conforme llegan; van juntos por capítulo (`SearchChapterHeading`), cada uno con su página, y «Aquí vas» (`HereMark`) marca dónde lees; sin resultados, `EmptyState` explica que buscó sin importar acentos ni mayúsculas; al deslizar la lista se esconde el teclado. Antes de escribir, las últimas `Reader.recentSearches` búsquedas de ese libro (`RecentSearchRow`), guardadas solo en el dispositivo. Al ir a un resultado queda sobre la página `SearchStepper`: anterior, siguiente, el centro reabre la lista y la ✕ termina la búsqueda; se esconde mientras están los controles.
- Pestaña Buscar: busca en títulos, autores y series, en tus subrayados y en tus notas, en secciones (Libros, Tus subrayados, Tus notas; de subrayados, los primeros `Reader.foundHighlights` y «Ver los N»); lo buscado va en verde y negritas (`Found`, `QuoteBlock(match:)`, `NoteRow(match:)`). Vacía, tus búsquedas recientes y los `Reader.recentBooks` libros que abriste hace poco; el teclado no se abre solo. Lo escrito queda entre las recientes tras `Reader.searchRemember` sin escribir.
- Al tocar un subrayado: tarjeta de vidrio con la cita (hasta `Reader.highlightLines` líneas) y
  cuatro acciones en mosaicos: Nota, A una nota, Copiar, Borrar.
- Ajustes del lector («Aa»): sin muestra; la página de atrás ya cambia en vivo. Toda la hoja
  toma el tema elegido. La barra del tamaño tiene nueve niveles con su marca y un toque
  de vibración en cada uno.
- Cuadrículas: columnas iguales (`GridItem(.flexible())` ×3) con 16 pt entre columnas
  y 24 pt entre filas.

## Cómo se cuida

`Packages/LectoraCore/Tests/LectoraCoreTests/DesignRulesTests.swift` lee el código de la
app como texto, línea por línea (como en Orbital), y corre en CI con `swift test`:

| Prueba | Qué exige |
|---|---|
| `testScreensUseOnlyTokens` | Sin números (también decimales, sombras, escalas y proporciones), colores, fuentes, esperas, animaciones ni curvas a mano en ningún archivo de `App/Shared` (pantallas, piezas, lector y Mac); los patrones viven en `scripts/design-patterns.txt` y las exclusiones en `scripts/design-sources.txt`, que lee también el lint (SD-1, 26 nov 2026) |
| `testScreensUseCatalogPieces` | Sin segmentados, `.searchable`, vacíos del sistema, botones `bordered`, `DateFormatter`, formas ni estilos nuevos en las pantallas: son piezas de `Components.swift` |
| `testDesignPiecesDontKnowTheApp` | Las piezas de `Design/` no conocen `AppModel` ni los almacenes: reciben datos y avisan con acciones |
| `testOneMainActionPerScreen` | Una `PrimaryButton` y un `AccentIconButton` por pantalla, como mucho |
| `testSkippingIsNeverTheMainAction` | Saltar, cerrar o no hacer nada («Ahora no», «Empezar sin…», «Cerrar resumen») nunca es `PrimaryButton`: va en `QuietButton` o `SecondaryButton` (ronda 6, A8) |
| `testScrollingScreensUseTheRecipe` | Toda pantalla con scroll usa `.screenContent()` |
| `testEveryPieceIsInTheCatalog` | Toda pieza de `Components.swift` tiene fila en el catálogo de arriba |
| `testEveryTokenIsUsed` | Ningún token de `Theme` sobra |
| `testAlertsFollowTheirItem` | Pieza de Apple del 1 dic 2026: una pregunta o un aviso sobre algo sale mientras ese algo exista y al cerrarse lo deja vacío (`question(_:item:)`, `pageAlert(_:item:)`, como `alert(_:item:)` de iOS 27); ninguna pantalla arma a mano el «sí o no» |
| `testExceptionsAreDocumented` | Toda `ds-exception` tiene su motivo en «Excepciones» |
| `testNoRedPencilLeft` | Decisión del 30 oct 2026: el rojo lápiz se fue; lo tuyo va en verde |
| `testDatesAndNumbersInSpanish` | Decisión del 18 nov 2026: fechas y porcentajes en español aunque el dispositivo no lo esté (`fecha.es(…)`, `percentText`); desde el 19 nov, todo porcentaje sale de `percentText` («57 %», con espacio que no se parte) |
| `testCountsAgreeWithTheirNumber` | Las cifras concuerdan con lo que cuentan: «1 libro», nunca «1 libros». Toda cifra con su sustantivo sale de `n.counted("libro", "libros")` (26 nov 2026) |
| `testNoArithmeticBetweenTokens` | Decisión del 19 nov 2026: ninguna medida se arma sumando tokens; se nombra en `Theme` |
| `testAccentActionGoesLast` | Decisión del 19 nov 2026: el ícono verde de un encabezado va siempre al final, a la derecha |
| `testPushedScreensUseTheRecipe` | Decisión del 22 nov 2026: ninguna pantalla arma a mano su fondo, su título en línea ni el color de los botones de la barra (van en tinta, como en iOS 26); usa `.screen()`, `.pushedScreen()` o `.formScreen()` |
| `testFormsUseThePaper` | Decisión del 19 nov 2026: todo `Form` lleva `.formScreen()`; desde el 27 nov 2026 la receta lo agrupa en la Mac y ninguna pantalla elige su estilo |
| `testNoPromisesOfFutureFeatures` | Decisión del 19 nov 2026: ningún texto dice «pronto» ni «próximamente»; lo que no funciona no se muestra. Desde UX-8a (27 nov 2026), tampoco en las capturas: lo que llega después vive tras `Features`, apagado en el código, y ningún botón visible tiene la acción vacía (el mini reproductor, «Guiada» y «Escuchar» no hacían nada) |
| `testTextColorsAreReadable` | Decisión del 19 nov 2026: sobre `paper`, tinta y secundario ≥ 4,5 : 1; terciario y verde ≥ 3 : 1, en claro y oscuro. Y nada que se lee va en `track`, el gris de las pistas: un día que todavía no llega en el calendario casi no se veía, y la muestra de «Interrumpida» lleva su filo (ronda 3, `testNothingReadIsPaintedLikeATrack`) |
| `testPageTurnNeverFreezesOrJumps` | Auditoría del 24 nov 2026: al pasar la hoja, nada se queda quieto a media vuelta ni brinca al final (la vuelta usa la foto que ya dio WebKit; un cuadro tarde avanza a lo más `Reader.turnFrameCap`) |
| `testLinesAreEvenlySpaced` | Decisión del 25 nov 2026: todos los renglones de un párrafo a la misma distancia, aunque el libro traiga su propio aire, letras de otra fuente o llamadas de nota |
| `testReadingNeverVibratesByItself` | Decisión del 24 nov 2026: leyendo, nada vibra porque la página avanzó; solo lo que haces tú (con «Vibrar al pasar de página» apagado, la barra de avance vibraba en cada hoja) |
| `testNoTextUnderTwelve` | Sistema base de la casa (SB-3), 24 nov 2026: ninguna letra de menos de 12 pt; `.caption2` (11) solo en íconos |
| `testRomanCapsOnlyForMarkAndLabels` | Decisión del 30 oct 2026: Cinzel solo por `BrandMark` y `SectionLabel` |
| `testOnlyPiecesPaintTheAccent` | Regla 1 (26 nov 2026): ninguna pantalla usa el verde directo; las acciones van en tinta (`TextAction`); `.formScreen()` y `.pushedScreen()` tiñen en tinta y solo los interruptores van en verde (auditoría de medios) |
| `testCapsComeFromThePieces` | Regla 3: las versalitas salen de `CapsText`, `SectionHeader` o `CountLine`, nunca a mano |
| `testSectionsUseTheirHeader` | Regla 3 (SD-2, 26 nov 2026): toda sección se anuncia con `SectionHeader` y su acción va dentro, no en un `HStack` a mano; `SectionLabel` solo para el «Nº» y el capítulo |
| `testFitsLargeTextAndFingers` | Regla 9 y SB-4 (SD-4, 26 nov 2026): nada usa `.fixedSize()` (solo los dibujos `…Art`, con tope de letra); los títulos y las letras propias crecen (`@ScaledMetric`, `relativeTo:`); encabezados, conteos, campos, opciones en fila y la tarjeta y barras del lector usan `AdaptiveStack`; las acciones de un encabezado son `IconButton` o `AccentIconButton`, toda pieza con un botón mide 44, y el índice A–Z se toca en 44, va en tinta, tiene tope de letra, cabe en su alto y quien lo pone le deja su columna, lo empieza bajo el conteo y lo esconde con la letra más grande (auditoría 1); los filtros van en un renglón o el elegido con su menú; `StatTrio` pone una cifra bajo otra con la letra más grande; toda hoja con `.medium` también tiene `.large` y se desplaza, y «Sesión terminada» abre a todo lo alto con la letra más grande; en la Mac ninguna medida de hoja pasa de `Mac.sheetMax`, que cabe bajo la barra de `Mac.window`, y `Size.macReader` es solo de la ventana del libro (auditoría 2); en la Mac toda celda de la tabla es `MacCell`, que corta con «…» en un renglón (MX-B), y sus columnas se encogen hasta `Mac.narrowColumn`; con la ficha abierta, solo las de más peso y autor y serie con `Mac.nameColumn`; los campos de la ficha, en tinta con su pista `.fieldPrompt`; las salidas de una hoja van con `.sheetActions`, botones lado a lado en `ButtonPair`, el conteo con cada cifra pegada a su palabra, el punto de una fila con `@ScaledMetric` y el índice A–Z con su instrucción en la pista (auditoría 3); en «Aa» nada se achica y las muestras van en la misma caja; lo que flota sobre el libro tiene tope de letra y de ancho (auditoría de medios); en el Duo, ninguna hoja, aviso ni globo se abre sobre el pliegue, lo que sube a la raíz lleva su ambiente y es modal para VoiceOver, doblar no pierde lo escrito ni dónde ibas, la página derecha no trae «atrás» en su raíz y el lomo es `Space.fold` (auditoría del Duo, 29 nov 2026) |
| `testFiguresAreExact` | Regla 4: toda pieza que enseña cifras las pone del mismo ancho |
| `testOneGreenForEverything` | Un solo verde: ningún color con tono verde se escribe fuera de `Theme.Green` (ni en `Theme.swift`, ni en pantallas, piezas o el libro), `action` y el color del sistema salen de él, `reader.js` no escribe ningún color, y en el catálogo solo vale `AccentColor` con los valores de `Theme.Green` |
| `testSpacingKeepsTheHouseScale` | Regla 5 y SB-2 de la casa: sin 12 ni 6, y nada heredado en `sistema-base.json` |
| `testMainActionIsDarkInBothModes` | Regla 6: `Theme.action` igual y oscuro en los dos modos, y `PrimaryButton` lo usa |
| `testBoldOnlyForTitlesAndFigures` | D2-B de la casa: negrita solo en el título más grande y en cifras |
| `testEveryScreenFollowsARecipe` | Toda pantalla usa `.screen()`, `.pushedScreen()` o `.formScreen()`, así lo nuevo nace con la forma de la app |
| `testNoticesSayWhatHappened` | Regla 7 (SD-2, 26 nov 2026): todo aviso sale de `.errorAlert` o `.noticeAlert` (a mano solo si pide escribir), su título tiene tres palabras o más y dice qué pasó, y nada dice «No se pudo», «Se borra», «Se copian» ni «Se guarda en» |
| `testButtonsSayWhatTheyDo` | Regla 7 y SB-1: ningún botón dice solo «Cancelar», «OK», «Listo», «Cerrar», «Seguir»…; toda ✕ y toda flecha que cierra el lector es `CloseButton` con su nombre, también en el lector; toda pregunta (`.question`, `alert`, `.pageAlert`) trae su botón con `role: .cancel`, y ninguna es `confirmationDialog`: en iOS 26 sale como globo y lo esconde (auditoría 8) |
| `testWaitingSaysWhat` | Regla 7: ninguna pantalla enseña una ruedita sola; `LoadingLine` dice qué estoy haciendo. Abrir un libro se dice igual en todos lados (`OpeningWords`), y toda espera tiene salida: «Esperando el Wi-Fi…» trae «Bajarlo ahora» y un libro que no abre, «Intentar de nuevo» (P1, 7 dic 2026) |
| `testSameWordsOnBothPlatforms` | Regla 8 (SD-3, 26 nov 2026): estados, acciones de la biblioteca, lo que haces con el texto, «Sin título» y la fecha corta salen de un solo lugar, y el iPhone y la Mac los usan; el dispositivo («En este iPhone», su dibujo, dónde queda la carpeta) sale de `DeviceKind`, y un texto solo nombra el iPhone si habla también de la Mac (auditoría 2) |
| `testTextsNeverRunTogether` | Regla 8 (UX-7 y UX-8b, 27 nov 2026): dos datos seguidos llevan algo en medio; un campo de un aviso empieza vacío con lo propuesto de pista («CorCortázar» al guardar un estante) y ninguna hoja escribe su campo al aparecer (renombrar en la Mac); la hendidura arma su texto bloque por bloque, con un salto entre el título del capítulo y su primera frase |
| `testNamesKeepTheirDirection` | Regla 8 (auditoría 8, 27 nov 2026): un título, autor o serie junto a cifras, «·» o «…» va aislado (`.isolated`): en hebreo o árabe revolvía su renglón |
| `testPeopleReadWordsNotSyntax` | Regla 8 (auditoría de medios, 27 nov 2026): ni rutas de archivo, ni la búsqueda cruda de un estante, ni el marcado de una nota, ni filtros `x:` en la pista de un buscador |
| `testMacSaysTheNameOnce` | Regla 8 (MX-B, 26 nov 2026): en la Mac `ScreenHeading` y `DeskHeader` no repiten el título en el contenido (va en la barra de la ventana), el engrane de Ajustes solo existe en el iPhone y Ajustes de la Mac va en pestañas; la ventana no le pone nombre por fuera a la Mesa, el Cuaderno ni Buscar, así lo que se abre dentro dice el suyo (27 nov 2026) |
| `ReadingStateTests` | Regla 8: lo que marcas manda y luego el avance; un nombre y un símbolo por estado; autores con « & » |

Cuando se decide algo de diseño que no debe volver a romperse, se vuelve una prueba con
su fecha. Lo que se entrega se reporta como dice [entrega.md](entrega.md).

## Excepciones

| Motivo | Dónde | Por qué |
|---|---|---|
| control nativo de Form | Reglas | Dentro de un `Form` del sistema, el segmentado nativo es lo esperado; `FilterBar` es para el contenido de una pantalla |
| portada dibujada | `CoverView` | La letra de la portada tipográfica es una fracción de su ancho (`Theme.CoverArt`), no un tamaño de la interfaz |
| índice A–Z | `LetterIndex` | Las 27 letras van en columna a la orilla, como el índice de Contactos: van en `.badge` (12, seminegrita, desde P3) con el paso `hair` entre letras |
| título de pantalla | `Screen.swift` | El único tamaño de letra escalado a mano (`@ScaledMetric`): la función que lo arma es `fileprivate`, así ninguna pantalla pide un título de tamaño suelto (P3) |
| fuente del lector | Lector › «Aa» | La muestra de cada fuente es la fuente que vas a leer, al tamaño que elegiste |
| portadas generadas | `CoverStyle.generated` | Las doce cubiertas de los libros sin portada son colores de libro, no acentos: una de ellas es verde a propósito |
| paleta del lector | `ReaderPalette` | Los fondos del lector son sus propios tokens: el texto viaja como color CSS a la página |
| nombre fijo para Siri | `GabineteIntents` | Siri y Atajos leen los nombres de un atajo al compilar: tienen que ir escritos tal cual, no pueden salir de `ReadingState` |

### Lectura guiada (26 nov 2026: LG-B, AV-1, HE-A y HE-B, EN-1)

«Guiada», el tercer botón junto a buscar y «Aa» en la tarjeta de abajo, abre un menú:

- **Renglón (LG-B):** lo demás en penumbra (`GuideShade`). Tocar baja un renglón; tocar en la orilla izquierda (`Reader.edgeZone`) lo regresa. En páginas la guía baja por la página y al pasar del último renglón la hoja da vuelta sola; en continuo la guía se queda a `Reader.guideAnchor` (38 %) de la pantalla y lo que sube es el texto. El círculo de vidrio con ✕ arriba a la izquierda la quita: todo lo del lector se cierra ahí, como el libro y la hendidura (antes la guía se cerraba abajo a la derecha y la hendidura arriba a la izquierda).
- **Hendidura (HE-B por frase, HE-A por palabra):** `SlitScreen`, el texto desde la página que ves hasta el fin del capítulo pasa por una ranura entre dos `Hairline`, con `Reader.slitContext` pedazos antes y después a `Emphasis.aside`. Abajo, en una sola fila, frase o palabra a la izquierda (`FilterBar`, como en toda la app) y el ritmo a la derecha (con la letra más grande, debajo), de 200 a 400 palabras/min (empieza en 260; la investigación no respalda más). Cada oración termina con un respiro, y entre bloques (el título del capítulo y su primera frase, dos párrafos) hay un salto: nunca pasan juntos (UX-8b). Tocar pausa; deslizar regresa o adelanta. Al cerrar, el libro queda donde ibas. El corte y los tiempos viven en `LectoraCore/Guided/Slit.swift`, con sus pruebas (`SlitTests`).

### Un PDF se maneja como un libro (4 dic 2026: PM1, VP1, CQ1)

Arriba, la flecha que cierra y el marcador (`BookmarkGlyph`, cfi `pdf:<página>`). Abajo, el mismo panel
de vidrio que un libro (`Reader.panelInset`, `Size.readingPanel`): el capítulo del índice del PDF (toca y
abre índice y marcadores), lupa, «Aa», `ScrubberBar` y «Pág. x de y». Tocar la hoja esconde o enseña los
controles. «Aa» abre «Cómo se ve el PDF»: Vista (`PDFLayout`: Hoja por hoja, Dos hojas, Seguido; con la
ventana ancha van dos hojas solas), Fondo (`PDFPaper`: Papel, Blanco `Reader.pdfWhite`, Noche: la hoja
invertida con `Reader.pdfNightHue`) y «Leer como cómic». Se recuerda por PDF (`PDFLook`). El cómic se
comprueba una vez en `PDFKind.panelSamplePages` (12 hojas), con avance y para cancelar; sin cuadros,
avisa y ofrece «Intentar de todos modos». Lo vigila `PDFReadsLikeABookTests`.

### «Cómo se lee» de un PDF o un cómic (4 dic 2026: TB2, QT1)

Una sola hoja para los dos (`ReadLookSheet`). Arriba, dos pestañas grandes (`ReadTabs`): Página («Hoja
entera») y Cómic («Cuadro a cuadro»), cada una con su ícono que se mueve cuando está elegida (la hoja que
se voltea, los cuadros que se encienden). Cambiar de pestaña cambia de lector. Adentro, mosaicos vivos
(`LookTile` con `LookPreview`, del tamaño `Size.lookArt`, una vuelta cada `Reader.lookLoop`), quietos con
Reducir movimiento. Página: Vista y Fondo. Cómic: Cómo avanzas, Orden y Al pasar de cuadro. La primera vez
que eliges Cómic en un PDF, un borde verde se llena alrededor de la pestaña mientras se buscan los cuadros
(QT1); tocarla otra vez lo detiene. Un CBZ no lleva pestañas.

### Cómics cuadro por cuadro (3 dic 2026: CU-1 con E1, A1, M1, S1 y O1)

Un PDF o un CBZ se abre en su propio lector (`BookReader` elige; el lector web no lee PDF) y empieza
ya en el primer cuadro (E1). Lo demás de la página queda en penumbra, `Reader.comicNight` al
`Reader.guideShade`, como la guía del renglón (A1); el cuadro ocupa `Reader.comicFit` de la pantalla.
Tocar la orilla derecha (`Reader.nextZone`) o el centro avanza, la izquierda (`Reader.edgeZone`)
regresa; deslizar más de `Reader.comicSwipe` también. La vista viaja de cuadro a cuadro con
`Motion.comicGlide`; con Reducir movimiento se funde (`Motion.comic(_:)`, M1). Doble toque, pellizcar
(`Reader.comicPinchOut` / `comicPinchIn`) o el botón «Página completa» enseñan la página entera; lo
mismo la regresa al cuadro (S1). La ✕ de vidrio arriba a la izquierda cierra, como en todo el lector.
El orden (izquierda a derecha o «Derecha a izquierda (manga)») se elige en el botón de las flechas y
cada cómic lo recuerda (O1). VoiceOver lo lee como un control ajustable: «Página 3 de 218 · cuadro 2
de 6», deslizar arriba o abajo cambia de cuadro. Los cuadros se buscan en el aparato cortando la página
por sus calles claras y se guardan por página: `LectoraCore/Comics` (`ComicPanelFinder`, `ComicPlan`,
`ComicArchive`), con sus pruebas (`ComicPanelsTests`). Una página sin calles (portada, ilustración
grande, cuadros pegados sin blanco) se lee entera.

## Antes de enseñar una tarjeta u hoja

Corre `scripts/revisar-tarjetas/revisar.sh <udid>` y mira las capturas juntas. Revisa, desde cada lugar donde aparece (libro, cómic, PDF; claro y oscuro):

1. ¿Se ve igual desde todos lados? Mismo papel, mismas piezas.
2. ¿Cabe al abrir? El script falla si se ve menos del 85 %.
3. ¿Nada queda pegado ni cortado en una orilla?
4. ¿Cada opción se distingue estando quieta, sin animación?
5. ¿Solo medidas y piezas del sistema?

Si una falla, se arregla antes de enseñarla.

- Lector (6 dic 2026): una parte del libro («PRIMERA PARTE…», «Parte II») nunca se presenta como capítulo: en el lector dice «Primera parte» encima, en el índice va como encabezado y sus capítulos como capítulos, y el aviso de continuo dice «Siguiente parte» (`ChapterHeading.split`, `isPart`, `contentsDepths`). Ese aviso no brinca: ancho fijo y el lugar de su letrero más largo. La tarjeta «Aa» es una sola para libro, PDF y cómic (`readSheet`): en panel es pantalla fija si cabe. Sin teclado, el campo de Buscar en el libro baja a la raya de inicio (`BottomBar(overHomeBar:)`). «Cómic» en un PDF abre cuadro por cuadro (`ComicView.startInPanels`). `LectorPulidoTests`.
- El paso de capítulo es una línea que se llena sobre el papel, sin tarjeta flotante; al jalar, los controles se esconden para no tapar el aviso (CB-1, `LectorPulidoTests.testPullHintKeepsItsPlace`).
- Un libro nunca se queda en «Abriendo…»: se abre el formato que se lee y, si no llega la primera página, lo dice; al bajar de iCloud se ve el porcentaje (`PDFReadsLikeABookTests.testOpeningNeverHangs`, `testDownloadSaysHowMuch`).
- Borrar un libro se confirma y dice lo que pasa de verdad; desde la ficha y desde la tabla de la Mac (`testBooksCanBeDeleted`).
