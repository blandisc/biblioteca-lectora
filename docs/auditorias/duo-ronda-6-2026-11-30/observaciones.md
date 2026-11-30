# Ronda 6 del iPhone Duo: observaciones de los tres críticos (30 nov 2026)

Con las correcciones de A, B y C de la ronda 5 (hasta 476e147; R2-D7-B se construyó después, en 610ac09).
Capturas: /tmp/gabinete-duo-estudio/ronda-6/<modo>/<pantalla>.png.

## C · Código y sistema de diseño

C1 Alta · La hoja de `.sidePanel` hereda `bridgeBelow` y `headingInBar`: a medio abrir, Editar datos lleva 48 pt muertos y sus botones a la barra de abajo.
C2 Media · `listWindow` se mide con el pliego sin franja; la lista cuenta portadas con 60 pt que no tiene.
C3 Media · `Size.shortTitleLines` 4 y `Size.titleLinesShort` 3: dos tokens casi iguales para la misma regla.
C4 Media · MesaScreen: el comentario «a lo más tres renglones, como en la ficha» miente.
C5 Media · Mesa con letra AX quita la portada (el documento dice «antes que la portada») y pierde el origen de la apertura del libro.
C6 Media · El comentario de `BarButton` quedó pegado a `ScreenAction`.
C7 Media · DuoBars: el comentario dice «la de quien lo presenta» y el código recorre el presentado.
C8 Media · `keyboardRoomHeight` 700: «un iPhone de pie mide más» es falso para el iPhone SE (667).
C9 Media · A medio abrir, el pie de `Spread` en la barra de abajo pierde el tope de letra y queda dentro del vidrio.
C10 Media · `leadingBarTitle` corta el título a media palabra y sin tope de letra.
C11 Media · `ScreenHeading(title: "")` es un encabezado vacío para VoiceOver.
C12 Baja · SettingsScreen: el comentario de la ✕ miente desde B6.
C13 Baja · `slimFooterHeight` con dos significados y `keyboardRoomHeight` repite el mismo 700.
C14 Baja · El título en la barra también se activa abierto de pie; el documento no lo dice.
C15 Baja · Bienvenida en la Mac: «Paso N de M» se fue a la derecha sin que nadie lo pidiera.
C16 Baja · BottomBar: un `0` suelto que la prueba exige.
C17 Baja · `formEdge()` no hace nada antes de iOS 26 y el documento no lo dice.
C18 Baja · El truco del título apartado se copia de `LargeSheetTitle`.
C19 Baja · `BridgeGap` y `bridgeBelow` sin fila en el catálogo.
C20 Baja · La prueba de `.formEdge()` cuenta en todo el archivo.
C21 Baja · RondaCincoDuoTests: el alto del pie inventado (30).
C22 Baja · La prueba de `.primaryAction` solo busca ese texto.
C23 Baja · La regla de la ✕ de Ajustes depende de la sangría.
C24 Baja · «No leíste esta semana.» con punto en la Mesa y sin punto en el Diario.

## B · Duo abierto (de pie y acostado) y a medio abrir

B1 Alta · Nota en edición, abierto de pie y a medio abrir: la mitad de abajo se rompe (la lista corrida, «‹ uaderno», un rectángulo blanco).
B2 Alta · Hendidura acostado: el panel no tapa toda la pantalla; asoman renglones cortados y cruza el pliegue.
B3 Alta · A medio abrir, lector AX5: arriba solo «Capítulo primero», ni un renglón.
B4 Alta · Mesa AX5 de pie: «Listo para leer» sobre el pliegue y «Empezar a leer» separado de su libro.
B5 Alta · Biblioteca y ficha AX5 de pie: la mitad de arriba corta un renglón a media altura antes del pliegue.
B6 Alta · Acostado, Reglas y Readwise sin «atrás» ni ✕; la izquierda atenuada.
B7 Alta · Índice, marcas y buscar del libro: el botón de arriba a la izquierda dice «Do…».
B8 Alta · Hojas de pie: 16 pt a la izquierda y 100 pt a la derecha.
B9 Media · Acostado, «Guardar cambios» y «Usar esta portada» escondidos en «···».
B10 Media · Hojas de pie que cruzan el pliegue con contenido encima.
B11 Media · Acostado, «No leíste esta semana» dos veces lado a lado; «Diario ›» lleva a lo ya abierto.
B12 Media · Lector AX5 y continuo acostado: «Capítulo primero» en las dos mitades; subrayados cortados con «…».
B13 Media · Acostado: la derecha titula a veces chico y centrado, a veces grande a la izquierda.
B14 Media · A medio abrir, lector: el texto termina 80 pt antes del pliegue; abajo papel vacío.
B15 Media · Abierto de pie: Buscar del libro en hoja completa que cruza el pliegue; Índice y Marcas en la mitad de abajo.
B16 Media · Lector acostado: la página derecha empieza 20 pt más arriba que la izquierda.
B17 Media · Bienvenida: la mitad de arriba es solo un título con 200 pt de aire.
B18 Media · La nota abierta trae un «‹» que no dice a dónde vuelve.
B19 Media · De pie: lo de arriba no corresponde a la lista de abajo (serie con «Todos», nota con «Subrayados»).
B20 Baja · Biblioteca de pie: los textos de las filas en tres orillas.
B21 Baja · De pie: hojas con media mitad vacía (Calibre, resumen).
B22 Baja · Ajustes acostado: «GABINETE» cortado contra el borde.
B23 Baja · Portada de internet: tres orillas izquierdas.
B24 Baja · Mesa de pie: los pies de las portadas de «En la mesa» bajo la barra de pestañas.

