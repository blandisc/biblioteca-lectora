# Lectura por viñetas · 16 de diciembre de 2026

Revisión local sobre ccdb15e, detector 10. La prioridad es que todo el texto tenga un turno de lectura y que la hoja, la imagen y el avance guardado coincidan.

## Resultado y alcance

[Medición por hoja](Cuadros.tsv) · Cada línea corresponde a una hoja desde 1. Los rectángulos siguen el orden occidental, con origen arriba a la izquierda y medidas en milésimas de página. Un paso puede ser la página completa. Una muestra vacía indica que esa hoja no se usó para clasificar el PDF.

| Obra | Hojas | Pasos | Hojas de un paso | Mediana / p95 en ms |
|---|---:|---:|---:|---:|
| Persépolis | 77 | 498 | 8 | 71 / 83 |
| La Liga I | 218 | 1014 | 47 | 90 / 125 |
| La Liga II | 230 | 1004 | 52 | 318 / 624 |
| Anda’s Game | 24 | 120 | 3 | 43 / 73 |
| Kavita, carpeta anidada | 3 | 5 | 1 | 43 / 65 |

Las dos entradas de Persépolis son idénticas por SHA-256. Las otras dos obras de la biblioteca son PDF distintos. Se usaron copias locales sin cambiar los originales. CBZ de prueba de [ComicTagger](https://github.com/comictagger/comictagger/tree/develop/testing/data) (objeto e12d05bcf1ef7cb3429973c4969f465bbb4bb17a) y [Kavita](https://github.com/Kareadita/Kavita/tree/develop/Kavita.Services.Tests/Test%20Data/ArchiveService/CoverImages) (0d288613085499d17219440f97bebaa758fcf8dd). El segundo ordenó 000, 001 y 200. No declara sentido. El primero declara lectura occidental.

Swift optimizado en Mac. Para repetir, abrir cada archivo local con ComicPages, pedir image a 2340 px (390 × 6, tope de lado 3000), pasarla a analyze sin resultados previos y cronometrar ambos juntos. Una pasada, con precarga desactivada en esta medición. En cada índice de PDFKind.panelSamplePages comparar PDFPageSampler a 600 px con ComicPages.panels. Los tiempos excluyen presentación, interacción y descarga. No son tiempos del iPhone. CoreGraphics emitió un aviso genérico en la corrida PDF, sin identificar hoja. Las 552 devolvieron imagen. Ningún rectángulo inválido ni duplicado exacto dentro de la misma hoja.

Guardar el plan por obra en ComicPlanStore temporal, cargarlo y recorrer cada índice de ComicPlan.step en ambos sentidos. Las 5272 parejas de avance y vuelta coincidieron, incluyendo 1094 cruces de página. Esto comprueba índices y persistencia del plan. No comprueba que la segmentación tenga sentido. Se contrastaron visualmente 11 hojas seleccionadas por discrepancias, recortes pequeños y portadas. La selección no estima una tasa global de aciertos.

## Dónde se pierde contenido

| Código | Evidencia contrastada con la hoja | Qué debe cumplir |
|---|---|---|
| C2a | Anda’s Game 13, el bloque de texto inferior derecho queda fuera de los seis encuadres. El último termina en 57,8 % del ancho. | Incluir los textos independientes. Si hay duda, mostrar la hoja completa sin oscurecerlos. |
| C2b | Persépolis 40, los cuadros superiores izquierdo y derecho dejan narración fuera del foco. En la 33 se separan los globos de la escena central y queda texto entre filas. | Ampliar el foco para incluir la narración vinculada. |
| C2c | Persépolis 20 tiene una cuadrícula de 3 × 3 y recibe 14 pasos. Liga I 88 tiene cuatro cuadros y recibe seis. Liga II 21 tiene cuatro franjas y recibe seis pasos, con solapamiento. | Mantener escenas y globos juntos. Contar estas páginas a mano como prueba de regresión. |
| C2d | Portada de Anda, cinco pasos. Kavita 2, dos recortes superpuestos. Liga II 3, dos recortes de un único emblema. | Reconocer ilustraciones únicas sin forzar un recorrido por fragmentos. |
| C2e | En 6 de 36 muestras cambia el número de pasos entre lectura y clasificación. Persépolis 33, 40 y 71, Liga I 2 y Liga II 21 y 192. En la 192 la muestra corta la columna derecha y omite del 49 al 70 % de la altura en esa columna. | Separar la clasificación del mapa de lectura. Usar una entrada canónica por hoja y conservar correcciones manuales. Aumentar versión solo al cambiar el detector y probar migración. |

El oscurecimiento deja contexto fuera del foco. Un texto fuera del foco puede seguir visible en ciertas proporciones de pantalla. Unir cuadros no recupera necesariamente un bloque que no está en ninguno. Hoy se puede elegir «Leer esta página entera» y deshacer la corrección.

## Estado del lector

Se ejecutó la lógica de ComicReader extraída en una prueba local sin la macro de observación de SwiftUI, con posición de biblioteca en memoria, PDF y CBZ reales, planes en carpeta temporal y servicios de nube y medición sustituidos. Se esperó la tarea de dibujo salvo en el caso rápido. Cada caso se repitió en los tres PDF y en Anda, en modo cómic. El archivo de tres imágenes solo se probó en el motor.

| Prioridad | Recorrido y resultado | Corrección y prueba de aceptación |
|---|---|---|
| Alta · C5 | En Cuadro pasar a Continuo, avanzar una hoja y elegir Cuadro. En 4/4 cambia la página y se conserva el mismo objeto de imagen anterior. En Persépolis pasa de 5 a 6 con la imagen de 5. | Al salir de Continuo cargar la hoja visible y publicar juntos imagen, cuadros, indicador y posición. Comprobar también saltos desde la tira mientras se desplaza. |
| Alta · C3/C6 | Desde el último cuadro avanzar y retroceder antes de terminar la carga. En 4/4 acaba en la siguiente. Con espera vuelve bien. Veinte saltos explícitos consecutivos sí acabaron en el último destino en 4/4. | Al invertir la intención cancelar el cambio pendiente. Comprobar también dos avances rápidos, con y sin vista general. |
| Alta · C3 | En horizontal abrir Página desde Cuadro. Falta la compañera en 4/4. Al saltar con la tira la elección sigue en Página pero wholePage pasa a falso. | Una sola fuente para el modo. Pedir ambas imágenes al cambiar y conservar la elección al saltar. |
| Alta · C3 | En el último par completo, avanzar repite la última hoja y retroceder cambia de pareja. Anda 23–24 → 24 → 22–23. Liga I 217–218 → 218 → 216–217. | Si la última ya está visible, detener el avance. Probar ambos sentidos, totales pares e impares y saltos a una hoja intermedia. |
| Media · C5 | Al cambiar el sentido desde el tercer cuadro se vuelve al primero. Cambia el dibujo en los tres PDF. En dos casos con vista general activa, girar entra al primer cuadro sin pedirlo. | Conservar el rectángulo y la vista general al reordenar o cambiar de tamaño. |
| Correcto · C5 | Tercer cuadro de Anda 3, Persépolis 5, Liga I 3 y Liga II 5. Guardar, detener, reabrir y pasar de 390 × 844 a 844 × 390 mantuvo el mismo rectángulo en los cuatro. | Mantener esta prueba con un cambio real de escena y otro dispositivo. |

## Mejoras y comprobaciones pendientes

- **A · Lectura segura, recomendada.** Si queda texto relevante sin foco, presentar la hoja entera y permitir volver a los cuadros. Da contexto aunque exija ampliar alguna hoja. Evitar un paso extra en páginas seguras. Probar primero con los casos C2a–e y un conjunto separado de páginas correctas.
- **B · Ajuste manual por página.** Permitir incluir una zona omitida, separar cuadros unidos y deshacer. Mayor precisión a cambio de trabajo del lector. Conservar el menú actual y validar gestos antes de cambiarlo.
- **C6 · Espera.** Liga II alcanzó 937 ms en una hoja. El dibujo principal espera el bloqueo de ComicPages y no recibe la bandera de cancelación que sí usan las miniaturas. Medir tiempo hasta destino y memoria con 20 cambios rápidos en dispositivo antes de fijar límites. No inferir fluidez del dato de Mac.
- **Entrada al cómic.** PDFKind clasificó Liga II como documento y el muestreo encontró cuadros en 10/12 hojas. Ofrecer el modo cómic al detectar contenido mixto sin imponerlo ni reemplazar preferencias. La primera clasificación del lector PDF y la detección de cuadros tienen criterios distintos.
- **C4/C7 · Revisión estática.** El toque central alterna controles y no hay doble toque dedicado, pese a lo descrito en funciones.md. Verificar que pellizco y arrastre simultáneos no avancen. VoiceOver ofrece corregir aun cuando canFix impide la acción. Validar que solo se anuncien acciones disponibles y que Continuo y la vista general digan el destino correcto.
- **Pendiente en hardware.** VoiceOver, cámara, pliegue y posturas del Duo, tamaño de letra grande, memoria, segundo plano real, pérdida de red y sincronización entre equipos. Sin simulador, instalación ni cambios de interfaz. Las secuencias anteriores son pruebas del modelo, no gestos ejecutados en pantalla.

## Detector 11 · Prueba de generalización

La sección anterior describe la versión 10. Esta segunda pasada compara el mismo dibujo con ambas versiones. El detector usa continuidad de bordes, tinta entre filas y separación entre cuadros. No recibe nombre de archivo, autor, número de hoja ni colección. Solo elige automáticamente la página completa si no obtiene una segmentación suficiente. El lector permite ampliar un encuadre, dividir en dos con solapamiento, unir y restaurar. Los cambios manuales tienen prioridad y sobreviven a la actualización. La versión 11 invalida solo mapas automáticos y clasificación. Si cambia el número de cuadros, el mismo índice guardado puede apuntar a otra escena.

[Resultados de 972 páginas](Detector-11.tsv). Para repetir el resumen desde la raíz del proyecto, ejecutar `python3 docs/auditorias/gabinete-2026-12-15/Medicion/validar-cuadros.py`. El resumen recalcula los indicadores sobre las mediciones registradas. No descarga ni redistribuye los libros.

| Conjunto | Uso | Hojas | Resultado |
|---|---|---:|---|
| Tres PDF y dos CBZ iniciales | Desarrollo y revisión de casos | 552 | Persépolis 20 pasa de 14 pasos a 9. La 33 recupera la narración entre filas y la 40 incluye el texto superior. Liga I 88 pasa de 6 a 4. Liga II 21 pasa de 6 a 4. Anda 13 conserva los seis pasos y da foco al texto inferior derecho. |
| [xkcd](https://github.com/sourcearchives/xkcd) | 100 tiras de desarrollo y 50 adicionales de control | 150 | Se abrieron y procesaron todas. Sin anotaciones independientes, no se calificó precisión. |
| [ComicScene154](https://github.com/Knorrsche/ComicScene154) | Desarrollo, cuatro colecciones | 154 | 724 → 766 coincidencias sobre 954. F1 de 80,44 a 84,13. |
| [IMCDB](https://github.com/gesstalt/IMCDB), Gupta y colaboradores, ICDAR 2021 | Validación posterior a congelar las reglas | 116 | 27 títulos procesados. Se puntuaron 101 páginas de 21 títulos con 444 viñetas de referencia. Diez hojas sin pareja de anotación y cinco con formato distinto quedaron fuera del indicador. |

Las tiras y páginas externas se descargaron como imágenes, se verificaron contra los identificadores de Git y se agruparon por colección en CBZ temporales. Se usó ComicPages con los mismos parámetros de la medición original. La muestra abarca páginas de títulos distintos, no 972 cómics completos. Solo se conservaron medidas y nombres. Las pruebas automáticas cubren también 27 combinaciones de escala, cuadrícula y tono de papel con ruido.

**Prueba independiente.** Antes de descargar IMCDB se fijó ComicPanels.swift con SHA-256 `3d704629a9985d89a81fda975ce541ac941316181b8bfeb5f2e81e9bc9238db4`. Por título se tomaron hasta cinco páginas distribuidas uniformemente entre las que tenían anotación con el mismo nombre base. En títulos sin pares se tomaron hasta dos para comprobar apertura. Las coordenadas de referencia de IMCDB se interpretaron como centro, ancho y alto normalizados. Las de ComicScene154 son esquinas en lienzos de 640 × 640.

Las cajas de lectura se redondearon a milésimas. Se ordenaron las parejas por la fracción del área compartida sobre el área unida y se aceptaron las de al menos 50 %, sin reutilizar cajas. Un paso de página completa cuenta como una predicción. F1 combina los cuadros omitidos y los recortes sin pareja. La métrica no verifica orden narrativo, legibilidad ni que todo el diálogo esté dentro.

- Sobre IMCDB coinciden 424 de 444 en ambas versiones. Los recortes sin pareja bajan de 38 a 36. F1 pasa de 93,60 a 93,81. Diez páginas mejoran y seis empeoran. En 85 queda igual.
- Intervalo exploratorio del 95 % del cambio al remuestrear 10 000 veces por título, de −0,65 a +1,03 puntos. Incluye cero. Los datos no prueban superioridad general. El agrupamiento por título tampoco garantiza independencia entre historias del mismo volumen.
- Retrocesos por revisar en Gita 11 y 31, Prajapati 31, Satyakama 26, The ten greatest fool 16 y Aadishankara 18. No se ajustaron reglas tras consultarlos.
- Para el siguiente cambio, tratar todas estas obras como desarrollo. Reservar de antemano otras series y autores, incluido manga con lectura nativa de derecha a izquierda. Comparar contra la versión publicada antes de modificar umbrales. Separar cobertura de texto, orden y geometría. No aceptar una mejora por aumentar el número de pasos.

**Verificación local.** 77 pruebas de SwiftPM seleccionadas, sin fallos. Pasaron las dos comprobaciones de diseño y el análisis sintáctico de ambas pantallas. El menú y las operaciones de ajuste se compilaron aparte con SwiftUI y se ejercitaron con un lector aislado en los dos sentidos. Xcode no pudo resolver el paquete local dentro del entorno restringido. No se probaron la app completa, los gestos ni el menú en dispositivo. Los problemas de navegación del diagnóstico inicial quedan fuera de esta revisión del detector.

## Detector 12 y consulta temporal · 16 dic

Una página sintética de 600 × 900 con seis ilustraciones sin marco negro, margen blanco y calles en sombra (gris 195) producía un único paso en la versión 11. La 12 recupera los seis, también a 360 puntos de ancho. Se conserva el primer resultado salvo que una región ocupe al menos el 40 % de la página y el papel del margen sea claro. Se vuelve a analizar a la misma escala con mayor tolerancia a la sombra. Para sustituir la región se exigen tres o más cajas, cobertura suficiente y poco solapamiento entre ellas y con sus vecinas. La regla usa geometría y luminancia. El nombre, la serie y el número de página quedan fuera del detector.

Se midieron 350 páginas anotadas, agrupadas en CBZ temporales, con la misma comparación geométrica de la versión 11. Se comprobó la línea base. [Resultados por página](Detector-12.tsv). Desde esta carpeta, ejecutar `python3 Medicion/validar-cuadros.py 12` para recalcular los indicadores y el intervalo por obra. Sin argumento conserva la comparación anterior.

| Muestra | Páginas | Viñetas encontradas v12 | Precisión v12 | Cobertura v12 | F1 v11 → v12 | Páginas que mejoran / empeoran |
|---|---:|---:|---:|---:|---:|---:|
| ComicScene154 | 154 | 806 de 954 | 89,16 % | 84,49 % | 84,13 → 86,76 | 9 / 0 |
| IMCDB ya medido | 101 | 437 de 444 | 92,58 % | 98,42 % | 93,81 → 95,41 | 3 / 0 |
| IMCDB reservado | 95 | 352 de 362 | 91,19 % | 97,24 % | 93,14 → 94,12 | 1 / 0 |

Se reservó una de cada tres páginas restantes con anotación estándar de IMCDB, en el orden del árbol de Git. Se evaluaron después de fijar ComicPanels.swift (SHA-256 `ce4c30dcf795ce08a611130fc35d6478bab6461f7a637a3d7573dfbd087150e7`). Son páginas distintas de 17 títulos conocidos. La mejora en la reserva viene de una sola página, con seis cuadros recuperados. Quedan diez viñetas sin detectar y 34 pasos sin pareja. El intervalo exploratorio del cambio va de 0 a +3,83 puntos. Falta comprobar autores y estilos ajenos a los conjuntos. No se modificaron los umbrales después de medir la reserva.

**Fallo pendiente reproducible.** Repetir la cuadrícula de `testShadowAcrossGuttersKeepsFrames` a 360 × 540 con tinta de borde 20 en vez de 120. Ambas versiones dan nueve pasos en lugar de seis. La calle central de 24 puntos queda encerrada entre bordes negros y el primer análisis la interpreta como tres recortes estrechos. A 600 × 900 da seis. Un filtro basado solo en anchura también podría eliminar viñetas verticales legítimas.

**Recuperación.** Desde un cuadro, cerrar dos dedos sin zoom o mantener presionado y elegir «Ver página sin perder el cuadro». Se ve la hoja sin recorte ni penumbra. Un toque o un intento de avanzar o retroceder sin zoom regresa al mismo cuadro. Las correcciones permanentes siguen separadas. Hay acciones de VoiceOver para consultar y volver.

Pasaron 108 pruebas seleccionadas de SwiftPM con advertencias tratadas como errores. Con un CBZ de 35 páginas de Alley Oop, un lector aislado conservó `comic:1:2` al consultar, guardar y volver en ambos sentidos. Tras intercambiar ancho y alto conservó página y cuadro. Se usaron ComicReader y ComicPages con biblioteca en memoria y sustitutos de las macros de estado bloqueadas por el entorno. Las dos pruebas nuevas de ContinuidadComicTests solo se analizaron sintácticamente. Falta ejecutar el destino de app y probar pellizco, arrastre, menú, contraste y VoiceOver en dispositivo.

### Revisión adversarial de la versión 12

Hallazgos abiertos. Para reproducir los dos primeros, partir de una hoja blanca de 360 × 540 con gris 195 en el interior, dejando 10 píxeles blancos por lado. Las coordenadas son x, y, ancho y alto en píxeles desde la esquina superior izquierda. A este ancho la versión 11 equivale a `panelsAtOneSize`. Comparar con `panels(in:)` de la 12.

1. **Pérdida de narración.** Dibujar tres franjas gris 110 de 330 × 150 en x = 15 e y = 15, 195 y 375. En cada hueco, a alturas 172 y 352, dibujar diez trazos gris 15 de 6 × 13 en x = 35 + 13i, con i de 0 a 9. La 11 muestra la hoja completa. La 12 encuadra las tres franjas y deja los veinte trazos fuera del recorrido. La cobertura geométrica de `refining` permite perder tinta entre los cuadros. Verificar que el recorrido cubra esos trazos, ya sea con pasos de narración o ampliando los encuadres.
2. **Inversión vertical.** En otra hoja dibujar tres rectángulos gris 95. A (15, 15, 155, 510), B (190, 15, 155, 245) y C (186, 280, 159, 245). La 11 muestra la hoja. La 12 da A, C, B en lectura occidental. B debe preceder a C. En `readingOrder` la caja alta A agrupa ambas cajas derechas en una fila. Cuatro píxeles de diferencia horizontal invierten su orden.
3. **Reanudación tras actualizar.** En los TSV de las dos versiones, Treasure Comics 36 pasa de cuatro a seis pasos. El rectángulo (512, 35, 428, 303) en milésimas pasa del segundo al cuarto. En lectura occidental, guardar el segundo cuadro con la 11 y abrir con la 12 conserva el índice 1, que ahora apunta a otra región. Deducido de los datos y del código de `ComicPlanStore.load` y `ComicReader.open`, pendiente de ejecución en app. Se descartan las cajas anteriores antes de restaurar el índice. Conservar una referencia geométrica permitiría recuperar el mismo dibujo. Hay cinco cambios de índice de cajas idénticas entre Treasure Comics 36 y The ten greatest fool 10.
4. **El F1 puede ocultar pasos sobrantes.** En Treasure Comics 41 las coincidencias suben de 2 a 5, pero los pasos sin pareja pasan de 1 a 3. En The ten greatest fool 10 pasan de 1 a 2. Un paso sin pareja requiere inspección antes de considerarlo un falso cuadro.

El agente reprodujo la pérdida de narración y la inversión vertical también a 600 × 900. Los trazos simulan texto breve. No se midió su legibilidad bajo la penumbra en pantalla.

## Correcciones de la revisión adversarial · versión 13

Los dos casos sintéticos anteriores fallaron en v12 a 360 × 540 y a 600 × 900. Se observaron tres pasos en vez de cinco y la viñeta inferior antes de la superior en las dos escalas. En v13 se comprueban con `testShortNarrationSurvivesShadowRefinement` y `testTallNeighborKeepsVerticalOrder`.

- La narración breve cuenta cuando se distinguen varios trazos separados en varias líneas de píxeles. Si coincide con los bordes de la columna anterior se amplía esa columna. Una raya corta continua no añade un paso. Para recuperar el inicio de una columna se exigen varios renglones separados, una columna vecina de ancho similar y que ninguna caja ocupe el hueco. La ampliación se aplica después de aceptar la división de página. Se trata de una señal geométrica, sin reconocimiento de letras.
- En una fila con una viñeta alta se agrupan las cajas apiladas por solapamiento horizontal y se recorren de arriba abajo. Se prueban columnas a ambos lados, desplazamientos horizontales en los dos sentidos y lectura de manga.
- La actualización toma primero la posición sincronizada. Antes de descartar la caché conserva el rectángulo anterior en el plan, incluso si se guarda entre el sondeo del PDF y la apertura. Al recibir la imagen se elige el mayor solapamiento sobre el área unida. Sin encuadre anterior o sin intersección se usa el índice acotado. Las correcciones manuales mantienen sus cajas. Si un cuadro se divide en varios, su geometría por sí sola no permite saber qué fragmento se estaba leyendo.
- El validador de las versiones 11 y 12 señala también los aumentos de pasos sin pareja aunque el F1 se mantenga o mejore. Con `python3 Medicion/validar-cuadros.py 12` se identifican los dos casos indicados arriba. No se han clasificado manualmente esos recortes externos.

**Comparación local.** [Recorridos por página](Recorridos-13.tsv). Se procesaron las 525 páginas de las tres copias de PDF con ComicPages a 2340 px, tope de 3000, muestra de 600 px. Se usaron los mismos píxeles con ambas versiones optimizadas. En milésimas, 522 recorridos son idénticos y tres cambian. Se revisaron las tres imágenes. Persépolis 25 muestra los dos cuadros apilados de la izquierda antes del derecho en la última fila. La Liga I 102 amplía la columna izquierda para cubrir las líneas finales y la derecha para recuperar el comienzo. En La Liga I 135 se recupera el inicio de la columna izquierda. En esta página de prosa aún quedan huecos entre fragmentos del texto. La Liga II conserva las 230 páginas sin cambios. En ambas versiones se obtuvieron 467, 1054 y 1008 pasos respectivamente. No hay anotaciones de referencia de estos PDF para calcular precisión. No se recalculó el F1 del conjunto externo para v13.

**Continuidad.** En las páginas modificadas de los TSV 11 y 12 se probaron las doce cajas idénticas conservadas en ambas versiones. Se recuperaron las doce en cada sentido de lectura, incluidas cinco que cambiaron de índice. En el lector aislado con biblioteca en memoria se simuló una caché antigua sobre el PDF real de Persépolis, hoja 10. Al dividir el primer cuadro, la posición sincronizada pasó de `comic:9:1` a `comic:9:2` y conservó el dibujo al consultar, retroceder, avanzar, cerrar y reabrir. Se probó tanto recibir el ancho antes de abrir como después. No se ejecutó la interfaz en dispositivo.

**Verificación final.** 115 pruebas seleccionadas de SwiftPM sin fallos con `-Xswiftc -warnings-as-errors` y filtro `Comic|DocumentHasNoPanels|PDFReadsLikeABook|PDFKind|LectorPulido|DuoPulido`. Pasaron ambos controles de diseño, el análisis sintáctico de las pantallas y de ContinuidadComicTests, y `git diff --check`. SHA-256 de ComicPanels.swift medido en v13 `69b2d98fe3490082be6bc5ad9d785a8f24cd61708449756e52e63693e30d950e`.

## Prosa entre fragmentos · versión 14

En La Liga I 135 la versión 13 dejaba fuera el intervalo vertical de 259 a 336 milésimas de la columna izquierda. Además saltaba a la derecha antes de acabar la izquierda. La versión 14 mantiene los nueve pasos, completa los cinco de la izquierda y sigue con los cuatro de la derecha. No usa nombres, números de página ni perfiles por libro.

La regla exige al menos dos columnas separadas con varios recortes alineados en cada una, papel claro, renglones repetidos de tinta discontinua en todas las columnas y evidencia de trazos omitidos en un hueco. Amplía cada recorte hasta el comienzo del siguiente de su columna. En lectura de derecha a izquierda se invierte el orden de las columnas completas. Se mantiene la interpretación anterior al recuperar un índice de manga guardado antes del cambio.

**Prueba.** `testContinuousProseFillsGapsInReadingDirection` usa dos y tres columnas. Comprueba el orden en ambos sentidos, la inclusión de la línea omitida y que los dibujos y las columnas con separaciones vacías conserven el recorrido original. Pasaron 116 pruebas seleccionadas de SwiftPM con advertencias tratadas como errores. También pasaron los controles de diseño.

**[Resultados por hoja modificada](Recorridos-14.tsv).** Se volvieron a renderizar los tres PDF y se compararon las versiones 13 y 14 optimizadas sobre los mismos píxeles. Se reprodujeron las 525 filas de v13. Las dos versiones dan 2529 pasos. En 522 hojas son idénticos también el orden y la geometría. En La Liga I 135, 206 y 210 se recuperaron respectivamente 2537, 2752 y 3357 píxeles oscuros sin perder ninguno según los rectángulos redondeados a milésimas sobre la muestra a 600 px. Se contó cada píxel con gris inferior a 128 que queda dentro de al menos un paso. La medida incluye ilustraciones, líneas y letras. No mide comprensión, palabras completas ni precisión F1. La 210 es publicidad ilustrada. Los títulos fuera del primer y último recorte de una columna siguen fuera de esta regla. Falta contrastar con otros estilos y en dispositivo.

**Integración pendiente.** Se aplicó el parche en una copia temporal de `main` ddaa7d8. Se generó el módulo LectoraCore para arm64 de iOS 27.1 con el SDK 27.2. Xcode no pudo resolver el paquete local en la compilación Release para dispositivo por `sandbox-exec: sandbox_apply: Operation not permitted`. La comprobación separada de la pantalla tampoco pudo cargar las macros de SwiftUI y Observation. El parche incluye la regla de cierre en docs/entrega.md. No se modificó la rama principal ni se instaló la app.
