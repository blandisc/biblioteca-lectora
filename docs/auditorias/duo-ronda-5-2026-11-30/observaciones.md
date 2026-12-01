# Ronda 5 del iPhone Duo: observaciones de los tres críticos (30 nov 2026)

Con las correcciones de A y C de la ronda 4 (commit f646e3e). Capturas: /tmp/gabinete-duo-estudio/ronda-5/<modo>/<pantalla>.png.

## C · Código y sistema de diseño

C1 Alta · FormButton pinta la acción en verde; la regla 1 dice que las acciones van en tinta, y la prueba solo mira pantallas.
C2 Alta · ReadingColumn quita el renglón cómodo en toda ventana baja sin pliegue: la prosa de un iPhone grande acostado va de orilla a orilla.
C3 Alta · La barra de pestañas propia sube con el teclado (safeAreaInset); en Buscar acostado se apilan teclado, pestañas y campo.
C4 Media · DuoBars: el comentario y el documento dicen una cosa y el código reemplaza también a las subclases.
C5 Media · objc_getClassList al arrancar: costo sin medir y no cubre clases que se cargan después.
C6 Media · SheetWindow mide sin márgenes seguros y la ventana con ellos; una hoja media de iPhone se vuelve «baja».
C7 Media · Reglas calculables vigiladas con cadenas exactas (tope de «Aa», pestañas al pie, id de capítulo, dos trimsDeadBottom).
C8 Media · El pie del lector cae en la primera palabra del capítulo: «Capítulo», que no dice cuál.
C9 Baja · SortMenu y LetterJumpMenu con fixedSize: en el VStack de CountLine ya no se pueden partir.
C10 Baja · besideSpine cuenta el pliego desde el origen de la ventana, sin la columna de pestañas.
C11 Baja · Space.joined usado como cero genérico.
C12 Baja · ReaderSpread.make sigue documentando la memoria que se quitó.
C13 Baja · ReviewScreen: los comentarios de split e intro cruzados.
C14 Baja · duo-estudio.sh: `timeout` no viene con macOS; check_shot toma portadas de color por la pantalla de inicio.

### Qué se hizo con C

- C1: `FormButton` en tinta; la prueba del verde también mira las piezas de acción.
- C2: en una ventana baja sin pliegue la columna llega hasta `Window.shortMeasure` (680), no de orilla a orilla (`WindowLayout.columnCap`, con prueba de conducta).
- C3: con el teclado arriba, la barra del pie se esconde.
- C4, C5: `DuoBars` vuelve a tocar solo la clase base; el comentario y el documento dicen lo que hace.
- C6: una hoja se mide con sus márgenes seguros, como la ventana.
- C7: pestañas al pie (`tabsAtFoot`), tope de columna (`columnCap`) y alto de «Aa» (`peekSheet`) son funciones de LectoraCore con pruebas de conducta.
- C8: si el capítulo no cabe, el pie dice lo que lo distingue («primero», `droppingFirstWord`).
- C9: orden y salto de letra en un renglón que se achica un poco, sin ancho fijo.
- C10: sin lugar medido, el pliego se cuenta después de la columna de pestañas.
- C11: cero donde es solo un número; `Space.joined` solo donde dos piezas van pegadas.
- C12, C13: comentarios corregidos.
- C14: el estudio usa `timeout` o, si no está, perl; la pantalla de inicio se reconoce porque no tiene el papel de Gabinete.

## A · Duo cerrado (de pie y acostado)

A1 Alta · Acostado, nota en edición: la barra de pestañas sube sobre el teclado y tapa la nota.
A2 Alta · De pie, resumen de sesión: iOS pone la hora al costado sobre «LUN · 30 NOV» y la corta.
A3 Alta · Acostado, ficha larga: el título en una columna de ~150 pt, ocho renglones, «Empezar a leer» fuera de la vista.
A4 Alta · Buscar en el libro: el teclado tapa todos los resultados; los pasajes se transparentan detrás.
A5 Alta · AX5 (Mesa, ficha, lista, Buscar): ningún libro entero ni la acción principal; en la Mesa la fecha más grande que «GABINETE».
A6 Media · «Aa»: acostado tapa todo menos el título; de pie se ve un renglón.
A7 Media · De pie: «Editar» y «Guardar la nota» a media barra, pegados a la hora.
A8 Media · Bienvenida 2: la tarjeta «En iCloud Drive» cortada por la raya del pie.
A9 Media · Bienvenida acostada: título y texto sin alinear; la raya del pie empieza antes de su columna.
A10 Media · Semana vacía (Mesa, Diario): un hueco de ~130 pt con rayitas; el vacío no está diseñado.
A11 Media · Buscar acostado: campo y barra se comen ~150 de 466 pt.
A12 Media · Por revisar › Elegir acostado: una sola fila a la vista.
A13 Media · Lector continuo de pie: el texto corre debajo de «2 min para terminar el capítulo».
A14 Media · Diario mes de pie: el día de hoy y la leyenda bajo la barra de pestañas.
A15 Media · Resumen de sesión acostado: hoja a todo lo alto con 40 % vacío.
A16 Baja · Hojas: título, rótulo y contenido en márgenes distintos.
A17 Baja · Un círculo negro (la cámara) sobre el contenido en nota-edicion y «Aa».
A18 Baja · Herramientas del lector: los botones redondos se asoman tras la hoja; título centrado acostado y a la izquierda de pie.
A19 Baja · «Conectar Readwise» y «Agregar regla»: una raya suelta con otra sangría.
A20 Baja · Ajustes de pie: la tarjetita «ESTA SESIÓN» del dibujo cortada.
A21 Baja · Biblioteca lista: el índice A–Z pisa las rayas y corre la orilla derecha respecto a portadas.
A22 Baja · El texto de abajo se transparenta en la barra de pestañas.
A23 Baja · Editar datos acostado: la tarjeta de portada con ~350 pt vacíos a la derecha.