## A · Duo cerrado (de pie y acostado)

A1 Alta · Acostado, ficha AX5: «Empezar a leer» partido por la barra de pestañas.
A2 Alta · Mesa AX5: «Empezar a leer» y «Listo para leer» bajo la barra de pestañas.
A3 Alta · De pie, ficha AX5: la portada a tamaño completo; el autor cortado.
A4 Alta · Acostado, Buscar AX5: ningún resultado completo.
A5 Alta · Índice, marcas y buscar del libro: el botón de arriba dice «Do…».
A6 Alta · Acostado: Buscar del libro en hoja completa; Índice y Marcas en panel.
A7 Alta · Acostado, «Aa»: un círculo negro tapa «Continuo»; las miniaturas cortadas.
A8 Alta · Resumen de sesión: «Cerrar resumen» es el botón oscuro.
A9 Alta · Acostado, resumen: «de 31 % a 36…» cortado.
A10 Alta · Ficha: «Nº 11» se lee «N º 1 1».
A11 Alta · Acostado, Biblioteca: el encabezado ocupa más de la mitad del alto.
A12 Media · Acostado, Biblioteca lista: las filas en la mitad izquierda.
A13 Media · Biblioteca: hueco de 40–60 pt entre el conteo y los estantes.
A14 Media · De pie, Biblioteca lista: «TÍTULO ↑↓» corrido por el índice.
A15 Media · AX5: el estante pierde su ícono; la portada de El Aleph desfasada.
A16 Media · Acostado, duplicados: la última fila cortada por la barra.
A17 Media · La portada de Rayuela no llena su marco.
A18 Media · De pie: la raya sobre la barra fija va de orilla a orilla; el botón a 8 pt de las pestañas.
A19 Media · Acostado, bienvenida: la raya sobre el botón sin margen derecho.
A20 Media · Acostado, bienvenida 2: la tarjeta toca la raya.
A21 Media · Títulos en la barra: centrados acostado, a la izquierda de pie; el Diario centrado siempre.
A22 Media · Diario mes: la leyenda bajo la barra de pestañas.
A23 Media · Acostado, Mesa: las portadas sin título.
A24 Media · Acostado, Mesa: la rayita de la pestaña en otra altura en Mesa.
A25 Media · Traer de Calibre: título y contenido en dos orillas.
A26 Media · Ajustes y sus subpáginas en márgenes distintos.
A27 Media · Portada de internet: tres orillas.
A28 Media · Nota en edición: el texto en 88 y «Hoy» en 72; sin salir sin guardar.
A29 Media · Ajustes: al bajar se van título y ✕; el contenido se corta en seco.
A30 Media · Acostado, Ajustes: la nota al pie bajo la raya de inicio.
A31 Media · Ajustes AX5: las muestras de Apariencia llenan la pantalla.
A32 Media · Acostado, Ajustes: la primera pantalla sin un ajuste que tocar.
A33 Media · «Conectar Readwise» con lápiz en la bienvenida y eslabón en Ajustes.
A34 Media · Acostado, bienvenida 4: sin botón principal.
A35 Media · Lector AX5: la barra de avance encogida; un segundo ícono de lista.
A36 Media · Lector sin controles: 140 pt vacíos arriba.
A37 Media · Selección sin texto resaltado.
A38 Media · Acostado: justificado con huecos grandes.
A39 Media · Acostado, «Aa»: nombres de letras partidos o cortados.
A40 Baja · Ficha: la serie dos veces.
A41 Baja · De pie, Mesa: la portada sola con 290 pt vacíos.
A42 Baja · Editar datos: hueco en Portada; «Guardar» pesa igual que «Dejar como está».
A43 Baja · Estante: «Cortázar» dos veces.
A44 Baja · Bienvenida 1: 220 pt muertos.
A45 Baja · Bienvenida 2 y 3: descripciones más angostas que su vecina.
A46 Baja · Ajustes: el dibujo de Lectura corrido.
A47 Baja · Resumen: «PALABRAS POR MINUTO» en dos renglones; 200 pt vacíos.
A48 Baja · «4 NOTAS» sin control de orden.
A49 Baja · Ajustes › datos: la pista se ve igual que un valor.
A50 Baja · Lector: aire muerto bajo «Pág. 1 de 40».
A51 Baja · Acostado, Mesa: una raya verde suelta bajo la fecha.

