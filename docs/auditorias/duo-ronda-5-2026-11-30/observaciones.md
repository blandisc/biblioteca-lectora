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