### Qué se hizo con A

- A1: ya lo resolvió C3 (la barra de pestañas se esconde mientras escribes); se vuelve a ver en la ronda 6.
- A2: cada controlador que aparece pide la franja de la hora apagada en su propia clase (`DuoBars`): la hoja de SwiftUI decía «automático» aunque su contenido llevara `.duoBars()`.
- A3: el título de la ficha tiene tope de `Size.shortTitleLines` renglones en una ventana baja.
- A4: el teclado de buscar en el libro baja solo al terminar en una ventana baja (`Window.keyboardRoomHeight`) y solo sube al abrir si no hay nada buscado.
- A5: rótulos, filtros, menús de orden y el encabezado de la Mesa crecen hasta `Letter.headerLargest`; con letra AX la Mesa pone el título y su botón antes que la portada.
- A6: «Aa» abre a lo más la mitad de la ventana (`Window.peekSheetShare` 0,5) y, acostado sin pliegue, va en la mitad derecha junto al libro (`sideBySide`).
- A7: la acción de una pantalla va en `ScreenAction`: con el Duo cerrado de pie, junto al «atrás» (`clockInBar`).
- A8, A9: en la bienvenida, volver y el paso van en un renglón, y la raya del pie de una página junto a otra empieza en su columna.
- A10: una semana sin lectura lo dice en un renglón, sin barras vacías (Mesa y Diario).
- A11: Buscar con el campo al pie en una ventana baja no repite «Buscar» arriba.
- A12, A14: en una ventana más baja que `Window.slimFooterHeight`, una pantalla empujada lleva su título en la barra junto al «atrás».
- A13: en continuo, el papel sólido empieza antes del pie (`Reader.folioFadeDrop` 8).
- A15: el resumen de la sesión, acostado sin pliegue, va en la mitad derecha junto a la Mesa.
- A18: las herramientas del libro llevan su título a la izquierda (`.leadingBarTitle`) y el lector esconde sus círculos mientras están abiertas.
- A19: la raya de la fila de `FormButton` empieza donde las demás.
- A20: la tarjetita del dibujo de Lectura lleva su aire abajo y cabe entera.
- A16: un formulario tiene dos márgenes: el rótulo y la nota de cada sección van a la orilla de su tarjeta, con el título (`.formEdge()`, `testFormLabelsLineUpWithTheTitle`); solo lo de dentro de la tarjeta lleva sangría.
- A23: las dos acciones de la portada son renglones que llegan a la orilla de la tarjeta, con su raya (`testCoverCardRowsReachTheEdge`).
- A17: falsa: el círculo es la cámara de la pantalla de fuera, que dibuja el simulador; nada de la app queda debajo (la hora y «Guardar la nota» la libran).
- A21: no se cambia: el índice A–Z va en el margen derecho, fuera de las filas, como en Contactos; las rayas de las filas terminan antes de él.
- A22: del sistema: la barra de pestañas de vidrio de iOS 26 deja ver lo que pasa debajo, borroso, a propósito.

## B · Duo abierto (de pie y acostado) y a medio abrir

