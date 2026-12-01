# Duo, ronda 10 (30 nov 2026)

Tres críticos: A (Duo cerrado), B (abierto y a medio abrir), C (código y sistema de diseño).

## C · Código y sistema de diseño

C1 Alta · NoteScreen.swift · «Dejar como está» no deja la nota como estaba si doblas o giras mientras escribes: la pantalla vieja guarda al desaparecer.
C2 Alta · NoteScreen.swift · Cerrado de pie, «Dejar como está» y «Guardar la nota» quedan los dos a la izquierda.
C3 Alta · NoteScreen.swift · A medio abrir, «Guardar la nota» baja a la franja, que el teclado tapa.
C4 Alta · NoteScreen.swift, DiaryScreen.swift · `navigationDestination(item:)` no suma su lugar en la pila: sin «atrás» en un pliego.
C5 Alta · Layout.swift + ReviewScreen.swift · Mostrar u ocultar el pie cambia de rama y rehace la lista de «Por revisar», que vuelve arriba.
C6 Media · NoteScreen.swift · Dos botones de texto a mano en la barra de la nota.
C7 Media · ReaderToolsSheet.swift · El comentario dice «la misma ✕ que Aa, en el mismo lugar» y no es así.
C8 Media · Layout.swift, Components.swift · A medio abrir, en una pantalla de toda la ventana solo baja el «atrás»; la acción sigue arriba, y el panel no esconde la barra de abajo ahí.
C9 Baja · sistema-diseno.md, ReaderView.swift · Documento y comentario de `pageTop` no dicen lo que hace el código.
C10 Baja · Components.swift · Comentarios de `BarButton` y `SheetActions` con ejemplos que ya no son.
C11 Baja · Layout.swift · El comentario de `FoldBack` solo habla del pliego.
C12 Baja · RondaCincoDuoTests.swift · Tres pruebas no atrapan lo que dicen.
C13 Baja · SearchScreen.swift + sistema-diseno.md · El catálogo no dice que con letra grande la búsqueda esconde su título.

## Qué se hizo con C

- C1, C2, C3, C6: la nota vuelve a una sola salida, «Guardar la nota»: se guarda sola, como en Notas de Apple (un descarte se perdía al rehacerse la pantalla). Mientras escribes, su acción va arriba (`ScreenAction(typing:)`). El documento lo dice.
- C4: `(item:)` también suma su lugar; la prueba revisa los dos.
- C5: `SpreadFooter` decide `shown` adentro de cada rama.
- C7, C9, C10, C11: comentarios y documento corregidos.
- C8: `WindowLayout.touchesBelow` es la regla para el «atrás», la acción y la barra escondida bajo un panel.
- C12: las pruebas miran `formScreen` mismo, la cápsula de lo que confirma y cualquier `BottomBar` con un `PrimaryButton`.
- C13: el catálogo lo dice.
