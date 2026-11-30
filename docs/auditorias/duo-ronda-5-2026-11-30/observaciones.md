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
- A16, A17, A21, A22, A23: se revisan en las capturas de la ronda 6 con todo lo anterior.
