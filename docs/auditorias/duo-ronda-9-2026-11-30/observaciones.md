# Duo, ronda 9 (30 nov 2026)

Tres críticos: A (Duo cerrado), B (abierto y a medio abrir), C (código y sistema de diseño).

## C · Código y sistema de diseño

C1 Alta · NotebookScreen.swift:76 + Layout.swift · «Llevar a una nota» se pega a la lista del Cuaderno, que abierto de pie es la mitad de abajo: el panel llena esa mitad, bajo el teclado.
C2 Alta · SessionSheet.swift · La nota de la sesión se abre escribiendo, sin `typing:` y dentro del resumen, ya en la mitad de abajo.
C3 Alta · ReaderView.swift · La primera vez que la ventana toma una forma con los controles escondidos, la página aprende el alto sin la hora y salta al mostrarlos.
C4 Media · ReaderView.swift · `typing: tools == .search` pasa a `false` al cerrar: el panel brinca de mitad mientras se desvanece.
C5 Media · Layout.swift · A medio abrir, los paneles en los que se escribe dejan sus botones arriba, contra R2-D4-B y R2-D7-B.
C6 Media · PanelPlacementTests.swift · Nada vigila que cada panel con un campo lleve `typing:`.
C7 Media · Components.swift · `.fixedSize` anula `lineLimit(1)`: un nombre largo se sale de la barra.
C8 Media · RondaCincoDuoTests.swift · Las pruebas nuevas buscan texto con la sangría exacta.
C9 Baja · RondaCincoDuoTests.swift · `testOnlyClosingGoesRight` se salta con un comentario y no ve `sheetActions(leave:)`.
C10 Baja · PanelPlacement.swift + sistema-diseno.md · Dicen que con `-duo.half sheet` las herramientas van como hoja alta, pero Buscar va arriba.
C11 Baja · Components.swift · El comentario cita «ronda 9» para un arreglo de la ronda 8.
C12 Baja · NoteScreen.swift · `Theme.ink.opacity(0)` por transparente, y un fundido a mano sin pieza en el catálogo.
C13 Baja · PanelPlacement.swift · `SearchHere` vive y se prueba en el archivo de `PanelPlacement`.
C14 Baja · MesaScreen.swift · A medio abrir, el «Empezar a leer» de la Mesa sigue otra regla que el de la ficha y el documento no la registra.

## Qué se hizo con C

- C1, C2: un panel que va en una mitad sube a la raíz cuando quien lo abre no cruza el pliegue (`outsideHalves`): desde la lista de abajo o desde «Sesión terminada», va en su mitad. La nota de la sesión dice `typing: true`.
- C3: con los controles a la vista se guarda el alto de verdad de cada forma; escondidos, una forma nueva toma el de la más alta vista.
- C4: `toolsTyping` recuerda si lo abierto era Buscar mientras se cierra.
- C5: a medio abrir, lo que se escribe va arriba con sus botones porque abajo va el teclado; el documento lo dice en `.sidePanel`.
- C6: `testEveryPanelWithAFieldSaysTyping` revisa cada `.sidePanel` de la app: si lo que abre tiene un campo, la llamada dice `typing:`.
- C7: `IdealWidthUpTo` da al nombre su ancho entero hasta `Size.barTitleShare` de la ventana, y de ahí «…». Está en el catálogo.
- C8: las pruebas comparan el código sin espacios (`flat`); la de la Mesa cuenta que el botón aparezca una vez por forma.
- C9: la única excepción a la izquierda es «Cerrar la nota», por nombre; una salida sola con `sheetActions` también se revisa.
- C10: el comentario y el documento dicen que Índice, Marcas y «Aa» van como hoja alta, y Buscar sigue arriba.
- C11: el comentario dice ronda 8.
- C12: `.fadesUnderTop()` en Components, con `.clear`, en el catálogo junto a `editorFade`.
- C13: `SearchHere` en su archivo, con `SearchHereTests`.
- C14: el documento registra la regla de la Mesa junto a `BridgeGap`.
