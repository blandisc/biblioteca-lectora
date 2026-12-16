# Revisión de Gabinete · 15 de diciembre de 2026

Versión 1c037ae. Primera revisión de arquitectura, integridad de datos y prácticas de desarrollo. Se revisaron rutas críticas de la app y LectoraCore, con foco en notas, catálogo y sincronización. Las rutas son relativas a ~/code/biblioteca-lectora. Las pruebas de reproducción usaron archivos temporales, sin conectar dos dispositivos reales ni modificar la biblioteca personal.

## Prioridad alta

### 1. Una edición anterior puede borrar trabajo posterior
App/Shared/Screens/NoteScreen.swift 169–186 y 206–217, App/Shared/Library/NotesStore.swift 91–97 y Packages/LectoraCore/Sources/LectoraCore/Notes/NoteFolder.swift 42–71.

Reproducido en el núcleo. Dos ediciones parten del mismo texto. Guardé la primera con una línea «Mac» y la segunda con «iPhone». Quedó un archivo sin «Mac». La pantalla conserva el texto inicial y al guardar entrega solo nombre y texto. La escritura atómica protege la integridad del archivo durante el reemplazo, pero no detecta cambios de otra ventana o editor. Añadir una cita también usa la versión en memoria.

Guardar la versión de partida y compararla dentro de una escritura coordinada. Si cambió, conservar ambas versiones y avisar. Probar con dos ventanas, una edición externa y una cita agregada mientras la nota está abierta.

### 2. El editor puede cerrarse después de fallar el guardado
App/Shared/Screens/NoteScreen.swift 94–99 y 195–218.

Por inspección. save captura el error y finishEditing continúa. Si la nota es nueva, fileName sigue vacío, se elimina el borrador del almacén y se cierra la vista. onDisappear puede reintentar, pero si el error persiste no hay garantía de recuperación. Con una nota existente se sale del modo de edición.

Separar éxito, nota vacía y error. Ante error, mantener el texto y el editor abierto. Verificar fallo persistente y reintento posterior, también al plegar el Duo.

### 3. La cola de iCloud puede quedarse solo en memoria
App/Shared/Library/LibraryStore.swift 437, 1167–1187 y 1261–1275, Packages/LectoraCore/Sources/LectoraCore/Sync/PendingWrites.swift 41–46 y 75–89.

Si falla el registro y tampoco admite escritura la carpeta de pendientes, appendLines devuelve false. Reproduje ese resultado usando un archivo en lugar del directorio de respaldo. La lista de pendientes quedó vacía. El código ignora el resultado y busca pendientes en disco para reintentar y proteger el cambio de carpeta. Un cierre en ese intervalo puede perder cambios.

Representar explícitamente los cambios aún sin respaldo. Reintentar desde memoria, indicar el fallo y proteger el cambio de carpeta hasta confirmar la escritura. Probar recuperación sin otro cambio del usuario y sin duplicar operaciones.

### 4. Vaciar y guardar una nota existente borra el archivo
App/Shared/Library/NotesStore.swift 74–80 y Packages/LectoraCore/Sources/LectoraCore/Notes/NoteFolder.swift 114–117.

Guardar texto vacío llama a delete y este usa removeItem. Comprobé la desaparición del archivo en una carpeta temporal. Esta ruta evita la confirmación del botón Borrar y no crea copia recuperable en la app. La recuperación que ofrezca el proveedor de almacenamiento puede variar.

Alinear el borrado con el principio 12. Probar que vaciar por accidente y guardar permita restaurar el contenido y nombre originales durante el plazo definido.

## Prioridad media

### 5. La copia local puede mostrar una versión antigua
Packages/LectoraCore/Sources/LectoraCore/Sync/ChangeLog.swift 160–175.

Reproducido al reemplazar «Uno» por «Dos» en un registro del mismo tamaño. readAll devolvió «Dos» y readCachedCopies devolvió «Uno». El tamaño decide si se actualiza la copia. La prueba simula un reemplazo, no una inserción normal al final del registro. Comparar contenido o versiones fiables. Probar lectura sin conexión tras reemplazo de igual longitud.

### 6. Un registro parcialmente ilegible puede ocultar libros
ChangeLog.swift 153–177 y App/Shared/Library/LibraryStore.swift 674, 772 y 849–865.

Por inspección. El núcleo distingue archivos omitidos, líneas inválidas y archivos pendientes de descarga. La app solo pasa la última categoría al reconstruir. Si queda un libro válido, la protección contra biblioteca vacía no cubre el resto. Conservar el último estado válido de la fuente incompleta e informar del problema. Probar dos registros, dañar uno sin copia y verificar que ambos libros sigan visibles y se recuperen después. No se comprobó borrado físico de libros.

### 7. Cada guardado vuelve a leer todas las notas en el hilo de la interfaz
App/Shared/Library/NotesStore.swift 5–27 y 74–87, NoteFolder.swift 15–29.

El coste crece con el contenido total de la carpeta. No se midió latencia en un dispositivo. Actualizar en memoria solo la nota afectada, leer cambios externos en segundo plano y descartar resultados de una carpeta anterior. Medir con 100, 1 000 y 10 000 notas.

## Arquitectura y orden de trabajo

Conservar el núcleo Swift independiente de la interfaz, el registro por dispositivo y las pruebas de reglas visuales. La separación permite reproducir problemas de archivos sin arrancar la app. El principal límite está en el contrato entre almacenamiento y pantalla. Un fallo, una ausencia y una lectura parcial se confunden en varios puntos.

Primero proteger borradores y ediciones simultáneas. Después hacer explícito qué cambios están guardados y qué fuentes se leyeron completas. Extraer esas responsabilidades de LibraryStore de forma gradual y con pruebas de fallos. Finalmente medir la interfaz y optimizar la lectura. El tamaño de ReaderView (1 835 líneas) y LibraryStore (1 418) orienta la revisión, pero por sí solo no justifica reescribirlos.

## Verificación

- Núcleo con advertencias tratadas como errores y segunda ejecución sin recompilar. En ambas, 811 pruebas, 800 aprobadas, 10 omitidas y un fallo. La segunda ejecución y una repetición aislada identificaron AuditoriaMediosTests.swift 359.
- **8. Prueba desactualizada de Estante nuevo.** La prueba exige un LinkRow literal. LibraryScreen.swift 113–125 y 216 usa desde el 14 de diciembre un CountLineButton con esa etiqueta que abre el formulario. El fallo demuestra dependencia de la implementación. Verificar mediante interacción que se encuentre el control, se abra el formulario y se cree el estante. Incluir filtros sin resultados y biblioteca vacía, porque la visibilidad depende del conteo. No se comprobó en iPhone.
- GabineteAppTests en Mac, 41 aprobadas y una omitida. Pasaron scripts/lint-design.sh y tools/sistema-base/revisar.py.
- Alcance pendiente de otra revisión específica: lector EPUB, PDF y cómic en dispositivo, rendimiento con bibliotecas grandes, conectores externos y sincronización real entre equipos. No se cambiaron los archivos fuente.