## Qué se hizo con C

- C1, C2: la hoja de `.sidePanel` no hereda la franja ni el título en la barra; cada pila del pliego mide lo que ocupa con la franja (`placed`).
- C3: un solo tope de renglones del título en ventana baja (`Size.titleLinesShort`).
- C4, C5: la Mesa con letra grande dice lo que hace: título, botón, avance, cita y la portada al final (de ella sale el libro al abrirse).
- C8, C13: `Window.roomyHeight` reemplaza a `slimFooterHeight` y `keyboardRoomHeight`, con un solo significado y sin decir que un iPhone de pie mide más.
- C10, C18: `leadingBarTitle` usa el título grande de iOS en el renglón de la barra (`inlineLarge`), sin botón de vidrio ni truco copiado.
- C24: «No leíste esta semana» sin punto, como en el Diario.
- C6, C7, C12: los comentarios dicen lo que hace el código (el de `BarButton` en su pieza, DuoBars recorre lo presentado, la ✕ de Ajustes).
- C9: a medio abrir, el pie de `Spread` en la franja lleva el tope de letra de `BottomBar` y sin cápsula de vidrio.
- C11: un `ScreenHeading` sin título no se anuncia en VoiceOver.
- C14, C17, C19: el documento dice que el título sube a la barra también en cada mitad del Duo abierto de pie, que `.formEdge()` no cambia nada antes de iOS 26, y `bridgeBelow` · `BridgeGap` · `FoldPair.bridged` tienen su fila.
- C15: en la Mac el «Paso N de M» se queda a la izquierda.
- C16: `BottomBar` sin el `0` suelto.
- C20–C23: las pruebas revisan cada rótulo por su cuenta, cualquier `.primaryAction`, el pie sin alto inventado y la ✕ de Ajustes sin depender de la sangría.

## Qué se hizo con B

- B1: al armarse el pliego, lo empujado pasa a su página sin animar (`.transaction(value: paired)`); la lista ya no queda a medio regresar.
- B2: la Hendidura en el pliego va de orilla a orilla y desde la izquierda.
- B6: Reglas y una conexión abiertas a la derecha llevan la ✕ de Ajustes (`settingsPages(closing:)`).
- B7: ver A5.
- B8: una ventana sin pliegue de hasta 680 de ancho (una hoja abierto de pie) va de orilla a orilla (`columnCap`).
- B3: en una página baja la letra del libro crece con iOS hasta `Reader.shortTextScale`.
- B9: `.sheetActions` cuenta la hora y el wifi del renglón de la barra (`Window.barClock`): «Guardar cambios» baja al pie en vez de esconderse.
- B11: con el Diario al lado, la Mesa no repite tu semana.
- B13: ver A21.
- B16: un título que abre el archivo sin ser de capítulo no lleva el margen de WebKit; las dos páginas empiezan a la misma altura.
- B17: abierto de pie, el primer paso de la bienvenida lleva sus dos frases con el título.
- Quedan para la ronda 7: B4, B5, B10, B12, B14, B15, B18–B24.

## Qué se hizo con A

- A1, A3: la ficha con letra grande pone la portada chica junto al título y, en ventana baja, «Empezar a leer» fijo al pie.
- A2: la Mesa con letra grande pone su botón antes del avance.
- A5: ver C10.
- A8: «Escribir sobre ella» es el botón oscuro; «Cerrar resumen», el claro. La prueba de saltar ahora también atrapa «Cerrar…».
- A10: las cifras y el «Nº» de un rótulo van sin espaciar (`Tracking.none`).
- A39: si los nombres de las letras no caben junto a su muestra, en los cuatro mosaicos la muestra va arriba.
- A9: el avance del resumen va en `DotLine`.
- A11, A13: en una ventana baja, los estantes y las portadas pegados al conteo.
- A14: el conteo y su orden van fuera del margen del índice A–Z, a la orilla de las acciones.
- A21: todo título en la barra va a la izquierda en la serif de los títulos (`inlineTitle`, `inlineLarge`); `leadingBarTitle` desaparece.
- A25, A27: el título grande de una hoja es siempre el de la app, en su margen (`LargeSheetTitle`).
- A28: cada `TextEditor` devuelve el margen de más del sistema (`Size.editorInset`).
- A40: una serie con el nombre del libro dice «Libro 1 de la serie».
- A42: lo que confirma una hoja va en seminegrita.
- A49: `FieldRow` lleva su fondo de campo y lo escrito en tinta.
- Quedan para la ronda 7: A4, A6, A7, A12, A15–A20, A22–A24, A26, A29–A38, A41, A43–A48, A50, A51.
