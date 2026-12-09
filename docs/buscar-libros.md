# Buscar libros (internet)

Escribes un título o un autor y ves lo que hay afuera para agregar a tu Gabinete. Vive **dentro de Buscar**, como el
catálogo de Música junto a tu biblioteca: arriba eliges **Tu Gabinete** o **Internet** (`SearchScope`, `SegmentedChoice`)
con el mismo campo para los dos (8 dic 2026). Los demás caminos («Buscarlo en internet» cuando tu Gabinete no tiene nada,
y en la Mac, Archivo › Buscar libros… ⇧⌘O) llevan ahí con «Internet» elegido. Lo que agregas entra por la misma puerta que
cualquier libro (`LibraryStore.importFiles`: duplicados, datos, portada); no hay camino aparte.

## Fuentes

| Fuente | Para quién | Cómo |
|---|---|---|
| Project Gutenberg | todos | Su catálogo OPDS (`GutenbergSearch`) |
| Internet Archive | todos | Búsqueda + metadatos (`InternetArchiveSearch`); sin libros de préstamo ni con impresión adaptada |
| Z-Library | **solo la edición personal** (iPhone y Mac) | La propia app habla con su API (`ZLibraryClient`); **buscar no pide cuenta, bajar sí** |

Cada fuente dice qué filtros entiende (`FilterSupport`): lo que no sabe filtrar lo quita Gabinete de lo que llega, y un
libro sin idioma, año o formato conocido nunca se esconde. Una fuente que falla no esconde a las otras: se explica con su
causa y su salida (`DiagnosisNote`), y el punto de color junto a su nombre (`HealthDot`) dice cómo le fue.

## Cómo se ve y se usa

- Bajo el selector, **los filtros en un renglón** (`FindFiltersBar`): idioma, formato, años (de un toque o «Elegir
  años…» en una tarjeta) y orden, cada uno con lo que tiene puesto a la vista; «Frase exacta» y «Quitar los filtros» en
  el último menú. Cambiar uno vuelve a pedir la lista. Busca solo al dejar de escribir (3 letras o más) o con Intro.
- Luego «N libros» (o «20+»), las fuentes con su punto de salud y los libros; «Ver más resultados» trae la página
  siguiente. Tocar un autor busca todo lo suyo.
- **Tocar un libro (portada o título) sube su tarjeta desde abajo** (`OfferDetailCard`), sin dejar la lista: portada,
  datos, sinopsis (con «Leer más») y sus ediciones, cada una con su «Agregar» y su avance en vivo. La cuenta de una fuente
  y su estado también suben desde abajo.
- Cada estado de una fila dice lo suyo: «Agregar» · «Preparando…» · el porcentaje con su barra y «Cancelar descarga» ·
  «Añadiendo…» · «En tu Gabinete» con «Leer» · «Ya lo tenías» · y si falla, la causa en rojo bajo los datos con
  «Intentar de nuevo».
- Una fuente con cuenta se ve «sin cuenta» hasta conectarla: **«Bajar» con candado** abre la pantalla de la cuenta y, al
  volver conectada, sigue sola con ese libro. Si el libro ya está en tu Gabinete (por ISBN) se dice antes de gastar una
  descarga. Al terminar, el archivo se revisa (que sea un libro y no una página de error, que no esté cortado); una huella
  distinta se avisa pero no bloquea.
- **Un libro de internet nunca entra sin autor si la fuente lo sabía.** Lo que la fuente dijo (autor, título, idioma, año)
  rellena solo lo que el archivo no trae (`ExtractedMetadata.filled(from:)`); el Internet Archive entrega EPUB sin autor.
  Lo vigila `OfertaRellenaDatosTests`.
- Tocar el nombre de la fuente abre **«Estado de …»**: qué se probó, qué hacer, Reintentar, Copiar informe (sin correo,
  contraseña ni sesión) y las últimas comprobaciones, guardadas solo en el aparato.

## Z-Library: personal, y la parte frágil

Z-Library no es una biblioteca autorizada (riesgo legal y de App Store), y esto rompe a propósito el «solo libros propios
sin DRM» de [arquitectura.md](arquitectura.md). Por eso:

- **Sin cuenta se puede buscar y mirar, no bajar.** El endpoint del archivo responde «Please login» y el de descarga
  directa va detrás de un filtro anti-bots; Gabinete no intenta saltarse ni la cuenta, ni el cupo diario, ni el filtro.
- **Tu contraseña se usa una sola vez**, para entrar (`/eapi/user/login`), y solo a una dirección a la vez. Lo que se
  guarda es la sesión (`remix_userid` y `remix_userkey`) en el Llavero de iCloud (`ZLibraryAccount`).
- **La sesión solo viaja a espejos conocidos** (`ZLibraryMirrors`, https, sin puerto). Buscar no lleva sesión; al bajar, el
  enlace a la red de entrega no la lleva y el del propio espejo, sí. Las direcciones que anuncia el directorio
  (`/eapi/info/domains`) solo sirven para buscar.
- **Los espejos cambian** y a veces hay un filtro anti-bots (513, 517 o una página de reto). Para buscar se prueban tres a la
  vez (nada se gasta); para entrar o bajar, una a la vez. Gabinete recuerda la que contestó y, si todas fallan, lo dice con su
  causa (sin internet, pide verificar, saturada, cambió el formato, sesión vencida, cupo agotado…). No resuelve captchas.
