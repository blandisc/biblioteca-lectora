# Duo, ronda 12 (30 nov 2026)

Tres críticos: A (Duo cerrado), B (abierto y a medio abrir), C (código y sistema de diseño).

## C · Código y sistema de diseño

- C1 Alta · «Completar los muy probables» llevaba la varita, que en toda la app es «Buscar datos».
- C2 Alta · La prueba de «un solo significado» solo veía `systemImage:` literal: se le escapaban «Datos» en la Mac, «Hoja» y «Por páginas» en «Aa» y «terminó» en la Mac.
- C3 Media · El panel de Calibre quedaba fuera del papel hondo de Ajustes: su marco seguía claro.
- C4 Media · `.trimsDeadBottom()` dentro de la pila solo en la bienvenida; otras hojas con pila podrían tener el mismo pie flotando.
- C5 Media · El vacío «sin duplicados» de la Mac usaba la marca de «está repetido».
- C6 Baja · «Elegir todos» y «Quitar la elección» con cuadros, cuando la fila se elige con un círculo.
- C7 Baja · La prueba de los pliegos no revisaba que la ventana de cada mitad se leyera adentro.
- C8 Baja · La Mesa y Buscar leían `window.isShort` de afuera dentro de un `InsideFold`.
- C9 Baja · El documento decía que los «Volver al libro» de «Aa» y de las herramientas son iguales, y no lo son en lugar.
- C10 Baja · La regla de un ícono con un solo significado no estaba en el documento.

## Qué se hizo con C

- C1, C2, C5, C6, C10: un ícono dice una sola cosa en toda la app (regla 8 del documento): «Completar» con `text.badge.checkmark`, «Elegir todos» con la marca de la fila elegida, «Quitar la elección» con `circle.slash`, «Hoja» y «Por páginas» con dibujos propios, «Datos» en la Mac con `info.circle`, «terminó» con `checkmark`, el vacío de duplicados con `checkmark.seal`. La prueba ahora busca cualquier aparición de un dibujo de estado en la app.
- C3: el papel hondo va sobre todo Ajustes, también afuera del panel de Calibre.
- C7, C8: en un pliego en dos mitades, la ventana se lee adentro (`InsideFold { inner, … }`), y la prueba falla si `window.isShort`, `usableHeight` o `pane` se leen afuera; Buscar y la Mesa, corregidas.
- C9: el documento dice dónde va cada «Volver al libro»: en la barra de las herramientas y en el renglón del primer rótulo de «Aa», que a media altura no tiene barra.
- C4: se revisa con las capturas del crítico A (ninguna hoja lo mostraba en la ronda 11).

## A · Duo cerrado

- A1 Alta · Acostado con la letra más grande, la tarjeta del libro dice solo «primero» del capítulo.
- A2 Media · De pie, la hoja de la sesión deja ~100 pt vacíos bajo sus botones.
- A3 Media · Acostado, el panel de la sesión deja aire entre las cifras y el pie, y ~50 pt bajo «Cerrar resumen».
- A4 Media · La ✕ de «Aa» en su página no está en el mismo lugar ni mide lo mismo que la de las herramientas.
- A5 Media · En «Aa» acostado, un círculo negro tapa la raya de «PÁGINA».
- A6 Media · Reglas y Traer de Calibre: la franja del título en papel claro sobre lo hondo.
- A7 Media · Acostado, la tarjeta del libro toca el último renglón y no trae el título del libro.
- A8 Baja · La hoja «Portada» acostada deja ~155 pt vacíos bajo portadas chicas.
- A9 Baja · «Por revisar» (punto) y un estante (dibujo) empiezan su nombre a distinta distancia.
- A10 Baja · En «En la mesa», un pie de portada baja a tres renglones y los otros a dos.
- A11 Baja · Con la hoja de la sesión abierta, la cápsula de la hora corta la fecha de la Mesa de atrás.

## B · Abierto y a medio abrir