B1 Alta · Abierto de pie, nota en edición: la mitad de abajo rota (rectángulo blanco, la lista del Cuaderno cortada a media palabra, un «atrás» huérfano).
B2 Alta · A medio abrir, nota en edición: el mismo destrozo; un engrane partido sobre un bloque blanco.
B3 Alta · A medio abrir, ficha: igual que abierta; «Editar», «Empezar a leer» y «Nota nueva» en la mitad que solo se mira.
B4 Alta · A medio abrir, Ajustes: la hoja ocupa todo; tema, interruptores y la ✕ arriba.
B5 Alta · A medio abrir, Cuaderno: «atrás» y «Editar» de la nota en la mitad de arriba.
B6 Alta · Abierto acostado, Ajustes: no se ve cómo cerrar; un círculo fantasma tras el wifi.
B7 Alta · Abierto acostado AX5: «Cortáz / ar» partido por el número y la flecha.
B8 Alta · Abierto de pie y a medio abrir, Mesa: «~15 h 36 min de lectura · Listo para leer» sobre el pliegue.
B9 Alta · Abierto acostado y a medio abrir, lector: la barra flotante tapa el final de la página derecha.
B10 Alta · Abierto de pie, Por revisar: la lista de arriba se corta en seco a media fila.
B11 Media · Abierto de pie, lector: el texto corre por encima del pliegue horizontal.
B12 Media · Abierto de pie, Diario semana: el eje de la gráfica sobre el pliegue y un hueco muerto arriba.
B13 Media · Abierto de pie, Ajustes: el dibujo de Lectura partido por el pliegue; tarjetas cortas dentro de la hoja; la ✕ fuera de la esquina.
B14 Media · Abierto de pie: la columna termina en distintos márgenes derechos según la pantalla.
B15 Media · Abierto de pie, índice del libro: tres márgenes derechos (título centrado, «Volver al libro», lista).
B16 Media · Abierto de pie: la barra de pestañas flotante tapa la única fila que asoma abajo.
B17 Media · Abierto de pie, Mesa AX5: la barra tapa «ESTA SEMANA» y «Diario ›».
B18 Media · Abierto de pie, Mesa: no es lista | detalle; «EN LA MESA» empujada al fondo.
B19 Media · Abierto de pie, ficha larga: el título en 10 renglones en ~260 pt.
B20 Media · Abierto acostado AX5: la columna de pestañas toca la orilla izquierda.
B21 Media · Abierto acostado, nota en edición: la columna de pestañas sube con el teclado.
B22 Media · Abierto acostado: los títulos de las dos mitades a alturas distintas.
B23 Media · A medio abrir, lector: la página de arriba con párrafo y medio y huecos muertos.
B24 Media · A medio abrir, bienvenida 2: «Volver al paso anterior» arriba, sin forma de botón.
B25 Media · Abierto de pie, bienvenida 1: título arriba, párrafo pegado al pliegue abajo, dos huecos.
B26 Baja · Abierto de pie, resumen de sesión: ~440 px vacíos bajo los botones.
B27 Baja · Abierto acostado, resumen de sesión: «PALABRAS POR MINUTO» en dos renglones; las cifras desalineadas.
B28 Baja · Abierto de pie, «Aa»: la última fila toca el borde inferior.
B29 Baja · Abierto acostado, lector: el pie dice cosas distintas según la postura.
B30 Baja · Abierto acostado, Cuaderno: la nota a la derecha trae un «atrás» aunque la lista se ve.

### Qué se hizo con B

- B1, B2: el teclado no cuenta para saber si caben las dos mitades: escribir en la nota de arriba ya no deshace el pliego a media escritura (`testKeyboardDoesNotUndoTheFold`).
- B6, B13 (la ✕): la ✕ de Ajustes va en el renglón del título de la página derecha, a su orilla: no cae bajo la hora y las dos páginas empiezan a la misma altura.
- B7: con la letra más grande, el dibujo del estante se quita y el nombre no se parte (`testShelfNameNeverSplitsAtLargestText`).
- B8, B18: abierto de pie, el libro que lees va en su forma corta y cabe arriba del pliegue; tu semana y la mesa, abajo (`testDeskBookFitsAboveTheFold`).
- B13, B14, B15: con el pliegue de lado a lado, todas las pantallas llegan a la misma orilla derecha (`columnCap`).
- B20, B21: la columna de pestañas no sube con el teclado y sus nombres tienen aire a los lados (`testRailStaysPutAndKeepsItsAir`).
- B28: «Aa» en la mitad de abajo deja aire bajo su última fila.
- B19: ya corregido en a3b6dbc (título de la ficha con tope); la captura de la ronda 5 era de antes.
- B3, B4, B5, B24: Fernando eligió R2-D7-B: a medio abrir, los botones de lo que abres arriba bajan a una franja bajo el pliegue (`FoldPair.bridged`, `testHalfOpenBridgeSitsBelowTheFold`).
- B11, B23: Fernando eligió R2-D8-A: abierto de pie, el libro es una sola página alta; no se cambia.
- B9: Fernando eligió R2-D9-A: los controles del libro flotan sobre la página y se van al tocar; no se cambia.
- B29: de los datos: «285 palabras» es lo que se leyó en esa sesión; sin sesión no se dice.
- B30: no se cambia: el «atrás» de la página derecha dice a dónde vuelve (D13-B, decisión de Fernando).
- B10, B12, B16, B17, B22, B25, B26, B27: se revisan en las capturas de la ronda 6 con todo lo anterior.

Decisiones (Canvas https://claude.ai/artifact/RcmusFsk98yogSK3WvU8HC): R2-D7-B · R2-D8-A · R2-D9-A (Fernando, 30 nov 2026).
