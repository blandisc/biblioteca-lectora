# Gabinete · Plan de diagnóstico integral

15 de diciembre de 2026 · Partida 1c037ae · Fernando

**Empezar por la confianza al leer.** Abrir un libro, subrayar, tomar una nota, cambiar de dispositivo y volver al mismo lugar. Es el recorrido que cruza más componentes y donde una falla puede costar trabajo personal. Cada prueba debe indicar equipo, versión, datos iniciales, pasos, resultado y cómo repetirla.

## Primera ronda ejecutada

| Frente | Qué se comprobó | Qué se cambió |
|---|---|---|
| G1 · Notas | Dos editores sobre una nota, borrado con versión antigua, texto vacío y recuperación del archivo | Se conserva la segunda edición en una copia si difiere del original leído. Un fallo de guardado manual mantiene el editor. Los borrados explícitos van a Notas/Recuperación, en una subcarpeta por borrado. |
| G2 · Registro | Se provocó un fallo simultáneo de escritura principal y respaldo. Se restauraron las dos rutas en orden y se comprobó una sola posición. También se cambió un título por otro del mismo largo y se truncó un registro. | Aviso, reintento y protección del cambio de carpeta. La copia se compara por contenido y se preserva la última versión legible. |
| G3 · Estantes | El control cambió de fila a icono. Se comprobó la creación de un estante sin libros en el modelo. | Prueba actualizada y nueva prueba funcional. Falta revisar si el icono se descubre con filtros vacíos. |
| G4 · EPUB | Selección con diez espacios, carácter de dos unidades, estrella ornamental, imagen inicial, dos notas consecutivas y tiempo restante. | Se usan posiciones originales y llamadas identificadas explícitamente. El tiempo se precalcula al cambiar capítulo, modo o ritmo. |
| G5 · PDF y cómic | Dos revisiones de continuidad mostraron que se perdía la página al cambiar de formato y que no se escribía el último cuadro al cerrar. | El cómic interpreta posiciones PDF y registra el último cuadro al cerrar. Si falla el subrayado de PDF, se conserva la selección y se avisa. Falta recorrido visual. |
| G6 · Rendimiento | Tres tamaños en Mac, tres repeticiones. A 10 000 notas, la relectura completa anterior costaba 401 ms de mediana. | Guardar actualiza la lista en memoria. Queda medir el coste completo en producción, incluido el refresco de la pantalla. |
| G7 · Equipos físicos | Un iPhone recibió el registro de la Mac, eligió «Sol azul mar.» y devolvió el nuevo progreso. La Mac combinó los dos registros. | Prueba aislada con el núcleo real. Se retiró la aplicación auxiliar. La transferencia fue directa. |
| G8 · UX/UI | Se revisaron errores, consistencia y reglas de diseño. | Avisos ante pérdida potencial y recuperación. Falta probar interacción, legibilidad y accesibilidad en pantalla. |

Tres revisiones independientes cubrieron EPUB, PDF y cómics, y rendimiento. Los informes conservan el estado previo para poder contrastarlo con las correcciones. En los casos de sincronización, el resultado local solo demuestra lo que sucede cuando los archivos ya llegaron.

## Segunda ronda · cómo certificar la aplicación

