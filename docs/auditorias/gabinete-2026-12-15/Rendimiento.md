# Gabinete · Rendimiento en Mac
15 de diciembre de 2026 · Apple M1 Pro · Núcleo local de desarrollo compilado a las 21:18 · Base 1c037ae

**Con 10 000 notas, escribir una tardó 0,75 ms y volver a leerlas todas tardó 401 ms.** La segunda operación se hace en el hilo que responde a los gestos. Conviene eliminar esa espera del guardado.

## Resultados en milisegundos

Medianas de tres repeticiones por tamaño. Cada columna se mide por separado. La columna de lectura del registro incluye la revisión para compactarlo. La última columna incluye aplicar los cambios y construir la lista de libros.

| Notas o libros | Escribir una nota | Recargar notas | Leer registro | Reconstruir libros |
|---:|---:|---:|---:|---:|
|100|0,52|3,83|28,09|3,83|
|1 000|0,72|40,38|216,33|40,57|
|10 000|0,75|400,96|10 442,03|414,60|

A 10 000 hubo mucha variación. Las recargas tardaron 401, 386 y 3 229 ms. Las lecturas del registro tardaron 7 777, 10 442 y 12 084 ms. No se aisló la carga de otros procesos. Estas cifras describen operaciones locales del núcleo en desarrollo. No predicen el tiempo de apertura de la app publicada ni la experiencia en iPhone.

## Qué corregir y qué verificar

1. **Notas.** En App/Shared/Library/NotesStore.swift, líneas 5–27 y 74–87, cada guardado vuelve a recorrer la carpeta completa. Actualizar solo la nota guardada. Hacer la reconciliación de cambios externos en segundo plano y comprobar que una lectura antigua no borre una edición más reciente ni se publique en otro Gabinete. Medir de nuevo y verificar que al guardar no se leen las demás notas.
2. **Catálogo.** En Packages/LectoraCore/Sources/LectoraCore/Sync/ChangeLog.swift, líneas 80–109 y 151–166, a partir de 20 000 cambios se decodifica el registro propio para buscar duplicados y después para leerlo. El conjunto de 10 000 libros no tiene duplicados, por lo que se paga esa búsqueda sin reducir el archivo. Comparar con una ejecución de control que lea el mismo registro como procedente de otro dispositivo antes de atribuir la demora a una sola causa. Verificar equivalencia de todos los campos y tratamiento de líneas incompletas.
3. **Arranque.** App/Shared/Library/LibraryStore.swift 753–772 y 849–869 lee la copia y reconstruye el catálogo en el hilo principal. Sin copia local puede leer todo el registro en ese mismo hilo. Medir en versión optimizada con y sin copia, con siete o más repeticiones, registrando tiempo hasta el primer gesto atendido y memoria máxima. Probar que se conservan las ediciones realizadas mientras carga.
4. **Prioridad.** Primero proteger borradores y detectar conflictos, luego optimizar. Una prueba que solo cuente libros no detecta un título viejo ni una edición sobrescrita. Ante cambios simultáneos, verificar texto y metadatos de cada versión en ambos dispositivos, también tras reabrir sin conexión.

## Reproducción

Ejecutar `bash MedirGabinete.sh` junto a `MedirGabinete.swift`. Requiere la biblioteca local ya compilada en Packages/LectoraCore/.build/debug. Si la biblioteca se ha recompilado, registrar la versión antes de comparar. Cada línea muestra tamaño, cambios, repetición y las cuatro columnas en el orden de la tabla.

La prueba crea archivos temporales de 2 KiB más título por nota y 17 cambios por libro con autor y etiqueta. Crea una biblioteca nueva por tamaño, excluye la preparación del cronómetro y comprueba los conteos en cada vuelta. No usa la biblioteca personal, red, portadas, coordinación de iCloud ni interfaz gráfica. Los temporales se eliminaron al terminar.
