# Gabinete · Procesamiento del catálogo en Mac

15 de diciembre de 2026 · Apple M1 Pro · Swift en configuración Release

Con 10 000 libros, el núcleo pasó de **1 139 a 459 ms** para leer los registros, reconstruir los libros y comprobar los títulos. El principal ahorro se produce al evitar una segunda lectura cuando el registro no se puede reducir a la mitad. También se actualizaron los campos de cada libro sin copiar su diccionario en cada cambio.

| Libros | Cambios | Mediana anterior | Mediana actual | Reducción | Percentil 95 anterior | Percentil 95 actual |
|---:|---:|---:|---:|---:|---:|---:|
| 100 | 1 700 | 6.96 ms | 5.00 ms | 28 % | 9.22 ms | 8.03 ms |
| 1 000 | 17 000 | 63.81 ms | 44.69 ms | 30 % | 65.15 ms | 48.52 ms |
| 10 000 | 170 000 | 1 138.60 ms | 458.89 ms | 60 % | 1 179.67 ms | 467.55 ms |

La lectura sola del registro mayor pasó de 926 a 268 ms de mediana. La mejora se calcula frente al código 3b33730 compilado con las mismas optimizaciones. La primera auditoría midió 10.44 segundos con una compilación de desarrollo que no sirve como referencia para esta comparación.

## Método y límites

Dos ejecutables, primero el anterior y luego el actualizado. Ambos leyeron los mismos archivos temporales locales. Veinte repeticiones por tamaño y por ejecutable. El percentil 95 es el valor 19 de 20, ordenados de menor a mayor. La mediana se calcula sobre las sumas de cada repetición. Se verificaron los títulos esperados, la cantidad de cambios y la lectura íntegra en cada ejecución.

Los archivos base.txt y actual.txt contienen tamaño, repetición, lectura en milisegundos y reconstrucción en milisegundos. El segundo intervalo incluye formar el conjunto de títulos. Las pruebas no miden la pantalla, las portadas, la batería ni iCloud. Se trata de un catálogo sintético recién importado, con pocos datos por libro. En registros con muchos cambios repetidos la compactación aún puede necesitar una lectura adicional. La prueba automática de 20 000 cambios repetidos comprueba que se conserva el dato vigente y su copia.

## Repetición

En cada versión, desde Packages/LectoraCore, compilar el núcleo y la prueba. Sustituir las rutas por las del archivo main.swift de esta carpeta y una carpeta de trabajo nueva. Para comparar los dos ejecutables se usa el mismo directorio de datos sintéticos, siempre separado de la biblioteca personal.

```sh
swift build -c release -Xswiftc -warnings-as-errors
swiftc -O -I .build/release -L .build/release -lLectoraCore "$MEDICION/main.swift" -o "$TRABAJO/medir"
"$TRABAJO/medir" "$TRABAJO/datos"
```

## Regresión y datos

Se ejecutaron 815 pruebas del núcleo y 46 de la aplicación Mac. En la primera pasada se omitieron 11. Al habilitar sus requisitos, las 11 pasaron también. Total de casos distintos aprobados, 861.

- Seis casos en un volumen APFS temporal sensible a mayúsculas y minúsculas cubrieron autores, carpetas gemelas, rutas y notas.
- Cuatro pruebas de red verificaron consultas, formatos, paginación y resolución de descargas en fuentes públicas. La prueba de Mac buscó en Gutenberg, descargó un EPUB y lo importó en una carpeta temporal.
- Una prueba nueva combina dos carpetas independientes con cambios sin conexión, entrega incompleta, reenvío y recepción en orden inverso. Las bibliotecas coinciden al final. Esta prueba reproduce el intercambio de archivos localmente. Quedan pendientes iCloud automático con dos instalaciones aisladas y mediciones de memoria y batería en el teléfono.
- La app de Mac, las pruebas del núcleo, las reglas de diseño y el extractor de lectura rápida pasaron. No se rediseñó ninguna pantalla.
