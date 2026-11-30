# Ronda 4 del iPhone Duo: observaciones de los tres críticos (30 nov 2026)

Primera ronda con el rediseño que eligió Fernando (R2-D1-B · R2-D2-B · R2-D3-C · R2-D4-B · R2-D5-B · R2-D6-B).
Capturas: /tmp/gabinete-duo-estudio/ronda-4/<modo>/<pantalla>.png.

## C · Código y sistema de diseño

C1 Alta · Ajustes abierto de pie como hoja hereda el pliegue: su FoldSplit se parte en dos mitades y «Tu Gabinete» sale dos veces.
C2 Alta · halfWindow cambia isShort pero no el alto: CoverGrid mide columnas con 951 de alto en una mitad de ~370.
C3 Alta · halfWindow (isShort y pliegue) se hereda a las hojas que se abren desde una mitad (causa de C1).
C4 Media · A medio abrir solo baja la caja del libro: cerrar y el marcador siguen en la mitad de arriba, la que solo se mira.
C5 Media · Reglas del rediseño sin prueba de conducta (stacks y FoldPairLayout, pageBox en tabletop, Mesa con Diario, fieldBelow, tabPage, forgetOnReset); testBarsAlwaysBelow frágil.
C6 Media · Las guardias de FoldSplit solo buscan cadenas (C20 de la ronda 3 sigue).
C7 Media · stacks() no usa wholePanel ni el origen de la vista; arrangement sí: dos cuentas que no coinciden.
C8 Media · FoldRail: tope de letra sin largeContentViewer; VoiceOver no la anuncia como pestañas ni «1 de 4»; tocar la elegida no vuelve a la raíz.
C9 Media · Buscar: el campo vive en dos ramas; al doblar con el teclado abierto se pierde el foco.
C10 Media · PanelFeed/CardFeed con task(id: UUID()) escriben al host en cada repintado (C12 de la ronda 3 sigue).
C11 Media · C16 a medias: notas en hoja o en la Mac nunca se olvidan; una nota en hoja se olvida al vaciarse otra pila.
C12 Baja · Nombre e ícono de cada pestaña escritos tres veces en RootView.
C13 Baja · El documento contradice al código (FoldSplit sin Mesa ni mitades, Spread dice que la Mesa va en dos páginas, Ajustes de pie, BottomBar sin Buscar).
C14 Baja · enum Duo dice «falta decidir»; Duo.onePane contradice R2-D3-C y R2-D5-B.
C15 Baja · foldListPlace es texto de la interfaz en el entorno, con valor por omisión.
C16 Baja · letterIndexRows(beside:) es suma disfrazada; Space.fold = 48 a mano aunque el documento dice 2 × gutter.
C17 Baja · Size.collapsed usado como espaciado y como valor por omisión de measuresWindow(rail:).
C18 Baja · Números a mano que el lint no ve en CGPoint/CGRect/CGSize, scale: y time: (Components 4257, 4354; PageCurl 506; MetadataExtractor 95, 142).

### Qué se hizo con C

