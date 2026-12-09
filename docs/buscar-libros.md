# Buscar libros (internet)

Escribes un título o un autor y ves lo que hay afuera para agregar a tu Gabinete. Se abre desde **Buscar** (el enlace
«Buscar libros en internet», y en la Mac, Archivo › Buscar libros… ⇧⌘O). Lo que agregas entra por la misma puerta que
cualquier libro (`LibraryStore.importFiles`: duplicados, datos, portada); no hay camino aparte.

## Fuentes

| Fuente | Para quién | Cómo |
|---|---|---|
| Project Gutenberg | todos | Su catálogo OPDS (`GutenbergSearch`) |
| Internet Archive | todos | Búsqueda + metadatos (`InternetArchiveSearch`); sin libros de préstamo ni con impresión adaptada |
| Z-Library | **solo la versión personal** (iPhone y Mac) | La propia app habla con su API (`ZLibraryClient`), con tu cuenta (decisión L3, 8 dic 2026) |

Una fuente que falla no esconde a las otras: lo que no respondió se dice en una línea sobre los resultados.

## Z-Library: personal, y la parte frágil

Z-Library no es una biblioteca autorizada (riesgo legal y de App Store), y esto rompe a propósito el «solo libros propios
sin DRM» de [arquitectura.md](arquitectura.md). Por eso:

- **Solo la versión personal.** `project.yml` enciende `GABINETE_PERSONAL`; para TestFlight o la App Store se quita esa línea
  y desaparecen las pantallas, la cuenta y la descarga (`#if GABINETE_PERSONAL`). El cliente de la API queda en
  LectoraCore sin que nada lo llame.
- **Tu contraseña se usa una sola vez**, para entrar (`/eapi/user/login`). Lo que se guarda es la sesión (`remix_userid` y
  `remix_userkey`) en el Llavero de iCloud (`ZLibraryAccount`), como las llaves de Readwise y Hardcover.
- **La sesión solo viaja a espejos conocidos** (`ZLibraryMirrors`, https, sin puerto). Al bajar, el enlace a la red de
  entrega no lleva tu sesión; el del propio espejo, sí.
- **Los espejos cambian** y a veces hay un filtro anti-bots (estados 513 y 517, o una página de reto). Gabinete prueba un
  espejo tras otro, recuerda el que contestó y, si todos fallan, dice «Z-Library no responde hoy». No resuelve captchas.
- Usa la misma API que [`zlib`](https://github.com/heartleo/zlib) (MIT): `POST /eapi/user/login`, `POST /eapi/book/search`,
  `GET /eapi/book/{id}/{hash}/file`, `GET /eapi/user/profile`. Si Z-Library la cambia, se rompe aquí primero: ese
  repositorio es el lugar donde mirar qué cambió.
- Con cuenta no se pudo probar de punta a punta (iniciar sesión y bajar). Sí está probado contra el servicio real que la
  búsqueda responde y se entiende (`LIVE_SEARCH=1`, sin sesión), y todo lo demás con respuestas escritas a mano.

## Pruebas

- `swift test --package-path Packages/LectoraCore` (incluye `BuscarLibrosTests`).
- A mano, contra los servicios de verdad: `LIVE_SEARCH=1 swift test --filter testLive` y
  `TEST_RUNNER_LIVE_SEARCH=1 scripts/app-tests.sh` (baja un libro de Gutenberg y lo importa a un Gabinete de prueba).
- Capturas: `-screenshot.screen findbooks -screenshot.findQuery quijote`, y `-screenshot.screen zlibrary` para la cuenta.
