# Duo, ronda 11 (30 nov 2026)

Tres críticos: A (Duo cerrado), B (abierto y a medio abrir), C (código y sistema de diseño).

## C · Código y sistema de diseño

C1 Alta · App/Shared/Design/Layout.swift:1453 con App/Shared/Screens/SearchScreen.swift:80 · Desde la ronda 10, B5, abierto de pie y a medio abrir las dos mitades no se mueven con el teclado. En Buscar, el campo y los resultados van en la lista de abajo, así que al escribir el teclado tapa esa mitad entera y la lista ya no se encoge para dejarlos a la vista: buscas y no ves ni un resultado, y quizá ni el campo. Es el mismo problema que el documento ya corrigió para Buscar en el libro (docs/sistema-diseno.md:521), y `testStackedPairIgnoresTheKeyboard` solo busca el texto en el código.
C2 Alta · App/Shared/Screens/LibraryScreen.swift:18, 134 y 158 · Es el mismo error que la ronda 10, B11, arregló solo en la Mesa: la Biblioteca lee `window` (`isShort`) desde afuera del `FoldSplit`, que a la lista le pone su propia ventana baja (Layout.swift:1418). Abierto de pie y a medio abrir, la lista de abajo se arma como si fuera alta: «Por revisar» y los estantes van uno bajo otro y las portadas con el aire grande, lo que A33 y A11 quisieron evitar. Además, `testFoldBuildersDoNotReadFoldEnvironmentFromOutside` (RondaCincoDuoTests.swift) no revisa `windowLayout`, así que no lo atrapa.
C3 Media · App/Shared/Screens/ReviewScreen.swift:130 y 143 · «Completar los muy probables» lleva `checkmark.circle` y «Salir sin elegir» lleva `xmark.circle`, que en toda la app son «Leído» y «Abandonado» (Wording.swift:76-77 dice «cada uno con un solo significado»). Sobre una lista de libros, el ✓ se lee como marcarlos leídos, y ninguna prueba vigila que un ícono tenga un solo significado.
C4 Media · App/Shared/Reader/ReaderAppearance.swift:458-463 · La ✕ de «Aa» como hoja va pegada a `SectionHeader("Letra")` dentro de un `HStack` hecho a mano, con el espacio que pone el sistema, y no en el lugar para la derecha que ya tiene `SectionHeader` (Components.swift:718-740). Ahí la ✕ de 44 cuelga sin empujar el rótulo y baja a su renglón con la letra grande; así, el rótulo baja y con la letra más grande se aprieta.
C5 Media · App/Shared/Reader/ReaderAppearance.swift:461 frente a App/Shared/Screens/ReaderToolsSheet.swift:64 · El documento dice que «Volver al libro» de «Aa» y de las herramientas son «las dos igual» (sistema-diseno.md:550), pero una es `.glass` dentro del contenido, junto a «LETRA», y la otra es `.bar` en la barra (`.confirmationAction`): cambian de lugar y de estilo. Además, «Aa» usa `@Environment(\\.dismiss)` aunque Layout.swift:1033 pide `SheetDismiss` para las hojas que también se abren como panel.
C6 Media · App/Shared/Design/Layout.swift:1652 · A medio abrir, `BridgeGap` pinta `Theme.paper` en el lomo y en la franja aunque el formulario esté sobre `formPaper` hondo. Readwise y Reglas, abiertos desde Ajustes, vuelven a mostrar dos tonos de papel, justo lo que la ronda 10, A7, quería quitar.
C7 Media · App/Shared/Screens/CalibreMigrationScreen.swift:47-48 · «Traer de Calibre» lleva `Theme.sunken` puesto a mano «de donde se abre», pero también se abre desde la bienvenida, que va sobre el papel normal (WelcomeScreen.swift:64), así que ahí sale con otro tono. Además, el documento dice que usa `formPaper` (sistema-diseno.md:264) y no es así.
C8 Baja · App/Shared/Screens/MesaScreen.swift:273 · `FoldListReader` es una pieza general (leer lo del pliego desde adentro), pero quedó como `private` en la Mesa, sin entrada en el catálogo y sin poder usarse en las otras pantallas que arman un pliego (ver C2); va contra «nada se crea suelto» de CLAUDE.md.
C9 Baja · App/Shared/Screens/MesaScreen.swift:73-76 · Al quitar `@Environment(\\.inFoldList)` quedó su comentario `///` sin declaración debajo, separado por un renglón en blanco del de `beside`: no documenta nada.
C10 Baja · App/Shared/Design/Layout.swift:604 · `@Environment(\\.bridgeBelow) private var bridgeBelow` de `SidePanelModifier` ya no se lee en ninguna parte (las tres apariciones restantes solo lo ponen en `nil`): es código muerto que dejó quitar `touchesBelow`.
C11 Baja · App/Shared/Screens/MesaScreen.swift:248 · La cifra de tu semana sigue en `.bookTitle` también en una ventana baja, mientras que `StatTrio` (Components.swift:3836), la ficha y la sesión ya usan `.bookTitleShort` ahí (ronda 10, A21): la regla no se aplicó en la Mesa.
C12 Baja · docs/sistema-diseno.md:312 y 330 · `StatTrio` aparece dos veces en el catálogo de componentes con descripciones distintas («centradas», «baja a un segundo renglón»). Ninguna dice que con la letra más grande va una cifra bajo otra, a la izquierda, ni que en una ventana baja usa la letra chica.
C13 Baja · docs/sistema-diseno.md:248 · La fila de `ScreenAction` no dice que a medio abrir baja a la franja, que mientras escribes se queda arriba (`typing`) ni que bajo un panel no se ofrece (`panelCovers`): ya no describe el código (Components.swift:2185-2194).
C14 Baja · docs/sistema-diseno.md:216 y App/Shared/Design/Components.swift:55-57 · `.formScreen()` sigue diciendo «el mismo papel que el resto de la app», pero desde la ronda 10, A7, dentro de Ajustes va sobre el papel hondo (`FormPaper`).
C15 Baja · App/Shared/Screens/ReviewScreen.swift:135 · «Elegir todos» y «Quitar la elección» van sin dibujo junto a «Salir sin elegir», que sí lo lleva: en la misma fila de acciones, una se lee como acción y la otra como rótulo, justo lo que A25 quería evitar.
C16 Baja · Packages/LectoraCore/Tests/LectoraCoreTests/RondaCincoDuoTests.swift (`testRoundTenClosedDuo`) · Las comprobaciones de A6 buscan que no aparezca un texto con su sangría exacta (`"CapsText(text: title)\
C17 Baja · App/Shared/Design/Components.swift:2273-2274 · Lo que confirma, apagado, pasa a `Theme.secondaryInk` sobre la cápsula `glassProminent` aclarada, con el comentario de que «sí se lee». Ninguna prueba mide ese contraste: la regla de contraste de CLAUDE.md solo se revisa sobre el papel.

## Qué se hizo con C

- C1: Buscar se escribe en la lista: su pliego sí se encoge con el teclado (`FoldSplit(typesInList:)`).
- C2, C8: `InsideFold` lee la ventana y el lugar del pliego desde adentro; la Biblioteca y la Mesa lo usan, en el catálogo y con prueba.
- C3, C15: las acciones de Por revisar llevan dibujos que no son de un estado del libro, toda la fila; una prueba vigila que los dibujos de los estados no se usen para otra cosa (también el vacío de duplicados de la Mac).
- C4, C5: la ✕ de «Aa» va en el lugar de la derecha de su rótulo y cierra con `SheetDismiss`.
- C6, C7, C14: `BridgeGap` y «Traer de Calibre» usan `formPaper`; Ajustes lo pone también en el panel de Calibre.
- C9, C10: comentario huérfano y `bridgeBelow` muerto, quitados.
- C11: la cifra de tu semana en la Mesa usa `.bookTitleShort` en ventana baja.
- C12, C13: una sola fila de `StatTrio`; la de `ScreenAction` dice la franja, `typing` y `panelCovers`.
- C16: la prueba de A6 compara sin espacios.
- C17: no hecho: el contraste sobre el vidrio de iOS 26 no se puede medir en una prueba (el vidrio toma el color de lo que tiene detrás).

## A y B · Duo cerrado, abierto y a medio abrir (resumen)

Las capturas de esta ronda son de antes de los arreglos de C, así que varias observaciones ya estaban resueltas. Lo principal:

- A1, A2: «Aa» y el resumen, como hojas a media altura, flotan con orillas y esquinas distintas a las de una hoja entera. Es la hoja de iOS 26: no se cambia (queda dicho en el documento).
- A3, A4: la bienvenida cerrada cortaba su tarjeta y dejaba aire muerto abajo. Hecho: `.trimsDeadBottom()`.
- A5, A6, A8 a A13, A16 y A17 a A36: la selección, la ✕ de Ajustes, los cierres de las hojas, los anchos de los botones y otras de menor peso. Se revisan otra vez en la ronda 12, con las capturas nuevas.
- B2, B8: Ajustes con dos tonos de papel en el lomo y en el panel de Calibre. Hecho: `FoldSplit` y los paneles usan `formPaper`.
- B9, B10: la ✕ de «Aa» (captura de antes de C4). Hecho en C4.
- B1, B3 a B7 y B11 a B29: se revisan otra vez en la ronda 12.