- C1, C3: una hoja es otra ventana (`.sheetWindow()`, `WindowLayout.ownWindow`); Ajustes cuenta su pliego con la misma cuenta de `FoldSplit` (lado a lado o en dos mitades).
- C2: cada mitad ve la ventana con su alto (`WindowLayout.pane`, `usableHeight`); las portadas se cuentan por él.
- C4: a medio abrir, cerrar y el marcador bajan a la mitad que se toca.
- C5, C6, C7: una sola cuenta en LectoraCore (`WindowLayout.pair`, `FoldPair`) con pruebas de conducta (`testPairFollowsTheFold`, `testHalvesSeeTheirOwnHeight`, `testSheetsAreTheirOwnWindow`).
- C8: `FoldRail` con visor de letra grande, «Pestaña, 1 de 4», rasgo de barra de pestañas y tocar la elegida vuelve al principio (`tabReturn`).
- C9: al doblar con el teclado arriba, Buscar devuelve el foco al campo.
- C10: revisado: escribe solo cuando quien lo abrió se pinta y el panel sigue abierto; se deja dicho en el código.
- C11: las notas en hoja, en el Diario y en la Mac se olvidan al cerrarse; la de hoja no es de la pila de atrás.
- C12: las pestañas salen de una sola lista.
- C13: el documento dice lo que hace el código (Spread y la Mesa, FoldSplit, hojas, BottomBar con Buscar).
- C14: fuera `Duo.onePane`; `enum Duo` dice lo que es.
- C15: `FoldListPlace` en vez de texto en el entorno.
- C16: `letterIndexByStrip` y `letterIndexBySpine` con nombre, cuadradas por prueba.
- C17: `Space.joined` y `Window.noRail` en vez de `Size.collapsed`.
- C18: los números de `CGRect`/`CGSize`/`CGPoint`/`scale:`/`time:` con nombre en Theme, y el lint los vigila.

## A · Duo cerrado (de pie y acostado)

A1 Alta · Letra gigante en capturas que deberían ir con letra normal (de bienvenida-3 a diario-semana, de pie): el estudio no fija el tamaño de letra.
A2 Alta · biblioteca-lista y portada-internet en blanco, diario-mes en la pantalla de inicio, ficha-oscuro en claro (de pie).
A3 Alta · icloud-no-bajo y resumen-sesion: iOS regresa la hora al costado y tapa el «+» y la fecha.
A4 Alta · Acostado, la barra de pestañas flota a ~70 pt del pie, en medio del contenido, y tapa «Empezar a leer», el Diario y filas.
A5 Alta · Ficha: «Empezar a leer» bajo la barra (acostado medio tapado, de pie fuera de la vista).
A6 Alta · Buscar acostado: campo, barra y franja muerta se comen ~40 % del alto; con AX5 no se ve ningún resultado.
A7 Alta · Por revisar › Elegir varios acostado: no queda ninguna fila a la vista.
A8 Alta · Lector acostado: la tarjeta flota a media altura con renglones detrás y debajo.
A9 Alta · Lector acostado AX5: solo «Capítulo primero», la tarjeta tapa el primer renglón.
A10 Alta · Lector de pie cerrado: columna de ~250 de 466 pt, ~34 letras por renglón, 100 pt vacíos a cada lado.
A11 Alta · Biblioteca lista AX5: «TÍTU-LO» partido con guion junto a «LETRA».
A12 Alta · Nota en edición: el primer renglón cortado bajo «Ayer» (A28 de la ronda 3).
A13 Media · Nota: dos salidas al editar sin decir cuál guarda; la edición muestra el marcado crudo (A29).
A14 Alta · Acostado con AX5: ningún libro entero ni la acción principal; la barra tapa el título (A32).
A15 Media · «Aa» tapa todo el libro, acostado y de pie (A24).
A16 Media · Hojas acostado: tarjetas de ~530 pt con la ✕ o «Guardar» en otra orilla; Editar datos sin portada a la izquierda (A43).
A17 Media · Editar datos y Nueva regla: título, rótulo y contenido en tres márgenes (A42).
A18 Media · Acostado: columna de ~530 pt pegada a la izquierda; las acciones del encabezado unas en la columna y otras en la orilla.
A19 Media · Acostado: barra de pestañas y aviso corridos ~28 pt a la izquierda del centro.
A20 Media · De pie: «Editar» apretado junto a la hora, a media barra.
A21 Media · Cinco formas distintas de salir, cada una a otra altura (A12 de la ronda 3).
A22 Media · Bienvenida acostada: títulos sin alinear, «GABINETE» centrado, raya a medias, 100 pt vacíos.
A23 Media · Bienvenida 4 con letra grande: no se ve «Conectar Readwise».
A24 Media · Por revisar con letra grande: la explicación llena la pantalla.
A25 Media · Biblioteca con letra grande: el encabezado se come la pantalla, ningún libro entero.
A26 Media · Buscar en el libro acostado: los resultados no enseñan su pasaje.
A27 Media · Diario semana acostado: «6 / de diciembre» partido; títulos de las dos partes a alturas distintas.
A28 Media · Botones apagados («Agregar regla», «Conectar Readwise») se ven como pista de un campo.
A29 Media · Hendidura: la frase que viene en un gris que no pasa el contraste.
A30 Media · Fecha fija en lunes: la semana sale vacía; la Mesa vacía no está diseñada (A40).
A31 Baja · Ajustes: el dibujo de Lectura cortado, sus tarjetas encimadas.
A32 Baja · Lector: «99 palabras ›» en claro y no en oscuro.
A33 Baja · Lector AX5: el capítulo queda en «C…».
A34 Baja · Lector cerrado: sombra de lomo en la orilla izquierda sin pliegue.
A35 Baja · Letra grande: la rayita del filtro elegido bajo la primera letra.
A36 Baja · El texto de abajo se transparenta en la barra de pestañas como letras fantasma.
A37 Baja · icloud-bajando: «Posibles duplicados» solo en su renglón parece subtítulo.

