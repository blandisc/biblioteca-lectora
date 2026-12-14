# Cómics cuadro por cuadro: qué hacen otras apps y qué traer a Gabinete

14 dic 2026 · Investigación, sin cambios de código. Se leyó `ComicPanels.swift` (buscador v2), `ComicScreen.swift`
y `docs/funciones.md` § «Cómics cuadro por cuadro». Regla que no se toca: **un cuadro se ve siempre entero.**

Cuando algo no se pudo confirmar en la web hoy, se marca *(sin fuente)*: es lo que se sabe de esas apps, pero
conviene comprobarlo antes de citarlo.

## 1. Lo que hacen otras apps

| App | Cómo encuentra los cuadros | Qué hace con un cuadro raro | Transición | Lo que se critica |
|---|---|---|---|---|
| **Comixology / Kindle (Guided View)** | A mano: una persona marca cada cuadro (y a veces cada globo) en cada número. | Sigue el recorrido marcado; puede ir globo por globo dentro de un cuadro grande. | Paneo y zoom animados de cuadro a cuadro; doble toque lo prende o lo apaga. | La versión Kindle de 2022 empeoró: no deja elegir vertical u horizontal para los cuadros, en web tardó meses y se veía borroso al acercar porque no cargaba la imagen grande; un interruptor que «no se apaga». |
| **Marvel Unlimited (Smart Panels)** | A mano, como Comixology. Las *Infinity Comics* se dibujan ya en vertical para el teléfono. | Según reseñas, en teléfonos chicos llega a **cortar hasta un tercio** del cuadro y del texto. | Paneo animado. | Recortes según la forma de la pantalla; en horizontal, las dobles páginas no llenan la pantalla. |
| **DC Universe Infinite** | A mano. | — | Paneo. | Hilo del foro: leer en modo cuadro «se vuelve molesto» en páginas grandes. |
| **Panels (iOS)** | Automático con aprendizaje automático en el aparato (Panels View, en «Labs»); modelos descargables. | Algunas páginas no las detecta y se leen enteras. | Zoom animado. | «Funciona casi siempre»; hay páginas que no recorta; mejoras recientes al orden de lectura. |
| **Smart Comic Reader** | Automático **al pedirlo**: doble toque en un cuadro y lo detecta y acerca; tocar el lado pasa al siguiente. | — | Zoom. | Con maquetas que cambian mucho, el zoom automático «no es gran cosa». |
| **Panel Flow, Yomu** | IA en el aparato; Panel Flow detecta también **globos** y mejoró cuadros anidados y splash pages. Yomu lo cobra (Premium). | — | Zoom. | Aún nuevos, pocas reseñas. |
| **Chunky, ComicRack, Perfect Viewer, YACReader** | *(sin fuente)* Sin cuadro por cuadro de verdad: zoom inteligente que recorta márgenes, ajustar a lo ancho y recorrido por «pantallazos» (arriba-izquierda a abajo-derecha) sin saber dónde están los cuadros. ComicRack tenía un modo de paneo así. | El paneo parte los cuadros por donde caiga. | Saltos o desplazamiento. | Justo lo que nuestra regla prohíbe. |
| **Mihon / Tachiyomi / Komga / Kavita** | No tienen cuadro por cuadro; Mihon se pide navegación tipo página en tira larga, nada de cuadros. Tienen recortar bordes, partir dobles páginas, derecha a izquierda, tira vertical. | — | — | Peticiones abiertas; KOReader tiene un complemento comunitario de navegación por cuadros. |
| **Webtoon, Shonen Jump, Kodansha** | No detectan: el webtoon ya es una tira vertical; Shonen Jump y Kodansha muestran página o doble página, de derecha a izquierda. *(sin fuente para el detalle)* | — | Desplazamiento continuo o pasar página. | — |
| **Kumiko (código abierto)** | Corte de la página por sus bordes con OpenCV (contornos), ordena cuadros y tiene versión para manga. AGPL. | Agrupa cuadros diminutos con el vecino. | — | Base de varias herramientas (lectores de e-ink, extractores). |
| **Magi / Magiv3 (Oxford, CVPR 2024)** | Modelo que detecta cuadros, personajes, textos y colitas de globos, y da el **orden de lectura de los globos**: primero ordena cuadros, luego textos dentro de cada cuadro. Entrenado con Manga109. | Falla con cuadros encimados. | — | Pesado para el teléfono; sirve de idea y para un trabajo en servidor. |

