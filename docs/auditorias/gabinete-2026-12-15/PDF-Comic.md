# Gabinete · Revisión de PDF y cómic

Versión 1c037ae · 15 de diciembre de 2026. Revisé el código y ejecuté dos pruebas Swift en memoria. No usé libros personales. Falta validar la interfaz y la sincronización con equipos físicos.

## Resultado prioritario

**Si cierras el cómic a mitad de una página, puedes volver a un cuadro anterior.** La primera prueba de continuidad partió de la página 37, cuadro 1. Avancé hasta el cuadro 3 y cerré. La app conserva dos posiciones distintas y al abrir da preferencia a la anterior.

| Caso | Esperado | Observado en Swift |
|---|---|---|
| Cerrar en el tercer cuadro y volver | Índice 2 en ambas copias | Local 2, registro comic:36:0, al interpretar el registro vuelve a 0 |
| Cómic a PDF | Mantener la página 37 | comic:36:2 devuelve 36, correcto |
| PDF a cómic | Mantener la página 37 | pdf:36 devuelve nil, queda el plan local previo |

Los índices técnicos empiezan en cero. Para reproducir, aislar los métodos originales save(), stop() y place(from:) de ComicScreen.swift. Usar un plan inicial vacío, biblioteca en memoria que retiene el último cfi y write() que copia el plan. Fijar pageCount = 100, page = 36 y panel = 0. Llamar save(), cambiar panel a 2, llamar save() y stop(). Comparar el plan escrito y place(from:) aplicado al cfi. La reinicialización se deduce del código en las líneas 64–66. La segunda prueba llamó directamente a los intérpretes de posición de ambas vistas. Las pruebas aíslan las decisiones de guardado y lectura, sin ejecutar SwiftUI ni iCloud.

En App/Shared/Reader/ComicScreen.swift 64–66, 95–97, 306 y 401–427, cada cambio de cuadro actualiza el plan pero el registro solo cambia al cambiar de página o al guardar por primera vez. Al salir, stop() escribe el plan local. La apertura prioriza el registro. PDFDocumentScreen.swift 90–100 y 709–716 admite ambas posiciones, mientras que el intérprete de cómic solo reconoce la suya.

**Corrección sugerida.** Guardar el último cuadro mostrado al salir o pasar al fondo si cambió, sin escribir por cada toque. Evitar que una ventana antigua sobrescriba una posición más reciente. Aceptar posiciones PDF al entrar a cómic y empezar en el primer cuadro de esa página. Verificar salida, fondo, cambio de modo y reapertura desde otro dispositivo con y sin conexión.

## Otros hallazgos

1. **Subrayado sin confirmación de guardado.** PDFDocumentScreen.swift 107–115 ignora el error de AnnotationStore.swift 142–152 y quita la selección. Por inspección, si falla el registro, el lector pierde la selección sin conocer la causa. Forzar un fallo de escritura, mantener selección, permitir reintentar y verificar un único subrayado tras reabrir.
2. **Una página ilegible puede adelantar el progreso.** ComicScreen.swift 218–250 asigna la página y guarda aunque no se haya dibujado. Probar un CBZ con dos páginas válidas y una intermedia ilegible. Ofrecer reintentar o saltar y conservar el último punto visible hasta una acción explícita.
3. **El modo automático de PDF cambia de forma inesperada.** En el PDFKind original probé un documento de 320 páginas con ocho muestras, variando de cero a tres las que tienen 300 letras y dejando las demás en blanco. La salida fue documento, cómic, cómic, documento. PDFDocumentScreen.swift 71–81 guarda esa primera elección. Probar escaneos con portada e índice seleccionables antes de ajustar la clasificación. Mantener la elección manual.
4. **Trabajo sobrante al saltar rápido.** ComicScreen.swift 194–218 cancela la tarea anterior pero comprueba su cancelación después del dibujo y el análisis. ComicPages.swift 60–65 serializa el dibujo. Medir el tiempo hasta la última imagen solicitada y cuántas páginas descartadas se dibujaron antes de cambiar la estrategia. En PDF grande medir aparte la lectura inicial de las proporciones de todas las páginas en ComicPages.aspects().

## Prueba de aceptación en equipos

| Recorrido | Cómo comprobarlo |
|---|---|
| Mac → iPhone → Mac | Usar el mismo Gabinete de prueba. Leer hasta el tercer cuadro, salir, esperar sincronización, abrir en el segundo equipo, cambiar de modo y volver. Registrar página y cuadro en cada paso. |
| PDF con texto | Buscar dos términos seguidos, seleccionar varias líneas, subrayar, cambiar orientación y reabrir. Confirmar anclaje, resultados y persistencia. |
| Manga y CBZ | Probar lectura de derecha a izquierda, página doble, zoom y veinte saltos rápidos. Comparar la página mostrada con el indicador, sin saltos atrasados. |
| UX y accesibilidad | Repetir con VoiceOver, letra máxima y movimiento reducido. Confirmar que se puede cambiar modo, cerrar, reintentar y volver con el foco en el mismo punto. |
| Rendimiento | Con el mismo archivo y dispositivo separar apertura en frío y en caliente. Registrar tiempo hasta la primera página legible, mediana y percentil 95 de 30 cambios de página, memoria máxima y memoria al cerrar. Comparar antes y después. |

No hay mediciones físicas de velocidad, memoria o propagación en esta revisión. Los hallazgos por inspección siguen pendientes de validación de extremo a extremo.
