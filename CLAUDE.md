# Gabinete (antes Lectora): reglas del proyecto

- Interfaz en español; código y comentarios en español, como el resto del repo.
- **Sistema de diseño obligatorio** (docs/sistema-diseno.md): las pantallas no usan
  números, colores ni fuentes sueltos; usan `Theme`, las fuentes de `Font` y los
  componentes de `App/Shared/Design/Components/`. **Nada se crea suelto**: si falta
  algo, se agrega al sistema y a su catálogo en el documento. `DesignRulesTests` (en
  `swift test`) lo verifica en CI; excepciones con `// ds-exception: <motivo>` y su fila
  en «Excepciones».
- Pulida del 19 nov 2026, cada una con su prueba en `DesignRulesTests`: nunca se suman
  tokens («s + xxs»): la medida que falte se nombra en `Theme`; toda pantalla usa su receta
  (`.screen()`, `.pushedScreen()` o `.formScreen()`: papel de fondo y botones de la barra en tinta, como iOS); el ícono verde va al final del
  encabezado; ningún texto dice «pronto» ni «próximamente»; saltar o no hacer nada («Ahora no», «Empezar sin libros») nunca es el botón oscuro; los grises de texto
  pasan el contraste mínimo sobre el papel; todo porcentaje sale de `percentText`.
- Pulida del 1 dic 2026 (Duo usado a mano, `DuoPulidoTests`): el nombre de un mosaico o de un libro bajo su portada nunca
  termina en «…» (dos renglones el mosaico, tres el libro, y los de una fila miden lo mismo); con un panel abierto en una página, la barra de pestañas
  se hace a un lado; las pestañas son una sola pieza, la `TabView` de iOS sin tocar (como Al Día y la guía de Apple para el Duo); dónde está la bisagra y si está doblada lo dice iOS (`ReservedRegion`), nunca se deduce del tamaño; una portada en una fila nunca toca la raya de abajo.
- Antes de decir «listo»: `docs/entrega.md` (medir, claro y oscuro, y el informe con
  «comprobado», «hecho sin comprobar» y «no hecho»).
- Nombre visible: **Gabinete**. El código interno conserva «Lectora» (`LectoraCore`,
  `Lectora.xcodeproj`, `.lectora/`) hasta un renombre aparte; en textos de la app, Gabinete.
- Interoperabilidad con Calibre: la carpeta de la biblioteca mantiene la forma de Calibre
  (`Gabinete/Biblioteca/Autor/Título (id)/archivo + cover.jpg + metadata.opf`). No romper ese formato.
- Notas: Markdown normal en `Gabinete/Notas/`, legible fuera de la app. Gabinete nunca cambia el nombre de tus notas por su cuenta: el archivo se renombra solo cuando tú cambias el título (si ya hay otra nota con ese nombre, va como «Ideas 2»), y el título se lee siempre igual (lo que quita la vista previa no toca el título; una cerca de código no es título); si no, se rompen sus enlaces en Obsidian (auditorías 7 y 8, `testNotesNeverRenameThemselves`, `testRenamingToATakenTitleUsesTheNextName`).
- Sin servidor: el catálogo y los subrayados viven en los registros de LectoraCore.
- Nada se pierde, nada se cuelga (P1, 7 dic 2026; `NadaSePierdeTests`): borrar un libro lo
  deja 30 días en «Borrados recientemente» y solo vaciarlo es final; ningún archivo falla
  callado (mover nunca va con `try?`; lo dañado se aparta como `.corrupt`, no se borra); toda
  espera al lector web o a un trabajo tiene tope que de verdad se rinde (`Deadline`) y al cerrar
  la pantalla deja de esperar; lo de las capturas solo existe en Debug.
- Rápido con mil libros (7 dic 2026; `RapidoTests`): lo que cambia seguido (pasar de página,
  «buscando datos», un aviso) no rehace la biblioteca ni vuelve a dibujar mil portadas; buscar usa el
  texto ya plegado de cada libro y corre fuera de la pantalla; nada se anima para siempre ni se enseña
  tras una espera fija, y toda caché tiene tope y suelta lo más lejano, no todo de golpe.
- Lo que la app guarda se prueba de verdad (P3, 7 dic 2026; `GabineteAppTests`, `scripts/app-tests.sh`):
  importar, borrar y recuperar, subrayados y lo que llega de otro aparato corren en la Mac sobre carpetas
  temporales; la app arranca vacía con ellas. Leer y escribir archivos va en `LibraryStore` o LectoraCore,
  nunca en una pantalla ni en `AppModel`.
- Pruebas con fechas: no supongas UTC. Arma las fechas en el calendario local (`Calendar.current`);
  CI corre `swift test` también con `TZ=America/Mexico_City` para atraparlo.
- Números que llegan del lector web (avance, progreso): siempre por `readingFraction`
  (foliate da NaN en secciones de dos páginas y la app se cerraba). Lo vigila `DesignRulesTests`.
- Una posición «está en la página» si cae entre su principio y su final (reader.js, con CFI);
  nunca compares el principio exacto ni el avance: cambian al volver a paginar.
- Sin advertencias de Xcode (26 nov 2026): GitHub compila el iPhone, el Mac y LectoraCore
  tratando cada advertencia como error; si aparece una, se arregla, no se apaga.
- Antes de subir: `swift test` en `Packages/LectoraCore` (en CI) y `scripts/lint-design.sh`.
