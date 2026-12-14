# Gabinete (antes Lectora): reglas del proyecto

- Interfaz, código y comentarios en español.
- Nombre visible: **Gabinete**. El código interno conserva «Lectora» (`LectoraCore`, `Lectora.xcodeproj`, `.lectora/`).
- Los principios viven en `docs/sistema-diseno.md` § Principios; uno nuevo solo si no cabe en uno existente y con su prueba.
- Antes de decir «listo»: `docs/entrega.md`.
- Antes de subir: `swift test -Xswiftc -warnings-as-errors` en `Packages/LectoraCore` (GitHub trata los avisos como errores; sin la bandera se sube en rojo, 10 dic 2026), `scripts/lint-design.sh` y `scripts/app-tests.sh`. Lo que solo exista en sistemas nuevos (como `Mutex`) no va en código que comparte la app de Mac.
- Sin advertencias de Xcode: CI las trata como errores; se arreglan, no se apagan.
- Pruebas con fechas: arma las fechas con `Calendar.current`, nunca supongas UTC (CI corre también con `TZ=America/Mexico_City`).
- Leer y escribir archivos solo en `LibraryStore` o LectoraCore, nunca en una pantalla ni en `AppModel`.
- Más: `docs/funciones.md` (cómo se comporta cada parte), `docs/arquitectura.md` (datos y decisiones), `docs/historial.md`.
- Instalar en el iPhone: `scripts/instalar-iphone.sh <udid>`; cada instalación lleva su número de compilación (los commits de `main`) y sale en Ajustes, en el colofón («Versión 0.1.0 · 311»).
- Ordenar una lista larga (la tabla de la Mac) no repite trabajo por cada comparación: la llave sin acentos se saca una vez al armar el renglón (`OrdenarSinRecalcularTests`).
- Lo que se importa llega limpio: la sinopsis en texto (sin HTML), los géneros en español y tres como mucho, los autores «Nombre Apellido» sin su rol, su cargo ni «PhD» (el programa que convirtió el archivo no es autor) y con mayúsculas normales (aunque vengan «Apellido| Nombre» o EN MAYÚSCULAS), el título sin la cola del archivo de descarga, sin partes repetidas y con las mayúsculas de su idioma (un código de tienda no es título), el idioma como código (si falta, del texto), sin fechas imposibles y el ISBN válido en 13 dígitos. Vive en `MetadataCleaner.clean` (`MetadataOrigenTests`).