| Frente | Ejercicio | Criterio para cerrar |
|---|---|---|
| G10 · EPUB y lectura rápida | Abrir EPUB con capítulos largos, imágenes tardías, índice, notas, acentos y tablas. Cambiar letra, orientación y modo continuo. Volver desde búsqueda, marcador y Hendidura. | El mismo fragmento permanece visible. La nota pulsada corresponde a su llamada y la velocidad medida coincide con la elegida. |
| G10 · PDF | Texto, escaneo, páginas rotadas, columnas y documento de 500 páginas. Seleccionar, buscar, ampliar, arrastrar miniatura y provocar un fallo de guardado. | La página, el texto elegido y las marcas se mantienen al cerrar, rotar y reabrir. El aviso permite reintentar. |
| G10 · Cómic | Probar CBZ y PDF ilustrado, manga de derecha a izquierda, página doble y viñetas irregulares. Cerrar en la tercera viñeta y regresar desde segundo plano. | La viñeta se conserva, el zoom sigue los dedos y no se pierde el orden al pasar de lector. |
| G11 · iCloud | Dos instalaciones aisladas con la misma carpeta de prueba. Leer en la Mac y seguir en iPhone. Editar en ambos sin conexión, reconectar en ambos órdenes, interrumpir la descarga y reiniciar. | Ambas ediciones recuperables, sin duplicados al repetir y con el progreso correcto. Registrar tiempos de convergencia y verificar archivos finales. |
| G12 · Biblioteca y servicios | Bienvenida, importación, Calibre, duplicados, metadatos, búsqueda, estantes, notas, diario, traslado, restauración y ajustes. Simular respuestas vacías, lentas o fallidas de cada conector habilitado. | Repetir no duplica datos. El error explica cómo continuar. Los archivos personales quedan intactos. |
| G13 · Rendimiento | Medir versión de distribución en Mac e iPhone con 100, 1 000 y 10 000 elementos. Separar apertura en frío y en caliente, guardado, salto de página, memoria y consumo tras 30 minutos. | Comparar mediana y percentil 95 con la misma base en al menos 20 repeticiones de operaciones cortas. Investigar esperas visibles y crecimiento sostenido de memoria. Prioridad al registro de 170 000 cambios, que tardó 10,44 s en desarrollo. |
| G14 · Entrega | Instalación nueva y actualización desde la versión anterior sobre copias, recuperación de datos y pruebas completas. | Cero pérdidas, cierres inesperados o bloqueos reproducibles. Documentar omisiones, defectos abiertos, versión exacta y reversión antes de distribuir. |

## UX/UI atraviesa cada recorrido

1. **Primera impresión.** Pedir a una persona que importe un libro, lo encuentre y lo abra sin explicarle los botones. Registrar dónde duda, retrocede o necesita ayuda.
2. **Lectura.** Revisar la misma escena en iPhone vertical y horizontal, Duo cerrado, abierto y a medio abrir, y Mac en ventana estrecha y amplia. Medir márgenes, contraste y zonas táctiles. Comprobar que plegar conserva texto, panel y selección.
3. **Accesibilidad.** Completar con VoiceOver, letra máxima, movimiento reducido, modo oscuro y teclado en Mac. Verificar orden del foco, nombre y acción de cada control, salida de hojas y lectura de avisos.
4. **Confianza.** Probar biblioteca vacía, falta de red, almacenamiento lleno, conflictos y recuperación. La persona debe poder decir qué se guardó, dónde está y cómo recuperarlo.
5. **Evaluación.** Registrar éxito sin ayuda, errores, tiempo, pasos y gravedad. Separar bloqueos, pérdidas de trabajo, fricción y detalle visual. Presentar propuestas comparables antes de rediseñar.

## Límites actuales

- Recuperación conserva el archivo original en una subcarpeta con identificador único. Se recupera manualmente devolviendo el Markdown a Notas. No hay purga automática ni restauración dentro de la app. Evité eliminar copias por antigüedad sin una decisión sobre retención.
- Si fallan simultáneamente ambos destinos y se fuerza el cierre antes de recuperarse, todavía puede perderse lo que solo existe en memoria. Un guardado fallido al abandonar la pantalla también requiere validar recuperación tras reiniciar.
- No se ejecutó la sincronización automática entre dos instalaciones por iCloud. Tampoco se completaron los recorridos táctiles, la auditoría con usuarios ni una medición de batería. El plan separa esas pruebas de las ya realizadas.

## G9 · Regresión de esta entrega

803 pruebas del núcleo y 45 de la aplicación de Mac aprobadas. Cero fallos y 11 omitidas. Pasaron la compilación de iOS sin firma, el control de diseño, el sistema base y la prueba de extracción de señales del EPUB. El iPhone conserva su aplicación habitual. La compilación completa nueva no se instaló encima.
