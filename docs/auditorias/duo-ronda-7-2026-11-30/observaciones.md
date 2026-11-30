# Ronda 7 del iPhone Duo: observaciones de los tres críticos (30 nov 2026)

Capturas con las correcciones de la ronda 6 hasta 654fabb; el crítico C revisó el código hasta 6745f88.
Capturas: /tmp/gabinete-duo-estudio/ronda-7/<modo>/<pantalla>.png.

## C · Código y sistema de diseño

C1 Alta · A medio abrir, la pila de arriba se mide con la franja (559 en vez de 451) y deja de ser ventana baja: portada grande y título sin tope en 451 pt visibles.
C2 Alta · Acostada, la Mesa esconde tu semana y con ella su «Diario ›»: tras abrir un libro de la mesa no hay forma de volver al Diario; el aviso dice «Toca tu semana…».
C3 Media · La rama `bridgeBelow` de `SpreadFooter` nunca corre: la ficha solo usa `footer:` sin pliegue; a medio abrir «Empezar a leer» se queda arriba.
C4 Media · `BridgeGap` da por hecho una barra de abajo de 60: sin botones abajo, el contenido queda 60 pt más abajo, sobre el pliegue.
C5 Media · La ✕ de Ajustes a medio abrir se queda arriba mientras el «atrás» baja a la franja.
C6 Media · El panel en su página que no sube a la raíz sigue heredando `bridgeBelow` y `headingInBar`.
C7 Media · `.sheetActions` resta la hora a todo panel, también al de la mitad de abajo, que no la tiene.
C8 Baja · El comentario de `titleLinesShort` no dice que también vale con la letra más grande.
C9 Baja · El comentario de `shortMeasure` no dice que también vale en una ventana sin pliegue de hasta 680.
C10 Baja · `Tracking.none` sin fila en el catálogo.
C11 Baja · La fila de `.inlineTitle` pone «Conexión», que usa `.sheetTitle`.
C12 Baja · La prueba del pie del continuo cambia un 30 inventado por otra cota inventada.
C13 Baja · La prueba de la franja usa 56 y `Size.bridgeBar` vale 60.
C14 Baja · `20 * 60` (la sesión larga) suelto en MesaScreen y repetido en Components.

## Qué se hizo con C

- C1: en `FoldSplit`, lo de arriba se mide con su mitad visible (`pair`) y la lista con lo que le deja la franja (`placed`): a medio abrir la ficha vuelve a ser ventana baja.
- C2: con el Diario al lado, la Mesa conserva «Esta semana · Diario ›» (sin repetir la semana); el aviso dice «Toca «Diario» o un libro de la mesa…».
- C3: la ficha pone «Empezar a leer» como pie de su `Spread` también con la franja, así baja bajo el pliegue.
- C4: `BridgeGap` mide lo que ya ocupa la barra de abajo y deja libre el resto de `Size.bridgeBar`.
- C5: la ✕ de Ajustes (en su página y en Reglas o una conexión) baja a la franja (`SettingsClose`, `SettingsPageClose`).
- C6: el panel en su página y el subido a la raíz limpian `bridgeBelow` y `headingInBar`.
- C7: `panelBelowClock` (falso en la mitad de abajo): solo el panel de arriba resta la hora.
- C8, C9: comentarios de `titleLinesShort` y `shortMeasure` al día.
- C10: fila de `Tracking.none` en el catálogo.
- C11: la fila de `.inlineTitle` nombra a quien de verdad lo usa.
- C12: la prueba del pie usa el alto real del botón del pie (`Size.tapTarget`).
- C13: la prueba de la franja lee `Size.bridgeBar` de `Theme`.
- C14: `Reader.longSession` (20 min) en la Mesa y en el Diario.
- Pruebas: `testRoundSevenKeepsTheBridgeWhole` y los cambios en `RondaCincoDuoTests`.
