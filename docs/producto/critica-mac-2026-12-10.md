# Crítica dura de la app de Mac (10 dic 2026)

Recorrido con clics, ventana de 1420 × 700, biblioteca de prueba de 22 libros y copia de 5000. Cada pantalla: lo que estaba mal, qué se hizo y lo que queda.

| Pantalla | Lo que estaba mal | Hecho | Queda abierto |
|---|---|---|---|
| Mesa | La portada del libro que lees (132) se veía más chica que la de «En la mesa»: la jerarquía al revés. La semana deja media columna vacía con un solo día. | Portada a 200 (`Mac.deskHero`). | La gráfica de la semana se queda igual que en el iPhone: con los días llenos dice cuánto leíste, y es la misma pieza en los dos. |
| Buscar | El campo al pie de la ventana, como el pulgar del teléfono; en la Mac se busca arriba. Selector y listas a 1150 de ancho. | Campo arriba, página centrada a 820. | Se quedan los dos buscadores a propósito: el de la barra filtra la tabla (como Finder o Música) y Buscar busca también en subrayados y notas, igual que en el iPhone. |
| Cuaderno | Notas a todo lo ancho: ~200 letras por renglón, ilegible. | Centrado a 820. | Las pestañas «Notas · Subrayados» se quedan: son las del iPhone y caben bien en la página centrada. |
| Por revisar | Filas de 1150 con la flecha a 1000 pt del título; «Más» suelto no decía qué abría. | Centrado a 820; «Leer más». | — |
| Posibles duplicados | «Se queda» a 1000 pt del título; media ventana vacía. | Centrado a 820. | — |
| Biblioteca (tabla) | Con la ficha abierta el autor se cortaba («Jorge Luis B…») con el título sobrado; «Buscar datos de 0 libros» en un botón apagado. Estado «Por leer» repetido 20 veces es ruido. | Autor a 130 mínimo; el botón dice «Buscar datos en internet»; «Por leer» en tinta tenue, así resalta lo que cambia. | — |
| Barra lateral | El menú de «Todos» decía «Buscar datos de 0 libros incompletos». Armaba los renglones de los 5000 libros por su cuenta (lento). | «No hay libros incompletos»; renglones compartidos. | — |
| Ficha | «Número en la serie» vacío en libros sin serie. Botón «Portada ⌄» sin decir qué hace con la portada. | El número solo con serie; el botón dice «Cambiar portada». | — |

## Rendimiento (5000 libros, Release, Instruments, 3 aperturas cada una)

| Medida | Antes | Después | Cambio |
|---|---|---|---|
| Trabajo de Gabinete en el hilo principal al abrir | 4205 ms | 1552 ms | −63 % |
| Trabas que detecta macOS | 2667 ms | 1010 ms | −62 % |
| Hilo principal total (con macOS) | 5729 ms | 3367 ms | −41 % |

Lo que falta del total es de macOS (restaurar la ventana, el sistema de foco) y la lectura guardada de la biblioteca (~320 ms), que se queda a propósito para no pintar una ventana vacía.