- Usa la misma API que [`zlib`](https://github.com/heartleo/zlib) (MIT). Si Z-Library la cambia, se rompe aquí primero:
  ese repositorio es el lugar donde mirar qué cambió.
- Con cuenta no se pudo probar de punta a punta (iniciar sesión y bajar). Sí está probado contra el servicio real que la
  búsqueda y el directorio responden y se entienden, y todo lo demás con respuestas escritas a mano.

## Reglas de «Buscar libros» (lo que la persona nota)

Cada una la vigila una prueba (`FuentesDeLibrosTests`, `DescargasDeLibrosTests`, `OfertaRellenaDatosTests`).

1. **Una descarga no depende de la hoja.** Vive en `OfferDownloads`: cerrar la búsqueda no la corta, se cancela desde su
   fila, avisa «Bajando 2 libros…» en la Biblioteca y el aparato la deja terminar un rato si sales de la app.
2. **Nada pesado baja sin preguntar.** Desde 50 MB (o 20 MB con datos móviles) se pregunta con el peso; sin espacio se
   dice antes de bajar; un archivo cortado se reanuda; lo que quedó a medias no se queda en el aparato.
3. **Se baja el archivo más ligero que sea un libro**, nunca el cifrado (`_lcp`). El peso sale en el detalle.
4. **Un libro es una fila.** Las ediciones de varias fuentes se juntan (`OfferGroup`); lo libre va antes que lo que pide
   cuenta, en secciones aparte. Sin autor no se junta por título.
5. **Un autor se dice igual en todas las fuentes** («Miguel de Cervantes Saavedra»), sin fechas ni «684 downloads».
6. **«Relevancia» ordena de verdad** (el título justo primero; el autor pesa menos) y «Más reciente» re-busca.
7. **Una fuente que cambió no es una fuente vacía:** se dice «cambió su servicio», no «Nada para…».
8. **El idioma de fábrica se dice y se quita** («Solo en español · Ver en todos los idiomas»); un ISBN lo ignora.
9. **Una búsqueda vieja nunca pisa a la nueva** (número de generación) y limpiar el campo detiene todo.
10. **El Internet Archive deja subir cualquier cosa:** anuncios («New Message!») y nombres de archivo («lazarillo_de_tormes»)
    se descartan o se leen como títulos.

Las respuestas reales de las fuentes libres están grabadas en `FuentesGrabadas.swift` (recortadas). Para regrabarlas:
`curl -A Gabinete 'https://www.gutenberg.org/ebooks/search.opds/?query=l.es+quijote'` y
`curl -A Gabinete 'https://archive.org/advancedsearch.php?q=title:(quijote)+AND+mediatype:texts+AND+format:EPUB&rows=3&output=json&fl[]=identifier&fl[]=title&fl[]=creator&fl[]=year&fl[]=language'`
(y `https://archive.org/metadata/<id>`, dejando solo `files` .epub/.pdf y `description`). Cada lunes,
`.github/workflows/fuentes-de-libros.yml` pregunta a las dos fuentes de verdad (`FuentesEnVivoTests`,
`GABINETE_EN_VIVO=1`) y se pone en rojo si cambiaron.

## Apagarla para la tienda (el interruptor)

Todo lo de Z-Library vive en `App/Shared/Personal/` (y sus pruebas en `AppTests/Personal/`), cada archivo dentro de
`#if GABINETE_PERSONAL`. Lo de afuera solo habla con `Edition` y el protocolo `PersonalSource` (`Library/Edition.swift`),
así que sin la bandera no queda ni una línea ni un texto de Z-Library.

- **Interruptor:** la variable `GABINETE_EDICION` de `project.yml` (`GABINETE_PERSONAL` por omisión). Las configuraciones
  **Debug Tienda** y **Release Tienda** la dejan vacía.
- **Compilar la de la tienda y comprobarla:** `scripts/compilar-tienda.sh` (Mac) o `scripts/compilar-tienda.sh ios`. Compila
  en Release Tienda y falla si el programa todavía lleva `z-lib`, `zlibrary` o `remix_user` en cualquier archivo.
- **Pruebas que lo vigilan** (`AppTests/EdicionTests`): todo archivo de `Personal/` empieza con `#if GABINETE_PERSONAL`;
  nada fuera de ahí nombra Z-Library en código o textos; las configuraciones «Tienda» vacían la bandera.
- Para subir a TestFlight o a la App Store: archivar con la configuración **Release Tienda** (no basta con quitar la bandera
  a mano). Los textos de la guía para el App Review no deben prometer ninguna fuente personal.

## Pruebas

- `swift test --package-path Packages/LectoraCore` (incluye `BuscarLibrosTests`: fuentes libres, filtros, páginas,
  diagnóstico y revisión del archivo).
- `scripts/app-tests.sh` (incluye `ZLibraryTests`, con respuestas escritas a mano, y `EdicionTests`).
- A mano, contra los servicios de verdad: `LIVE_SEARCH=1 swift test --filter testLive` y
  `TEST_RUNNER_LIVE_SEARCH=1 scripts/app-tests.sh` (baja un libro de Gutenberg y lo importa a un Gabinete de prueba).
- Capturas: `-screenshot.screen findbooks -screenshot.findQuery quijote`, y `-screenshot.screen fuente-personal` para la cuenta.
