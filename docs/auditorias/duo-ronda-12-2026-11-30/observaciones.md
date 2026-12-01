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
