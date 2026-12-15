# Historial de decisiones

Lo que pasó una vez y por qué se decidió así. Las reglas vigentes están en
[sistema-diseno.md § Principios](sistema-diseno.md#principios); esto es solo memoria. El texto
completo de las reglas anteriores (las nueve de la libreta, la tabla de la casa, «Cómo se cuida»)
queda en el historial de git, antes de la consolidación RC1 (7 dic 2026).

## Octubre y noviembre de 2026

- **30 oct:** el lápiz rojo se fue; lo tuyo va en verde. Cinzel solo para la marca y los rótulos.
- **18 nov:** fechas y porcentajes en español aunque el dispositivo no lo esté.
- **19 nov (pulida):** nunca se suman tokens; toda pantalla usa su receta; el ícono verde va al final
  del encabezado; ningún texto dice «pronto»; saltar nunca es el botón oscuro; los grises pasan el
  contraste; todo porcentaje sale de `percentText`; todo `Form` lleva `.formScreen()`.
- **22 nov:** ninguna pantalla arma a mano su fondo ni su título en línea.
- **24 nov:** auditoría del lector: la hoja nunca se queda a media vuelta ni brinca; leyendo, nada
  vibra solo; ninguna letra de menos de 12 (SB-3). Controles en páginas sin franja detrás (D3-B); texto
  a 24 pt de las orillas con 1,45 de aire entre renglones (D1-B, D2-B).
- **25 nov:** la libreta del futuro reemplaza a la de cuero; todos los renglones a la misma distancia;
  el marcador en continuo es un hilo con su cinta (MC-E1).
- **26 nov:** sistema elegido (AC-3, SD-1 a SD-8, AJ-B): verde botella como único acento, `Theme.Green`
  como única fuente del verde, sin 12 ni 6 en la escala (SD-2), la prueba y el lint leen la misma lista
  (SD-1). La Mac se viste de papel (MG-1, MX-B). Ajustes en tarjetas ilustradas (AJ-D). Lectura guiada
  (LG-B, HE-A, HE-B). Sin advertencias de Xcode.
- **27 nov:** el iPhone Duo; Por revisar también en la Mac (UX-5); nada prometido se enseña (UX-8a);
  dos textos nunca se pegan (UX-7, UX-8b); el verde de la Mac es el de Gabinete.
- **29 y 30 nov:** auditoría y rediseño del Duo (ronda 2: R2-D1-B a R2-D9-A).

## Diciembre de 2026

- **8 dic · Buscar libros, segunda pasada y prueba de punta a punta.** Sin ✕ en la tarjeta del libro (se baja con el
  dedo); filtros en renglones que nunca se cortan, todos en tinta y con su dibujo (el idioma ya no usa el globo de
  «Internet»); selector con íconos; al bajar, el porcentaje y una ✕ chica en vez de «Cancelar descarga» (apretaba el
  título). Entrar a Z-Library sin «Qué debes saber», con campos con dibujo (`IconField`). Lo que se encontró al probar
  buscar → agregar → editar: el título se limpia al entrar («… Jules Verne» sin el autor, «Drácula por bram stoker» →
  «Drácula» de Bram Stoker, «Al/En» en minúscula), la lista reconoce como tuyo lo que llega con el autor dentro del
  título, y los campos de «Editar datos» ya no se autocorrigen. Pruebas: `TituloDeInternetTests`.

- **8 dic · Buscar libros como en Música.** Internet vive dentro de Buscar con un selector «Tu Gabinete | Internet» y el
  mismo campo; los filtros en un renglón de la misma pantalla (ya no hay pantalla de filtros); el detalle de un libro sube
  desde abajo; estados de cada fila pulidos (barra de avance, causa del fallo, «Leer»). La entrada a Z-Library: qué hace,
  «Entrar» a lo ancho y «¿No tienes cuenta? Regístrate aquí». Prueba: `testInternetLivesInsideSearchAndTheBookComesUpFromBelow`.

- **1 dic (Duo usado a mano):** los nombres bajo una portada nunca terminan en «…»; con un panel
  abierto la barra de pestañas se hace a un lado; las pestañas son la `TabView` de iOS (T-1); la
  bisagra la dice iOS (`ReservedRegion`, E-1B); una portada en una fila nunca toca la raya; la Mesa
  abierta es solo Mesa (M-1).
- **2 dic:** Ajustes de una sola columna, también con el Duo abierto (antes a lo ancho de las dos
  páginas daba el destello gris).
- **3 dic:** cómics cuadro por cuadro (CU-1); la tarjeta de abajo del lector respira 16 por lado.
- **4 dic:** un PDF se maneja como un libro (PM1, VP1, CQ1) y «Cómo se lee» (TB2, QT1); portadas
  fuera del hilo de la pantalla.
- **6 dic:** con Reducir movimiento nada se desliza en las pestañas (B12); ningún vacío sin salida
  (C4 · P2); pulido de las lecturas guiadas y del lector.
- **7 dic:** nada se pierde, nada se cuelga (P1: «Borrados recientemente», `Deadline`); rápido con mil
  libros; lo que la app guarda se prueba de verdad (P3, `GabineteAppTests`); las reglas se consolidan en
  catorce principios (RC1). En el Duo abierto de pie, «Aa» deja la tarjeta propia de la mitad de
  abajo (`HalfCard`) y vuelve a ser la hoja de iOS del iPhone; arrastrar la cinta del marcador ya no
  selecciona el texto (Fernando, en el aparato).
- **8 dic:** la hendidura trae el capítulo entero y empieza en la palabra elegida o en la primera
  oración completa de la página, marcada antes de taparla; brinca oraciones, dice cuánto falta, cambia
  de ritmo sin pausar, en pausa enseña el párrafo y deja ✦ donde había una nota o una imagen (LR1, SA1,
  AV1, RI1, LR3, NP1).
- 8 dic 2026: «Aa» con interlineado (IL1) y «Más ajustes ›» (AJ-B): justificar (JU1), ancho del texto (AN1), respetar el diseño del libro (ES1), noche cálida, vibrar y modo tinta (ET1) encima de lo tuyo; Aumentar contraste pone la letra pura.
- 8 dic 2026: «Aa» abre entera en el iPhone; interlineado con su dibujito, «Modo tinta» a la vista bajo los fondos y también en el PDF y el cómic (hoja pura, sin animación, controles planos); «Más ajustes» en Texto y Pantalla.
- 8 dic 2026: lectura rápida pulida: la palabra no se mueve (40 % del alto), un pedazo de contexto, sin fundido por palabra, columna de palabras en pausa como el selector de la hora, final «Terminaste el capítulo», y el ritmo elegido es el real (antes a 1000 se leía a menos de 400).
- 8 dic 2026: muchos marcadores (MC1): el botón suma uno en el renglón que lees, «Marcar aquí» al seleccionar, mantener el dedo sobre una cinta la quita con «Deshacer» (QT1, PA1), una rayita por marcador en la barra (BA1); viajan entre páginas, continuo y aparatos (SY1).
- 8 dic 2026: los tres huecos. En lectura rápida, en pausa, tocar la seña ✦ abre la nota que se brincó (y con VoiceOver, «Abrir la nota»). Con VoiceOver, «Ir al marcador siguiente / anterior» llega a cualquier marcador para quitarlo o moverlo. Por frase, la frase empieza a 30 %; si ahí no cabe entera, en la guía corta de 12 %.
- 8 dic 2026: el libro abre donde lo dejaste: al reacomodarse la letra vuelve a lo que leías, no a lo que quedó a la vista (abría cada vez un poco antes). «Marcador quitado» y «Quité el subrayado» duran 4 s, no 10.
- 8 dic 2026: el aviso de «Deshacer» se quita deslizándolo hacia abajo, como una notificación (y con VoiceOver, «Quitar el aviso»).
- 8 dic 2026 · Hendidura: por palabra, dos muescas verdes marcan dónde cae la letra de enfoque; por frase, lo de antes y después empieza en la misma guía; la ranura y el renglón de la columna, más altos (64 y 44) y la banda marcada más ancha. Un solo verde: prueba `testNoSystemBlueOrLooseColors`; las asas de selección del PDF y del libro, en el verde.
- 8 dic 2026 · Hendidura VC1 CO1 HP2: la ranura es una tarjeta sin rayas, la banda elegida lleva filo del verde pleno con el mismo ancho y esquina que la ranura, en modo tinta ambas llevan filo de tinta; tocar fuera de la ranura nunca atora en la nota ✦ y tocar la elegida sigue leyendo. El libro ya no se queda en «Abriendo…» al reacomodarse; «Esta semana» no se sale de su marco; una portada que no se pudo leer se reintenta.
- 8 dic 2026 · Hendidura: el verde sigue al papel del libro, la ranura crece con letra grande, lo de antes y después sigue la guía real de la frase, al cambiar a Palabra en pausa no se pierde la palabra elegida; la columna se lee mejor, se desvanece en sus orillas y las muescas van dentro de la tarjeta. Capturas: `-screenshot.screen slitWord` y `-reader.slitUnit`.
- 8 dic 2026 · Hendidura revisada con el sistema base: ranura más arriba (32 %), frase desde 20 %, «Toca para seguir» sobre la ranura, «Oración anterior» junto al avance, grupos de controles a 24 y letra chica en un solo tamaño.
- 8 dic 2026: la tarjeta de la hendidura deja margen por dentro (Space.l), mayor que su separación (B2); las frases largas ya no tocan el borde.
- 8 dic 2026: RP2 — en pausa la ranura muestra la frase alrededor de la palabra elegida, en verde y con palabras enteras (nunca partidas).
- 8 dic 2026: en pausa la columna va más tenue y su marca con filo suave; el verde fuerte queda solo en la ranura.
- 8 dic 2026: las muescas de «Palabra» solo aparecen leyendo; en pausa la palabra no va al centro.
- 8 dic 2026: TT2/TT1 — en pausa la ranura usa letra mediana; un selector «A A» junto a «Oración anterior» la cambia a grande (como al leer) y se recuerda. La columna sube a rowTitle.
- 8 dic 2026: pulido de pausa — cifra de velocidad más grande que su unidad, columna con aire bajo la ranura y menos desvanecida, selector A A con la elegida en verde.
- 8 dic 2026: CM2 — la caja de la columna en pausa es un velo gris de la tinta, sin verde; el único verde en pausa vive en la ranura.
- 8 dic 2026: con letra grande, el renglón «Faltan… · A A · Oración anterior» se compacta a «21 min · A A · ↺» en vez de partirse en dos.
- 8 dic 2026: Ajustes › Lectura: cada interruptor dice qué hace en una línea y el dibujo queda centrado.
- 8 dic 2026: al agregar un libro se completa solo con aviso «Agregué… · Deshacer» y corrige acentos del título (AG2); la vista previa enseña solo lo que cambia (VP2); la clave de Google vive en «Fuentes de datos» (AJ2); «+» en la Mesa (EN2); la portada nueva se ve al momento.
- 8 dic 2026: Ajustes con Tu Gabinete primero (AO2), Google Books en Conexiones con la forma de Readwise (AG2), sin «Más» (AM2) y dibujo de conexiones simétrico; estantes aceptan libros a mano desde la ficha, guardados como etiqueta «Estante: …» (CO1, CG1).
- 8 dic 2026: lectura rápida más abajo (38 % de la altura) y, por frase, la columna en pausa elige frases; regla 11 con `testPhraseModeChoosesPhrases`.
- 8 dic 2026: estantes se llenan de una lista (Editar › Agregar libros…, VL1) y en la Mac con clic derecho › Poner en estante, varios a la vez; regla 7 con `testShelfFillsFromAListAndManyAtOnce`.
- 8 dic 2026: las preguntas de un estante (nuevo, renombrar, borrar, guardar búsqueda) suben como tarjeta de Gabinete desde abajo en vez del aviso del sistema (TA1), con botones cortos de un renglón; regla 7 con `testShelfQuestionsAreBottomCardsWithShortButtons`.
- 8 dic 2026: «Esta semana» en la Mesa sale al abrir la app con la copia de lo último leído, sin esperar a iCloud (LS1); regla 14 con `testWeekShowsAtLaunchWithoutWaitingForICloud`.
- 8 dic 2026: los lentes del lector abren una hoja que explica la lectura guiada y enseña cada modo (HR1); al empezar, tocas la palabra donde quieres arrancar y ahí empieza; regla 11 con `testGuideIsASheetAndStartsWhereYouTap`.
- 8 dic 2026: añadir un libro ya no es silencioso: sube la tarjeta de llegada con lo que encontré y solo pide revisar cuando falta algo (AL1 + DA1); «Estante nuevo» a la vista en la Biblioteca (CO2) y un estante vacío ya no dice «0 libros»; regla 7 con `testAddingShowsAnArrivalCardAndShelvesAreFindable`.
- 8 dic 2026: tarjeta de llegada revisada a fondo: «Ver ficha» con varios libros ya no abre Por revisar, «No la encontré» (portada), leer es lo fuerte y cerrar va callado, se cierra si borras el libro, pila más visible; vive en Library/ (no es pieza del sistema).
- 8 dic 2026: si al añadir algo entra y algo no, sube igual la tarjeta de llegada y dice dentro lo que no entró o ya estaba.
- 8 dic 2026: lector pulido: la opción elegida de todo selector es más clara que su riel (de noche parecía un hueco); Justificar con dibujo; la tarjeta «Aa» sin aire muerto abajo; «Noche cálida al atardecer» solo aparece con el fondo Auto; con modo tinta los fondos se esconden y su explicación siempre se lee. Lectura guiada: muestra clara por modo; tocar dónde empezar atina a la palabra más cercana desde su principio, nunca pasa la página y nada encima se come el toque. Lectura rápida más abajo en el Duo de pie. Marcador: sostener lo levanta, arrastrar lo mueve, soltar ahí lo quita. CI: arreglos para el Xcode de GitHub y una sola corrida del núcleo.
- 8 dic 2026: hoja Aa: la opción elegida va dentro de su riel con margen de un paso y esquinas paralelas (no roza); «Sin animación» pasa a «Directo» y los cuatro mosaicos caben en un renglón; «Más ajustes» y «Justificar» sin aire de más; Automático con dibujo de texto justificado.
- 8 dic 2026: en continuo el libro abre exactamente donde lo cerraste: si las marcas de pantalla se rehacen al abrir, vuelve a tu punto guardado y no a lo que quedó a la vista.
- 8 dic 2026: tocar el final de una palabra (o su coma) para empezar la lectura guiada empieza en esa palabra, no en la siguiente.
- 8 dic 2026: el libro abre donde lo dejaste aunque salgas de la app: el punto guardado solo cambia cuando tú lo mueves; si el texto se reacomoda solo (iOS cambia el tamaño al salir, girar, la letra), vuelve a ese punto. En continuo, cada salida lo regresaba un renglón o dos.
- 14 dic 2026: con la biblioteca en iCloud las portadas tardaban mucho en aparecer y se veían como bloques de color mudos. Al abrir ya no se piden de golpe las mil portadas (se piden 20 s después): las que tienes en pantalla van primero, preguntan a iCloud y se descifran fuera de la pantalla con prioridad. Mientras una todavía baja, se ve dibujada con su título, su autor y una nube tenue.