- B1 Alta · Abierto de pie, al editar la nota la lista baja ~110 pt y lo de arriba cruza el pliegue.
- B2 Media · Readwise y Reglas: la franja del título en papel claro (lo mismo que A6).
- B3 Media · Acostado, el título de la derecha va ~30 pt más arriba que el de la izquierda; la ✕ de Readwise en el renglón de la hora.
- B4 Media · De pie, «Tu Gabinete» termina cortada contra el pliegue, sin pista de que hay más.
- B5 Media · A medio abrir y de pie, el «⌄» y la ✕ de la guía y la hendidura no van en el mismo lugar.
- B6 Media · A medio abrir, las acciones de Por revisar se quedan arriba y la franja va vacía.
- B7 Media · A medio abrir, el «atrás» de «Elige los datos» baja como un «‹» suelto al centro.
- B8 Media · De pie con la letra más grande, el último renglón de arriba queda rebanado por el pliegue.
- B9 Media · De pie, un renglón del libro atenuado queda partido sobre el pliegue.
- B10 Media · De pie, la ficha larga corta el título aunque sobra espacio; la portada generada corta el autor.
- B11 Media · Buscar llega con la página de lo que abres vacía.
- B12 Media · La captura de Reglas a medio abrir muestra el Cuaderno con su mitad de arriba vacía.
- B13 Baja · Los títulos de lo que abres arriba siguen dos patrones.
- B14 Baja · A medio abrir, la página de arriba termina ~60 pt antes del pliegue.
- B15 Baja · En «En la mesa», El Aleph dice solo «Nuevo» y su autor baja.
- B16 Baja · Acostado con la letra más grande, «Empezar a leer» y la semana se parten.
- B17 Baja · Acostado con la letra más grande, «Plaza & Janés» y «Libro 1 de la serie» se parten.
- B18 Baja · El aviso «Falta parte de tu biblioteca» deja asomar letras por sus orillas.
- B19 Baja · En la bienvenida acostada, el título y su párrafo no comparten renglón.
- B20 Baja · En el último paso de la bienvenida, la raya del pie baja ~50 pt.
- B21 Baja · «Editar datos» cambia de forma al girar.
- B22 Baja · Acostado, el teclado cubre las dos páginas y de la nota quedan tres renglones.

## Qué se hizo con A y B

Hecho (comprobado con pruebas en `RondaCincoDuoTests.testRoundTwelve` y la compilación; se ve en la ronda 13):

- B1: mientras escribes arriba (una nota), la lista de abajo queda en papel (`WritingAbove`).
- A2: la hoja que mide su contenido ya no suma la raya de inicio.
- A4: «Aa» en su página cierra con la misma ✕ de barra que las herramientas.
- A6, B2: todo Ajustes en su papel hondo, también bajo su título, en el título grande de una hoja y en la barra fija de abajo.
- B3: en la página derecha, el título grande de una hoja baja a la altura del de la lista.
- A9: el punto de «Por revisar» y el dibujo de un estante en el mismo lugar (`rowMark`).
- B4, B8: abierto de pie, lo de arriba asoma su barra de desplazamiento al abrirse: hay más abajo del pliego.
- B6: a medio abrir, las acciones de Por revisar bajan a la franja.
- B7: a medio abrir, el «atrás» de la franja va a la orilla, no suelto al centro.

No hecho, con su razón:

- A1, A7: es a propósito y ya está en el documento. La barra dice el capítulo (si no cabe, lo que lo distingue) y flota sobre la página sin moverla (R2-D9-A).
- A5: no se repite; al volver a capturar, el círculo negro no sale (era la cascada de fondos a medio entrar).
- A3, A8, B14: el panel y las hojas son de alto fijo y su pie va abajo, como en iOS; el hueco es el de su contenido corto.
- B5: la ✕ de la guía, la de la hendidura y el «⌄» del libro salen de la misma medida (`chromeTop`, `chromeInset`); se revisa en la ronda 13.
- B9: la página del libro cruza el pliegue a propósito (R2-D8-A).
- B11: es el aviso de la página vacía (`FoldPlaceholder`), como «Ningún mensaje» en Mail.
- A10, A11, B10, B12, B13, B15–B22: se vuelven a mirar en las capturas de la ronda 13. Si siguen, quedan en su lista.
