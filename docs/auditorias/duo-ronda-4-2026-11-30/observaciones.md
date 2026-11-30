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
