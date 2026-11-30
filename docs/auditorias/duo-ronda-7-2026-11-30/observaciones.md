# Ronda 7 del iPhone Duo: observaciones de los tres críticos (30 nov 2026)

Capturas con las correcciones de la ronda 6 hasta 654fabb; el crítico C revisó el código hasta 6745f88.
Capturas: /tmp/gabinete-duo-estudio/ronda-7/<modo>/<pantalla>.png.

## A · Duo cerrado (de pie y acostado)

A1 Alta · cerrado-vertical/buscar-otros-datos · «Escribir a mano», fijo al pie, queda detrás de la barra de pestañas.
A2 Alta · cerrado-horizontal/ficha-larga · La barra de pestañas corta «Empezar a leer».
A3 Alta · cerrado-horizontal · La pestaña elegida se marca distinto acostado (tinta y rayita verde) que de pie (verde en cápsula).
A4 Alta · cerrado-vertical/mesa · Al abrir, la barra de pestañas rebana «ESTA SEMANA · Diario ›».
A5 Alta · cerrado-vertical/diario-mes · El día de hoy queda tapado por la barra de pestañas.
A6 Alta · cerrado-horizontal/biblioteca-portadas · La barra tapa los títulos de la fila de portadas al abrir.
A7 Alta · cerrado-vertical/ficha · La barra fija corta «Libro 1 de la serie» y «Publicado 1951»; arriba de la portada sobran ~100 pt.
A8 Alta · cerrado-vertical/resumen-sesion · La hora y el wifi tapan la fecha de la Mesa.
A9 Media · cerrado-vertical/lector-paginas-ax5 · Con letra grande la barra de avance se encoge a ~40 pt.
A10 Media · cerrado-vertical/lector-paginas-ax5 · Dos íconos de lista casi iguales que hacen cosas distintas.
A11 Media · editar-datos, portada-internet · «Guardar cambios» y «Usar esta portada» sin negrita, iguales a «Dejar como está».
A12 Media · cerrado-vertical/icloud-no-bajo · «Volver a mi biblioteca» en verde.
A13 Media · cerrado-horizontal/ficha, ficha-larga, nota · ~75 pt vacíos entre los botones de arriba y el contenido.
A14 Media · cerrado-horizontal/ficha, nota · «Editar» cambia de lado entre de pie y acostado.
A15 Media · cerrado-horizontal/buscar · Buscar acostado sin título; campo y pestañas dejan ver dos resultados.
A16 Media · cerrado-horizontal/nota · La nota corre ~110 letras por renglón.
A17 Media · cerrado-vertical/buscar · La misma búsqueda dice «3 libros · 1 nota» y «3 resultados».
A18 Media · cerrado-vertical/lector-buscar · En el libro el campo va arriba; en Buscar, abajo.
A19 Media · cerrado-vertical/lector-buscar · «Aquí vas · pág. 1» entre resultados de la misma página confunde.
A20 Media · cerrado-vertical/lector-seleccion · No se ve texto seleccionado.
A21 Media · cerrado-vertical/lector-pagina-limpia, continuo, seleccion · ~130 pt vacíos arriba del texto.
A22 Media · cerrado-vertical/lector-indice, marcas · «Volver al libro» arriba a la derecha; otras hojas cierran a la izquierda.
A23 Media · cerrado-horizontal/ficha-larga · El título se corta y no se puede leer entero.
A24 Media · estante, serie, diario, por revisar, elegir datos · El título empieza ~3 pt a la izquierda de la lista.
A25 Media · editar-datos, portada-internet, Calibre · El título de la hoja en otro margen que botones y etiquetas.
A26 Media · ajustes-conexion, ajustes-reglas · Otro margen que Ajustes; el contenido brinca al entrar.
A27 Media · resumen-sesion · «Cerrar resumen» es una caja gris rellena distinta de los otros secundarios.
A28 Media · resumen-sesion · «PALABRAS POR MINUTO» en dos renglones; la fila queda chueca.
A29 Media · bienvenida-4-readwise · «Conectar Readwise» con lápiz; en Ajustes, eslabón.
A30 Media · bienvenida-3 vs biblioteca · El ícono de estante significa Calibre y también un estante.
A31 Media · biblioteca-lista-ax5 · Portada desalineada de su título; desaparece el ícono del estante.
A32 Baja · cerrado-vertical/ficha · «Nº 1» y «Libro 1 de la serie» dicen lo mismo.
A33 Baja · Biblioteca · El «+» antes del margen; las rayas terminan antes que la del encabezado.
A34 Baja · Biblioteca · ~50 pt vacíos entre «18 LIBROS» y «Por revisar».
A35 Baja · biblioteca-duplicados, portada-internet · La portada no llena su marco.
A36 Baja · bienvenida · La raya del pie brinca de altura entre pasos.
A37 Baja · diario · Flechas de fecha metidas; «TUS ÚLTIMAS SESIONES» apretado.
A38 Baja · por-revisar-elegir · «Dejar de elegir» ambiguo.
A39 Baja · cerrado-horizontal/mesa · «Nuevo» repetido, «Jorge Luis Borges» partido, «ESTA SEMANA» más alto que «GABINETE».
A40 Baja · buscar-resultados · Conteo en minúsculas; los demás en versalitas.
A41 Baja · buscar-resultados · Orillas del campo distintas de las de la barra de pestañas.
A42 Baja · lector-paginas · La tarjeta deja vacía la esquina de abajo a la derecha.
A43 Baja · resumen-sesion · Hueco vacío bajo los botones.
A44 Baja · cerrado-horizontal · La barra de pestañas acostada ocupa ~78 pt con espacio muerto.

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