### Qué se hizo con A

- A1, A2: el estudio fija la letra en cada arranque (`-UIPreferredContentSizeCategoryName`), espera a que la app de antes se cierre de verdad y revisa cada captura: casi en blanco, la pantalla de inicio o el tema equivocado se repiten y, si siguen mal, quedan en `avisos.txt`. Además, tope a la bisagra y una pausa tras prender el simulador (se quedaba en «a display swap is already in flight»).
- A3: `DuoBars.install()` apaga la franja de la hora también en las subclases que la piden por su cuenta.
- A4, A8, A5: el Duo cerrado y acostado reserva 82 pt al pie sin pintar nada; `.trimsDeadBottom()` (raíz de cada ventana y cada hoja) los devuelve a la app. Las pestañas van en la barra de la app pegada al pie, la tarjeta del libro abajo y «Empezar a leer» siempre a la vista (`Spread(footer:)`).
- A7, A18: con el pie recuperado y las columnas sin tope en una ventana baja, se ven filas y las acciones llegan a la orilla.
- A10: el libro usa el aire de los lados de ahora (se quedaba con 76 pt de una franja que ya no estaba): el renglón llega a su margen.
- A11, A25, A35: la letra grande ya no parte «TÍTULO»; el trazo del filtro mide su palabra.
- A15: «Aa» abre a lo más `Window.peekSheetShare` de la ventana y se desplaza; el libro se ve detrás.
- A16, A17: una hoja en una ventana baja sin pliegue va a todo lo ancho, con sus botones en sus orillas.
- A22: la marca de la bienvenida va en el margen, como el título.
- A24: la explicación de Por revisar se abre con «Más» (`HelpText`).
- A26: dos causas: el renglón de una copia escondida movía el pasaje (`explicitAlignment`) y el primer resultado de cada capítulo compartía nombre con su capítulo.
- A27: las fechas del Diario no se parten (`glued`).
- A28: los botones apagados son `FormButton`, no una pista de campo.
- A29: `Emphasis.aside` sube a 0,62 y pasa el contraste.
- A31, A33, A34: el dibujo de Lectura cabe; el capítulo del pie dice su nombre, su primera palabra o el ícono; sin pliegue no hay sombra de lomo.
- A37: los filtros van en un renglón o el elegido con su menú, nunca uno solo abajo.
- A13: no se cambia: las notas son Markdown para que las abra Obsidian; el editor enseña el texto tal cual (decisión de la regla de Notas).
- A32: del estudio, no de la app: las palabras de la sesión dependen de lo que se leyó antes de esa captura.
- A6, A9, A12, A14, A19, A20, A21, A23, A30, A36: se revisan en las capturas de la ronda 5 con todo lo anterior.
