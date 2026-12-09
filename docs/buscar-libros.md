# Buscar libros (internet)

Escribes un título o un autor y ves lo que hay afuera para agregar a tu Gabinete. Se abre desde **Buscar** (el enlace
«Buscar libros en internet», y en la Mac, Archivo › Buscar libros… ⇧⌘O). Lo que agregas entra por la misma puerta que
cualquier libro (`LibraryStore.importFiles`: duplicados, datos, portada); no hay camino aparte.

## Fuentes

| Fuente | Para quién | Cómo |
|---|---|---|
| Project Gutenberg | todos | Su catálogo OPDS (`GutenbergSearch`) |
| Internet Archive | todos | Búsqueda + metadatos (`InternetArchiveSearch`); sin libros de préstamo ni con impresión adaptada |
| Z-Library | **solo la versión personal de la Mac** | Programa `zlib` de la Mac (`ZLibraryCLI`), con tu cuenta |

Una fuente que falla no esconde a las otras: lo que no respondió se dice en una línea sobre los resultados.

## Z-Library: personal y solo en la Mac

Z-Library no es una biblioteca autorizada (riesgo legal y de App Store), y esto rompe a propósito el «solo libros propios
sin DRM» de [arquitectura.md](arquitectura.md). Por eso:

- Todo su código vive bajo `#if os(macOS) && GABINETE_PERSONAL` (`Library/Personal/`). `project.yml` enciende la bandera
  solo para el SDK de la Mac; para una Mac de la App Store se quita esa línea y el conector desaparece del programa.
- En el iPhone no existe (no puede correr programas). Lo que bajas en la Mac llega al iPhone por tu carpeta de iCloud,
  como cualquier libro: sin servidor propio.
- Gabinete **nunca ve tu contraseña**: entras una vez con `zlib login` en la Terminal.
- La Mac vive en una caja cerrada: Gabinete corre `zlib` con `NSUserUnixTask` mediante un script de dos líneas que tú
  guardas (botón «Preparar Z-Library») en `~/Library/Application Scripts/mx.iracheta.gabinete/zlib-gabinete.sh`.
- Sin cuenta no se pudo probar de punta a punta: está probado con respuestas escritas a mano (`BuscarLibrosTests`).

## Pruebas

- `swift test --package-path Packages/LectoraCore` (incluye `BuscarLibrosTests`).
- A mano, contra los servicios de verdad: `LIVE_SEARCH=1 swift test --filter testLive` y
  `TEST_RUNNER_LIVE_SEARCH=1 scripts/app-tests.sh` (baja un libro y lo importa a un Gabinete de prueba).
- Captura: `-screenshot.screen findbooks -screenshot.findQuery quijote`.