## Qué se hizo con A

- A7, A13, A24 (y A2, A5, en parte): el título de una pantalla empujada vuelve a su renglón, en el margen de la lista; `inlineLarge` nunca lo ponía junto al «atrás» sino en un renglón grande propio. Sin título, la barra es de un renglón y no guarda el lugar del grande: la ficha y la nota suben 75 a 100 pt. Se quitó `headingInBar`.
- A3: la pestaña elegida de la barra de la app va en verde, ícono y nombre, como la de iOS.
- A12: los botones de un aviso del sistema van en tinta.
- A28: «por minuto» bajo «palabras»: el rótulo cabe en un renglón.
- A32: «Ficha Nº 11»: el número de ficha ya no se lee como el de la serie.
- A40: el conteo de Buscar en versalitas (`CountLine`).
- Así a propósito, escrito en el documento: lo que se desplaza pasa bajo las pestañas y se alcanza deslizando (A1, A4, A5, A6); con una hoja abierta, iOS pone la hora al costado sobre lo de atrás atenuado (A8).
- A11: «Guardar cambios» en negrita ya estaba en 6745f88, que esta captura no tenía; se revisa en la ronda 8.
- A16: la nota va en el renglón cómodo también acostada (`readingColumn(prose:)`).
- A34: el conteo de Biblioteca pegado a «Por revisar», también de pie.
- A37: las flechas del Diario en el margen.
- Así a propósito: A21 (el aire arriba del texto del libro es el lugar de sus botones, `Reader.pageMarginTop`); A14 (con la hora en el renglón de la barra, la acción va junto al «atrás», `ScreenAction`).
- A9: la barra de avance del lector mide al menos `Size.scrubberMin`; si no cabe, la página dice «1/300».
- A10: la lectura guiada con unos lentes, distinta del índice.
- A38: «Salir sin elegir».
- Así a propósito: A39 (el estado y el autor bajo cada portada, y un nombre en dos renglones antes que cortado); A23 (el título de un libro en una ventana baja, hasta `Size.titleLinesShort` renglones).
- Quedan para la ronda 8: A15, A17 a A20, A22, A25 a A27, A29 a A31, A33, A35, A36, A41 a A44.

## Pedido de Fernando: el espacio muerto de «Sesión terminada»

- Sobraba: la hoja abría siempre a media pantalla (`.medium`) aunque su contenido midiera menos. Ahora abre a la altura de su contenido y se puede subir a todo lo alto (`.fitsSheet`); con la letra más grande, a todo lo alto como antes.
- Lo mismo en «Llevar a una nota», la otra hoja a media pantalla fija. «Aa» ya medía lo suyo; las demás hojas son pantallas completas que se desplazan.
- Regla y prueba: ninguna hoja abre a media pantalla fija (`DesignRulesTests`, «hoja a media pantalla fija»).
