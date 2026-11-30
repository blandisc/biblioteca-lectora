# Duo, ronda 8 (30 nov 2026)

Tres críticos de solo lectura: A (Duo cerrado), B (abierto y a medio abrir) y C (código y sistema de diseño).

## C · Código y sistema de diseño

C1 Alta · RootView.swift:107 + Layout.swift:603-609 · «Sesión terminada» (`beside` sin `lowerHalf`) se abre como hoja sobre el pliegue con el pliegue de lado a lado.
C2 Alta · ReaderView.swift:161-165 · `pageTop = safeTop` al cambiar el tamaño: al girar o doblar con los controles escondidos toma el alto sin la hora y B3 vuelve; el orden de los dos `onGeometryChange` no está garantizado.
C3 Media · Layout.swift:606 · «Editar datos», «Portada», «Llevar a una nota» y los paneles de Por revisar, con campos, van a la mitad de abajo, que el teclado tapa.
C4 Media · ReaderToolsSheet.swift:156-158 · Buscar del libro como hoja abierto de pie no tiene pliegue (`ownWindow`): el campo también baja, y el comentario miente.
C5 Media · sistema-diseno.md:222 · El catálogo de `Spread` todavía dice «si lo principal cabe entero arriba».
C6 Media · ReaderView.swift:190 · `Size.collapsed` usado como relleno; para eso es `Space.joined`.
C7 Media · RondaCincoDuoTests · Las pruebas nuevas solo buscan cadenas, no el comportamiento.
C8 Baja · Layout.swift:606 + LaunchOptions.swift:100-103 · `-duo.half sheet` ya no afecta «Aa».
C9 Baja · Layout.swift:606 · `whole ||` es código muerto.
C10 Baja · ReaderToolsSheet.swift:137-143 · «Aquí vas» desaparece si los resultados que faltan están en tu misma página.
C11 Baja · sistema-diseno.md:220 · `.screenContent()` dice `Space.s` arriba en ventana baja; el código usa `Space.l`.
C12 Baja · RondaCincoDuoTests · `testBackHidingGoesBeforeTheRecipe` solo mira la primera aparición y solo en Screens.

## Qué se hizo con C

- C1, C3, C8, C9: dónde se abre un panel lo decide `PanelPlacement`, en el paquete y con su prueba (`PanelPlacementTests`). Con el pliegue de lado a lado (abierto de pie, a medio abrir), nada va como hoja sobre él: lo que se escribe («Editar datos», «Llevar a una nota», buscar en el libro, Readwise, los paneles de Por revisar) va en la mitad de arriba con el teclado abajo, como una laptop; lo demás, también «Sesión terminada», en la de abajo. `-duo.half sheet` vuelve a afectar «Aa». Se quitó `whole ||`. Esto cambia B2 de la ronda 7: Buscar en el libro ya no es hoja alta, va arriba con el teclado abajo.
- C2: el alto de arriba y la forma de la ventana se miden juntos, y cada forma recuerda lo más que bajó la hora: al girar o doblar con los controles escondidos y volver, la página no se mueve.
- C4: el comentario dice la verdad: el campo baja cuando el panel es hoja (su propia ventana, sin pliegue); abierto de pie va en la mitad de arriba con el campo arriba.
- C5, C11: el documento dice lo que hace el código (`Spread` siempre por mitades; `Space.l` arriba en ventana baja).
- C6: `Space.joined` en vez de `Size.collapsed` como relleno.
- C7: las dos decisiones se prueban por lo que hacen, no por su texto: `PanelPlacement` y `SearchHere` (dónde va «Aquí vas»).
- C10: «Aquí vas» va antes de los resultados de tu página, nunca entre ellos, y se ve aunque haya resultados en tu misma página.
- C12: la prueba del «atrás» revisa toda la app y cada vez que se esconde: debe ir justo antes de la receta.