Lo que se repite:

- **Lo manual es lo mejor y no escala**: Comixology y Marvel lo hacen a mano por número. Lo automático (Panels, Panel
  Flow, Smart Comic Reader) siempre tiene páginas que no entiende y entonces enseña la página entera, igual que Gabinete.
- **La queja número uno es el recorte**: que el cuadro no quepa y se corte texto (Marvel), o que el modo cuadro moleste en
  splash pages (DC). Nadie elogia el paneo dentro de un cuadro.
- **Doble toque** para alternar página y cuadro es casi universal (Comixology, Smart Comic Reader). Gabinete ya lo tiene.
- **Girar el teléfono**: las apps manuales dejan leer en horizontal; la crítica es que no se puede **elegir** cómo se
  encuadran los cuadros en cada orientación.
- **Globos**: solo Comixology (a mano) y los nuevos con IA aíslan diálogos. Es la frontera.

Fuentes:
[Comixology Guided View (Timeframing, USC)](https://scalar.usc.edu/works/timeframing/comixologys-guided-view) ·
[Gizmodo, Comixology 2022](https://gizmodo.com/amazon-comixology-2022-update-review-1848558136) ·
[Comics Beat, problemas de UX](https://www.comicsbeat.com/comixology-update-ux-issues/) ·
[Comics Beat, Guided View en la web](https://www.comicsbeat.com/comixology-announces-that-guided-view-has-arrived-to-the-kindle-web-reader) ·
[Six Colors, Guided View en Kindle](https://sixcolors.com/post/2017/05/comixology-guided-view-comes-to-kindle-apps/) ·
[Bleeding Cool, Kindle en escritorio](https://bleedingcool.com/comics/the-kindle-app-replacing-comixology-on-desktop-displays-comics-poorly) ·
[UX Collective, la mejor UX para cómics](https://uxdesign.cc/the-best-ux-for-comics-so-far-b0c75bc76c03) ·
[Comic Book Herald, Marvel Unlimited Android](https://www.comicbookherald.com/so-hows-the-marvel-unlimited-for-android-app-update/) ·
[TechRadar, Marvel Unlimited](https://www.techradar.com/reviews/marvel-unlimited-review) ·
[Marvel, relanzamiento 2021](https://marvel.com/articles/comics/all-new-all-different-marvel-unlimited-app-relaunch-announcement) ·
[TidBITS, Marvel 2013](https://tidbits.com/2013/05/24/funbits-marvel-unlimited-app-a-97-pound-weakling/) ·
[DC Infinite, foro](https://community.dcuniverseinfinite.com/t/reading-in-panel-mode-gets-pretty-annoying/46073) ·
[Panels en App Store](https://apps.apple.com/app/panels-comic-reader/id1236567663) ·
[Smart Comic Reader](https://apps.apple.com/us/app/app/id1511175212) ·
[Panel Flow](https://apps.apple.com/us/app/id6755895197) ·
[Yomu](https://apps.apple.com/us/app/id6760745234) ·
[Kumiko](https://github.com/njean42/kumiko) ·
[Magi / Manga Whisperer (CVPR 2024)](https://openaccess.thecvf.com/content/CVPR2024/papers/Sachdeva_The_Manga_Whisperer_Automatically_Generating_Transcriptions_for_Comics_CVPR_2024_paper.pdf) ·
[Issues de Mihon](https://issues.ecosyste.ms/hosts/GitHub/repositories/mihonapp%2Fmihon/issues) ·
[Kavita, discusión](https://www.github.com/Kareadita/Kavita/discussions/2826).

## 2. Lo que Gabinete ya hace bien

- **Nunca parte un cuadro.** Es justo la queja más grande de Marvel y de los lectores con paneo; nosotros lo tenemos como
  regla con prueba (`testFoundPanelsAreNeverSplitFurther`).
- **Automático, en el aparato y sin servidor** (unos 4 ms por página), con calle clara u oscura según el tono de la orilla,
  manchas de dibujo para viñetas inclinadas y rayas compartidas. Ninguna app manual sirve para tus propios CBZ y PDF.
- **Si no entiende la página, la enseña entera** en vez de inventar cuadros. Es lo correcto (Panels hace lo mismo).
- **Lo demás en penumbra** en lugar de negro: se ve dónde estás dentro de la página. Comixology lo oscurece del todo.
- **Viaje animado** entre cuadros y **fundido con Reducir movimiento**: pocas apps respetan ese ajuste.
- **Doble toque, pellizco y botón «Página completa»** para alternar, como el estándar del mercado.
- **Manga derecha a izquierda recordado por cómic**, y VoiceOver como control ajustable con «cuadro 2 de 6».
- **Vista general al llegar a una página nueva** (`overview`): ya enseña la página antes de su primer cuadro al avanzar.

## 3. Propuestas (de más valor y menos esfuerzo a menos)

| Código | Qué notaría el lector | Valor | Esfuerzo |
|---|---|---|---|
| **CC-1 · Un cuadro muy ancho se ve mejor de lado** | Si un cuadro es mucho más ancho que alto, aparece un aviso discreto con el ícono de girar; al girar el teléfono, ese cuadro llena la pantalla. Nunca se parte ni se pasea. | Alto | Bajo: ya se calcula la forma del cuadro. |
| **CC-2 · Ajuste «Empezar por la página»** | Opción: al entrar a cada página, verla entera un momento y luego ir al primer cuadro (hoy pasa al avanzar; hacerlo elegible y también al regresar). Otra opción: «Terminar con la página», que la enseña entera tras su último cuadro. | Alto | Bajo: ya existe `overview`. |
| **CC-3 · Tocar un cuadro para ir a él** | En la página completa, tocar un cuadro acerca directo a ese cuadro (como Smart Comic Reader), en vez de volver siempre al primero. | Alto | Bajo-medio. |
| **CC-4 · Marco y fondo a elegir** | En lugar de solo penumbra: «Penumbra» (hoy), «Negro» (como Comixology, para leer de noche) o «Color del papel». | Medio | Bajo: tokens nuevos. |
| **CC-5 · Corregir un cuadro a mano** | Mantener presionado en la página completa: «Unir con el siguiente» o «Leer esta página entera». Se guarda por página, como ya se guardan los cuadros. Arregla las páginas que el buscador no entiende (anuncios, portadilla) sin tocar el buscador. | Alto | Medio. |
| **CC-6 · Barra de cuadros** | Puntitos abajo (uno por cuadro de la página) que dicen dónde vas y en cuántos falta; se esconden solos. | Medio | Bajo. |
| **CC-7 · Splash page sin modo cuadro** | Si un cuadro cubre casi toda la página, se trata como página completa y se pasa de largo sin zoom (queja de DC). | Medio | Bajo. |
| **CC-8 · Velocidad del viaje** | Ajuste «Rápido / Normal / Fundido» para la transición; algunos lectores quieren cambio instantáneo. | Bajo-medio | Bajo. |
| **CC-9 · Globo por globo (opcional)** | En un cuadro grande con muchos diálogos, un paso extra acerca cada globo en orden y luego regresa al cuadro entero. El cuadro se ve entero primero, así que no rompe la regla. Necesita detectar globos (Magi/Panel Flow). | Alto | Alto: modelo de IA. |
| **CC-10 · Detector con IA de respaldo** | Cuando el corte por calles no encuentra cuadros o cubre poco, probar un modelo pequeño en el aparato (tipo YOLO de cuadros, ya listado en `04-pdf-y-comics.md`). Más páginas bien leídas. | Alto | Alto. |

## 4. Mi recomendación: tres

1. **CC-1 (cuadro ancho de lado).** Es la mejor respuesta a la queja más común de todo el mercado (cuadros que no
   caben y se cortan o se pasean) y respeta al pie la regla de verlo entero.
2. **CC-5 (corregir a mano).** El buscador nunca va a acertar el 100 %; dejar que el lector arregle una página en dos
   toques es lo que hace que las apps manuales se sientan perfectas, y cubre los anuncios y la portadilla de La Liga.
3. **CC-2 (empezar o terminar con la página).** Casi gratis porque ya existe la vista general, y da contexto de la
   página entera, que es lo que más se pierde al leer cuadro por cuadro.
