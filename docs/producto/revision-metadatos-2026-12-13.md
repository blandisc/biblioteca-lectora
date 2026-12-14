# Revisión de metadatos de la biblioteca de Gabinete

Fecha: 13 de diciembre de 2026. Solo lectura: no se modificó ningún archivo de la biblioteca ni del registro, y no hay commit.

## Alcance y método

- Registro leído: 3 archivos JSONL en `Biblioteca/.lectora/registro/` (36,177 líneas de cambios; 17,309 de tipo `book`, el resto son `progress`, `job` y `bookmark`, que no se revisaron).
- Libros en el registro: 1,015. Excluidos del informe: 10 (6 con `_deleted`, 4 con `_trashed`; uno de ellos además fusionado con `merged_into`). Libros revisados: **1005**.
- Nota sobre los campos: en el registro los campos de borrado son `_deleted` (booleano), `_trashed` (fecha Unix) y `merged_into` (UUID). No existe `deleted_at`; se usaron los tres reales.
- Valor vigente de cada campo: el de mayor (wallMillis, counter, node), como indica el registro.
- Los géneros «que debería decir» salen de portar a Python la lógica de `GenreMap.swift` (mismas claves y pesos). Se añadió una tabla pequeña de equivalencias en español (p. ej. «Relato» → Cuento). Es una sugerencia, no un cambio aplicado.
- Cuando algo no viene en el registro, se dice «no está en el registro». Las pocas sugerencias tomadas de conocimiento general están marcadas como tales.

## Hallazgos del registro

- **Rayuela queda fuera de la biblioteca.** El registro tiene dos entradas: `3F414D46` está fusionada (`merged_into`) hacia `D9AE78AB`, y esa segunda también está marcada `_deleted = true`. Ninguna de las dos queda visible. Conviene revisar si la fusión debió dejar una activa.
- **Dune: tomo diez** y **La ladrona de libros** (dos copias) están en papelera (`_trashed`). Son decisiones de Fernando; no se tocaron.
- Los problemas más repetidos (sinopsis en HTML, géneros en inglés o crudos y autores «Apellido| Nombre») parecen venir de la importación original, no de casos sueltos. Corregir el origen evitaría que vuelvan en libros nuevos.

## Corrección aplicada (14 dic 2026)

**Origen:** `MetadataCleaner.clean` (lo usan la importación de archivos, la búsqueda en internet y Buscar libros) ahora deja la sinopsis en texto, los géneros en español (máximo 3, con `GenreMap` más un mapa de etiquetas sueltas como «Relato» → Cuento, «Horror» → Terror), separa «Apellido| Nombre» y «A; B», y quita la cola « -- Autor -- edición -- … -- Annas Archive» y el «_» entre título y subtítulo. Pruebas: `MetadataOrigenTests`.

**Libros existentes:** respaldo de `registro/` en `/tmp/metadatos-respaldo/`. Se agregaron 1,248 cambios en un registro nuevo `9C3886B7-2D33-4C22-90CB-F5C068D2DE89.jsonl` (reloj mayor que todo lo anterior; ninguna línea existente se tocó), hechos con `Book.changes(from:clock:)` de la app. Se dejaron fuera las dos «La ladrona de libros» (61DE5A0C, 6FE78391).

| Problema | Antes | Corregidos | Después (releído del registro) |
|---|---:|---:|---:|
| SIN-1 Sinopsis con HTML | 597 | 597 | 0 |
| GEN-2/3/4 Géneros crudos, en inglés, basura o más de 3 | 617 | 617 | 0 |
| AUT-3 Autor con «|» o «;» | 30 | 30 | 0 |
| TIT-1/2 Marca de descarga o «_» en el título | 4 | 4 | 0 |

Notas: 32 libros se quedaron sin géneros porque lo que traían era basura (enlaces de archive.org, «fenix_81 busca mas libros…», «Epub3», códigos BISAC). El conteo «antes» de autores es 30 y no 35 porque el informe también contaba «;» en otros casos ya separados.

**Sin corregir a propósito (no se inventa el valor):**

- F53474B1 quedó «The Immersive Worlds Handbook Designing Theme Parks and»: falta la palabra final (¿«Resorts»?). Confirmar.
- 79B98C7B quedó «The Pyramid Principle Barbara Minto» con autor «Unknown»: debería ser título «The Pyramid Principle» y autora Barbara Minto. Confirmar.
- 88CFA775 «The Book of Bill»: el autor sigue «Unknown» (el nombre de archivo decía Alex Hirsch).
- Los demás tipos (TIT-3 a 7, AUT-1/2/4/5/6, idioma, fechas, serie, editorial, ISBN, sin sinopsis, sin géneros) no se tocaron: piden datos de fuera o una decisión.
- Los 30 grupos de repetidos de la sección «Libros repetidos» siguen sin fusionar: los decide Fer.

**Firma de la página de descarga (14 dic 2026, «que no diga esto de descargado de Z Library»):** `MetadataCleaner` reconoce ahora Z-Library, z-lib, 1lib, singlelogin, Anna's Archive, libgen y «… busca más libros en …», y quita entera la línea corta que solo es firma. Antes había 1 libro vivo con la marca en la sinopsis (3627EC84, «Una breve estancia en el infierno», que solo decía «Downloaded from Z-Library https://z-library.sk»): queda sin sinopsis. Releído el registro: 0 libros con la marca en título, sinopsis, autores, géneros o serie. Respaldo previo en `/tmp/metadatos-respaldo-2/`. Quedan sin tocar: la editorial «ePubLibre» de unos 100 libros (es el nombre de quien hizo la edición digital, no una frase de descarga) y la ruta del archivo de 79B98C7B, que es el nombre del archivo en disco.

## Los detalles que quedaban (14 dic 2026, tercera pasada)

**Origen (`MetadataCleaner.clean`, pruebas en `MetadataOrigenTests`):** títulos EN MAYÚSCULAS o en minúsculas pasan a la forma de su idioma (español: solo la primera; inglés: Title Case); un código de tienda o ISBN en lugar del título ya no es título; se quita una parte repetida («X: Y: Y»), el traductor entre corchetes («[T. Sergio Pitol]») y «-Spanish» al final; «Woke, Inc.» conserva su punto. Autores sin rol ni grado («(editor)», «(coord.)», «(ed. lit.)», «(tr. …)», «PhD», «PsyD», «Dr», «Et Al»), sin años sueltos ni «ed», con las iniciales unidas a su apellido («Jung», «C. G.» → «C. G. Jung») y con mayúsculas normales («CAMILLA TOWNSEND» → «Camilla Townsend»; «qntm» y «AA. VV.» se respetan). Idioma: «und» no es idioma; si falta, se deduce de la sinopsis con mucha seguridad (NaturalLanguage, 90 %). Fechas imposibles («0101», «2057») se quitan. ISBN: se valida el dígito de control, pasa a 13 dígitos y uno inválido se quita.

**Libros existentes:** respaldo en `/tmp/metadatos-respaldo-3/`. 258 cambios nuevos en 223 libros, agregados al final de `9C3886B7-….jsonl` con `Book.changes(from:clock:)` y `ChangeLog.append` (reloj mayor que todo; las 1,249 líneas anteriores quedaron idénticas). Sinopsis y géneros nuevos salen de OpenLibrary, solo con coincidencia por ISBN o por título y autor exactos; la sinopsis solo si su idioma es el del libro (Google Books respondió «demasiadas consultas» y no se usó). No se tocaron F53474B1, 79B98C7B, 88CFA775, 61DE5A0C ni 6FE78391, ni se fusionó nada.

| Tipo | Antes | Después (releído) | Libros corregidos |
|---|---:|---:|---:|
| Título en MAYÚSCULAS o minúsculas | 4 | 0 | 4 («Los Borgia», «Derecho de réplica», «En 90 minutos: pack científicos 1 (…)», C619F1BA) |
| Título con parte repetida | 4 | 0 | 4 |
| Título con traductor, «(Spanish Edition)», «-Spanish», «español» o «4th Ed» | 7 | 0 | 7 |
| Título con «.», «;» o «...» sobrante al final | 4 | 0 | 4 |
| Autor con rol, grado o año pegado | 15 | 0 | 15 |
| Autor en MAYÚSCULAS o minúsculas | 6 | 0 | 6 |
| Autor partido en iniciales | 2 | 0 | 2 (M. R. James; C. G. Jung, R. F. C. Hull, Gerhard Adler) |
| Idioma vacío, «und» o equivocado («fr» en un libro en inglés) | 62 | 46 | 16 |
| Fecha imposible (0101, 2057) | 2 | 0 | 2 (quedan sin fecha) |
| ISBN con guiones, de 10 dígitos o inválido | 21 | 0 | 20 a 13 dígitos, 1 quitado (5B4AF32D, «1125246») |
| Sin sinopsis | 131 | 116 | 15 (todas en inglés: OpenLibrary casi no tiene sinopsis en español) |
| Sin géneros | 384 | 222 | 162 |

Conteos sobre los mismos 1,004 libros vivos, solo con este cambio. Mientras se hacía, otro aparato (`A7E1D0C2-….jsonl`, 56 líneas) juntó y mandó a la papelera 25 libros repetidos; con eso hoy hay 979 libros vivos.

**Lo que queda y por qué:**

- Títulos que son un código: 0B1D06C2 «B07QT9QR41 (NF)» (Gene Kim) y D6B5AE04 «0465004836 text.qxd…». No hay dato seguro del título real; la regla nueva los manda a «Sin título» solo al importar, aquí se dejó la pista.
- Títulos largos con subtítulo (18): la app no tiene campo de subtítulo, así que no se separan.
- Autores «Unknown» (7 vivos, más los 3 dudosos): 2007B93A, 45A796B7, 58CF7223, CC0900A4, 2128822A, B7435318, 64707D59 (Persépolis; se arregló su título e idioma, no el autor). Sin dato seguro en el registro.
- Autores que no son autores: FE22A111 «Fausto (tr. H. Cortes)…» (es el título; el autor no viene), 32AEB9B9 («Treatment Plans», …), A6748613 «Zamzar» (el convertidor), C7E79564 «Shortcut Edition», 187A9A4D (autor con su cargo), B1E8B031 quedó «Soberanes», «Martinez» (solo apellidos). Piden revisión a mano.
- Idioma: 46 sin idioma porque no tienen sinopsis o el texto no da 90 % de seguridad; 4B5BF246 «Aristoteles» sigue «tur» (no hay texto para confirmarlo).
- Fechas vacías (71) y editoriales vacías (152): OpenLibrary no se usó para esto; sin dato seguro.
- Sin sinopsis (116) y sin géneros (222): no hubo coincidencia segura por ISBN o título y autor.
- Repetidos: no se fusionó nada desde aquí.

## Conteo por tipo de problema

Un libro puede tener varios problemas. Porcentaje sobre 1005 libros revisados.

| Código | Tipo de problema | Libros afectados | % |
|---|---|---:|---:|
| TIT-1 | Título con marca de descarga o de archivo | 3 | 0.3% |
| TIT-2 | Título con separadores de archivo («--», «_») | 3 | 0.3% |
| TIT-3 | Título en MAYÚSCULAS | 4 | 0.4% |
| TIT-4 | Título que es un código (ASIN) | 2 | 0.2% |
| TIT-5 | Título con corchetes de traductor o volúmenes | 2 | 0.2% |
| TIT-6 | Título con parte repetida | 5 | 0.5% |
| TIT-7 | Título muy largo (más de 120 caracteres) | 23 | 2.3% |
| AUT-1 | Autor «Unknown» | 10 | 1.0% |
| AUT-2 | Campo autor con descripción o título | 2 | 0.2% |
| AUT-3 | Autor con formato invertido («Apellido| Nombre») o con «|» / «;» | 35 | 3.5% |
| AUT-4 | Autor en MAYÚSCULAS o minúsculas | 4 | 0.4% |
| AUT-5 | Rol o sufijo pegado al autor («auth», «Et Al», «(editor)», «PhD», «AA. VV.») | 18 | 1.8% |
| AUT-6 | Autores repetidos o mal ordenados | 2 | 0.2% |
| IDI-1 | Idioma vacío | 60 | 6.0% |
| IDI-2 | Idioma «und» | 2 | 0.2% |
| IDI-3 | Idioma que no coincide con el título | 4 | 0.4% |
| FEC-1 | Fecha imposible | 3 | 0.3% |
| FEC-2 | Fecha de publicación vacía | 69 | 6.9% |
| SER-1 | Número de serie sospechoso | 7 | 0.7% |
| SIN-1 | Sinopsis con HTML | 597 | 59.4% |
| SIN-2 | Sinopsis con basura de descarga o prefijo pegado | 3 | 0.3% |
| SIN-3 | Sin sinopsis | 131 | 13.0% |
| SIN-4 | «Sinopsis» que no es sinopsis | 3 | 0.3% |
| EDT-1 | Editorial vacía | 153 | 15.2% |
| ID-1 | Sin identificadores | 2 | 0.2% |
| ID-2 | ISBN con formato inválido | 3 | 0.3% |
| GEN-1 | Sin géneros | 355 | 35.3% |
| GEN-2 | Géneros en inglés o crudos de internet | 616 | 61.3% |
| GEN-3 | Basura en géneros (URL, códigos, metadatos) | 66 | 6.6% |
| GEN-4 | Más de 3 géneros | 279 | 27.8% |
| DUP | Libros repetidos (grupos) | 30 grupos | — |

Libros con al menos un problema: **987** de 1005 (98%).
Sin contar géneros ni sinopsis (problemas puntuales de título, autor, idioma, fecha, serie, ISBN y repetidos): **110** libros.

## Tablas por tipo

Columnas: ID (8 primeros caracteres del `entityID`), título, autor (como está en el registro), qué está mal, y qué debería decir (sugerencia; «no está en el registro» cuando no se puede deducir).

### TIT-1. Título con marca de descarga o de archivo (3)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 88CFA775 | The Book of Bill -- Alex Hirsch -- Illustrated 2024 -- Hyperion Avenue -- 1368092209 -- 1485256db2644795f5e35… | Unknown | Marca de descarga o archivo en el título | The Book of Bill (quitar «-- Alex Hirsch -- Illustrated 2024 -- ... Annas Archive 1»; año, editorial, ISBN y hash no van en el título) |
| F53474B1 | The Immersive Worlds Handbook Designing Theme Parks and -- Scott A Lukas -- First edition Waltham Massachuset… | Unknown | Marca de descarga o archivo en el título | Quitar «-- Scott A Lukas -- First edition ... -- ...»; el título probablemente es «The Immersive Worlds Handbook: Designing Theme Parks and Resorts» pero «Resorts» no aparece en el registro: confirmar |
| 79B98C7B | The Pyramid Principle Barbara Minto Z-Library | Unknown | Marca de descarga o archivo en el título | The Pyramid Principle (quitar «Barbara Minto Z-Library»; autor ya viene en el campo autor) |

### TIT-2. Título con separadores de archivo («--», «_») (3)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 64707D59 | Persepolis-Vol-1-4-Spanish | Unknown | Separadores de archivo («--», «_») o nombre de archivo | Persépolis (Vol. 1-4) (quitar «-Spanish» y «-Vol-1-4»; el autor real Marjane Satrapi no está en el registro) |
| 0376B0E8 | Why Greatness Cannot Be Planned_The Myth of the Objective | Kenneth O. O. Stanley, Joel Lehman | Separadores de archivo («--», «_») o nombre de archivo | Why Greatness Cannot Be Planned: The Myth of the Objective (cambiar «_» por «:») |
| F026C403 | Why Men Earn More: The Startling Truth Behind the Pay Gap -- and What Women Can Do About It | Dr Warren Farrell | Separadores de archivo («--», «_») o nombre de archivo | Why Men Earn More: The Startling Truth Behind the Pay Gap and What Women Can Do About It (el «--» es formato; se lee mejor con «:» y «y») |

### TIT-3. Título en MAYÚSCULAS (4)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 0B1D06C2 | B07QT9QR41 (NF) | Gene Kim | Todo en MAYÚSCULAS | Un código de Amazon (ASIN) no es título; el archivo es de Gene Kim (revisar el libro real) |
| 1C3953DF | DERECHO DE REPLICA | Carlos Ahumada | Todo en MAYÚSCULAS | Derecho de réplica (mayúscula inicial; las mayúsculas sostenidas no se leen bien) |
| 9BA7271F | EN 90 MINUTOS - PACK CIENTIFICOS 1. CURIE, EINSTEIN, BOHR HAWKING, NEWTON Y GALILEO | Paul Strathern | Todo en MAYÚSCULAS | En 90 minutos: pack científicos 1 (Curie, Einstein, Bohr, Hawking, Newton y Galileo) (formato: solo mayúscula inicial; faltan comas entre nombres) |
| C22037E5 | LOS BORGIA | Mario Puzo | Todo en MAYÚSCULAS | Los Borgia (mayúsculas sostenidas) |

### TIT-4. Título que es un código (ASIN) (2)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| D6B5AE04 | 0465004836 text.qxd:0465004836 Codevilla | Trish Wilkinson | Título con ISBN o nombre de archivo en lugar de título | El título real no está en el registro (la palabra «Codevilla» parece pista del nombre de la obra; confirmar con el archivo) |
| 0B1D06C2 | B07QT9QR41 (NF) | Gene Kim | Código de tienda (ASIN) en lugar de título | Un código de Amazon (ASIN) no es título; el archivo es de Gene Kim (revisar el libro real) |

### TIT-5. Título con corchetes de traductor o volúmenes (2)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 72824B99 | El corazón de las tinieblas [T. Sergio Pitol] | Joseph Conrad | Corchetes con traductor o volúmenes en el título | El corazón de las tinieblas (el traductor va en el campo de autor o en nota, no en corchetes del título) |
| D67C29DE | Libros de sangre [Volúmenes I, II y III] | Clive Barker | Corchetes con traductor o volúmenes en el título | Libros de sangre (Volúmenes I, II y III) (corchetes por paréntesis; es solo formato) |

### TIT-6. Título con parte repetida (5)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 28E39711 | EMPOWERED: Ordinary People, Extraordinary Products: Ordinary People, Extraordinary Products | Marty Cagan | Parte del título repetida: «Ordinary People, Extraordinary Products» | Dejar una sola vez |
| A0CDA108 | Lean Software Development: An Agile Toolkit: An Agile Toolkit | Mary Poppendieck, Tom Poppendieck | Parte del título repetida: «An Agile Toolkit» | Dejar una sola vez |
| 643666BF | Nonviolent Communication: A Language of Life: Life-Changing Tools for Healthy Relationships (Nonviolent Commu… | Marshall B. Rosenberg | Parte del título repetida: «Nonviolent Communication» | Dejar una sola vez |
| FACDA564 | Value Stream Mapping: How to Visualize Work and Align Leadership for Organizational Transformation: How to Vi… | Karen Martin, Mike Osterling | Parte del título repetida: «How to Visualize Work and Align Leadership for Organizational Transfor» | Dejar una sola vez |
| 187A9A4D | When Languages Die : The Extinction of the World's Languages and the Erosion of Human Knowledge: The Extincti… | K. David Harrison Assistant Professor Of Linguistics Swarthmore College | Parte del título repetida: «The Extinction of the World's Languages and the Erosion of Human Knowl» | Dejar una sola vez |

### TIT-7. Título muy largo (más de 120 caracteres) (23)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 276BE118 | All Marketers Are Liars : The Underground Classic That Explains How Marketing Really Works--And Why Authentic… | Seth Godin | Título muy largo (141 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| 49504498 | Brevísima Relación de la Destrucción de Las Indias: Colegida Por el Obispo Don Fray Bartolomé de Las Casas o … | Fray Bartolomé de las Casas | Título muy largo (155 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| CF518F2C | Exponential Organizations: Why New Organizations Are Ten Times Better, Faster, and Cheaper Than Yours (And Wh… | Salim Ismail | Título muy largo (127 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| D9DC0B41 | Feel the Fear... And Do It Anyway: Dynamic Techniques for Turning Fear, Indecision, and Anger Into Power, Act… | Susan Jeffers | Título muy largo (122 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| D7C6D342 | HBR's 10 Must Reads 2018: The Definitive Management Ideas of the Year From Harvard Business Review (With Bonu… | Harvard Business Review, Michael E. Porter, Robert S. Kaplan, Daniel Kahneman, Roger L. M… | Título muy largo (173 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| 26B617F1 | HBR's 10 Must Reads 2019: The Definitive Management Ideas of the Year From Harvard Business Review (With Bonu… | Harvard Business Review, Joan C. Williams, Thomas H. Davenport, Michael E. Porter, Marco … | Título muy largo (193 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| 46CE42DA | HBR's 10 Must Reads on Emotional Intelligence (with featured article "What Makes a Leader?" by Daniel Goleman… | Harvard Business Review | Título muy largo (131 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| AD726DDC | How Big Things Get Done: The Surprising Factors That Determine the Fate of Every Project, from Home Renovatio… | Bent Flyvbjerg, Dan Gardner | Título muy largo (158 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| 19141C77 | How to Change Your Mind: What the New Science of Psychedelics Teaches Us About Consciousness, Dying, Addictio… | Michael Pollan | Título muy largo (141 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| 643666BF | Nonviolent Communication: A Language of Life: Life-Changing Tools for Healthy Relationships (Nonviolent Commu… | Marshall B. Rosenberg | Título muy largo (125 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| C7E79564 | SUMMARY - Factfulness: Ten Reasons We’re Wrong About The World And Why Things Are Better Than You Think By Ha… | Shortcut Edition | Título muy largo (157 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| 942448F1 | Tao of Charlie Munger: A Compilation of Quotes From Berkshire Hathaway's Vice Chairman on Life, Business, and… | David Clark | Título muy largo (162 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| 88CFA775 | The Book of Bill -- Alex Hirsch -- Illustrated 2024 -- Hyperion Avenue -- 1368092209 -- 1485256db2644795f5e35… | Unknown | Título muy largo (139 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| E6825C54 | The Book of Lists: Horror: An All-New Collection Featuring Stephen King, Eli Roth, Ray Bradbury, and More, Wi… | Amy Wallace, Del Howison, Scott Bradley | Título muy largo (143 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| F53474B1 | The Immersive Worlds Handbook Designing Theme Parks and -- Scott A Lukas -- First edition Waltham Massachuset… | Unknown | Título muy largo (208 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| 53A1D13C | The Invincible Company: How to Constantly Reinvent Your Organization With Inspiration From the World's Best B… | Alexander Osterwalder, Yves Pigneur, Alan Smith, Frederic Etiemble | Título muy largo (123 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| 16CE0083 | The Meritocracy Trap: How America's Foundational Myth Feeds Inequality, Dismantles the Middle Class, and Devo… | Daniel Markovits | Título muy largo (122 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| 34587FD9 | The New Gold Standard: 5 Leadership Principles for Creating a Legendary Customer Experience Courtesy of the R… | Joseph A. Michelli | Título muy largo (134 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| 1C9ADEBD | The New Gold Standard: 5 Leadership Principles for Creating a Legendary Customer Experience Courtesy of the R… | Joseph Michelli | Título muy largo (134 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| 75BDF57E | The new toughness training for sports : mental, emotional, and physical conditioning from one of the world's … | Loehr\| James E | Título muy largo (137 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| 3CE58E0E | The Rise and Fall of American Growth: The U.S. Standard of Living since the Civil War (The Princeton Economic… | Robert J. Gordon | Título muy largo (139 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| FACDA564 | Value Stream Mapping: How to Visualize Work and Align Leadership for Organizational Transformation: How to Vi… | Karen Martin, Mike Osterling | Título muy largo (176 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |
| 187A9A4D | When Languages Die : The Extinction of the World's Languages and the Erosion of Human Knowledge: The Extincti… | K. David Harrison Assistant Professor Of Linguistics Swarthmore College | Título muy largo (171 caracteres; suele ser título + subtítulo completo) | Acortar solo el subtítulo si la app lo corta mal |

### AUT-1. Autor «Unknown» (10)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 2007B93A | Gateway to the great books | Unknown | Autor «Unknown» | Gateway to the Great Books (autor real no está en el registro) |
| CC0900A4 | Goecia La Clave Menor Del Rey Salomon | Unknown | Autor «Unknown» | Autor no está en el registro (título: Goecia, La clave menor del Rey Salomón) |
| 45A796B7 | Great books of the Western world | Unknown | Autor «Unknown» | Great Books of the Western World (Encyclopaedia Britannica): el autor real no está en el registro; «Unknown» no es autor |
| 2128822A | Mexico Tenochtitlan | Unknown | Autor «Unknown» | Mexico Tenochtitlan (autor no está en el registro) |
| 64707D59 | Persepolis-Vol-1-4-Spanish | Unknown | Autor «Unknown» | Autor no está en el registro |
| B7435318 | Roald Dahls Book of Ghost Stories | Unknown | Autor «Unknown» | Roald Dahl's Book of Ghost Stories (escribir «Roald Dahl»: el campo dice Unknown) |
| 88CFA775 | The Book of Bill -- Alex Hirsch -- Illustrated 2024 -- Hyperion Avenue -- 1368092209 -- 1485256db2644795f5e35… | Unknown | Autor «Unknown» | Autor no está en el registro |
| F53474B1 | The Immersive Worlds Handbook Designing Theme Parks and -- Scott A Lukas -- First edition Waltham Massachuset… | Unknown | Autor «Unknown» | Autor no está en el registro |
| 58CF7223 | The Orchidaceae of Mexico & Guatemala | Unknown | Autor «Unknown» | The Orchidaceae of Mexico & Guatemala (autor no está en el registro) |
| 79B98C7B | The Pyramid Principle Barbara Minto Z-Library | Unknown | Autor «Unknown» | Autor no está en el registro |

### AUT-2. Campo autor con descripción o título (2)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| E8DBFE47 | Daryl Kulak Hong Li auth | The Journey to Enterprise Agility Systems Thinking Organizational Legacy-Springer Interna… | El campo autor trae un título o descripción | Daryl Kulak; Hong Li (el campo tiene el título, «auth» y la editorial; las dos palabras de autor sí aparecen) |
| C7E79564 | SUMMARY - Factfulness: Ten Reasons We’re Wrong About The World And Why Things Are Better Than You Think By Ha… | Shortcut Edition | El campo autor trae un título o descripción | Quitar la descripción |

### AUT-3. Autor con formato invertido («Apellido| Nombre») o con «|» / «;» (35)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 2A26A9EE | "Oh Whistle, and I'll Come to you, my Lad" | James\| M. R. | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | M. R. James |
| 120CADBD | (Vol. 97 No. 3) Harvard Business Review | Harvard Business Review (May-June 2019)-Ha | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Harvard Business Review (quitar el número de volumen y el mes del campo autor) |
| CD4C6B88 | (Vol. 97 No. 5) Harvard Business Review | Harvard Business Review (September-October | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Harvard Business Review (quitar el número de volumen y el mes del campo autor) |
| C619F1BA | a general introduction to the great books and to a liberal education | mortimer j. adler\| peter wolf\| robert m. hutchins | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Mortimer J. Adler; Peter Wolf; Robert M. Hutchins (campo con «\|» y minúsculas) |
| D5000794 | A Story of Us | Lesley Newson;Peter Richerson; | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Lesley Newson; Peter Richerson (quitar el «;» final) |
| 3E0CCC58 | Basic Economics 4th Ed | Sowell\| Thomas | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Thomas Sowell |
| 5F5054BD | Collected Works of C.G. Jung, Volume 7: Two Essays in Analytical Psychology | Jung\| C. G.\| Hull\| R. F.C.\| Adler\| Gerhard | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | C. G. Jung; R. F.C. Hull; Gerhard Adler |
| 9BCE719B | Cynical Theories | Helen Pluckrose;James A. Lindsay; | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Helen Pluckrose; James A. Lindsay (quitar «;» final) |
| E8DBFE47 | Daryl Kulak Hong Li auth | The Journey to Enterprise Agility Systems Thinking Organizational Legacy-Springer Interna… | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Daryl Kulak; Hong Li (el campo tiene el título, «auth» y la editorial; las dos palabras de autor sí aparecen) |
| B119C4CA | En busca del dragón | Dixon\| Andy | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Andy Dixon (campo «Dixon\| Andy») |
| FE22A111 | Fausto | Fausto (tr. H. Cortes) [12894] (r1.4) [epu | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Autor no está en el registro (el campo trae notas de archivo «(tr. H. Cortes) [12894] (r1.4) [epub») |
| D159B651 | George Orwell | The Collected Essays\| Journalism | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Dato no es autor: «The Collected Essays\| Journalism» (título de otra obra; el autor es George Orwell según el título) |
| 04E1A4CA | Great books of the Western World. Encyclopaedia Britannica, inc., in collaboration with the University of Chi… | Hutchins\| Robert Maynard\| 1899-1977\| ed | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Robert Maynard Hutchins (campo autor: «Hutchins\| Robert Maynard\| 1899-1977\| ed») |
| 1F1D030C | HBR Guide to Office Politics | Dillon\| Karen | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Karen Dillon |
| 5E80FBAA | How to Lead in Product Management: Practices to Align Stakeholders, Guide Development Teams, and Create Value… | Pichler\| Roman | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Roman Pichler (campo «Pichler\| Roman») |
| 001CAC76 | In Search of Excellence: Lessons From America's Best-Run Companies | Thomas J. Peters, Robert H. Waterman\| Jr. | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Thomas J. Peters; Robert H. Waterman Jr. (campo «Waterman\| Jr.») |
| 370E8732 | Influence | Cialdini\| Robert B. | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Robert B. Cialdini |
| DF5D32C6 | Influence: The Psychology of Persuasion | Robert B. Cialdini\| Phd | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Robert B. Cialdini (quitar «\| Phd») |
| FB79B7C5 | Killing the Dead: Vampire Epidemics from Mesopotamia to the New World | John Blair; | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | John Blair (quitar «;») |
| B1E8B031 | Masoneria y sociedades secretas en Mexico | Soberanes; Martinez (coords.) | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Soberanes; Martínez (coords.) (formato con «;») |
| A54E7ECC | Ni venganza ni perdón (Spanish Edition) | Fernández Menéndez\| Jorge, Scherer Ibarra\| Julio | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Jorge Fernández Menéndez; Julio Scherer Ibarra |
| 6B0FF12A | Nueva historia mínima de México ilustrada | Pablo Escalante Gonzalbo\| Bernardo García Martínez\| Luis Jáuregui\| Josefina Zoraida Vá… | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Autores separados por «\|» en un solo texto: separar en autores individuales |
| BC2AD8E5 | Permission Marketing™ | Godin\| Seth | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Seth Godin |
| 727CC026 | Show Your Work!: 10 Ways to Share Your Creativity and Get Discovered | Kleon\| Austin | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Austin Kleon |
| ADA0F1BC | Soldados del Rey. El ejercito borbónico en América colonial en vísperas de la Independencia | Marchena Fernández\| Juan | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Juan Marchena Fernández (campo «Marchena Fernández\| Juan») |
| 8FF9C7C8 | The Big Leap | Gay Hendricks\| PhD | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Gay Hendricks (quitar «\| PhD») |
| 4E86D9E3 | The Book of Elon: A Guide to Purpose and Success | Jorgenson\| Eric | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Eric Jorgenson (campo «Jorgenson\| Eric») |
| 2B99A363 | The Great Conversation: The Substance of a Liberal Education | Robert Maynard 1899- Hutchins | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Robert Maynard Hutchins (campo autor: «Robert Maynard 1899- Hutchins») |
| 75BDF57E | The new toughness training for sports : mental, emotional, and physical conditioning from one of the world's … | Loehr\| James E | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | James E. Loehr (campo «Loehr\| James E») |
| 04257B09 | The Reflective Practitioner: How Professionals Think in Action | Schon\| Donald A. | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Donald A. Schön (campo «Schon\| Donald A.») |
| 697687AC | The Scaling Era: An Oral History of AI, 2019–2025 | Dwarkesh Patel\| Gavin Leech | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Gavin Leech Dwarkesh Patel (revisar: orden del nombre) |
| 081BAC90 | The Seasons of a man's life | Levinson\| Daniel J | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Daniel J. Levinson (campo «Levinson\| Daniel J») |
| 05754713 | The Tactical Guide to Women: How Men Can Manage Risk in Dating and Marriage | Smith\| Shawn T. | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Shawn T. Smith |
| C2376BCF | Understanding the Lean Enterprise: Strategies, Methodologies, and Principles for a More Responsive Organizati… | Andrea Chiarini\| Pauline Found\| Nicholas Rich | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Andrea Chiarini; Pauline Found; Nicholas Rich (quitar «\|») |
| 127255B1 | You Are the One You've Been Waiting For: Applying Internal Family Systems to Intimate Relationships | Richard Schwartz\| Ph.D. | Campo autor sucio: separadores «\|» o «;», fechas, editorial o título dentro | Richard Schwartz |

### AUT-4. Autor en MAYÚSCULAS o minúsculas (4)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| C619F1BA | a general introduction to the great books and to a liberal education | mortimer j. adler\| peter wolf\| robert m. hutchins | Autor en minúsculas | Mortimer J. Adler; Peter Wolf; Robert M. Hutchins (campo con «\|» y minúsculas) |
| 2F06CA02 | El último samurái (Spanish Edition) | HELEN DEWITT | Autor en MAYÚSCULAS | Helen Dewitt |
| 05899DA6 | Fifth Sun: A New History of the Aztecs | CAMILLA TOWNSEND | Autor en MAYÚSCULAS | Camilla Townsend |
| 4A53BD5C | Storytelling With Data: A Data Visualization Guide for Business Professionals | cole nussbaumer knaflic | Autor en minúsculas | Cole Nussbaumer Knaflic |

### AUT-5. Rol o sufijo pegado al autor («auth», «Et Al», «(editor)», «PhD», «AA. VV.») (18)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| C36BCA9E | Accelerate | Forsgren PhD | Rol o sufijo pegado al nombre («auth», «Et Al», «(editor)», «PhD», notas de archivo) |  |
| 570566B8 | Accelerate: The Science of Lean Software and DevOps: Building and Scaling High Performing Technology Organiza… | Nicole Forsgren Phd, Jez Humble, Gene Kim | Rol o sufijo pegado al nombre («auth», «Et Al», «(editor)», «PhD», notas de archivo) |  |
| C341441F | Burn: New Research Blows the Lid Off How We Really Burn Calories, Lose Weight, and Stay Healthy | Herman Pontzer PhD | Rol o sufijo pegado al nombre («auth», «Et Al», «(editor)», «PhD», notas de archivo) |  |
| 7749143D | Cuentos de terror | AA. VV. | Abreviatura «AA. VV.» (varios autores) | «Varios autores» o el nombre del antologador |
| EE56009C | El horror según Lovecraft | AA. VV. | Abreviatura «AA. VV.» (varios autores) | «Varios autores» o el nombre del antologador |
| FE22A111 | Fausto | Fausto (tr. H. Cortes) [12894] (r1.4) [epu | Rol o sufijo pegado al nombre («auth», «Et Al», «(editor)», «PhD», notas de archivo) | Autor no está en el registro (el campo trae notas de archivo «(tr. H. Cortes) [12894] (r1.4) [epub») |
| 2BB5BB74 | Felices pesadillas | AA. VV. | Abreviatura «AA. VV.» (varios autores) | «Varios autores» o el nombre del antologador |
| 5B380264 | Historia de la Vida Cotidiana en Mexico. Tomo II | Antonio Rubial Garcia (coord.) | Rol o sufijo pegado al nombre («auth», «Et Al», «(editor)», «PhD», notas de archivo) | Antonio Rubial García (coord.) (quitar «(coord.)») |
| DF5D32C6 | Influence: The Psychology of Persuasion | Robert B. Cialdini\| Phd | Rol o sufijo pegado al nombre («auth», «Et Al», «(editor)», «PhD», notas de archivo) | Robert B. Cialdini (quitar «\| Phd») |
| A842B914 | La vida literaria de México y la literatura mexicana durante la guerra de la independencia | Luis G. Urbina, Antonio Castro Leal (ed. lit.) | Rol o sufijo pegado al nombre («auth», «Et Al», «(editor)», «PhD», notas de archivo) | Luis G. Urbina; Antonio Castro Leal (quitar «(ed. lit.)») |
| 95ED1D03 | Manage Your Day-To-Day: Build Your Routine, Find Your Focus, and Sharpen Your Creative Mind | Jocelyn K. Glei (editor), Fred Stella, Laural Merlington, Scott Belsky | Rol o sufijo pegado al nombre («auth», «Et Al», «(editor)», «PhD», notas de archivo) | Jocelyn K. Glei, Fred Stella, Laural Merlington, Scott Belsky (quitar «(editor)» del nombre) |
| B1E8B031 | Masoneria y sociedades secretas en Mexico | Soberanes; Martinez (coords.) | Rol o sufijo pegado al nombre («auth», «Et Al», «(editor)», «PhD», notas de archivo) | Soberanes; Martínez (coords.) (formato con «;») |
| D98C61EE | Obras maestras, la mejor ciencia ficción del siglo XX | AA. VV. | Abreviatura «AA. VV.» (varios autores) | «Varios autores» o el nombre del antologador |
| DC14E2FE | Relatos de ciencia ficción soviética | AA. VV. | Abreviatura «AA. VV.» (varios autores) | «Varios autores» o el nombre del antologador |
| A1DE3551 | Segundo gran libro del terror | AA. VV. | Abreviatura «AA. VV.» (varios autores) | «Varios autores» o el nombre del antologador |
| 8FF9C7C8 | The Big Leap | Gay Hendricks\| PhD | Rol o sufijo pegado al nombre («auth», «Et Al», «(editor)», «PhD», notas de archivo) | Gay Hendricks (quitar «\| PhD») |
| B4496E94 | The Fifth Discipline Fieldbook | Peter Senge, Et Al | Rol o sufijo pegado al nombre («auth», «Et Al», «(editor)», «PhD», notas de archivo) | Peter Senge (quitar «Et Al») |
| 127255B1 | You Are the One You've Been Waiting For: Applying Internal Family Systems to Intimate Relationships | Richard Schwartz\| Ph.D. | Rol o sufijo pegado al nombre («auth», «Et Al», «(editor)», «PhD», notas de archivo) |  |

### AUT-6. Autores repetidos o mal ordenados (2)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| DC9896AB | Practical Statistics for Data Scientists: 50+ Essential Concepts Using R and Python | Peter Bruce, Peter C. Bruce, Andrew Bruce, Peter Gedeck | Autor repetido en la lista («Peter Bruce», «Peter C. Bruce», «Andrew Bruce») | Peter C. Bruce; Andy Bruce; Peter Gedeck (revisar) |
| 63AADB28 | The Strategy-Focused Organization: How Balanced Scorecard Companies Thrive in the New Business Environment | Robert S. Kaplan, Norton P. David Kaplan S. Robert, Robert Steven Kaplan, David P. Norton | Nombres duplicados y mal ordenados («Norton P. David Kaplan S. Robert») | Robert S. Kaplan; David P. Norton |

### IDI-1. Idioma vacío (60)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 120CADBD | (Vol. 97 No. 3) Harvard Business Review | Harvard Business Review (May-June 2019)-Ha | Idioma vacío | No se puede deducir |
| CD4C6B88 | (Vol. 97 No. 5) Harvard Business Review | Harvard Business Review (September-October | Idioma vacío | No se puede deducir |
| D6B5AE04 | 0465004836 text.qxd:0465004836 Codevilla | Trish Wilkinson | Idioma vacío | No se puede deducir |
| EA2EA884 | Baile y Cochino... | José Tomás de Cuéllar | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| FE4DDBAA | Cambio democrático de estructuras | Efrain Gonzalez Morfin | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| 9C3CB21B | Class A Guide Through the American Status | Paul Fussell | Idioma vacío | Probablemente «en» (según el título; confirmar) |
| D2DDA359 | Como Fumar Marihuana Y Tener Un Buen Viaje | Howard Becker | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| E9AC9E6F | Curso de Filosofia Oculta | Eliphas Levi | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| E8DBFE47 | Daryl Kulak Hong Li auth | The Journey to Enterprise Agility Systems Thinking Organizational Legacy-Springer Interna… | Idioma vacío | No se puede deducir |
| C4BE2A0D | Del Paganismo Al Cristianismo. La Época De Constantino El Grande | Burckhardt Jacob | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| C3387468 | Documentos para la historia de Méjico. Tomo II. | Antonio de Robles | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| 79D160F9 | Drive: The Surprising Truth About What Motivates Us | Daniel H. Pink | Idioma vacío | Probablemente «en» (según el título; confirmar) |
| C19F36DC | El cielo y sus maravillas y el infierno de cosas vistas y oídas | Emanuel Swedenborg | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| 1D0AA071 | Ensayos y articulos escogidos | Justo Sierra | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| 9DDB9286 | Escritos sobre moralidad y eticidad | Jurgen Habermas | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| F733EE5D | Familias empresariales en México: sucesión generacional y continuidad en el siglo XX | Araceli Almaraz y Luis Alfonso Ramírez | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| D159B651 | George Orwell | The Collected Essays\| Journalism | Idioma vacío | No se puede deducir |
| CC0900A4 | Goecia La Clave Menor Del Rey Salomon | Unknown | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| 04E1A4CA | Great books of the Western World. Encyclopaedia Britannica, inc., in collaboration with the University of Chi… | Hutchins\| Robert Maynard\| 1899-1977\| ed | Idioma vacío | Probablemente «en» (según el título; confirmar) |
| FC061344 | HBR's 10 Must Reads Ultimate Bpoxed Set (14 Books) | Harvard Business Review | Idioma vacío | No se puede deducir |
| 6E3321E2 | Historia de la Magia | Eliphas Levi | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| 750F2D1A | Historia de la vida cotidiana en Mexico s | Aurelio de los Reyes | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| 5B380264 | Historia de la Vida Cotidiana en Mexico. Tomo II | Antonio Rubial Garcia (coord.) | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| 667E9862 | Historia de la vida cotidiana en México: Tomo I | Pablo Escalante Gonzalbo | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| D0BEAF95 | How to Make a New Spain | Enrique Rodríguez-Alegría | Idioma vacío | Probablemente «en» (según el título; confirmar) |
| 7C4E1B76 | Ideas Fuerza Mistica de Accion Nacional | Manuel Gomez Morin | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| 42D989BB | Intercom on Product Management | Des Traynor | Idioma vacío | Probablemente «en» (según el título; confirmar) |
| D7763DE1 | Juventudes fragmentadas socializacion, cl | Gonzalo Andres Saravi | Idioma vacío | No se puede deducir |
| E86E5B06 | La Ruina de La Casona: Novela de La Revolucion Mexicana | Estaeban Maqueo Castellanos | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| A842B914 | La vida literaria de México y la literatura mexicana durante la guerra de la independencia | Luis G. Urbina, Antonio Castro Leal (ed. lit.) | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| E6D84997 | Las Escuelas Lancasterianas en la Ciudad de Mexico | Dorthy T. Estrada | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| 80C10C2D | Las Fuentes de la Civilizacion | Ellsworth Huntington | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| 19638398 | Las fuerzas armadas mexicanas su funcion | Alicia Hernandez Chavez | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| 3CFA75CC | Las fuerzas armadas mexicanas. Su función en el montaje de la República | Alicia Hernandez Chavez | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| B1E8B031 | Masoneria y sociedades secretas en Mexico | Soberanes; Martinez (coords.) | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| 2128822A | Mexico Tenochtitlan | Unknown | Idioma vacío | No se puede deducir |
| A7E7580B | Nuevo Plan Contable General Empresarial | Revista Actualidad Empresarial | Idioma vacío | No se puede deducir |
| 64707D59 | Persepolis-Vol-1-4-Spanish | Unknown | Idioma vacío | No se puede deducir |
| 93465816 | Poor Charlie's Almanack The Wit and Wisdo | Zamzar | Idioma vacío | Probablemente «en» (según el título; confirmar) |
| A6748613 | Poor Charlies Almanack The Wit and Wisdom of Charles T Munger | Zamzar | Idioma vacío | Probablemente «en» (según el título; confirmar) |
| 9EA85C35 | Raise a Genius! | Laszlo Polgar | Idioma vacío | Probablemente «en» (según el título; confirmar) |
| DBD9527F | Reglas del desorden Habitar la metropoli | Emilio Duhau | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| B7435318 | Roald Dahls Book of Ghost Stories | Unknown | Idioma vacío | Probablemente «en» (según el título; confirmar) |
| 40F27170 | Seventy-Two Letters | Ted Chiang | Idioma vacío | No se puede deducir |
| CFFED3BC | Slide ology The Art and Science of Creati | Nancy Duarte | Idioma vacío | Probablemente «en» (según el título; confirmar) |
| ADA0F1BC | Soldados del Rey. El ejercito borbónico en América colonial en vísperas de la Independencia | Marchena Fernández\| Juan | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| 88CFA775 | The Book of Bill -- Alex Hirsch -- Illustrated 2024 -- Hyperion Avenue -- 1368092209 -- 1485256db2644795f5e35… | Unknown | Idioma vacío | Probablemente «en» (según el título; confirmar) |
| FE34EDF3 | The Digital Transformation Playbook: Rethink Your Business for the Digital Age | David Rogers | Idioma vacío | Probablemente «en» (según el título; confirmar) |
| F53474B1 | The Immersive Worlds Handbook Designing Theme Parks and -- Scott A Lukas -- First edition Waltham Massachuset… | Unknown | Idioma vacío | Probablemente «en» (según el título; confirmar) |
| 58CF7223 | The Orchidaceae of Mexico & Guatemala | Unknown | Idioma vacío | Probablemente «en» (según el título; confirmar) |
| E5F1AA55 | The Product Book How to Become a Great Pr | Carlos Gonzalez de Villaumbrosia | Idioma vacío | Probablemente «en» (según el título; confirmar) |
| 0E3C599F | The Product Book: How to Become a Great Product Manager | Carlos Gonzalez de Villaumbrosia | Idioma vacío | Probablemente «en» (según el título; confirmar) |
| 79B98C7B | The Pyramid Principle Barbara Minto Z-Library | Unknown | Idioma vacío | Probablemente «en» (según el título; confirmar) |
| 081BAC90 | The Seasons of a man's life | Levinson\| Daniel J | Idioma vacío | Probablemente «en» (según el título; confirmar) |
| 5692E7D7 | The True Grimoire Encyclopaedia Goetica, V | Jake Stratton-Kent | Idioma vacío | Probablemente «en» (según el título; confirmar) |
| 32AEB9B9 | Treatment Plans and Interventions for Evidence-Based Psychotherapy Robert L Leahy Stephen J F Holland Lata K … | Treatment Plans, Interventions for Depression, Anxiety Disorders-Gui | Idioma vacío | Probablemente «en» (según el título; confirmar) |
| C2376BCF | Understanding the Lean Enterprise: Strategies, Methodologies, and Principles for a More Responsive Organizati… | Andrea Chiarini\| Pauline Found\| Nicholas Rich | Idioma vacío | Probablemente «en» (según el título; confirmar) |
| E86B47FB | Valis | Philip K. Dick | Idioma vacío | No se puede deducir |
| DA16C259 | Verdad y justificacion ensayos filosofico | Jurgen Habermas | Idioma vacío | Probablemente «es» (según el título; confirmar) |
| ABC8A0DF | Vida cotidiana en la Edad Media | Julio Valdeon Baruque | Idioma vacío | Probablemente «es» (según el título; confirmar) |

### IDI-2. Idioma «und» (2)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 3019CEA4 | Hyperion 05 - Huérfanos de la Hélice | Dan Simmons | Idioma «und» (indeterminado) | Probablemente «es» (según el título; confirmar) |
| 3627EC84 | Una breve estancia en el infierno | Steven L. Peck | Idioma «und» (indeterminado) | Probablemente «es» (según el título; confirmar) |

### IDI-3. Idioma que no coincide con el título (4)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 4B5BF246 | Aristoteles | W. David Ross | Idioma «tur» (turco) en un libro de W. David Ross en español | Probablemente «es» o «en»: revisar |
| 23E9394D | Clave Mayor Del Rey Salomon, La | Liddell S. MacGregor Mathers | Idioma «en» no coincide con el título | Revisar: el título sugiere «es» |
| 9A3B23C9 | Made in America | Sam Walton | Idioma «es» no coincide con el título | Revisar: el título sugiere «en» |
| C7E79564 | SUMMARY - Factfulness: Ten Reasons We’re Wrong About The World And Why Things Are Better Than You Think By Ha… | Shortcut Edition | Idioma «fr» no coincide con el título | Revisar: el título sugiere «en» |

### FEC-1. Fecha imposible (3)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| C957362E | El Gatopardo | Giuseppe Tomasi di Lampedusa | Fecha imposible «2057-12-17» | Año futuro/inválido. La obra es de 1958 según conocimiento general; el registro no lo trae: confirmar (dato de registro: 2057-12-17) |
| C1A18BAF | La Biblioteca De Babel | Jorge Luis Borges | Fecha imposible «0101» | Año inválido. La obra es de 1941 según conocimiento general; el registro no lo trae: confirmar con la edición (dato de registro: 0101) |
| 91B96A8F | Libro de las maravillas del mundo | Jehan de Mandeville | Fecha imposible «1370» | Revisar |

### FEC-2. Fecha de publicación vacía (69)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 120CADBD | (Vol. 97 No. 3) Harvard Business Review | Harvard Business Review (May-June 2019)-Ha | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| CD4C6B88 | (Vol. 97 No. 5) Harvard Business Review | Harvard Business Review (September-October | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 08400114 | A Good Man Is Hard to Find and Other Stories | Flannery O'Connor | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| C36BCA9E | Accelerate | Forsgren PhD | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 0B1D06C2 | B07QT9QR41 (NF) | Gene Kim | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| EA2EA884 | Baile y Cochino... | José Tomás de Cuéllar | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 9E95A565 | Blood Gun Money | Ioan Grillo | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 457B59F5 | Carlos Slim | Diego Osorno | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 9C3CB21B | Class A Guide Through the American Status | Paul Fussell | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| C4BE2A0D | Del Paganismo Al Cristianismo. La Época De Constantino El Grande | Burckhardt Jacob | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| C0CE1191 | El cantar de los Nibelungos | Anónimo | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| C19F36DC | El cielo y sus maravillas y el infierno de cosas vistas y oídas | Emanuel Swedenborg | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| E25BE326 | Enciclopedia de las cosas que nunca existieron / Encyclopedia of Things that never Existed | Michael Page, Robert R. Ingpen, Juan Manuel Ibeas | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 3B6FD171 | Filth Eaters | Ito Romo | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| CD114852 | Financial Literacy for Managers | Richard Lambert | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 37E9A716 | For a Left Populism | Chantal Mouffe | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| CC0900A4 | Goecia La Clave Menor Del Rey Salomon | Unknown | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| F5A12C94 | Good to Great | Jim Collins | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 04E1A4CA | Great books of the Western World. Encyclopaedia Britannica, inc., in collaboration with the University of Chi… | Hutchins\| Robert Maynard\| 1899-1977\| ed | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 10A26A99 | Grit | Angela Duckworth | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 3475CE92 | Harvard Business Review on Measuring Corporate Performance, 1998 | Robert G. Eccles | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 6E3321E2 | Historia de la Magia | Eliphas Levi | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| F99E6139 | How to Fail at Almost Everything and Still Win Big: Kind of the Story of My Life | Scott Adams | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 7C4E1B76 | Ideas Fuerza Mistica de Accion Nacional | Manuel Gomez Morin | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| F8DD156E | Investing 101 | Michele Cagan | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 19FBCD6A | La noche de Tlatelolco | Elena Poniatowska | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| E86E5B06 | La Ruina de La Casona: Novela de La Revolucion Mexicana | Estaeban Maqueo Castellanos | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 2F98BBAB | Las Confesiones | San Agustín | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 80C10C2D | Las Fuentes de la Civilizacion | Ellsworth Huntington | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 3CE500D2 | Leadership Strategy and Tactics | Jocko Willink | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 4D3ABC3B | Leonardo da Vinci | Walter Isaacson | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| C22037E5 | LOS BORGIA | Mario Puzo | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 32687837 | Making Work Visible | Dominica DeGrandis | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| B1E8B031 | Masoneria y sociedades secretas en Mexico | Soberanes; Martinez (coords.) | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 94A8425C | Models | Mark Manson | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 93465816 | Poor Charlie's Almanack The Wit and Wisdo | Zamzar | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| A6748613 | Poor Charlies Almanack The Wit and Wisdom of Charles T Munger | Zamzar | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 72041AC8 | Quest for Community | Robert Nisbet | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| CA62EC80 | Quick Start Guide | John Schember | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| EB32F978 | Radical Candor | Kim Scott | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 9EA85C35 | Raise a Genius! | Laszlo Polgar | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| C128419C | Red Road from Stalingrad | Mansur Abdulin | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| B7435318 | Roald Dahls Book of Ghost Stories | Unknown | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| E6F6193E | Search Inside Yourself | Chade-Meng Tan | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| CFFED3BC | Slide ology The Art and Science of Creati | Nancy Duarte | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 12641654 | Solaris | Stanislaw Lem | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 4F426E8F | Strategy Safari | Henry Mintzberg | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 9E64E25E | Talent | Tyler Cowen | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 3E4E03EA | Ten Lessons for a Post-Pandemic World | Fareed Zakaria | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 88CFA775 | The Book of Bill -- Alex Hirsch -- Illustrated 2024 -- Hyperion Avenue -- 1368092209 -- 1485256db2644795f5e35… | Unknown | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| A9570281 | The Book: The Ultimate Guide to Rebuilding Civilization | Hungry Minds | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 7DAA58B8 | The Choice | Edith Eva Eger | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| D6119214 | The Culture Map | Erin Meyer | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 9B554D2E | The Jamaica Kollection of the Shante Dream Arkive | Marcia Douglas | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 782F0A57 | The Jesuit Guide to (Almost) Everything | James Martin | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 58CF7223 | The Orchidaceae of Mexico & Guatemala | Unknown | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| AC92E46A | The Organization Man | William H. Whyte | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| DF45F212 | The Origin of Consciousness in the Breakdown of the Bicameral Mind | Julian Jaynes | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 081BAC90 | The Seasons of a man's life | Levinson\| Daniel J | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 92F1B939 | The Time Traveller's Almanac | Ann VanderMeer | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 5692E7D7 | The True Grimoire Encyclopaedia Goetica, V | Jake Stratton-Kent | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 32AD6C30 | The WEIRDest People in the World | Joseph Henrich | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 1966394B | Traction | Gino Wickman | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 438F6379 | Troublemakers | Leslie Berlin | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| ABC8A0DF | Vida cotidiana en la Edad Media | Julio Valdeon Baruque | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| FA6B50DA | What Happened to You? | Oprah Winfrey | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 542D03BB | What the Heck Is EOS? | Gino Wickman | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| E3633DBD | Working Backwards | Colin Bryar | Fecha de publicación vacía | Completar desde el ISBN o editorial |
| 127255B1 | You Are the One You've Been Waiting For: Applying Internal Family Systems to Intimate Relationships | Richard Schwartz\| Ph.D. | Fecha de publicación vacía | Completar desde el ISBN o editorial |

### SER-1. Número de serie sospechoso (7)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 3F4E71D5 | Eifelheim | Michael F. Flynn | Número de serie 208 en «Nova» (parece número de páginas o de catálogo, no de tomo) | Revisar el número real del tomo |
| 9D7DA831 | Flores para Algernon | Daniel Keyes | Número de serie 263 en «Gran angular» (parece número de páginas o de catálogo, no de tomo) | Revisar el número real del tomo |
| 4B339212 | La montaña mágica | Thomas Mann | Número de serie 202 en «Colección Reno» (parece número de páginas o de catálogo, no de tomo) | Revisar el número real del tomo |
| FEEA977D | La redención del tiempo | Baoshu | Número de serie 297 en «Nova» (parece número de páginas o de catálogo, no de tomo) | Revisar el número real del tomo |
| 2835E650 | Proyecto Hail Mary | Andy Weir | Número de serie 327 en «Nova» (parece número de páginas o de catálogo, no de tomo) | Revisar el número real del tomo |
| 2C966AC4 | Relatos inquietantes para chicos valientes | Erckmann-Chatrian, William F. Harvey, M. R. James, Charles Nodier, Hugh Walpole, Edward G… | Número de serie 271 en «Valdemar - El Club Diógenes» (parece número de páginas o de catálogo, no de tomo) | Revisar el número real del tomo |
| 4FEF952B | Trilogía Fundación (Ed. ilustrada) | Isaac Asimov | Número de serie 337 en «Nova» (parece número de páginas o de catálogo, no de tomo) | Revisar el número real del tomo |

### SIN-1. Sinopsis con HTML (597)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| CE64E86B | 1 Kilo de cultura general | Florence Braunstein, Jean-François Pépin | Sinopsis con HTML («<p») | Texto plano: «Ponemos a disposición del lector, posiblemente el libro sobre cultura más completo y ambic…» |
| 0C8DA03B | 100+ Management Models: How to Understand and Apply the World's Most Powerful Business Tools | Fons Trompenaars, Piet-Hein Coebergh | Sinopsis con HTML («<p») | Texto plano: «Fashions in business thinking change abruptly, and a wide range of management theories has…» |
| 0FCDE81F | 12 reglas para vivir | Jordan Peterson | Sinopsis con HTML («<p») | Texto plano: «¿Cuáles son las reglas esenciales para vivir que todos deberíamos conocer? Regla n.° 1: ma…» |
| 3E6A7FFF | 12 Rules for Life: An Antidote to Chaos | Jordan B. Peterson | Sinopsis con HTML («<p») | Texto plano: «The #1 Sunday Times and International Bestseller from 'the most influential public intelle…» |
| F7DDF604 | 1493: Uncovering the New World Columbus Created | Charles C. Mann | Sinopsis con HTML («<p») | Texto plano: «From the author of 1491— the best-selling study of the pre-Columbian Americas—a deeply eng…» |
| C5078C3B | 7 Powers: The Foundations of Business Strategy | Hamilton Helmer | Sinopsis con HTML («<p») | Texto plano: «What are the secrets to making a company enduringly valuable? 7 Powers breaks fresh ground…» |
| 2D2F3A2C | A Billion Wicked Thoughts: What the Internet Tells Us About Sexual Relationships | Ogi Ogas, Sai Gaddam | Sinopsis con HTML («<p») | Texto plano: «The book on sex in the twenty-first century“Alfred Kinsey only scratched the surface. Inte…» |
| 6C936073 | A Dark Muse: A History of the Occult | Gary Lachman | Sinopsis con HTML («<div») | Texto plano: «Product Description The occult was a crucial influence on the Renaissance, and it obsessed…» |
| 08400114 | A Good Man Is Hard to Find and Other Stories | Flannery O'Connor | Sinopsis con HTML («<p») | Texto plano: «The collection that established O'Connor's reputation as one of the american masters of th…» |
| 973D6590 | A Popular History of Witchcraft | Montague Summers | Sinopsis con HTML («<p») | Texto plano: «First published in 1937, this volume offers an overview of witchcraft and its practices an…» |
| C36BCA9E | Accelerate | Forsgren PhD | Sinopsis con HTML («<strong») | Texto plano: «Accelerate your organization to win in the marketplace. How can we apply technology to dri…» |
| 48045F67 | Accelerate: Building Strategic Agility for a Faster-Moving World | John P. Kotter | Sinopsis con HTML («<p») | Texto plano: «Based on the award-winning article in Harvard Business Review, from global leadership expe…» |
| 570566B8 | Accelerate: The Science of Lean Software and DevOps: Building and Scaling High Performing Technology Organiza… | Nicole Forsgren Phd, Jez Humble, Gene Kim | Sinopsis con HTML («<p») | Texto plano: «"We strongly recommend this book to anyone involved in a digital transformation for solid …» |
| DDF58261 | Acting With Power: Why We Are More Powerful Than We Believe | Deborah Gruenfeld | Sinopsis con HTML («<p») | Texto plano: «There is so much we get wrong about power. This eye-opening look at the true nature of pow…» |
| E6E5879B | Actionable Agile Metrics for Predictability: An Introduction | Daniel S. Vacanti | Sinopsis con HTML («<p») | Texto plano: «"When will it be done?" That is probably the first question your customers ask you once yo…» |
| C5790462 | Adapt: Why Success Always Starts With Failure | Tim Harford | Sinopsis con HTML («<p») | Texto plano: «Everything we know about solving the world's problems is wrong. Out: Plans, experts and ab…» |
| 8BFA8AC1 | Adiós a Berlín | Christopher Isherwood | Sinopsis con HTML («<em») | Texto plano: «Christopher Isherwood alcanzó un gran éxito con dos novelas autobiográficas acerca de su e…» |
| 607965BE | Advanced Analytics With R and Tableau | Jen Stirrup, Ruben Oliva Ramos | Sinopsis con HTML («<p») | Texto plano: «Leverage the power of advanced analytics and predictive modeling in Tableau using the stat…» |
| E6A9A3B1 | Against the Gods: The Remarkable Story of Risk | Peter L. Bernstein | Sinopsis con HTML («<p») | Texto plano: «A Business Week , New York Times Business, and USA Today Bestseller "Ambitious and readabl…» |
| 34054C5B | Agile Metrics in Action: How to Measure and Improve Team Performance | Christopher Davis | Sinopsis con HTML («<p») | Texto plano: «SummaryAgile Metrics in Action is a rich resource for agile teams that aim to use metrics …» |
| 271F89FE | Agile Project Management: Creating Innovative Products | Jim Highsmith | Sinopsis con HTML («<p») | Texto plano: «Best practices for managing projects in agile environments—now updated with new techniques…» |
| 94E8CABE | Algunas memorias de mis tiempos | Guillermo Prieto | Sinopsis con HTML («<p») | Texto plano: «Selección de su célebre y extensa obra Memorias de mis tiempos, crónica detallada del abig…» |
| 276BE118 | All Marketers Are Liars : The Underground Classic That Explains How Marketing Really Works--And Why Authentic… | Seth Godin | Sinopsis con HTML («<p») | Texto plano: «Seth Godin's three essential questions for every marketer: "What's you story?" "Will the p…» |
| 32848ABB | American Awakening | Joshua Mitchell | Sinopsis con HTML («<p») | Texto plano: «We are living in the midst of an American Awakening, without God and without forgiveness. …» |
| 7F1FDCF8 | Amp It Up | Frank Slootman | Sinopsis con HTML («<span») | Texto plano: «The secret to leading growth is your mindset Snowflake CEO Frank Slootman is one of the te…» |
| A0742D83 | Amplitud (Range) | David Epstein | Sinopsis con HTML («<div») | Texto plano: «Este gran éxito del New York Times, ha sido uno de los libros de no ficción más vendidos d…» |
| E5B14F4F | An Anxious Age | Joseph Bottum | Sinopsis con HTML («<p») | Texto plano: «We live in a profoundly spiritual age, but not in any good way. Huge swaths of American cu…» |
| 15EF89A2 | An Elegant Puzzle: Systems of Engineering Management | Will Larson | Sinopsis con HTML («<p») | Texto plano: «A human-centric guide to solving complex problems in engineering management, from sizing t…» |
| E668E720 | An Encyclopaedia of Occultism | Lewis Spence | Sinopsis con HTML («<h») | Texto plano: «Product Description This "compendium of information on the occult sciences, occult persona…» |
| 7C21D075 | Analysis Without Paralysis: 12 Tools to Make Better Strategic Decisions | Babette E. Bensoussan, Craig S. Fleisher | Sinopsis con HTML («<p») | Texto plano: «Since the publication of the original edition, the importance of interpreting business dat…» |
| F730EF1E | Angel Down: A Novel | Daniel Kraus | Sinopsis con HTML («<b») | Texto plano: «The critically acclaimed author of the "crazily enjoyable" ( The New York Times ) Whalefal…» |
| 3B2C9228 | Antifragile: Things That Gain From Disorder | Nassim Nicholas Taleb | Sinopsis con HTML («<p») | Texto plano: «Antifragile is a standalone book in Nassim Nicholas Taleb’s landmark Incerto series, an in…» |
| 39516B6C | Anxious People: A Novel | Fredrik Backman | Sinopsis con HTML («<b») | Texto plano: «From the #1 New York Times bestselling author of A Man Called Ove and "writer of astonishi…» |
| 11318B11 | Arcana Coelestia, Volume 1 (Annotated Edition) | Emanuel Swedenborg | Sinopsis con HTML («<p») | Texto plano: «This is an exposition of the internal or spiritual sense of the books of Genesis and Exodu…» |
| 52F2956E | Are Your Lights On?: How to Figure Out What the Problem Really Is | Donald C. Gause, Gerald M. Weinberg | Sinopsis con HTML («<p») | Texto plano: «A Practical Guide for Everyone Involved in Product and Systems Development The fledgling p…» |
| 0D317146 | Ask Your Developer | Jeff Lawson | Sinopsis con HTML («<p») | Texto plano: «Jeff Lawson, software developer turned CEO of Twilio, creates a new playbook for unleash i…» |
| 0BC999A8 | Atomic Habits: Tiny Changes, Remarkable Results: An Easy & Proven Way to Build Good Habits & Break Bad Ones | James Clear | Sinopsis con HTML («<b») | Texto plano: «Tiny Changes, Remarkable Results No matter your goals, Atomic Habits offers a proven frame…» |
| 720D2242 | Automate the Boring Stuff With Python: Practical Programming for Total Beginners | Al Sweigart | Sinopsis con HTML («<p») | Texto plano: «**Learn how to code while you write programs that effortlessly perform useful feats of aut…» |
| 16AD9C56 | Aztecs | Inga Clendinnen | Sinopsis con HTML («<p») | Texto plano: «In 1521, the city of Tenochtitlan, magnificent centre of the Aztec empire, fell to the Spa…» |
| 0B1D06C2 | B07QT9QR41 (NF) | Gene Kim | Sinopsis con HTML («<p») | Texto plano: «The Phoenix Project wowed over a half-million readers. Now comes The Unicorn Project ! "Th…» |
| E2A41135 | Bad Blood: Secrets and Lies in a Silicon Valley Startup | John Carreyrou | Sinopsis con HTML («<b») | Texto plano: «The full inside story of the breathtaking rise and shocking collapse of Theranos, the mult…» |
| 6F1B284B | Bad Dreams in the Night | Adam Ellis | Sinopsis con HTML («&#…») | Texto plano: «Like a graphic novel version of Scary Stories to Tell in the Dark, this collection of orig…» |
| DE005773 | Bankable Business Plans | Edward G. Rogoff | Sinopsis con HTML («<p») | Texto plano: «The secrets behind creating compelling and successful business plans sure to attract finan…» |
| 490AE5BB | Bankable Business Plans: Second Edition | Edward G. Rogoff | Sinopsis con HTML («<p») | Texto plano: «The secrets behind creating compelling and successful business plans sure to attract finan…» |
| 222BF49D | Barking Up the Wrong Tree | Eric Barker | Sinopsis con HTML («<p») | Texto plano: «Founder of the hugely popular blog Barking Up the Wrong Tree, Eric Barker looks at the sur…» |
| 8F15893A | Basic Economics, Fourth Edition: A Common Sense Guide to the Economy | Thomas Sowell | Sinopsis con HTML («<p») | Texto plano: «A fully revised (4th) edition of the classic introduction to economics from Thomas Sowell,…» |
| D815C1BE | Become a Python Data Analyst | Alvaro Fuentes | Sinopsis con HTML («<p») | Texto plano: «Enhance your data analysis and predictive modeling skills using popular Python tools Key F…» |
| 289AF04F | Being Mortal: Medicine and What Matters in the End | Atul Gawande | Sinopsis con HTML («<p») | Texto plano: «#1 New York Times BestsellerIn Being Mortal, bestselling author Atul Gawande tackles the h…» |
| 9B46AF79 | Beyond the Occult: A Twenty Years' Research Into the Paranormal | Colin Wilson | Sinopsis con HTML («<p») | Texto plano: «"Twenty years after writing The occult, Colin Wilson re-examines the whole spectrum of the…» |
| FB4502CB | Big Data MBA: Driving Business Strategies With Data Science | Bill Schmarzo | Sinopsis con HTML («<p») | Texto plano: «Integrate big data into business to drive competitive advantage and sustainable success "B…» |
| 9E95A565 | Blood Gun Money | Ioan Grillo | Sinopsis con HTML («<b») | Texto plano: «From the author of El Narco , a searing investigation into the enormous black market for f…» |
| AB282968 | Blueprint: The Evolutionary Origins of a Good Society | Nicholas A. Christakis, James H. Fowler | Sinopsis con HTML («<div») | Texto plano: «Drawing on advances in social science, evolutionary biology, genetics, neuroscience, and n…» |
| 0E5DC526 | Boom: Bubbles and the End of Stagnation | Byrne Hobart, Tobias Huber | Sinopsis con HTML («<p») | Texto plano: «A timely investigation of the causes of technological and scientific stagnation, and a rad…» |
| 31CAD0E4 | Born to Be Good: The Science of a Meaningful Life | Dacher Keltner | Sinopsis con HTML («<p») | Texto plano: «“A landmark book in the science of emotions and its implications for ethics and human univ…» |
| 16703CAB | Bowling Alone: Revised and Updated: The Collapse and Revival of American Community | Robert D. Putnam | Sinopsis con HTML («<p») | Texto plano: «Once we bowled in leagues, usually after work -- but no longer. This seemingly small pheno…» |
| 49504498 | Brevísima Relación de la Destrucción de Las Indias: Colegida Por el Obispo Don Fray Bartolomé de Las Casas o … | Fray Bartolomé de las Casas | Sinopsis con HTML («<p») | Texto plano: «He aquí uno de los ejemplos supremos de la forma en que un pueblo puede llegar a desprecia…» |
| 829020E6 | Built to Last | Jim Collins | Sinopsis con HTML («<p») | Texto plano: «"This is not a book about charismatic visionary leaders. It is not about visionary product…» |
| 5CF0BF26 | Built to Sell: Creating a Business That Can Thrive Without You | John Warrillow | Sinopsis con HTML («<div») | Texto plano: «According to John Warrillow, the number one mistake entrepreneurs make is to build a busin…» |
| C341441F | Burn: New Research Blows the Lid Off How We Really Burn Calories, Lose Weight, and Stay Healthy | Herman Pontzer PhD | Sinopsis con HTML («<b») | Texto plano: «New research blows the lid off how we really burn calories, lose weight, and stay healthy.…» |
| F7540B05 | Business Adventures: Twelve Classic Tales From the World of Wall Street | John Brooks | Sinopsis con HTML («<p») | Texto plano: «“ Business Adventures remains the best business book I’ve ever read.” —Bill Gates, The Wal…» |
| EC41463C | Business and Competitive Analysis: Effective Application of New and Classic Methods | Craig S. Fleisher, Babette E. Bensoussan | Sinopsis con HTML («<p») | Texto plano: «Meet any business or competitive analysis challenge: deliver actionable business insights …» |
| 88887682 | Business Model Generation: A Handbook for Visionaries, Game Changers, and Challengers | Alexander Osterwalder, Yves Pigneur | Sinopsis con HTML («<p») | Texto plano: «Business Model Generation is a handbook for visionaries, game changers, and challengers st…» |
| 932005F5 | Capital in the Twenty-First Century | Thomas Piketty, Arthur Goldhammer | Sinopsis con HTML («<p») | Texto plano: «A New York Times #1 Bestseller An Amazon #1 Bestseller A Wall Street Journal #1 Bestseller…» |
| 457B59F5 | Carlos Slim | Diego Osorno | Sinopsis con HTML («<b») | Texto plano: «Can one of the richest men in the world be a good person? The biography of Carlos Slim, on…» |
| BB96994C | Change by Design, Revised and Updated: How Design Thinking Transforms Organizations and Inspires Innovation | Tim Brown | Sinopsis con HTML («<p») | Texto plano: «The subject of “design thinking” is the rage at business schools, throughout corporations,…» |
| B4CC4A50 | Chaos | Tom O'Neill, Dan Piepenbring | Sinopsis con HTML («<b») | Texto plano: «What really happened in 1969? Over two grim nights in Los Angeles, the young followers of …» |
| 445E875A | Clash!: How to Thrive in a Multicultural World | Hazel Rose Markus, Alana Conner | Sinopsis con HTML («<p») | Texto plano: «“If you fear that cultural, political, and class differences are tearing America apart, re…» |
| 072F3565 | Class: A Guide Through the American Status System | Paul Fussell | Sinopsis con HTML («<div») | Texto plano: «Product Description The bestselling, comprehensive, and carefully researched guide to the …» |
| 4B7DB9D4 | Classics: A Very Short Introduction | Mary Beard, John Henderson | Sinopsis con HTML («<div») | Texto plano: «This Very Short Introduction to Classics links a haunting temple on a lonely mountainside …» |
| 61C9AFAF | Click Here | Alex Schultz | Sinopsis con HTML («<B») | Texto plano: «The ultimate guide to digital marketing and advertising from one of the most influential d…» |
| 5F27919A | Codes of the Underworld: How Criminals Communicate | Diego Gambetta | Sinopsis con HTML («<div») | Texto plano: «The signs and signals of criminal communicationHow do criminals communicate with each othe…» |
| 14CF0038 | Cognitive Gadgets: The Cultural Evolution of Thinking | Cecilia Heyes | Sinopsis con HTML («<p») | Texto plano: «“This is an important book and likely the most thoughtful of the year in the social scienc…» |
| 0DB35A49 | Colin Wilson's 'Occult Trilogy': A Guide for Students | Colin Stanley | Sinopsis con HTML («<p») | Texto plano: «The 'Occult Trilogy' is the collective label applied to Colin Wilson's three major works o…» |
| 7BF8B24E | Collected Essays, Journalism and Letters, Vol. 1: An Age Like This, 1920-40 | George Orwell | Sinopsis con HTML («<div») | Texto plano: «This volume is drawn from the years when George Orwell began to explore the life of the po…» |
| 538238DB | Collected Works of C.G. Jung, Volume 9 (Part 2). | C. G. Jung | Sinopsis con HTML («<p») | Texto plano: «Aion, originally published in German in 1951, is one of the major works of Jung's later ye…» |
| AC38E5B2 | Coming Apart: The State of White America, 1960-2010 | Charles Murray | Sinopsis con HTML («<p») | Texto plano: «NEW YORK TIMES BESTSELLER • A fascinating explanation for why white America has become fra…» |
| D08FB845 | Communicating Data With Tableau | Ben Jones | Sinopsis con HTML («<p») | Texto plano: «Go beyond spreadsheets and tables and design a data presentation that really makes an impa…» |
| EEAFDADC | Como un ladrón en pleno día: El Poder en la Era de la Poshumanidad | Slavoj Žižek | Sinopsis con HTML («<p») | Texto plano: «Žižek analiza cuál ha de ser el papel del filósofo en el nuevo desorden nihilista provocad…» |
| DAEC8743 | Company of One | Paul Jarvis | Sinopsis con HTML («<p») | Texto plano: «What if the real key to a richer and more fulfilling career was not to create and scale up…» |
| F6C8F0FC | Compendium Maleficarum | Francesco Maria Guazzo, E. Allen Ashwin, Montague Summers | Sinopsis con HTML («<div») | Texto plano: «2011 Reprint of 1929 Edition. Full facsimile of the original edition, not reproduced with …» |
| C35394F7 | Competing Against Luck: The Story of Innovation and Customer Choice | Clayton M. Christensen, Taddy Hall, Karen Dillon, David S. Duncan | Sinopsis con HTML («<p») | Texto plano: «The foremost authority on innovation and growth presents a path-breaking book every compan…» |
| 6310A88F | Competitive Strategy: Techniques for Analyzing Industries and Competitors | Michael E. Porter | Sinopsis con HTML («<div») | Texto plano: «Now nearing its sixtieth printing in English and translated into nineteen languages, Micha…» |
| 506A7613 | Complexity: The Emerging Science at the Edge of Order and Chaos | M. Mitchell Waldrop | Sinopsis con HTML («<p») | Texto plano: «“If you liked Chaos , you’ll love Complexity . Waldrop creates the most exciting intellect…» |
| 53F35C8B | Concept of the Corporation | Peter Drucker | Sinopsis con HTML («<p») | Texto plano: «Concept of the Corporation was the first study ever of the constitution, structure, and in…» |
| 9BE4FF58 | Continuous Delivery: Reliable Software Releases Through Build, Test, and Deployment Automation | Jez Humble, David Farley | Sinopsis con HTML («<div») | Texto plano: «Winner of the 2011 Jolt Excellence Award ! Getting software released to users is often a p…» |
| 717958B0 | Corporate Turnaround Artistry: Fix Any Business in 100 Days | Jeff Sands | Sinopsis con HTML («<p») | Texto plano: «How to steer your business through times of financial distress and achieve sustained profi…» |
| B7DF2E61 | Crazy for God: How I Grew Up as One of the Elect, Helped Found the Religious Right, and Lived to Take All (Or… | Frank Schaeffer | Sinopsis con HTML («<p») | Texto plano: «By the time he was nineteen, Frank Schaeffer's parents, Francis and Edith Schaeffer, had a…» |
| 449FC431 | Creative Selection | Ken Kocienda | Sinopsis con HTML («<p») | Texto plano: «An insider's account of Apple's creative process during the golden years of Steve Jobs. Hu…» |
| DA5BDADD | Creativity, Inc.: Overcoming the Unseen Forces That Stand in the Way of True Inspiration | Ed Catmull, Amy Wallace | Sinopsis con HTML («<p») | Texto plano: «From a co-founder of Pixar Animation Studios—the Academy Award–winning studio behind Coco,…» |
| 59F49B93 | Crucial Conversations Skills | Kerry Patterson, Joseph Grenny, Ron McMillan, Al Switzler | Sinopsis con HTML («<p») | Texto plano: «How Do You Communicate When the Stakes Are High? Learn how with these TWO GROUNDBREAKING B…» |
| E37887A9 | Cryptoassets: The Innovative Investor's Guide to Bitcoin and Beyond | Chris Burniske, Jack Tatar | Sinopsis con HTML («<p») | Texto plano: «The innovative investor’s guide to an entirely new asset class—from two experts on the cut…» |
| D802A1F1 | Customer Relationship Management | V. Kumar | Sinopsis con HTML («<div») | Texto plano: «The Legends in Marketing series captures the essence of the most important contributions m…» |
| 5D4C1F02 | Customer Relationship Management: Concept, Strategy, and Tools | V. Kumar, Werner Reinartz | Sinopsis con HTML («<p») | Texto plano: «Customer relationship management (CRM) as a strategy and as a technology has gone through …» |
| D0191F22 | Daily Rituals How Artists Work | Mason Currey | Sinopsis con HTML («<div») | Texto plano: «Franz Kafka, frustrated with his living quarters and day job, wrote in a letter to Felice …» |
| CF1418DD | Data Analysis With Open Source Tools: A Hands-On Guide for Programmers and Data Scientists | Philipp K. Janert | Sinopsis con HTML («<p») | Texto plano: «Collecting data is relatively easy, but turning raw information into something useful requ…» |
| D0BB6895 | Data Science for Business | Foster Provost, Tom Fawcett | Sinopsis con HTML («<p») | Texto plano: «This broad, deep, but not-too-technical guide introduces you to the fundamental principles…» |
| D54B08FB | Data Science From Scratch | Joel Grus | Sinopsis con HTML («<div») | Texto plano: «Data science libraries, frameworks, modules, and toolkits are great for doing data science…» |
| 71C4C9C3 | Data Strategy: How to Profit From a World of Big Data, Analytics and Artificial Intelligence | Bernard Marr | Sinopsis con HTML («<p») | Texto plano: «BRONZE RUNNER UP: Axiom Awards 2018 - Business Technology Category (1st edition)Data is an…» |
| 1674B647 | Dataclysm | Christian Rudder | Sinopsis con HTML («<p») | Texto plano: «What is the secret to a stable marriage? How many gay people are still in the closet? Do w…» |
| 88815D92 | De cero a uno. Cómo inventar el futuro | Peter Thiel | Sinopsis con HTML («<div») | Texto plano: «El próximo Bill Gates no diseñará un sistema operativo. Los próximos Larry Page o Sergey B…» |
| 3EA7F429 | Debate sobre el liberalismo político | Jürgen Habermas, John Rawls | Sinopsis con HTML («<div») | Texto plano: «En este libro se recogen los textos del debate entre dos de los mas grandes filosofos cont…» |
| 63FF4B56 | Dedicated: The Case for Commitment in an Age of Infinite Browsing | Pete Davis | Sinopsis con HTML («<b») | Texto plano: «A profoundly inspiring and transformative argument that purposeful commitment can be a pow…» |
| C4BE2A0D | Del Paganismo Al Cristianismo. La Época De Constantino El Grande | Burckhardt Jacob | Sinopsis con HTML («<p») | Texto plano: «Burckhardt examina los hechos y las significaciones mayores de una etapa histrica de trans…» |
| 04E9D3DB | Del paganismo al cristianismo: la época de Constantino el Grande | Jacob Burckhardt | Sinopsis con HTML («<div») | Texto plano: «Burckhardt examina los hechos y las significaciones mayores de una etapa hist rica de tran…» |
| 2364F4A1 | Delivering Happiness: A Path to Profits, Passion, and Purpose | Tony Hsieh | Sinopsis con HTML («<p») | Texto plano: «Pay brand-new employees $2,000 to quit Make customer service the responsibility of the ent…» |
| CFA7F8B6 | Democracy's Discontent: A New Edition for Our Perilous Times | Michael J. Sandel | Sinopsis con HTML («<p») | Texto plano: «A renowned political philosopher updates his classic book on the American political tradit…» |
| 1C3953DF | DERECHO DE REPLICA | Carlos Ahumada | Sinopsis con HTML («<h») | Texto plano: «Product Description EMPRENDÍ LA REDACCIÓN DE ESTE LIBRO CON EL PROPÓSITO DE DEJAR UN TESTI…» |
| A9EF2714 | Devil Take the Hindmost: A History of Financial Speculation | Edward Chancellor | Sinopsis con HTML («<p») | Texto plano: «A lively, original, and challenging history of stock market speculation from the 17th cent…» |
| DA56EDC5 | Diecinueve garras y un pájaro oscuro | Agustina Bazterrica | Sinopsis con HTML («<p») | Texto plano: «El nuevo libro de Agustina Bazterrica, ganadora del Premio Clarín Novela 2017 con Cadáver …» |
| EFF37A37 | Double Your Profits | Bob Fifer | Sinopsis con HTML («<p») | Texto plano: «One of the nations' foremost financial consultants shares 78 proven ways to cut costs dram…» |
| 4EC9E745 | Ego Is the Enemy | Ryan Holiday | Sinopsis con HTML («<p») | Texto plano: «"While the history books are filled with tales of obsessive, visionary geniuses who remade…» |
| E2605188 | El choque de civilizaciones: y la reconfiguración del orden mundial | Samuel P. Huntington | Sinopsis con HTML («<p») | Texto plano: «El presente libro, basado en un influyente artículo que «ha configurado la totalidad de lo…» |
| BD734B97 | El Extranjero | Albert Camus | Sinopsis con HTML («<p») | Texto plano: «El extranjero es una de las obras más relevantes del escritor francés Albert Camus. Esta o…» |
| 87A8252D | El futuro de la naturaleza humana: ¿Hacia una eugenesia liberal? | Jürgen Habermas | Sinopsis con HTML («<p») | Texto plano: «El avance de las biociencias y el desarrollo de las biotecnologías no sólo amplían las pos…» |
| D119F408 | El hombre en el castillo | Philip K. Dick | Sinopsis con HTML («<p») | Texto plano: «El hombre en el castillo nos sumerge en un mundo alternativo en el cual el Eje ha derrotad…» |
| A64CE08F | El Kybalion | Tres Iniciados | Sinopsis con HTML («<p») | Texto plano: «Esta breve obra está basada en las antiquísimas enseñanzas herméticas que han llegado hast…» |
| BEBABE75 | El orador | Marco Tulio Cicerón, Cicerón | Sinopsis con HTML («<div») | Texto plano: «Última de las obras que escribió CICERÓN (106-43 a. C.) sobre retórica, EL ORADOR es aquel…» |
| 961222EA | El paraíso recuperado | Hugo Bouter | Sinopsis con HTML («<p») | Texto plano: «Después de haber pecado, Adán y Eva fueron expulsados del paraíso terrenal en el que había…» |
| 552D9765 | El poder de los mercados: Entendiendo su Mensaje | Roberto Ruarte | Sinopsis con HTML («<p») | Texto plano: «En El poder de los mercados, Roberto Ruarte desarrolla en forma brillante toda su sabidurí…» |
| 8FBB1BB5 | El problema de los Tres Cuerpos | Liu Cixin | Sinopsis con HTML («<p») | Texto plano: «El primer libro de esta trilogía, El problema de los Tres Cuerpos , empieza en el contexto…» |
| 522CC78F | El Rey de Amarillo | Robert W. Chambers | Sinopsis con HTML («<p») | Texto plano: «Entroncado dentro de lo que ha dado en llamarse "los mitos de Cthulhu", creados alrededor …» |
| DCA9AA79 | El siglo soviético. Arqueologia de un mundo perdido | Karl Schlögel | Sinopsis con HTML («<p») | Texto plano: «Karl Schlögel ha dedicado toda su vida al estudio de la Unión Soviética, desde que en 1966…» |
| 1C4516D9 | El Silmarillion | J. R. R. Tolkien | Sinopsis con HTML («<p») | Texto plano: «El Silmarillion es el cuerpo central de los textos narrativos de J.R.R. Tolkien, una obra …» |
| 3E64233A | El Ultimo Anillo | Kiril Yeskov | Sinopsis con HTML («<p») | Texto plano: «La guerra ha terminado. Con traiciones y engaños, los bárbaros supersticiosos de la Alianz…» |
| 366CB502 | Elegant Defense, An: The Extraordinary New Science of the Immune System: A Tale in Four Lives | Matt Richtel | Sinopsis con HTML («<p») | Texto plano: «National Bestseller "Gives you all the context you need to understand the science of immun…» |
| 92945ED3 | Elon Musk | Ashlee Vance | Sinopsis con HTML («<p») | Texto plano: «Esta es una mirada compleja a un hombre complejo, una moderna combinación de Thomas Edison…» |
| 9870A3CC | Emperor of Rome: Ruling the Ancient Roman World | Mary Beard | Sinopsis con HTML («<div») | Texto plano: «'[Mary Beard] has always had the sharpest eyes for telling detail and colourful anecdote' …» |
| E25BE326 | Enciclopedia de las cosas que nunca existieron / Encyclopedia of Things that never Existed | Michael Page, Robert R. Ingpen, Juan Manuel Ibeas | Sinopsis con HTML («<div») | Texto plano: «"Hay un mundo a la vuelta de la esquina de tu mente, donde la realidad es un intruso y los…» |
| 22B4EB9C | EntreLeadership: 20 Years of Practical Business Wisdom From the Trenches | Dave Ramsey | Sinopsis con HTML («<p») | Texto plano: «From the New York Times bestselling author of The Total Money Makeover and radio and podca…» |
| 4C531AF5 | Escape Velocity (Enhanced Edition): Free Your Company's Future From the Pull of the Past | Geoffrey A. Moore | Sinopsis con HTML («<p») | Texto plano: «This book is enhanced with content such as audio or video, resulting in a large file that …» |
| 73D7A0C0 | Escaping the Build Trap: How Effective Product Management Creates Real Value | Melissa Perri | Sinopsis con HTML («<p») | Texto plano: «To stay competitive in today’s market, organizations need to adopt a culture of customer-c…» |
| 7E637B33 | Essentialism: The Disciplined Pursuit of Less | Greg McKeown | Sinopsis con HTML («<p») | Texto plano: «NEW YORK TIMES BESTSELLER • More than one million copies sold! Essentialism isn’t about ge…» |
| 9E266CD0 | Ethos y Polis: Bases para la reconstrucción de la filosofía política | Alfredo Cruz Prados | Sinopsis con HTML («<p») | Texto plano: «Asistimos en la actualidad a una revitalización de la filosofía política, después de décad…» |
| EACFF298 | Execution : The Discipline of Getting Things Done | Larry Bossidy | Sinopsis con HTML («<p») | Texto plano: «Larry Bossidy is one of the world's most acclaimed CEOs, with a track record for deliverin…» |
| A3766ADA | Execution Excellence: Making Strategy Work Using the Balanced Scorecard | Sanjiv Anand | Sinopsis con HTML («<b») | Texto plano: «A hands-on guidebook for making your strategy work with effective Balanced Scorecard desig…» |
| D7E73C50 | Exit, Voice, and Loyalty: Responses to Decline in Firms, Organizations, and States | Albert O. Hirschman | Sinopsis con HTML («<p») | Texto plano: «An innovator in contemporary thought on economic and political development looks here at d…» |
| 36002D35 | Experimentation Works | Stefan H. Thomke | Sinopsis con HTML («<p») | Texto plano: «Don't fly blind. See how the power of experiments works for you. When it comes to improvin…» |
| CF518F2C | Exponential Organizations: Why New Organizations Are Ten Times Better, Faster, and Cheaper Than Yours (And Wh… | Salim Ismail | Sinopsis con HTML («<p») | Texto plano: «Frost Sullivan's 2014 Growth, Innovation, and Leadership Book of the Year "EXPONENTIAL ORG…» |
| 829DB89A | Extreme Ownership: How U.S. Navy SEALs Lead and Win | Jocko Willink, Leif Babin | Sinopsis con HTML («<p») | Texto plano: «The #1 New York Times bestsellerSent to the most violent battlefield in Iraq, Jocko Willin…» |
| 7939DD29 | Fear Is Just a Word: A Missing Daughter, a Violent Cartel, and a Mother's Quest for Vengeance | Azam Ahmed | Sinopsis con HTML («<div») | Texto plano: «A riveting true story of a mother who fought back against the drug cartels in Mexico, purs…» |
| D9DC0B41 | Feel the Fear... And Do It Anyway: Dynamic Techniques for Turning Fear, Indecision, and Anger Into Power, Act… | Susan Jeffers | Sinopsis con HTML («<p») | Texto plano: «The classic bestseller that has inspired millions to face their fears once and for all is …» |
| 05899DA6 | Fifth Sun: A New History of the Aztecs | CAMILLA TOWNSEND | Sinopsis con HTML («<p») | Texto plano: «In November 1519, Hernando Cortés walked along a causeway leading to the capital of the Az…» |
| 3B6FD171 | Filth Eaters | Ito Romo | Sinopsis con HTML («<p») | Texto plano: «A high-strung and inventive literary horror that will delight fans of Stephen Graham Jones…» |
| 8AFAA344 | Financial Intelligence, Revised Edition: A Manager's Guide to Knowing What the Numbers Really Mean | Karen Berman, Joe Knight | Sinopsis con HTML («<p») | Texto plano: «The book Inc. magazine calls one of "the best, clearest guides to the numbers" on the mark…» |
| CD114852 | Financial Literacy for Managers | Richard Lambert | Sinopsis con HTML («<p») | Texto plano: «The language of business In order to understand how your business is performing right now …» |
| 3FF3A16D | Fire & Blood | T. R. Fehrenbach | Sinopsis con HTML («<p») | Texto plano: «The author of many critically acclaimed books, military historian T.R. Fehrenbach provides…» |
| 86C319FE | Fire and Fury | Michael Wolff | Sinopsis con HTML («<p») | Texto plano: «SUNDAY TIMES NUMBER ONE BESTSELLERNEW YORK TIMES NUMBER ONE BESTSELLERWith extraordinary a…» |
| CB4D035C | First, Break All the Rules | Marcus Buckingham | Sinopsis con HTML («<p») | Texto plano: «The world's greatest managers differ in sex, age, and race. They employ different styles a…» |
| 37E9A716 | For a Left Populism | Chantal Mouffe | Sinopsis con HTML («<b») | Texto plano: «What is the "populist moment" and what does it mean for the left? Populism, today, is the …» |
| 1AFA8D2A | Founder vs Investor | Elizabeth Joy Zalman | Sinopsis con HTML («<p») | Texto plano: «How many world-changing startups will fail because the founders and investors never figure…» |
| CBD57944 | Frightful Folklore of North America | Mike Bass | Sinopsis con HTML («<b») | Texto plano: «Tapping into the resurgence of interest in horror and folklore and illustrated with 75 lin…» |
| 679246CB | From Bacteria to Bach and Back | Daniel C. Dennett | Sinopsis con HTML («<p») | Texto plano: «One of America's foremost philosophers offers a major new account of the origins of the co…» |
| 01319FF1 | Games People Play: The Psychology of Human Relationships | Eric Berne | Sinopsis con HTML («<p») | Texto plano: «The bestselling "Games People Play" is the book that has helped millions of people underst…» |
| 5EE4D4AA | Gatekeeper: The Tactical Guide to Commitment | Shawn T Smith | Sinopsis con HTML («<div») | Texto plano: «Romantic commitment is the most consequential investment a man can make. It affects every …» |
| 1D642CA9 | Get a Grip: An Entrepreneurial Fable . . . Your Journey to Get Real, Get Simple, and Get Results | Gino Wickman, Mike Paton | Sinopsis con HTML («<p») | Texto plano: «It's time to take your business to the next level. Eileen Sharp and Vic Hightower were fru…» |
| AD6093A7 | Get Together: How to Build a Community With Your People | Bailey Richardson, Kevin Huynh, Kai Elmer Sotto | Sinopsis con HTML («<div») | Texto plano: «A practical and heartfelt guide to cultivating a community, online or IRL.Although communi…» |
| 51CEA9A8 | Getting Everything You Can Out of All You've Got: 21 Ways You Can Out-Think, Out-Perform, and Out-Earn the Co… | Jay Abraham | Sinopsis con HTML («<div») | Texto plano: «A trusted advisor to America's top corporations and recognized as one of today's preeminen…» |
| CAF37940 | God's Middle Finger: Into the Lawless Heart of the Sierra Madre | Richard Grant | Sinopsis con HTML («<p») | Texto plano: «From the acclaimed author of Dispatches From Pluto and Deepest South of All, a harrowing t…» |
| B70D2438 | Good Charts Workbook: Tips, Tools, and Exercises for Making Better Data Visualizations | Scott Berinato | Sinopsis con HTML («<div») | Texto plano: «Talk. Sketch. Prototype. Repeat. You know right away when you see an effective chart or gr…» |
| DC12EDCA | Good Strategy/Bad Strategy: The Difference and Why It Matters | Richard Rumelt | Sinopsis con HTML («<p») | Texto plano: «When Richard Rumelt's Good Strategy/Bad Strategy was published in 2011, it immediately str…» |
| F5A12C94 | Good to Great | Jim Collins | Sinopsis con HTML («<p») | Texto plano: «The Challenge Built to Last, the defining management study of the nineties, showed how gre…» |
| E3054300 | Great Applications for Business School | Paul Bodine | Sinopsis con HTML («<p») | Texto plano: «Get into the elite professional school of your dreams with a college application that will…» |
| 10A26A99 | Grit | Angela Duckworth | Sinopsis con HTML («<BR») | Texto plano: «In this must-read book for anyone striving to succeed, pioneering psychologist Angela Duck…» |
| 1B536ADE | Guía de la Biblia. Nuevo Testamento | Isaac Asimov | Sinopsis con HTML («<em») | Texto plano: «Guía de la Biblia es un libro publicado por Asimov dividido en dos volúmenes, el primero q…» |
| BEE36922 | Handbook of Principles of Organizational Behavior: Indispensable Knowledge for Evidence-Based Management | Edwin Locke | Sinopsis con HTML («<p») | Texto plano: «There is a strong movement today in management to encourage management practices based on …» |
| 53143A88 | Harvard Business Review Entrepreneur's Handbook: Everything You Need to Launch and Grow Your New Business | Harvard Business Review | Sinopsis con HTML («<p») | Texto plano: «The one primer you need to develop your entrepreneurial skills. Whether you're imagining y…» |
| 27151908 | Harvard Business Review Manager's Handbook: The 17 Skills Leaders Need to Stand Out | Harvard Business Review | Sinopsis con HTML («<p») | Texto plano: «The one primer you need to develop your managerial and leadership skills. Whether you're a…» |
| FB4E2428 | HBR 20-Minute Manager Boxed Set | Harvard Business Review | Sinopsis con HTML («<p») | Texto plano: «You’ll get up to speed fast on the most essential business skills with this set of concise…» |
| E31596B7 | HBR Guide to Data Analytics Basics for Managers (HBR Guide Series) | Harvard Business Review | Sinopsis con HTML («<p») | Texto plano: «Don't let a fear of numbers hold you back. Today's business environment brings with it an …» |
| 86A66EA2 | HBR Guide to Dealing With Conflict (HBR Guide Series) | Amy Gallo | Sinopsis con HTML («<p») | Texto plano: «Learn to assess the situation, manage your emotions, and move on. While some of us enjoy a…» |
| AE79B36D | HBR Guide to Thinking Strategically (HBR Guide Series) | Harvard Business Review | Sinopsis con HTML («<p») | Texto plano: «Bring strategy into your daily work. It's your responsibility as a manager to ensure that …» |
| F2D1A3B4 | HBR Guides Boxed Set (7 Books) (HBR Guide Series) | Harvard Business Review, Nancy Duarte | Sinopsis con HTML («<div») | Texto plano: «Master your most pressing professional challenges with this seven-volume set that collects…» |
| 73E35074 | HBR Guides to Being an Effective Manager Collection (5 Books) (HBR Guide Series) | Harvard Business Review, Bryan A. Garner, Nancy Duarte | Sinopsis con HTML («<p») | Texto plano: «Master the most critical professional skills with this five-volume set that covers topics …» |
| D7C6D342 | HBR's 10 Must Reads 2018: The Definitive Management Ideas of the Year From Harvard Business Review (With Bonu… | Harvard Business Review, Michael E. Porter, Robert S. Kaplan, Daniel Kahneman, Roger L. M… | Sinopsis con HTML («<p») | Texto plano: «A year's worth of management wisdom, all in one place. We've reviewed the ideas, insights,…» |
| 26B617F1 | HBR's 10 Must Reads 2019: The Definitive Management Ideas of the Year From Harvard Business Review (With Bonu… | Harvard Business Review, Joan C. Williams, Thomas H. Davenport, Michael E. Porter, Marco … | Sinopsis con HTML («<p») | Texto plano: «A year's worth of management wisdom, all in one place. We've reviewed the ideas, insights,…» |
| 1E21C99C | HBR's 10 Must Reads for New Managers Collection | Harvard Business Review, Michael D. Watkins, Peter F. Drucker, W. Chan Kim, Renee A. Maub… | Sinopsis con HTML («<div») | Texto plano: «Learn to lead others, while managing yourself. Becoming a manager for the first time means…» |
| 46CE42DA | HBR's 10 Must Reads on Emotional Intelligence (with featured article "What Makes a Leader?" by Daniel Goleman… | Harvard Business Review | Sinopsis con HTML («<B») | Texto plano: «In his defining work on emotional intelligence, bestselling author Daniel Goleman found th…» |
| 1B6EC8F1 | Hegemony How-To: A Roadmap for Radicals | Jonathan Smucker | Sinopsis con HTML («<p») | Texto plano: «Hegemony How-To is a practical guide to political struggle for a generation that is deeply…» |
| EE7238EF | Helter Skelter: Part One of the Shocking Manson Murders | Vincent Bugliosi | Sinopsis con HTML («<p») | Texto plano: «Part One: The Shocking Story of the Manson Murders. On August 9th 1969, seven people were …» |
| EB52E8A4 | Hierarchy in the Forest: The Evolution of Egalitarian Behavior | Christopher Boehm | Sinopsis con HTML («<p») | Texto plano: «Are humans by nature hierarchical or egalitarian? Hierarchy in the Forest addresses this q…» |
| D17B601F | High Growth Handbook: Scaling Startups From 10 to 10,000 People | Elad Gil | Sinopsis con HTML («<div») | Texto plano: «High Growth Handbook is the playbook for growing your startup into a global brand. Global …» |
| F5C2CC8B | High Output Management | Andrew S. Grove | Sinopsis con HTML («<p») | Texto plano: «In this legendary business book and Silicon Valley staple, the former chairman and CEO of …» |
| 63C2CA77 | High-Tech Ventures: The Guide for Entrepreneurial Success | C. Gordon Bell, John E. Mcnamara | Sinopsis con HTML («<div») | Texto plano: «High-Tech Ventures is for those who design, build, and market innovative products—people w…» |
| D283216C | Hillbilly, una elegía rural | J. D. Vance | Sinopsis con HTML («<p») | Texto plano: «La gran novela americana del año no es una novela. Hillbilly, una elegía rural es un relat…» |
| 3DBEA4CF | Historia de las creencias y las ideas religiosas: de la Edad de Piedra a los misterios de Eleusis. Volumen I | Mircea Eliade | Sinopsis con HTML («<div») | Texto plano: «La erudición, la fuerza intelectual y la capacidad para la síntesis de su autor dan como r…» |
| 9E81969A | Historia de Mexico | Lucas Alaman | Sinopsis con HTML («<div») | Texto plano: «This work has been selected by scholars as being culturally important, and is part of the …» |
| F49DD80C | Historia económica general de México: de la colonia a nuestros días | Sandra Kuntz Ficker | Sinopsis con HTML («<div») | Texto plano: «Esta obra es el resultado de un proyecto auspiciado por la Secretaría de Economía y realiz…» |
| 5C2C8E19 | Historia pensamiento filosofico/cientifico, Vol. 2 | Giovanni Reale, Dario Antiseri | Sinopsis con HTML («<div») | Texto plano: «Uno de los manuales mas completos de la historia de la filosofia y de la ciencia. Se ofrec…» |
| 98C41125 | Hit Refresh: The Quest to Rediscover Microsoft's Soul and Imagine a Better Future for Everyone | Satya Nadella, Greg Shaw, Jill Tracie Nichols | Sinopsis con HTML («<p») | Texto plano: «“At the core, Hit Refresh, is about us humans and the unique quality we call empathy, whic…» |
| DE410891 | Hitler: Ascent 1889-1939 | Volker Ullrich | Sinopsis con HTML («<b») | Texto plano: «A major new biography an extraordinary, penetrating study of the man who has become the pe…» |
| AD726DDC | How Big Things Get Done: The Surprising Factors That Determine the Fate of Every Project, from Home Renovatio… | Bent Flyvbjerg, Dan Gardner | Sinopsis con HTML («<b») | Texto plano: «The secrets to successfully planning and delivering projects on any scale from home renova…» |
| 591BCB45 | How Finance Works: The HBR Guide to Thinking Smart About the Numbers | Mihir Desai | Sinopsis con HTML («<p») | Texto plano: «Based on a popular class taught by a Harvard Business School professor. If you're not a nu…» |
| D78A73BA | How Google Works | Eric Schmidt | Sinopsis con HTML («</br») | Texto plano: «Google Executive Chairman and ex-CEO Eric Schmidt and former SVP of Products Jonathan Rose…» |
| A2AF4A6E | How the Other Half Banks: Exclusion, Exploitation, and the Threat to Democracy | Mehrsa Baradaran | Sinopsis con HTML («<p») | Texto plano: «The United States has two separate banking systems today—one serving the well-to-do and an…» |
| 2A12E97A | How the World Really Works | Vaclav Smil | Sinopsis con HTML («<p») | Texto plano: «'There is no author whose books I look forward to more than Vaclav Smil' Bill Gates_______…» |
| A88D7D8E | How to Build a Dinosaur: The New Science of Reverse Evolution | James Gorman | Sinopsis con HTML («<p») | Texto plano: «A world-renowned paleontologist reveals groundbreaking science that trumps science fiction…» |
| 19141C77 | How to Change Your Mind: What the New Science of Psychedelics Teaches Us About Consciousness, Dying, Addictio… | Michael Pollan | Sinopsis con HTML («<b») | Texto plano: «A brilliant and brave investigation by Michael Pollan, author of five New York Times best …» |
| F0EEF51C | How to Measure Anything | Douglas W. Hubbard | Sinopsis con HTML («<p») | Texto plano: «Now updated with new measurement methods and new examples, How to Measure Anything shows m…» |
| 9CC46318 | How to Not Die Alone: The Surprising Science That Will Help You Find Love | Logan Ury | Sinopsis con HTML («<b») | Texto plano: «A funny and practical guide to help you find, build, and keep the relationship of your dre…» |
| F144A10F | How to Spot a Fascist | Umberto Eco | Sinopsis con HTML («<div») | Texto plano: «We are here to remember what happened and to declare solemnly that ‘they’ must never do it…» |
| 27E7FDE5 | How to Trade in Stocks | Jesse Livermore | Sinopsis con HTML («<p») | Texto plano: «The Success Secrets of a Stock Market Legend Jesse Livermore was a loner, an individualist…» |
| 622D6767 | How to Win Friends and Influence People | Dale Carnegie | Sinopsis con HTML («<p») | Texto plano: «Updated in 2022 for today’s readers, Dale Carnegie’s timeless bestseller How to Win Friend…» |
| AAAD1A5C | How We Got to Now: Six Innovations That Made the Modern World | Steven Johnson | Sinopsis con HTML («<p») | Texto plano: «From the New York Times–bestselling author of Where Good Ideas Come From and Extra Life, a…» |
| 3BABD608 | How Will You Measure Your Life? (Harvard Business Review Classics) | Clayton M. Christensen | Sinopsis con HTML («<p») | Texto plano: «In the spring of 2010, Harvard Business School’s graduating class asked HBS professor Clay…» |
| B37E8066 | Humor, Seriously: Why Humor Is a Secret Weapon in Business and Life (And how anyone can harness it. Even you.) | Jennifer Aaker, Naomi Bagdonas | Sinopsis con HTML («<b») | Texto plano: «Anyone even you! can learn how to harness the power of humor in business (and life), based…» |
| 7918C405 | I See Satan Fall Like Lightning | Rene Girard, James G. Williams | Sinopsis con HTML («<p») | Texto plano: «Rene Girard holds up the gospels as a mirror to reflect our broken humanity and, in the sa…» |
| EE2CCE75 | If You're an Egalitarian, How Come You're So Rich? | G. A. Cohen | Sinopsis con HTML («<div») | Texto plano: «This book presents G. A. Cohen's Gifford Lectures, delivered at the University of Edinburg…» |
| 07D3F4A0 | Impact Mapping: Making a Big Impact With Software Products and Projects | Gojko Adzic | Sinopsis con HTML («<p») | Texto plano: «Software is everywhere today, but countless software products and projects die a slow deat…» |
| 0C3C1086 | Impromptu: Amplifying Our Humanity Through AI | Reid Hoffman | Sinopsis con HTML («<p») | Texto plano: «Impromptu: Amplifying Our Humanity Through AI, written by Reid Hoffman with GPT-4, offers …» |
| 001CAC76 | In Search of Excellence: Lessons From America's Best-Run Companies | Thomas J. Peters, Robert H. Waterman\| Jr. | Sinopsis con HTML («<p») | Texto plano: «The "Greatest Business Book of All Time" (Bloomsbury UK), In Search of Excellence has long…» |
| DF5D32C6 | Influence: The Psychology of Persuasion | Robert B. Cialdini\| Phd | Sinopsis con HTML («<p») | Texto plano: «The foundational and wildly popular go-to resource for influence and persuasion—a renowned…» |
| 9341E028 | Innovation Prowess Leadership Strategies for Accelerating Growth | George S. Day | Sinopsis con HTML («<div») | Texto plano: «A framework for achieving superior rates of organic growth Achieving superior growth throu…» |
| B50CCA79 | Inside the Mind of the Shopper: The Science of Retailing | Herb Sorensen | Sinopsis con HTML («<p») | Texto plano: «World-Renowned Shopper Scientist Dr. Herb Sorensen Reveals: How Today’s Shoppers Think, Be…» |
| D2A1751F | INSPIRED: How to Create Tech Products Customers Love | Marty Cagan | Sinopsis con HTML («<p») | Texto plano: «How do today s most successful tech companies Amazon, Google, Facebook, Netflix, Tesla des…» |
| C49DB19B | Instant Creativity: Simple Techniques to Ignite Innovation & Problem Solving | Brian Clegg, Paul Birch | Sinopsis con HTML («<p») | Texto plano: «Instant Creativity is a collection of tried and tested techniques to encourage individuals…» |
| 1F9FABCB | Introducción a la ciencia I. Ciencias Físicas | Isaac Asimov | Sinopsis con HTML («<em») | Texto plano: «Nueva Guía Asimov de la ciencia es un libro publicado en dos volúmenes donde Asimov hace u…» |
| 4092C9F0 | Introducción a la ciencia II. Ciencias Biológicas | Isaac Asimov | Sinopsis con HTML («<em») | Texto plano: «Nueva Guía Asimov de la ciencia es un libro publicado en dos volúmenes donde Asimov hace u…» |
| F8DD156E | Investing 101 | Michele Cagan | Sinopsis con HTML («<p») | Texto plano: «A crash course in managing personal wealth! Too often, textbooks turn the noteworthy detai…» |
| CD66486B | JFK: Coming of Age in the American Century, 1917-1956 | Fredrik Logevall | Sinopsis con HTML («<p») | Texto plano: «A Pulitzer Prize-winning historian takes us as close as we have ever been to the real John…» |
| AB82FA90 | Keeping Up With the Quants: Your Guide to Understanding and Using Analytics | Thomas H. Davenport, Jinho Kim | Sinopsis con HTML («<p») | Texto plano: «Why Everyone Needs Analytical SkillsWelcome to the age of data. No matter your interests (…» |
| ECFF67A3 | Key Business Analytics: The 60+ Tools Every Manager Needs to Turn Data Into Insights | Bernard Marr | Sinopsis con HTML («<p») | Texto plano: «Key Business Analytics will help managers apply tools to turn data into insights that help…» |
| 9C426DCA | Know Thyself | Stephen M Fleming | Sinopsis con HTML («<b») | Texto plano: «The surprising science of the human mind's greatest power: introspection It happens to eve…» |
| 784B18A2 | Kubark: Counterintelligence Interrogation | Central Intelligence Agency (cia) Staff | Sinopsis con HTML («<div») | Texto plano: «The CIA's one-and-only official interrogation manual was published in 1963 and has recentl…» |
| 8D338D76 | La Biblioteca de la Medianoche | Matt Haig | Sinopsis con HTML («<p») | Texto plano: ««Entre la vida y la muerte hay una biblioteca. Y los estantes de esa biblioteca son infini…» |
| DC4DBA51 | La canción de Aquiles | Madeline Miller | Sinopsis con HTML («<p») | Texto plano: «El joven príncipe Patroclo mata por accidente a un muchacho. Repudiado por su padre, es ex…» |
| D51B3472 | La Casa En El Confin De La Tierra | William H. Hodgson | Sinopsis con HTML («<p») | Texto plano: «Un hombre solitario vive con su hermana en una enorme casa situada en medio del campo y co…» |
| FA4C3CB7 | La Castañeda | Cristina Rivera Garza | Sinopsis con HTML («<P») | Texto plano: «La Castañeda fue un hospital, una cárcel apenas disfrazada; una última oportunidad. Para a…» |
| 137EC156 | La conciencia contada por un sapiens a un neandertal | Juan José Millás, Juan Luis Arsuaga | Sinopsis con HTML («<p») | Texto plano: «EL FENÓMENO LITERARIO DE LOS ÚLTIMOS AÑOS Vuelve el tándem más exitoso para abordar el may…» |
| 8BADDBCA | La conjura de los necios | John Kennedy Toole | Sinopsis con HTML («<p») | Texto plano: «La conjura de los necios es una disparatada, ácida e inteligentísima novela. Pero no sólo …» |
| 6A897902 | La democracia en América | Alexis de Tocqueville | Sinopsis con HTML («<i») | Texto plano: «Pocos libros han ejercido influencia tan notable en nuestro pensamiento constitucional y p…» |
| 74074A12 | La empresa E-Myth | Michael E. Gerber | Sinopsis con HTML («<div») | Texto plano: «A mediados de la década de los 80, Michael E. Gerber publicó El mito revisado , del cual s…» |
| F9EF7C75 | La gran historia de todo | David Christian | Sinopsis con HTML («<span») | Texto plano: «David Christian, el creador de la «big history», de la «gran historia» que enlaza la evolu…» |
| 0A59E9C1 | La guerra es una estafa | Smedley D. Butler | Sinopsis con HTML («<p») | Texto plano: «Célebre obra de Smedley Butler (1881-1940), Mayor General del Cuerpo de Infantería de Mari…» |
| F3BC44DD | La Hora de las Brujas | Anne Rice | Sinopsis con HTML («<p») | Texto plano: «Rowan Mayfair, una bella neurocirujana consciente de sus poderes especiales, encuentra a u…» |
| 4B339212 | La montaña mágica | Thomas Mann | Sinopsis con HTML («<p») | Texto plano: «La montaña mágica ( Der Zauberberg , en el original alemán) es una novela de Thomas Mann q…» |
| 19FBCD6A | La noche de Tlatelolco | Elena Poniatowska | Sinopsis con HTML («<p») | Texto plano: «La noche de Tlatelolco es el libro más popular sobre el movimiento estudiantil del 68 en M…» |
| 07A8A32A | La presentación de la persona en la vida cotidiana | Erving Goffman | Sinopsis con HTML («<p») | Texto plano: «La presentación de la persona en la vida cotidiana describe en detalle una perspectiva soc…» |
| 60D26AE4 | Las virtudes burguesas. Ética para la era del comercio | Deirdre N. McCloskey | Sinopsis con HTML («&#…») | Texto plano: «Esta obra pretende explorar el impacto econ mico y social del capitalismo en la vida moral…» |
| 3CE500D2 | Leadership Strategy and Tactics | Jocko Willink | Sinopsis con HTML («<p») | Texto plano: «The ultimate guide on leadership from the #1 New York Times bestselling co-author of Extre…» |
| A0CDA108 | Lean Software Development: An Agile Toolkit: An Agile Toolkit | Mary Poppendieck, Tom Poppendieck | Sinopsis con HTML («<p») | Texto plano: «Lean Software Development: An Agile Toolkit Adapting agile practices to your development o…» |
| EE4CE0BC | Learning Agile: Understanding Scrum, XP, Lean, and Kanban | Andrew Stellman, Jennifer Greene | Sinopsis con HTML («<p») | Texto plano: «Learning Agile is a comprehensive guide to the most popular agile methods, written in a li…» |
| B85D1B63 | Learning Python | Mark Lutz, David Ascher | Sinopsis con HTML («<p») | Texto plano: «Portable, powerful, and a breeze to use, Python is the popular open source object-oriented…» |
| 04709747 | Learning R: A Step-By-Step Function Guide to Data Analysis | Richard Cotton | Sinopsis con HTML («<p») | Texto plano: «Learn how to perform data analysis with the R language and software environment, even if y…» |
| 4D3ABC3B | Leonardo da Vinci | Walter Isaacson | Sinopsis con HTML («<p») | Texto plano: «El aclamado autor de los best sellers Steve Jobs y Einstein nos vuelve a cautivar con la v…» |
| 60295A7E | Libertad real para todos: qué puede justificar al capitalismo (si hay algo que pueda hacerlo) | Philippe Van Parijs | Sinopsis con HTML («<p») | Texto plano: «Este libro esta basado en dos premisas esenciales. Uno: nuestras sociedades capitalistas e…» |
| 4A92A179 | Lights Out | Thomas Gryta | Sinopsis con HTML («<B») | Texto plano: «How could General Electric perhaps America's most iconic corporation suffer such a swift a…» |
| 3780C2BE | Living With Complexity | Donald A. Norman | Sinopsis con HTML («<p») | Texto plano: «If only today’s technology were simpler! It’s the universal lament, but it’s wrong. We don…» |
| 52BD4620 | Loose-Leaf for Essentials of Negotiation | Roy J. Lewicki, Bruce Barry, David M. Saunders | Sinopsis con HTML («<p») | Texto plano: «Essentials of Negotiation, 7e is a condensed version of the main text, Negotiation, 8e. It…» |
| E61D4DCC | Los alquimistas | Neil Irwin | Sinopsis con HTML («<div») | Texto plano: «Cuando las primeras grietas se hicieron visibles para todos, en agosto de 2007, empezamos …» |
| 5ABDF4B4 | Los orígenes del totalitarismo | Hannah Arendt | Sinopsis con HTML («<br/») | Texto plano: «Los totalitarismos han constituido un fenómeno que no se podrá soslayar siempre que se qui…» |
| 00E9F55E | Los primeros 90 días | Michael D. Watkins | Sinopsis con HTML («<p») | Texto plano: «Más de 1.500.000 ejemplares vendidos. Uno de los 100 libros de empresa más vendidos de tod…» |
| CE16C90F | Lost Connections | Johann Hari | Sinopsis con HTML («<p») | Texto plano: «From the New York Times best-selling author of Chasing the Scream , a radically new way of…» |
| 0DBDBD3E | Machine Learning With Python Cookbook: Practical Solutions From Preprocessing to Deep Learning | Chris Albon | Sinopsis con HTML («<p») | Texto plano: «This practical guide provides nearly 200 self-contained recipes to help you solve machine …» |
| 9A3B23C9 | Made in America | Sam Walton | Sinopsis con HTML («<P») | Texto plano: «"Es una historia sobre el espíritu empresarial, el riesgo, y el trabajo duro, y sobre sabe…» |
| 0A3345A3 | Made to Stick | Chip Heath | Sinopsis con HTML («<p») | Texto plano: «BONUS: This edition contains an excerpt from Chip Heath and Dan Heath's Switch . Mark Twai…» |
| BA8AB133 | Main Street Millionaire: How to Make Extraordinary Wealth Buying Ordinary Businesses | Codie Sanchez | Sinopsis con HTML («<b») | Texto plano: «Rich people know a secret. In this book, former Wall Street investor Codie Sanchez pulls b…» |
| EF11AECA | Making Great Strategy: Arguing for Organizational Advantage | Glenn R. Carroll, Jesper B. Sørensen | Sinopsis con HTML («<p») | Texto plano: «Making strategy requires undertaking major—often irreversible—decisions aimed at long-term…» |
| 24E613C2 | Making Hispanics: How Activists, Bureaucrats, and Media Constructed a New American | G. Cristina Mora | Sinopsis con HTML («<p») | Texto plano: «How did Puerto Ricans, Mexicans, and Cubans become known as “Hispanics” and “Latinos” in t…» |
| 2B3DB0BA | Making Things Happen | Scott Berkun | Sinopsis con HTML («<p») | Texto plano: «In the updated edition of this critically acclaimed and bestselling book, Microsoft inside…» |
| EC07EC81 | Making Things Happen: Mastering Project Management | Scott Berkun | Sinopsis con HTML («<p») | Texto plano: «In the updated edition of this critically acclaimed and bestselling book, Microsoft projec…» |
| 32687837 | Making Work Visible | Dominica DeGrandis | Sinopsis con HTML («&#…») | Texto plano: «Today's IT workers are drowning in nonstop requests for time, days filled to the brim with…» |
| 290B0E6F | Man's Search for Meaning | Viktor Frankl | Sinopsis con HTML («<p») | Texto plano: «Psychiatrist Viktor Frankl's memoir has riveted generations of readers with its descriptio…» |
| 95ED1D03 | Manage Your Day-To-Day: Build Your Routine, Find Your Focus, and Sharpen Your Creative Mind | Jocelyn K. Glei (editor), Fred Stella, Laural Merlington, Scott Belsky | Sinopsis con HTML («<p») | Texto plano: «Are you overextended, over-distracted, and overwhelmed? Do you work at a breakneck pace al…» |
| 744C802C | Management | Peter Drucker | Sinopsis con HTML («<div») | Texto plano: «In this classic text, Peter Drucker studies how modern-day managers, whether in business o…» |
| E980F289 | Management 3.0: Leading Agile Developers, Developing Agile Leaders | Jurgen Appelo | Sinopsis con HTML («<p») | Texto plano: «In many organizations, management is the biggest obstacle to successful Agile development.…» |
| D712E316 | Management 3.0; Leading Agile Developers, Developing Agile Leaders | Jurgen Appelo | Sinopsis con HTML («<div») | Texto plano: «Review “ I don’t care for cookbooks, as in ‘5 steps to success at whatever.’ I like books …» |
| 4ABBDDE7 | Management Control Systems | Robert Anthony, Vijay Govindarajan | Sinopsis con HTML («<div») | Texto plano: «Management Control Systems helps students to develop the insight and analytical skills req…» |
| AD296F24 | Managing for Results | Peter F. Drucker | Sinopsis con HTML («<div») | Texto plano: «Review The pre-eminent management thinker of our time.' Harvard Business Review ...it woul…» |
| 6319B24C | Managing Oneself | Peter Ferdinand Drucker | Sinopsis con HTML («<p») | Texto plano: «We live in an age of unprecedented opportunity: with ambition, drive, and talent, you can …» |
| 3B99F518 | Maniac | Benjamín Labatut | Sinopsis con HTML («<div») | Texto plano: «Una novela vertiginosa sobre los límites del pensamiento y los delirios de la razón. Un in…» |
| 83FC88C6 | Mastering Bitcoin | Andreas M. Antonopoulos | Sinopsis con HTML («<p») | Texto plano: «Join the technological revolution that's taking the financial world by storm. Mastering Bi…» |
| 4C486B8F | Maxwell 2in1 (Developing the Leader W/in You/Developing Leaders Around You) | John C. Maxwell | Sinopsis con HTML («<p») | Texto plano: «This edition offers tremendous value as its two-books-in-one. So you get the benefit of tw…» |
| 883751FF | McKinsey Mind | Ethan M. Rasiel, Paul N. Friga | Sinopsis con HTML («<p») | Texto plano: «The groundbreaking follow-up to the international bestseller­­a hands-on guide to putting …» |
| D901DCD1 | Measure What Matters: How Google, Bono, and the Gates Foundation Rock the World With OKRs | John Doerr | Sinopsis con HTML («<div») | Texto plano: «** #1 New York Times Bestseller Legendary venture capitalist John Doerr reveals how the go…» |
| 5295CAE3 | Meditations | Marcus Aurelius | Sinopsis con HTML («<p») | Texto plano: «Meditations is a series of personal writings by Marcus Aurelius, Roman Emperor 161–180 CE,…» |
| 0CFAD30F | Mephistopheles: The Devil in the Modern World | Jeffrey Burton Russell | Sinopsis con HTML («<p») | Texto plano: «Mephistopheles is the fourth and final volume of a critically acclaimed history of the con…» |
| A92E0C2F | Meridiano de Sangre | Cormac McCarthy | Sinopsis con HTML («<div») | Texto plano: «Una impresionante e imaginativa fábula moral acerca de la naturaleza de la violencia y la …» |
| E8E3FCF3 | Mexico as I Saw It | Alec-Tweedie | Sinopsis con HTML («<p») | Texto plano: «This work has been selected by scholars as being culturally important, and is part of the …» |
| 86B16782 | Mind Fixers | Anne Harrington | Sinopsis con HTML («<p») | Texto plano: «Mind Fixers tells the history of psychiatry's quest to understand the biological basis of …» |
| F6BD860D | Mindset: The New Psychology of Success (Updated Edition) | Carol S. Dweck | Sinopsis con HTML («<b») | Texto plano: «Now updated with new research the book that has changed millions of lives After decades of…» |
| 9821E031 | More Damned Lies and Statistics: How Numbers Confuse Public Issues | Joel Best | Sinopsis con HTML («<div») | Texto plano: «In this sequel to the acclaimed Damned Lies and Statistics, which the Boston Globe said "d…» |
| 97456A84 | My Country Right or Left 1940-1943 | George Orwell, Sonia Orwell, Ian Angus | Sinopsis con HTML («<div») | Texto plano: «Considering that much of his life was spent in poverty and ill health, it is something of …» |
| 5F77159F | Mysteries: An Investigation Into the Occult, the Paranormal, and the Supernatural | Colin Wilson | Sinopsis con HTML («<p») | Texto plano: «The acclaimed author of The Occult presents a groundbreaking theory of unexplained phenome…» |
| 7071C7D8 | Naked Statistics: Stripping the Dread From the Data | Charles Wheelan | Sinopsis con HTML («<p») | Texto plano: «A New York Times bestseller "Brilliant, funny…the best math teacher you never had. " —San …» |
| 09C5819D | Never Split the Difference: Negotiating as if Your Life Depended on It | Chris Voss | Sinopsis con HTML («<div») | Texto plano: «A former international hostage negotiator for the FBI offers a new, field-tested approach …» |
| BE5B559A | Night-Side of Nature Or, Ghosts and Ghost-Seers | Catherine Crowe | Sinopsis con HTML («<div») | Texto plano: «A nineteenth century British novelist examines the evidence for apparitions, precognition,…» |
| 82BC1D6C | No More Mr Nice Guy: A Proven Plan for Getting What You Want in Love, Sex, and Life | Robert A. Glover | Sinopsis con HTML («<p») | Texto plano: «Originally published as an e-book that became a controversial media phenomenon, No More Mr…» |
| D84AED31 | No pienses en un elefante: Lenguaje y debate político | George Lakoff | Sinopsis con HTML («<p») | Texto plano: «Las palabras no son inocentes. Puede que aún menos de lo que pensábamos. La palabra «elefa…» |
| 8A963950 | No Rules Rules: Netflix and the Culture of Reinvention | Reed Hastings, Erin Meyer | Sinopsis con HTML («<p») | Texto plano: «The New York Times **bestseller Shortlisted for the 2020 Financial Times McKinsey Business…» |
| 643666BF | Nonviolent Communication: A Language of Life: Life-Changing Tools for Healthy Relationships (Nonviolent Commu… | Marshall B. Rosenberg | Sinopsis con HTML («<div») | Texto plano: «The latest edition of the communication guide that has sold more than 1,000,000 copies An …» |
| 262CE84F | Noticias De Mexico; | Joaquin Garcia Icazbalceta, Francisco Sedano, V P de A | Sinopsis con HTML («<p») | Texto plano: «This work has been selected by scholars as being culturally important, and is part of the …» |
| 32820B9C | Now I Know: The Revealing Stories Behind the World's Most Interesting Facts | Dan Lewis | Sinopsis con HTML («<p») | Texto plano: «Covering 100 outrageous topics, Now I Know is the ultimate challenge for any know-it-all w…» |
| D0A9DC18 | Nudge: Improving Decisions About Health, Wealth, and Happiness | Richard H. Thaler, Cass R. Sunstein | Sinopsis con HTML («<p») | Texto plano: «Now available: Nudge: The Final EditionThe original edition of the multimillion-copy New Y…» |
| 5B4AF32D | Nuestra parte de noche | Mariana Enriquez | Sinopsis con HTML («<div») | Texto plano: «Un padre y un hijo atraviesan Argentina por carretera, desde Buenos Aires hacia las catara…» |
| BB0E8AB7 | Numbers Don't Lie: 71 Things You Need to Know About the World | Vaclav Smil | Sinopsis con HTML («<p») | Texto plano: «'My favourite author has done it again. Numbers Don't Lie is by far his most accessible bo…» |
| F4051B40 | Occultism and Modern Science | T. Konstantin Oesterreich | Sinopsis con HTML («<p») | Texto plano: «Traugott Konstantin Oesterreich (1880–1949) was a German professor of philosophy and an ex…» |
| D416B52B | Occultism and Modern Science: The Proper Philosophical Consequences | Traugott Konstantin Oesterreich | Sinopsis con HTML («<p») | Texto plano: «In 1921, when the second edition of Der Okkultismus Im Modernen Weltbild was translated fr…» |
| DCFA630E | Occultism for Beginners | William H. Dower | Sinopsis con HTML («<p») | Texto plano: «Excerpt from Occultism for Beginners In that reside all Sound, Number, Color, and Form - E…» |
| 27B500C2 | On Grand Strategy | John Lewis Gaddis | Sinopsis con HTML («<div») | Texto plano: «A master class in strategic thinking, distilled from the legendary program the author has …» |
| 51817998 | On Guard: Defending Your Faith With Reason and Precision | William Lane Craig | Sinopsis con HTML («<p») | Texto plano: «Renowned scholar William Lane Craig offers a readable, rich training manual for defending …» |
| 15B4B658 | On Human Nature | Edward O. Wilson | Sinopsis con HTML («<div») | Texto plano: «In his new preface E. O. Wilson reflects on how he came to write this book: how The Insect…» |
| DDD2C5FB | On Savage Shores: How Indigenous Americans Discovered Europe | Caroline Dodds Pennock | Sinopsis con HTML («<b») | Texto plano: «A landmark work of narrative history that shatters our previous Eurocentric understanding …» |
| 8AC04E5B | Organizational Behavior: Managing People and Organizations | Ricky W. Griffin | Sinopsis con HTML («<p») | Texto plano: «Prepare to Think and Act like a manager with the powerful insights, solid concepts, and re…» |
| 6AF55A28 | Ortodoxia | G.k Chesterton | Sinopsis con HTML («<p») | Texto plano: «Esta nueva traducción de la principal obra de Chesterton, sin crítica alguna a las realiza…» |
| 98BBA7DC | Outliers | Malcolm Gladwell | Sinopsis con HTML («<p») | Texto plano: «There is a story that is usually told about extremely successful people, a story that focu…» |
| 1C4CAE80 | Outlive: The Science and Art of Longevity | Peter Attia, Bill Gifford | Sinopsis con HTML («<div») | Texto plano: «A groundbreaking manifesto on living better and longer that challenges the conventional me…» |
| 29696284 | Pensar en sistemas | Donella Meadows | Sinopsis con HTML («<p») | Texto plano: «En los años posteriores a su papel como autora principal del bestseller internacional, Lím…» |
| 8ABE3E26 | Permission Marketing | Seth Godin | Sinopsis con HTML («<p») | Texto plano: «Whether it is the TV commercial that breaks into our favourite programme or the telemarket…» |
| 36CFAFEE | Peter Drucker on the Profession of Management | Peter Ferdinand Drucker | Sinopsis con HTML («<div») | Texto plano: «For nearly half a century, Peter Drucker has inspired and educated managers--and influence…» |
| E2DDEC9B | Pieces of the Action | Vannevar Bush | Sinopsis con HTML («<div») | Texto plano: «An inside account of one of the most innovative R D ecosystems of the 20th century, from t…» |
| 855B9E5B | Playing to Win: How Strategy Really Works | A. G. Lafley, Roger L. Martin | Sinopsis con HTML («<div») | Texto plano: «Are you just playing—or playing to win ? Strategy is not complex. But it is hard. It’s har…» |
| 449F6D9E | Poor Charlie's Almanack | Charles T. Munger | Sinopsis con HTML («<p») | Texto plano: «From the legendary vice-chairman of Berkshire Hathaway, lessons in investment strategy, ph…» |
| 19E5E687 | Poor Charlie's Almanack: The Wit and Wisdom of Charles T Munger | Charles T. Munger | Sinopsis con HTML («<div») | Texto plano: «Poor Charlie's Almanack contains the wit and wisdom of Charlie Munger: his talks, lectures…» |
| 327D8DAB | Poor Charlie’s Almanack: The Essential Wit and Wisdom of Charles T. Munger | Charles T. Munger, Peter D. Kaufman, Warren Buffett, John Collison | Sinopsis con HTML («<p») | Texto plano: «From the legendary vice-chairman of Berkshire Hathaway, lessons in investment strategy, ph…» |
| F5FAC58A | Possession Demoniacal and Other | Traugott Konstantin Oesterreich | Sinopsis con HTML («<div») | Texto plano: «Book by Oesterreich, Traugott Konstantin…» |
| DAD310B8 | Post Corona: From Crisis to Opportunity | Scott Galloway | Sinopsis con HTML («<b») | Texto plano: «"This is as good an analysis as you could wish to read." —The Financial Times From bestsel…» |
| BEB6AA12 | Power: Why Some People Have Itand Others Don't | Jeffrey Pfeffer | Sinopsis con HTML («<div») | Texto plano: «SUMMARY: Although much has been written about how to make better decisions, a decision by …» |
| FD854FD6 | Practical Occultism | H P Blavatsky | Sinopsis con HTML («<p») | Texto plano: «Practical Occultism is a book written by Helena Petrovna Blavatsky, the founder of Theosop…» |
| DC9896AB | Practical Statistics for Data Scientists: 50+ Essential Concepts Using R and Python | Peter Bruce, Peter C. Bruce, Andrew Bruce, Peter Gedeck | Sinopsis con HTML («<p») | Texto plano: «Statistical methods are a key part of data science, yet few data scientists have formal st…» |
| 48F570EB | Practical Tableau: 100 Tips, Tutorials, and Strategies From a Tableau Zen Master | Ryan Sleeper | Sinopsis con HTML («<div») | Texto plano: «Whether you have some experience with Tableau software or are just getting started, this m…» |
| EB38C895 | Pre-suasión: Un método revolucionario para influir y persuadir | Robert Cialdini | Sinopsis con HTML («<div») | Texto plano: «Un método revolucionario para influir y persuadir. La persuasión es una habilidad impresci…» |
| 2B65300C | Principles | Ray Dalio | Sinopsis con HTML («<p») | Texto plano: «#1 New York Times Bestseller “Significant...The book is both instructive and surprisingly …» |
| CB63E9B6 | Problemas de legitimación en el capitalismo tardío | Jürgen Habermas | Sinopsis con HTML («<p») | Texto plano: «El autor emprende en esta obra un análisis de los fenómenos producidos por el capitalismo …» |
| 27B3E671 | Project to Product: How to Survive and Thrive in the Age of Digital Disruption With the Flow Framework | Mik Kersten | Sinopsis con HTML («<p») | Texto plano: «In the Age of Software, will your business dominate and maintain relevance--or will it bec…» |
| 3796A80F | Protestantes, liberales y francmasones: Sociedades de ideas y modernidad en América Latina siglo XIX | Jean Pierre Bastian | Sinopsis con HTML («<div») | Texto plano: «La historia del liberalismo como ideología fundadora de nuestro continente se remonta hast…» |
| CC69711E | Protocols | Andrew D. Huberman | Sinopsis con HTML («<div») | Texto plano: «In Protocols, Dr Andrew Huberman introduces simple, science-based practices that can subst…» |
| 4DCFC784 | Psych | Paul Bloom | Sinopsis con HTML («<p») | Texto plano: «A Next Big Idea Club Must-Read A compelling and accessible new perspective on the modern s…» |
| 6A0804A0 | Python Data Science Handbook | Jake VanderPlas | Sinopsis con HTML («<p») | Texto plano: «Python is a first-class tool for many researchers, primarily because of its libraries for …» |
| 72041AC8 | Quest for Community | Robert Nisbet | Sinopsis con HTML («<p») | Texto plano: «One of the leading thinkers to emerge in the postwar conservative intellectual revival was…» |
| 9FD96624 | R Cookbook: Proven Recipes for Data Analysis, Statistics, and Graphics | Paul Teetor | Sinopsis con HTML («<p») | Texto plano: «With more than 200 practical recipes, this book helps you perform data analysis with R qui…» |
| EC5F7122 | R in a Nutshell | Joseph Adler | Sinopsis con HTML («<p») | Texto plano: «If you’re considering R for statistical computing and data visualization, this book provid…» |
| EB32F978 | Radical Candor | Kim Scott | Sinopsis con HTML («<p») | Texto plano: «Now a New York Times bestseller "I raced through Radical Candor It's thrilling to learn a …» |
| 7B4A6B41 | Range: Why Generalists Triumph in a Specialized World | David Epstein | Sinopsis con HTML («<b») | Texto plano: «"Urgent and important. . . an essential read for bosses, parents, coaches, and anyone who …» |
| AC56A9CA | Real Freedom for All: What | Philippe Van Parijs | Sinopsis con HTML («<p») | Texto plano: «Capitalist societies are full of unacceptable inequalities. Freedom is of paramount import…» |
| 48E24EAF | Reflections on the Revolution in Europe: Immigration, Islam and the West | Christopher Caldwell | Sinopsis con HTML («<p») | Texto plano: «Why has Europe's half-century of mass immigration failed to produce anything resembling th…» |
| 3F27B282 | Reglas del desorden: Habitar la metropoli | Emilio Duhau, Angela Giglia | Sinopsis con HTML («<p») | Texto plano: «Hay quienes piensan que en una metrópoli como la Ciudad de México ya no es posible encontr…» |
| DC072E3F | Reglas para un caballero | Ethan Hawke | Sinopsis con HTML («<div») | Texto plano: «NUNCA TE ANUNCIES COMO UN CABALLERO; SIMPLEMENTE, COMPÓRTATE COMO TAL. Un noble caballero,…» |
| 2C966AC4 | Relatos inquietantes para chicos valientes | Erckmann-Chatrian, William F. Harvey, M. R. James, Charles Nodier, Hugh Walpole, Edward G… | Sinopsis con HTML («<p») | Texto plano: «Quizá este libro no debería haber caído en tus manos. Aún estás a tiempo. No te dejes enga…» |
| CD178567 | Reverse Innovation: Create Far From Home, Win Everywhere | Vijay Govindarajan, Chris Trimble, Indra K. Nooyi | Sinopsis con HTML («<p») | Texto plano: «A New York Times , Wall Street Journal , USA Today , Amazon Bestseller Reverse Innovation …» |
| 69E3D0B9 | Roald Dahl's Book of Ghost Stories | Roald Dahl | Sinopsis con HTML («<p») | Texto plano: «Who better to investigate the literary spirit world than that supreme connoisseur of the u…» |
| 6F43A56F | Running Lean: Iterate from Plan A to a Plan That Works | Ash Maurya | Sinopsis con HTML («<div») | Texto plano: «We live in an age of unparalleled opportunity for innovation. We re building more products…» |
| F3169B15 | Russia Against Napoleon: The Battle for Europe, 1807 to 1814 | Dominic Lieven | Sinopsis con HTML («<p») | Texto plano: «'A compulsive page-turner ... a triumph of brilliant storytelling ... an instant classic t…» |
| 8EDD68D8 | SAFe 5.0 Distilled: Achieving Business Agility with the Scaled Agile Framework | Richard Knaster, Dean Leffingwell | Sinopsis con HTML («<span») | Texto plano: «SAFe® 5.0: The World's Leading Framework for Business Agility "Those who master large-scal…» |
| 0112828A | Sam Walton: Made in America | Sam Walton, John Huey | Sinopsis con HTML («<p») | Texto plano: «"Wise and inspiring autobiography... Walton tells his quietly fantastic story with convict…» |
| 110ED3E6 | Same as Ever: A Guide to What Never Changes | Morgan Housel | Sinopsis con HTML («<b») | Texto plano: «Want to understand the changing world? Start with what stays the same. That s the amazing …» |
| E65C9B40 | Santa Anna of Mexico | Will Fowler | Sinopsis con HTML («<p») | Texto plano: «Antonio López de Santa Anna (1794–1876) is one of the most famous, and infamous, figures i…» |
| D63CF393 | Sapiens | Yuval Noah Harari | Sinopsis con HTML («<i») | Texto plano: «Hace 100.000 años al menos seis especies de humanos habitaban la Tierra. Hoy solo queda un…» |
| 80E385D1 | Scaling for Success: People Priorities for High-Growth Organizations | T. Brad Harris | Sinopsis con HTML («<p») | Texto plano: «Managing a high-growth organization requires both strategy and adaptability. Unfortunately…» |
| 0D12A030 | Scaling People: Tactics for Management and Company Building | Claire Hughes Johnson | Sinopsis con HTML («<p») | Texto plano: «From a Stripe and Google executive, a practical guide to company building and scaling the …» |
| 6B642C4A | Scaling Up | Verne Harnish | Sinopsis con HTML («<p») | Texto plano: «Winner of the 2015 International Book Awards for General Business Winner of the 2015 Natio…» |
| 36F0CED1 | Schopenhauer: On the Fourfold Root of the Principle of Sufficient Reason and Other Writings: Volume 4 | Arthur Schopenhauer, David E. Cartwright, Edward E. Erdmann, Christopher Janaway | Sinopsis con HTML («<p») | Texto plano: «This volume of new translations unites three shorter works by Arthur Schopenhauer that exp…» |
| EDEBADE0 | Schopenhauer: Parerga and Paralipomena: Volume 1: Short Philosophical Essays | Arthur Schopenhauer | Sinopsis con HTML («<p») | Texto plano: «With the publication of the Parerga and Paralipomena in 1851, there finally came some meas…» |
| 1A056AB5 | Scoring Points | Clive Humby | Sinopsis con HTML («<div») | Texto plano: «Scoring Points tells the dramatic story of how Tesco Clubcard was conceived, launched and …» |
| E6F6193E | Search Inside Yourself | Chade-Meng Tan | Sinopsis con HTML («<p») | Texto plano: «For the benefits of meditation to become widely accessible to humanity, it cannot just be …» |
| BA0A1E67 | Secrets of Sand Hill Road: Venture Capital and How to Get It | Scott Kupor | Sinopsis con HTML («<b») | Texto plano: «What are venture capitalists saying about your startup behind closed doors? And what can y…» |
| 0DF49009 | Seeing Like a State: How Certain Schemes to Improve the Human Condition Have Failed | James C. Scott | Sinopsis con HTML («<div») | Texto plano: «“Illuminating and beautifully written, this book calls into sharp relief the nature of the…» |
| F3D2B889 | Six Easy Pieces: Essentials of Physics Explained by Its Most Brilliant Teacher | Richard P. Feynman, Robert B. Leighton, Matthew Sands | Sinopsis con HTML («<p») | Texto plano: «Learn how to think like a physicist from a Nobel laureate and "one of the greatest minds o…» |
| 2E9384A1 | Skin in the Game: Hidden Asymmetries in Daily Life | Nassim Nicholas Taleb | Sinopsis con HTML («<b») | Texto plano: «From the New York Times bestselling author of The Black Swan, a bold new work that challen…» |
| 5E840DA3 | Slide:ology: The Art and Science of Creating Great Presentations | Nancy Duarte | Sinopsis con HTML («<div») | Texto plano: «No matter where you are on the organizational ladder, the odds are high that you've delive…» |
| BE91FC19 | Small Unit Leadership: A Commonsense Approach | Dandridge M. Malone | Sinopsis con HTML («<p») | Texto plano: «Required reading for all present and future leaders, this classic is for those who have to…» |
| 9332D100 | Smart and Gets Things Done: Joel Spolsky's Concise Guide to Finding the Best Technical Talent | Avram Joel Spolsky | Sinopsis con HTML («<div») | Texto plano: «A guide to attracting, recruiting, interviewing, and hiring the best technical talent. A c…» |
| 518BA692 | Smart Retail: Winning Ideas and Strategies From the Most Successful Retailers in the World | Richard Hammond | Sinopsis con HTML («<div») | Texto plano: «Smart Retail reveals what the most successful retailers in the world know and how you can …» |
| AE70352C | So Good They Can't Ignore You: Why Skills Trump Passion in the Quest for Work You Love | Cal Newport | Sinopsis con HTML («<p») | Texto plano: «In an unorthodox approach, Georgetown University professor Cal Newport debunks the long-he…» |
| 36F006FB | Society of Mind | Marvin Minsky | Sinopsis con HTML («<div») | Texto plano: «Marvin Minsky -- one of the fathers of computer science and cofounder of the Artificial In…» |
| 450E60D9 | Sociologia de La Religion | Max Weber | Sinopsis con HTML («<div») | Texto plano: «Entre los años 1903 y 1920 Max Weber centró sus investigaciones en el estudio de la religi…» |
| F36E4A65 | Somme | Peter Hart | Sinopsis con HTML («<p») | Texto plano: «One of the bloodiest battles of modern warfare a military tragedy that would come to defin…» |
| 43979F87 | SPIN Selling | Neil Rackham | Sinopsis con HTML («<div») | Texto plano: «The international bestseller that revolutionized high-end selling! Written by Neil Rackham…» |
| 4F440D4C | Sprint: How to Solve Big Problems and Test New Ideas in Just Five Days | Jake Knapp, John Zeratsky, Braden Kowitz, Dan Bittner | Sinopsis con HTML («<p») | Texto plano: «From inside Google Ventures, a unique five-day process for solving tough problems, proven …» |
| 82DCE8D1 | Staff Engineer: Leadership Beyond the Management Track | Will Larson | Sinopsis con HTML («<p») | Texto plano: «At most technology companies, you'll reach Senior Software Engineer, the career level for …» |
| 237A2EB9 | Startup CXO: A Field Guide to Scaling Up Your Company's Critical Functions and Teams | Matt Blumberg | Sinopsis con HTML («<p») | Texto plano: «One of the greatest challenges for startup teams is scaling because usually there's not a …» |
| 9010A58F | Statistics in a Nutshell | Sarah Boslaugh | Sinopsis con HTML («<p») | Texto plano: «Need to learn statistics for your job? Want help passing a statistics course? Statistics i…» |
| 84D60BF2 | Stealing Fire: How Silicon Valley, the Navy SEALs, and Maverick Scientists Are Revolutionizing the Way We Liv… | Steven Kotler, Jamie Wheal | Sinopsis con HTML («<p») | Texto plano: «National Bestseller CNBC and Strategy + Business Best Business Book of the Year It’s the b…» |
| 5BC24CB2 | Stealing the Corner Office: The Winning Career Strategies They'll Never Teach You in Business School | Brendan Reid | Sinopsis con HTML («<p») | Texto plano: «Stealing the Corner Office is mandatory reading for smart, hardworking managers who always…» |
| FEC84478 | Stop Doing That Sh*t | Gary John Bishop | Sinopsis con HTML («<p») | Texto plano: «From the author of the New York Times and international bestseller Unfu*k Yourself Gary Jo…» |
| 4A53BD5C | Storytelling With Data: A Data Visualization Guide for Business Professionals | cole nussbaumer knaflic | Sinopsis con HTML («<p») | Texto plano: «Don't simply show your data — tell a story with it! Storytelling with Data teaches you the…» |
| 25A62AB8 | Strategic Human Resources: Frameworks for General Managers | James N. Baron, David M. Kreps | Sinopsis con HTML («<div») | Texto plano: «Human Resources are the most important resource that a firm commands and should be regarde…» |
| B39452BD | Strategy Beyond the Hockey Stick: People, Probabilities, and Big Moves to Beat the Odds | Chris Bradley, Martin Hirt, Sven Smit | Sinopsis con HTML («<p») | Texto plano: «Beat the odds with a bold strategy from McKinsey Company "Every once in a while, a genuine…» |
| 88FDFF26 | Strategy Maps: Converting Intangible Assets Into Tangible Outcomes | Robert S. Kaplan, David P. Norton | Sinopsis con HTML («<p») | Texto plano: «More than a decade ago, Robert S. Kaplan and David P. Norton introduced the Balanced Score…» |
| A5E9730E | Strategy Safari: The Complete Guide Through the Wilds of Strategic Management | Henry Mintzberg, Bruce Ahlstrand, Joseph B. Lampel | Sinopsis con HTML («<p») | Texto plano: «“Henry Mintzberg’s views are a breath of fresh air which can only encourage the good guys.…» |
| 375340BA | Structures: Or Why Things Don't Fall Down | J. E. Gordon | Sinopsis con HTML («<p») | Texto plano: «In a book that Business Insider noted as one of the "14 Books that inspired Elon Musk," J.…» |
| F1025882 | Suddenly in Charge: Managing Up, Managing Down, Succeeding All Around | Roberta Chinsky Matuson | Sinopsis con HTML («<p») | Texto plano: «New 2nd edition is now available. As companies reorganize and reengineer, thousands of peo…» |
| 89019B75 | Suma de teología | Santo Tomás de Aquino | Sinopsis con HTML («<div») | Texto plano: «La "Summa Theologiae" no sólo representa la cumbre de la ciencia teológica tal como se cul…» |
| C7E79564 | SUMMARY - Factfulness: Ten Reasons We’re Wrong About The World And Why Things Are Better Than You Think By Ha… | Shortcut Edition | Sinopsis con HTML («<p») | Texto plano: «* Our summary is short, simple and pragmatic. It allows you to have the essential ideas of…» |
| 61D84356 | Super Pumped: The Battle for Uber | Mike Isaac | Sinopsis con HTML («<div») | Texto plano: «New York Times and Wall Street Journal **Bestseller A New York Times technology correspond…» |
| D4A3332D | Super Thinking | Gabriel Weinberg, Lauren McCann | Sinopsis con HTML («<b») | Texto plano: «"You can't really know anything if you just remember isolated facts. If the facts don't ha…» |
| 55B6EFB0 | Superconsumers: A Simple, Speedy, and Sustainable Path to Superior Growth | Eddie Yoon | Sinopsis con HTML («<div») | Texto plano: «Not your average consumer. Pork dorks. Craftsters. American Girl fans. Despite their diffe…» |
| 3AC26198 | Systems Thinking, Second Edition: Managing Chaos and Complexity: A Platform for Designing Business Architectu… | Jamshid Gharajedaghi | Sinopsis con HTML («<p») | Texto plano: «The first edition of Systems Thinking was the first book to develop a working concept of s…» |
| CB51876A | Systems Thinking: Managing Chaos and Complexity: A Platform for Designing Business Architecture | Jamshid Gharajedaghi | Sinopsis con HTML («<div») | Texto plano: «Systems Thinking, Third Edition combines systems theory and interactive design to provide …» |
| 6547244C | Tableau 2019.x Cookbook | Dmitry Anoshin | Sinopsis con HTML («<p») | Texto plano: «Perform advanced dashboard, visualization, and analytical techniques with Tableau Desktop,…» |
| 9E64E25E | Talent | Tyler Cowen | Sinopsis con HTML («<p») | Texto plano: «The art and science of talent search: how to spot, assess, woo, and retain highly talented…» |
| 942448F1 | Tao of Charlie Munger: A Compilation of Quotes From Berkshire Hathaway's Vice Chairman on Life, Business, and… | David Clark | Sinopsis con HTML («<div») | Texto plano: «Words of wisdom from Charlie Munger—Warren Buffett’s longtime business partner and the vis…» |
| 69B2CCBE | Team of Teams: New Rules of Engagement for a Complex World | Gen. Stanley McChrystal, Tantum Collins, David Silverman, Chris Fussell | Sinopsis con HTML («<p») | Texto plano: «From the New York Times bestselling author of My Share of the Task and Leaders, a manual f…» |
| 39F6FE91 | Techniques of Harassment | Victor Santoro | Sinopsis con HTML («<h») | Texto plano: «Product Description Become a one-man army of revenge! This book is loaded with dirty, rott…» |
| 3E4E03EA | Ten Lessons for a Post-Pandemic World | Fareed Zakaria | Sinopsis con HTML («<p») | Texto plano: «COVID-19 is speeding up history, but how? What is the shape of the world to come? Lenin on…» |
| A3DE36A2 | Textos escogidos | Ignacio Manuel Altamirano | Sinopsis con HTML («<div») | Texto plano: «En Textos escogidos, de Ignacio Manuel Altamirano, se ofrece un panorama de los géneros qu…» |
| ADD3CB36 | The 21 Irrefutable Laws of Leadership Workbook: Revised and Updated | John C. Maxwell | Sinopsis con HTML («<p») | Texto plano: «Required reading for both developing and experienced leaders, this one-of-a-kind workbook …» |
| 04F1D577 | The 5 Levels of Leadership: Proven Steps to Maximize Your Potential | John C. Maxwell | Sinopsis con HTML («<p») | Texto plano: «Use this helpful book to learn about the leadership tools to fuel success, grow your team,…» |
| EE83641A | The Advantage: Why Organizational Health Trumps Everything Else in Business | Patrick M. Lencioni | Sinopsis con HTML («<p») | Texto plano: «There is a competitive advantage out there, arguably more powerful than any other. Is it s…» |
| 8C682A9B | The Alliance: Managing Talent in the Networked Age | Reid Hoffman, Ben Casnocha, Chris Yeh | Sinopsis con HTML («<p») | Texto plano: «The New York Times Bestelling guide for managers and executives. Introducing the new, real…» |
| FB2BB419 | The Almanack of Naval Ravikant: A Guide to Wealth and Happiness | Eric Jorgenson | Sinopsis con HTML («<p») | Texto plano: «Getting rich is not just about luck; happiness is not just a trait we are born with. These…» |
| C6E3A5F7 | The Amazon Way: 14 Leadership Principles Behind the World's Most Disruptive Company | John Rossman | Sinopsis con HTML («<div») | Texto plano: «Revised second edition in September, 2016Interested in innovating and creating a customer …» |
| 64F8CBA5 | The Antisocial Personalities | David T. Lykken | Sinopsis con HTML («<p») | Texto plano: «This volume presents a scholarly analysis of psychopathic and sociopathic personalities an…» |
| 3AD5A4C8 | The Art of Doing Science and Engineering: Learning to Learn | Richard Hamming | Sinopsis con HTML («<div») | Texto plano: «A groundbreaking treatise by one of the great mathematicians of our age, who outlines a st…» |
| CA8F7B3E | The Art of Spirited Away | Hayao Miyazaki | Sinopsis con HTML («<p») | Texto plano: «The Art of Spirited Away collects colour illustrations of Spirited Away for the first time…» |
| 8CF30809 | The Art of Worldly Wisdom | Baltasar Gracián | Sinopsis con HTML («<div») | Texto plano: «The remarkable best-seller -- a long-lost, 300-year-old book of wisdom on how to live succ…» |
| 0B4AED13 | The Balanced Scorecard: Translating Strategy Into Action | Robert S. Kaplan, David P. Norton | Sinopsis con HTML («<div») | Texto plano: «The Balanced Scorecard translates a company's vision and strategy into a coherent set of p…» |
| 9A707BDA | The Beginning of Infinity: Explanations That Transform the World | David Deutsch | Sinopsis con HTML («<p») | Texto plano: «The New York Times bestseller: A provocative, imaginative exploration of the nature and pr…» |
| 0B9DB1A6 | The Benedict Option | Rod Dreher | Sinopsis con HTML («<b») | Texto plano: «In a radical vision for the future of Christianity, New York Times bestselling author and …» |
| 8FF9C7C8 | The Big Leap | Gay Hendricks\| PhD | Sinopsis con HTML («<p») | Texto plano: «Most of us believe that we will finally feel satisfied and content with our lives when we …» |
| 87BB2284 | The Big Score: The Billion Dollar Story of Silicon Valley | Michael S. Malone | Sinopsis con HTML («<div») | Texto plano: «The only contemporary history of the birth of Silicon Valley, from the reporter who had a …» |
| 30E6DEAF | The Black Swan: Second Edition: The Impact of the Highly Improbable Fragility" | Nassim Nicholas Taleb | Sinopsis con HTML («<p») | Texto plano: «The most influential book of the past seventy-five years: a groundbreaking exploration of …» |
| 16E43397 | The Body Keeps the Score: Brain, Mind, and Body in the Healing of Trauma | Bessel van Der Kolk M. D. | Sinopsis con HTML («<p») | Texto plano: «#1 New York Times **bestseller “Essential reading for anyone interested in understanding a…» |
| E6825C54 | The Book of Lists: Horror: An All-New Collection Featuring Stephen King, Eli Roth, Ray Bradbury, and More, Wi… | Amy Wallace, Del Howison, Scott Bradley | Sinopsis con HTML («<div») | Texto plano: «The phenomenally popular Book of Lists series has sold millions of copies from coast to co…» |
| E4BD60F2 | The Boy Kings: A Journey Into the Heart of the Social Network | Katherine Losse | Sinopsis con HTML («<p») | Texto plano: «Kate Losse was a grad school refugee when she joined Facebook as employee #51 in 2005. Hir…» |
| E0D2A39F | The Business Book: Big Ideas Simply Explained | Dk | Sinopsis con HTML («<div») | Texto plano: «You can achieve your business dream. Beat the odds as you learn from the best - including …» |
| 76042262 | The Business of Venture Capital: The Art of Raising a Fund, Structuring Investments, Portfolio Management, an… | Mahendra Ramsinghani | Sinopsis con HTML («<p») | Texto plano: «The new edition of the definitive guide for venture capital practitioners—covers the entir…» |
| 8FDA0DE0 | The Cathedral & the Bazaar: Musings on Linux and Open Source by an Accidental Revolutionary | Eric S. Raymond | Sinopsis con HTML («<div») | Texto plano: «Open source provides the competitive advantage in the Internet Age. According to the Augus…» |
| 3A8B65D9 | The Charisma Myth: How Anyone Can Master the Art and Science of Personal Magnetism | Olivia Fox Cabane | Sinopsis con HTML («<p») | Texto plano: «What if charisma could be taught?For the first time, science and technology have taken cha…» |
| 7DAA58B8 | The Choice | Edith Eva Eger | Sinopsis con HTML («<BR») | Texto plano: «A powerful, moving memoir and a practical guide to healing written by Dr. Edith Eger, an e…» |
| 6799D12C | The Circle | Dave Eggers | Sinopsis con HTML («<p») | Texto plano: «The Circle is the exhilarating new novel from Dave Eggers, bestselling author of A Hologra…» |
| 71A3E25C | The Cold Start Problem | Andrew Chen | Sinopsis con HTML («<p») | Texto plano: «A venture capitalist draws on expertise developed at the premier venture capital firm, And…» |
| AB5FAF9B | The Complacent Class: The Self-Defeating Quest for the American Dream | Tyler Cowen | Sinopsis con HTML («<p») | Texto plano: «A Wall Street Journal and Washington Post Bestseller "Tyler Cowen's blog, Marginal Revolut…» |
| B4D475B2 | The Complete Persepolis | Satrapi Marjane | Sinopsis con HTML («<div») | Texto plano: «Jess becomes a close friend of Leslie, a new girl in his school, suffers agony after her a…» |
| 4D71C016 | The Compound Effect | Darren Hardy | Sinopsis con HTML («<p») | Texto plano: «The New York Times and Wall Street Journal bestseller, based on the principle that little,…» |
| D6119214 | The Culture Map | Erin Meyer | Sinopsis con HTML («<p») | Texto plano: «As today's business world becomes ever-more global and virtual, executives and managers ar…» |
| C8BC007B | The Daily Laws: 366 Meditations on Power, Seduction, Mastery, Strategy, and Human Nature | Robert Greene | Sinopsis con HTML («<b») | Texto plano: «From the world s foremost expert on power and strategy comes a daily devotional designed t…» |
| BA9BC901 | The Deficit Myth | Stephanie Kelton | Sinopsis con HTML («<b») | Texto plano: «The leading thinker and most visible public advocate of modern monetary theory - the fresh…» |
| 20060357 | The Defining Decade: Why Your Twenties Matter--And How to Make the Most of Them Now | Meg Jay | Sinopsis con HTML («<p») | Texto plano: «The Defining Decade has changed the way millions of twentysomethings think about their twe…» |
| 90D6CF31 | The Design of Everyday Things: Revised and Expanded Edition | Don Norman | Sinopsis con HTML («<p») | Texto plano: «Design doesn't have to complicated, which is why this guide to human-centered design shows…» |
| 0C02A379 | The Devil Within: Possession & Exorcism in the Christian West | Brian Levack | Sinopsis con HTML («<div») | Texto plano: «A fascinating, wide-ranging survey of the history of demon possession and exorcism through…» |
| 09AE9F7F | The Dictator's Handbook: Why Bad Behavior Is Almost Always Good Politics | Bruce Bueno de Mesquita, Alastair Smith | Sinopsis con HTML («<p») | Texto plano: «A groundbreaking new theory of the real rules of politics: leaders do whatever keeps them …» |
| 375674EC | The Dip: A Little Book That Teaches You When to Quit | Seth Godin | Sinopsis con HTML («<p») | Texto plano: «A New York Times , USA Today , and Wall Street Journal bestseller In this iconic bestselle…» |
| 0B3B6A85 | The E-Myth Revisited: Why Most Small Businesses Don't Work and What to Do About It | Michael E. Gerber | Sinopsis con HTML («<p») | Texto plano: «E-Myth \ 'e-,'mith\ n 1: the entrepreneurial myth: the myth that most people who start sma…» |
| B6C22CB6 | The Economics Book: Big Ideas Simply Explained | Dk | Sinopsis con HTML («<div») | Texto plano: «All your complicated economic questions and theories explained by world experts. Economics…» |
| 9292DD84 | The Effective Executive | Peter F. Drucker | Sinopsis con HTML («<strong») | Texto plano: «What makes an effective executive? The measure of the executive, Peter F. Drucker reminds …» |
| 81826308 | The Elephant in the Brain: Hidden Motives in Everyday Life | Kevin Simler, Robin Hanson | Sinopsis con HTML («<p») | Texto plano: «Human beings are primates, and primates are political animals. Our brains, therefore, are …» |
| 65DD82D7 | The End of History and the Last Man | Francis Fukuyama | Sinopsis con HTML («<p») | Texto plano: «THE GLOBAL BESTSELLER. STILL AS RELEVANT TODAY. 20th anniversary edition of The End of His…» |
| 4C4A4FBF | The Essential Drucker | Peter F. Drucker | Sinopsis con HTML («<div») | Texto plano: «Peter Drucker's wide-ranging book, drawn from his best work, looks at management, the indi…» |
| 0ACF67CB | The Everything Store: Jeff Bezos and the Age of Amazon | Brad Stone | Sinopsis con HTML («<p») | Texto plano: «The authoritative account of the rise of Amazon and its intensely driven founder, Jeff Bez…» |
| A8BF8856 | The Execution Premium: Linking Strategy to Operations for Competitive Advantage | Robert S. Kaplan, David P. Norton | Sinopsis con HTML («<div») | Texto plano: «In a world of stiffening competition, business strategy is more crucial than ever. Yet mos…» |
| 3DE37F72 | The Expanded and Annotated My Life and Work: Henry Ford's Universal Code for World-Class Success | William A. Levinson, Henry Ford, Samuel Crowther | Sinopsis con HTML («<p») | Texto plano: «Henry Ford's industrial innovations were directly responsible for the transformation of th…» |
| 12598710 | The Fast Forward MBA in Project Management | Eric Verzuh | Sinopsis con HTML («<p») | Texto plano: «The all-inclusive guide to exceptional project management The Fast Forward MBA in Project …» |
| B4496E94 | The Fifth Discipline Fieldbook | Peter Senge, Et Al | Sinopsis con HTML («<p») | Texto plano: «This pragmatic guide shows how to create an organization of learners. The stories in this …» |
| BF79B420 | The First 90 Days, Updated and Expanded: Proven Strategies for Getting Up to Speed Faster and Smarter | Michael Watkins | Sinopsis con HTML («<p») | Texto plano: «The world’s most trusted guide for leaders in transition Transitions are a critical time f…» |
| 698540CD | The Five Dysfunctions of a Team, Enhanced Edition: A Leadership Fable (J-B Lencioni Series) | Patrick M. Lencioni | Sinopsis con HTML («<p») | Texto plano: «​The Five Dysfunctions of a Team: A Leadership Fable by Patrick Leoncioni - Book Summary -…» |
| 28B9DC0F | The Fourth Turning | William Strauss | Sinopsis con HTML («<p») | Texto plano: «First came the postwar High, then the Awakening of the '60s and '70s, and now the Unraveli…» |
| 5E564F6E | The Future of Management | Gary Hamel, Bill Breen | Sinopsis con HTML («<p») | Texto plano: «What fuels long-term business success? Not operational excellence, technology breakthrough…» |
| 68F5DD1B | The Future of the Professions: How Technology Will Transform the Work of Human Experts | Richard Susskind, Daniel Susskind | Sinopsis con HTML («<div») | Texto plano: «This book predicts the decline of today's professions and describes the people and systems…» |
| 980A6AD8 | The Goodness Paradox: The Strange Relationship Between Virtue and Violence in Human Evolution | Richard Wrangham | Sinopsis con HTML («<b») | Texto plano: «"A fascinating new analysis of human violence, filled with fresh ideas and gripping eviden…» |
| 8D18FBDC | The Great CEO Within: The Tactical Guide to Company Building | Matt Mochary | Sinopsis con HTML («<p») | Texto plano: «Matt Mochary coaches the CEOs of many of the fastest-scaling technology companies in Silic…» |
| 2B99A363 | The Great Conversation: The Substance of a Liberal Education | Robert Maynard 1899- Hutchins | Sinopsis con HTML («<div») | Texto plano: «This work has been selected by scholars as being culturally important and is part of the k…» |
| 5C2ED02D | The Great Game of Business, Expanded and Updated | Jack Stack | Sinopsis con HTML («<p») | Texto plano: «In the early 1980s, Springfield Remanufacturing Corporation (SRC) in Springfield, Missouri…» |
| CD1590C8 | The Great Mental Models: General Thinking Concepts | Rhiannon Beaubien, Shane Parrish | Sinopsis con HTML («<p») | Texto plano: «THE MUCH ANTICIPATED FIRST INSTALLMENT IN THE WALL STREET JOURNAL BESTSELLING SERIES ‘THE …» |
| 230D0747 | The Greatest Salesman in the World | Og Mandino | Sinopsis con HTML («<p») | Texto plano: «The runaway bestseller with more than four million copies in print! You too can change you…» |
| 5AAC6ABC | The Handbook of Conflict Resolution: Theory and Practice | Peter T. Coleman, Morton Deutsch, Eric C. Marcus | Sinopsis con HTML («<p») | Texto plano: «Praise for The Handbook of Conflict Resolution "This handbook is a classic. It helps conne…» |
| 1717BC77 | The Hard Thing About Hard Things: Building a Business When There Are No Easy Answers | Ben Horowitz | Sinopsis con HTML («<p») | Texto plano: «Ben Horowitz, cofounder of Andreessen Horowitz and one of Silicon Valley's most respected …» |
| 654AA986 | The Harvard Business Review Family Business Handbook | Josh Baron, Rob Lachenauer | Sinopsis con HTML («<span») | Texto plano: «Navigate the complex decisions and critical relationships necessary to create and sustain …» |
| 1287FE96 | The History of Witchcraft and Demonology | Montague Summers | Sinopsis con HTML («<p») | Texto plano: «Originally published between 1920-70, The History of Civilization was a landmark in early …» |
| 25DD7C80 | The Inclusion of the Other: Studies in Political Theory | Jürgen Habermas, Ciaran P. Cronin, Pablo de de Greiff | Sinopsis con HTML («<p») | Texto plano: «edited by Ciaran Cronin and Pablo De Greiff Since its appearance in English translation in…» |
| 0C9A5037 | The Inevitable | Kevin Kelly | Sinopsis con HTML («<b») | Texto plano: «From one of our leading technology thinkers and writers, a guide through the twelve techno…» |
| B40A1667 | The Innovator's Dilemma: When New Technologies Cause Great Firms to Fail | Clayton M. Christensen | Sinopsis con HTML («<p») | Texto plano: «The bestselling classic on disruptive innovation, renowned author Clayton M. Christensen. …» |
| 53A1D13C | The Invincible Company: How to Constantly Reinvent Your Organization With Inspiration From the World's Best B… | Alexander Osterwalder, Yves Pigneur, Alan Smith, Frederic Etiemble | Sinopsis con HTML («<div») | Texto plano: «The long-awaited follow-up to the international bestsellers, Business Model Generation and…» |
| 9B554D2E | The Jamaica Kollection of the Shante Dream Arkive | Marcia Douglas | Sinopsis con HTML («<p») | Texto plano: «A startling new dream-like vision of Jamaica a work of surreal poetic fiction, lavishly st…» |
| 4BE8986B | The Jesuit Guide to (Almost) Everything: A Spirituality for Real Life | James Martin | Sinopsis con HTML («<p») | Texto plano: «NEW YORK TIMES BESTSELLER. WINNER OF THE CHRISTOPHER AWARD.The Jesuit Guide to (Almost) Ev…» |
| 084ADA8B | The Journey to Enterprise Agility: Systems Thinking and Organizational Legacy | Daryl Kulak, Hong Li | Sinopsis con HTML («<div») | Texto plano: «This is the first book to seriously address the disconnection between nimble Agile teams a…» |
| 139DFF0E | The Language of Creation: Cosmic Symbolism in Genesis: A Commentary | Matthieu Pageau | Sinopsis con HTML («<div») | Texto plano: «The Language of Creation is a commentary on the primeval stories from the book of Genesis.…» |
| CFC1B4D7 | The Leadership Challenge: How to Make Extraordinary Things Happen in Organizations | James M. Kouzes, Barry Z. Posner | Sinopsis con HTML («<p») | Texto plano: «The most trusted source of leadership wisdom, updated to address today's realities The Lea…» |
| 19E75F53 | The Lean Startup: How Today's Entrepreneurs Use Continuous Innovation to Create Radically Successful Business… | Eric Ries | Sinopsis con HTML («<p») | Texto plano: «Most startups fail. But many of those failures are preventable. The Lean Startup is a new …» |
| FB08D931 | The Lessons of History | Will Durant | Sinopsis con HTML («<p») | Texto plano: «In this illuminating and thoughtful book, Will and Ariel Durant have succeeded in distilli…» |
| E92C7DD3 | The Listening Society: A Metamodern Guide to Politics, Book One | Hanzi Freinacht | Sinopsis con HTML («<div») | Texto plano: «As we move from the industrial age and its nation state to an internet age with a globaliz…» |
| 9CF7C147 | The Making of a Manager: What to Do When Everyone Looks to You | Julie Zhuo | Sinopsis con HTML («<b») | Texto plano: «Congratulations, you're a manager! After you pop the champagne, accept the shiny new title…» |
| ECBFD7B1 | The Mating Mind | Geoffrey Miller | Sinopsis con HTML («<p») | Texto plano: «At once a pioneering study of evolution and an accessible and lively reading experience, T…» |
| 014916A1 | The Medici | Paul Strathern | Sinopsis con HTML («<p») | Texto plano: «A dazzling history of the modest family that rose to become one of the most powerful in Eu…» |
| ABF1DB4D | The Medium and the Light: Reflections on Religion | Marshall McLuhan | Sinopsis con HTML («<p») | Texto plano: «Say the name Marshall McLuhan and you think of the great discover's explorations of the me…» |
| 16CE0083 | The Meritocracy Trap: How America's Foundational Myth Feeds Inequality, Dismantles the Middle Class, and Devo… | Daniel Markovits | Sinopsis con HTML («<b») | Texto plano: «A revolutionary new argument from an eminent Yale Law professor, attacking the myth of mer…» |
| ACFD46AC | The Millionaire Fastlane: Crack the Code to Wealth and Live Rich for a Lifetime | MJ DeMarco | Sinopsis con HTML («<p») | Texto plano: «10TH ANNIVERSARY EDITIONIs the financial plan of mediocrity -- a dream-stealing, soul-suck…» |
| C458EDCE | The Mind of the Strategist | Kenichi Ohmae | Sinopsis con HTML («<h») | Texto plano: «Product Description IN A GROUND BREAKING APPROACH TO STRATEGIC PLANNING IN THE WORLD OF BU…» |
| DA18BF60 | The Mom Test: How to Talk to Customers & Learn if Your Business Is a Good Idea When Everyone Is Lying to You | Rob Fitzpatrick | Sinopsis con HTML («<div») | Texto plano: «The Mom Test is a quick, practical guide that will save you time, money, and heartbreak. T…» |
| 95D83C54 | The Motive | Patrick M. Lencioni | Sinopsis con HTML («<p») | Texto plano: «Shay was still angry but shrugged nonchalantly as if to say, it s not that big of a deal. …» |
| EAA45D4B | The Mountain Is You: Transforming Self-Sabotage Into Self-Mastery | Brianna Wiest | Sinopsis con HTML («<p») | Texto plano: «THIS IS A BOOK ABOUT SELF-SABOTAGE.Why we do it, when we do it, and how to stop doing it-f…» |
| B336ED99 | The New Dictionary of Cultural Literacy | Eric Donald Hirsch, Joseph F. Kett, James S. Trefil | Sinopsis con HTML («<p») | Texto plano: «In this fast-paced information age, how can Americans know what's really important and wha…» |
| 34587FD9 | The New Gold Standard: 5 Leadership Principles for Creating a Legendary Customer Experience Courtesy of the R… | Joseph A. Michelli | Sinopsis con HTML («<p») | Texto plano: «When it comes to refined service and exquisite hospitality, one name stands high above the…» |
| 1C9ADEBD | The New Gold Standard: 5 Leadership Principles for Creating a Legendary Customer Experience Courtesy of the R… | Joseph Michelli | Sinopsis con HTML («<p») | Texto plano: «Discover the secrets of world-class leadership! When it comes to refined service and exqui…» |
| 74DC88C8 | The Occult: A History | Colin Wilson | Sinopsis con HTML («<div») | Texto plano: «This wonderful book is a voluminous history of the occult, using the principle figures in …» |
| AC92E46A | The Organization Man | William H. Whyte | Sinopsis con HTML («<p») | Texto plano: «Regarded as one of the most important sociological and business commentaries of modern tim…» |
| DF45F212 | The Origin of Consciousness in the Breakdown of the Bicameral Mind | Julian Jaynes | Sinopsis con HTML («<p») | Texto plano: «At the heart of this classic, seminal book is Julian Jaynes's still-controversial thesis t…» |
| 8782EE6F | The Origins of Creativity | Edward O. Wilson | Sinopsis con HTML («<p») | Texto plano: «An eloquent exploration of creativity, The Origins of Creativity grapples with the questio…» |
| 62056F79 | The Origins of Efficiency | Brian Potter | Sinopsis con HTML («<p») | Texto plano: «An examination of how production processes from penicillin to steel to semiconductors get …» |
| 4A1D2F31 | The Origins of Political Order: From Prehuman Times to the French Revolution | Francis Fukuyama | Sinopsis con HTML («<p») | Texto plano: «**A landmark history of the origins of modern democratic societies by one of our most impo…» |
| C039E1CA | The Oxford Handbook of Witchcraft in Early Modern Europe and Colonial America | Brian P. Levack | Sinopsis con HTML («<p») | Texto plano: «The essays in this Handbook , written by leading scholars working in the rapidly developin…» |
| FC65EE3E | The Parasitic Mind: How Infectious Ideas Are Killing Common Sense | Gad Saad | Sinopsis con HTML («<p») | Texto plano: «"Read this book, strengthen your resolve, and help us all return to reason." — JORDAN PETE…» |
| E7941F0C | The Philosophy Book: Big Ideas Simply Explained | Dk | Sinopsis con HTML («<div») | Texto plano: «Discover how our big social, political and ethical ideas are formed with The Philosophy Bo…» |
| BBDF74D9 | The Phoenix Project: A Novel About IT, DevOps, and Helping Your Business Win | Gene Kim, Kevin Behr, George Spafford | Sinopsis con HTML («<p») | Texto plano: «Over a half-million sold! *And available now, the Wall Street Journal Bestselling sequel T…» |
| 4F893707 | The Power of Now: A Guide to Spiritual Enlightenment | Eckhart Tolle | Sinopsis con HTML («<p») | Texto plano: «It's no wonder that The Power of Now has sold over 2 million copies worldwide and has been…» |
| 45C92431 | The Price of Tomorrow: Why Deflation Is the Key to an Abundant Future | Jeff Booth | Sinopsis con HTML («<p») | Texto plano: «We live in an extraordinary time. Technological advances are happening at a rate faster th…» |
| 0B83ACC2 | The Principles of Product Development Flow: Second Generation Lean Product Development | Donald G Reinertsen | Sinopsis con HTML («<p») | Texto plano: «"...the dominant paradigm for managing product development is wrong. Not just a little wro…» |
| 7ECEBB26 | The Product Manager's Handbook | Linda Gorchels | Sinopsis con HTML («<p») | Texto plano: «The essential guide to seamless product management for today's fluid, unpredictable busine…» |
| F76314C6 | The Product Manager's Handbook 4/E | Linda Gorchels | Sinopsis con HTML («<p») | Texto plano: «The essential guide to seamless product management for today's fluid, unpredictable busine…» |
| AAF6DC9D | The Psychology Book: Big Ideas Simply Explained | Dk | Sinopsis con HTML («<div») | Texto plano: «Learn about human nature, behavior and how the mind works with The Psychology Book. Part o…» |
| 9D71DC95 | The Psychology of Money: Timeless Lessons on Wealth, Greed, and Happiness | Morgan Housel | Sinopsis con HTML («<div») | Texto plano: «Doing well with money isn’t necessarily about what you know. It’s about how you behave. An…» |
| 6BCCC1BA | The Rational Optimist: How Prosperity Evolves | Matt Ridley | Sinopsis con HTML («<p») | Texto plano: «Shortlisted for the BBC Samuel Johnson Prize for Non-fiction 2011. Life is on the up. We a…» |
| 91770896 | The Red Book: Liber Novus | Carl G. Jung | Sinopsis con HTML («<p») | Texto plano: «The most influential unpublished work in the history of psychology. “The years, of which I…» |
| 7A252ED4 | The Red Queen: Sex and the Evolution of Human Nature | Matt Ridley | Sinopsis con HTML («<p») | Texto plano: «Referring to Lewis Carroll's Red Queen from Through the Looking-Glass , a character who ha…» |
| 04257B09 | The Reflective Practitioner: How Professionals Think in Action | Schon\| Donald A. | Sinopsis con HTML («<p») | Texto plano: «A leading M.I.T. social scientist and consultant examines five professions -- engineering,…» |
| 6A1CCD0C | The Right It | Alberto Savoia | Sinopsis con HTML («<p») | Texto plano: «In this accessible, prescriptive, and widely applicable manual, Google's first engineering…» |
| 3CE58E0E | The Rise and Fall of American Growth: The U.S. Standard of Living since the Civil War (The Princeton Economic… | Robert J. Gordon | Sinopsis con HTML («<p») | Texto plano: «In the century after the Civil War, an economic revolution improved the American standard …» |
| 64751B74 | The Rise and Fall of the Third Chimpanzee | Jared M. Diamond | Sinopsis con HTML («<p») | Texto plano: «More than 98 per cent of human genes are shared with the two species of chimpanzee. The 't…» |
| C23F020C | The Rise and Fall of the Third Reich: A History of Nazi Germany | William L. Shirer | Sinopsis con HTML («<div») | Texto plano: «SINCE ITS PUBLICATION FIVE DECADES AGO, William L. Shirer’s monumental study of Hitler’s e…» |
| DB887A05 | The Rise of the Meritocracy | Michael Young | Sinopsis con HTML («<div») | Texto plano: «Michael Young has christened the oligarchy of the future “Meritocracy.” Indeed, the word i…» |
| B22CCA46 | The Science Book: Big Ideas Simply Explained | Dk | Sinopsis con HTML («<div») | Texto plano: «Learn about our world, the universe, and groundbreaking discoveries in The Science Book. P…» |
| B772BE60 | The Score Takes Care of Itself: My Philosophy of Leadership | Bill Walsh, Steve Jamison, Craig Walsh | Sinopsis con HTML («<p») | Texto plano: «The last lecture on leadership by the NFL's greatest coach: Bill Walsh Bill Walsh is a tow…» |
| 84E26068 | The Scrum Field Guide: Practical Advice for Your First Year (Agile Software Development Series) | Mitch Lacey | Sinopsis con HTML («<div») | Texto plano: «Thousands of IT professionals are being asked to make Scrum succeed in their organizations…» |
| 1D3EF9D1 | The Seasons of a Man's Life: The Groundbreaking 10-Year Study That Was the Basis for Passages! | Daniel J. Levinson | Sinopsis con HTML («<p») | Texto plano: «The first full report from the team that discovered the patterns of adult development, thi…» |
| 4E455CCA | The Second Mountain: The Quest for a Moral Life | David Brooks | Sinopsis con HTML («<b») | Texto plano: «A thought-provoking exploration of the four major commitments in life that fundamentally s…» |
| 896E0B84 | The Secret Life of Groceries | Benjamin Lorr | Sinopsis con HTML («<b») | Texto plano: «In the tradition of Fast Food Nation and The Omnivore's Dilemma , an extraordinary investi…» |
| ACAD4855 | The Self-Made Billionaire Effect: How Extreme Producers Create Massive Value | John Sviokla, Mitch Cohen | Sinopsis con HTML («<p») | Texto plano: «Imagine what Atari might have achieved if Steve Jobs had stayed there to develop the first…» |
| E01839F5 | The Self-Taught Programmer: The Definitive Guide to Programming Professionally | Cory Althoff | Sinopsis con HTML («<div») | Texto plano: «I am a self-taught programmer. After a year of self-study, I learned to program well enoug…» |
| A64F7A55 | The Social Leap | William von Hippel | Sinopsis con HTML («<p») | Texto plano: «In the compelling popular science tradition of Sapiens and Guns, Germs, and Steel, a groun…» |
| DF4A5CCD | The Social Leap: The New Evolutionary Science of Who We Are, Where We Come From, and What Makes Us Happy | William von Hippel | Sinopsis con HTML («<p») | Texto plano: «In the compelling popular science tradition of Sapiens and Guns, Germs, and Steel, a groun…» |
| 82480E7A | The Square and the Tower: Networks, Hierarchies and the Struggle for Global Power | Niall Ferguson | Sinopsis con HTML («<div») | Texto plano: «'Silicon Valley needed a history lesson and Ferguson has provided it' Eric Schmidt 'The mo…» |
| FF478AE0 | The Startup of You (Revised and Updated): Adapt, Take Risks, Grow Your Network, and Transform Your Career | Reid Hoffman, Ben Casnocha | Sinopsis con HTML («<p») | Texto plano: «The groundbreaking #1 New York Times bestseller that taught a generation how to transform …» |
| 1739CA03 | The Startup Owner's Manual: The Step-By-Step Guide for Building a Great Company | Steve Blank, Bob Dorf | Sinopsis con HTML («<p») | Texto plano: «More than 100,000 entrepreneurs rely on this book. The National Science Foundation pays hu…» |
| BBB09BBD | The Startup Way | Eric Ries | Sinopsis con HTML («<b») | Texto plano: «Entrepreneur and bestselling author of The Lean Startup Eric Ries reveals how entrepreneur…» |
| AF0C457F | The Status Game: On Social Position and How We Use It | Will Storr | Sinopsis con HTML («<div») | Texto plano: «From the Sunday Times bestselling author of The Science of Storytelling , a bold and ambit…» |
| 63AADB28 | The Strategy-Focused Organization: How Balanced Scorecard Companies Thrive in the New Business Environment | Robert S. Kaplan, Norton P. David Kaplan S. Robert, Robert Steven Kaplan, David P. Norton | Sinopsis con HTML («<div») | Texto plano: «A Powerful New Approach to Performance Management from the Creators of the Balanced Scorec…» |
| C3700963 | The Supernatural Omnibus | Montague Summers | Sinopsis con HTML («<p») | Texto plano: «This collection of haunting tales delves into the thrilling world of the supernatural, and…» |
| C238D911 | The Superorganism: The Beauty Elegance and Strangeness of Insect Societies | Bert Holldobler, Edward O Wilson | Sinopsis con HTML («<p») | Texto plano: «The Pulitzer Prize-winning authors of The Ants render the extraordinary lives of the socia…» |
| 29AE7576 | The Sweaty Startup | Nick Huber | Sinopsis con HTML («<p») | Texto plano: «Filled with common sense and practical, actionable, advice, Nick Huber's book reveals that…» |
| D9987A92 | The Systems Bible: The Beginner's Guide to Systems Large and Small : Being the Third Edition of Systemantics | John Gall | Sinopsis con HTML («<p») | Texto plano: «Being the Third Edition of Systemantics, extensively revised and expanded by the addition …» |
| D952BD25 | The Theory of the Business (Harvard Business Review Classics) | Peter F. Drucker | Sinopsis con HTML («<p») | Texto plano: «Peter F. Drucker argues that what underlies the current malaise of so many large and succe…» |
| 92F1B939 | The Time Traveller's Almanac | Ann VanderMeer | Sinopsis con HTML («<p») | Texto plano: «THE TIME TRAVELER'S ALMANAC is the largest, most definitive collection of time travel stor…» |
| F1E31B7E | The Toyota Way: 14 Management Principles From the World's Greatest Manufacturer | Jeffrey K. Liker | Sinopsis con HTML («<div») | Texto plano: «How to speed up business processes, improve quality, and cut costs in any industry In fact…» |
| 696D1F27 | The True Believer: Thoughts on the Nature of Mass Movements | Eric Hoffer | Sinopsis con HTML («<p») | Texto plano: «“Its theme is political fanaticism, with which it deals severely and brilliantly.” —New Yo…» |
| 2BF45BF7 | The Ultimate Resource 2 | Julian Lincoln Simon | Sinopsis con HTML («<p») | Texto plano: «Arguing that the ultimate resource is the human imagination coupled to the human spirit, J…» |
| E0A10828 | The Vampire, His Kith and Kin: A Critical Edition | Montague Summers | Sinopsis con HTML («<p») | Texto plano: «In all the dark pages of the supernatural there is no more terrible tradition than that of…» |
| 32AD6C30 | The WEIRDest People in the World | Joseph Henrich | Sinopsis con HTML («<p») | Texto plano: «Harvard University's Joseph Henrich, Chair of the Department of Human Evolutionary Biology…» |
| 0315EAEE | The Witch-Hunt in Early Modern Europe | Brian P. Levack | Sinopsis con HTML («<div») | Texto plano: «Between 1450 and 1750 thousands of people – most of them women – were accused, prosecuted …» |
| FE620269 | The Witchcraft Sourcebook | Brian P. Levack | Sinopsis con HTML («<h») | Texto plano: «Review " The Witchcraft Sourcebook will benefit both undergraduate and graduate students w…» |
| E25ADE17 | The Zombie Survival Guide: Complete Protection From the Living Dead | Max Brooks | Sinopsis con HTML («<div») | Texto plano: «From Publishers Weekly In this outrageous parody of a survival guide, Saturday Night Live …» |
| 7633BBDD | The Zombie Survival Guide: Recorded Attacks | Max Brooks, Ibraim Roberson | Sinopsis con HTML («<p») | Texto plano: «Those who don’t learn from history are condemned to repeat it. From the Stone Age to the i…» |
| 80EFAA3F | There Is No Antimemetics Division | qntm | Sinopsis con HTML («<p») | Texto plano: «An antimeme is an idea with self-censoring properties ; an idea which, by its intrinsic na…» |
| EB0A3277 | Things Hidden Since the Foundation of the World | René Girard, Stephen Bann, Michael Metteer | Sinopsis con HTML («<p») | Texto plano: «An astonishing work of cultural criticism, this book is widely recognized as a brilliant a…» |
| 5E1EFEC0 | Thinking in Systems: A Primer | Donella H. Meadows | Sinopsis con HTML («<div») | Texto plano: «In the years following her role as the lead author of the international bestseller, Limits…» |
| BC2347B2 | Thinking Physics: Understandable Practical Reality | Lewis Carroll Epstein | Sinopsis con HTML («<p») | Texto plano: «Lewis Carroll Epstein explains deep ideas in physics in an easy-to-understand way. Thinkin…» |
| 74B92895 | Thinking, Fast and Slow | Daniel Kahneman | Sinopsis con HTML («<p») | Texto plano: «Major New York Times bestsellerWinner of the National Academy of Sciences Best Book Award …» |
| 6EBA9804 | This Explains Everything | John Brockman | Sinopsis con HTML («<p») | Texto plano: «Drawn from the cutting-edge frontiers of science, This Explains Everything will revolution…» |
| 40126EFA | This Is Service Design Doing: Applying Service Design Thinking in the Real World | Marc Stickdorn, Markus Hormess, Adam Lawrence, Jakob Schneider | Sinopsis con HTML («<p») | Texto plano: «How can you establish a customer-centric culture in an organization? This is the first com…» |
| B510FA77 | This Is Service Design Thinking: Basics - Tools - Cases | Marc Stickdorn, Jakob Schneider | Sinopsis con HTML («<p») | Texto plano: «This is Service Design Thinking outlines a contemporary approach for service innovation. S…» |
| 0F13539A | Thomas Becket: Warrior, Priest, Rebel | John Guy | Sinopsis con HTML («<p») | Texto plano: «A revisionist new biography reintroducing readers to one of the most subversive figures in…» |
| 5606F930 | Tim Gunn's Fashion Bible: The Fascinating History of Everything in Your Closet | Tim Gunn, Ada Calhoun | Sinopsis con HTML («<p») | Texto plano: «In the beginning there was the fig leaf... and the toga. Crinolines and ruffs. Chain maila…» |
| 5446E878 | Tomorrow's Lawyers: An Introduction to Your Future | Richard Susskind | Sinopsis con HTML («<p») | Texto plano: «In its first and second editions, Tomorrow's Lawyers became an international bestseller, w…» |
| B3375B6C | Toyota Production System: Beyond Large-Scale Production | Taiichi Ohno | Sinopsis con HTML («<div») | Texto plano: «In this classic text, Taiichi Ohno--inventor of the Toyota Production System and Lean manu…» |
| B5E68E9E | Traction: Get a Grip on Your Business | Gino Wickman | Sinopsis con HTML («<p») | Texto plano: «OVER 1 MILLION COPIES SOLD!Do you have a grip on your business, or does your business have…» |
| D2672AD2 | Trillion Dollar Coach | Eric Schmidt | Sinopsis con HTML («<p») | Texto plano: «The team behind How Google Works returns with management lessons from legendary coach and …» |
| 6BD665EA | Triumphs of Experience: The Men of the Harvard Grant Study | George E. Vaillant | Sinopsis con HTML («<p») | Texto plano: «At a time when many people around the world are living into their tenth decade, the longes…» |
| 438F6379 | Troublemakers | Leslie Berlin | Sinopsis con HTML («<BR») | Texto plano: «The richly told narrative of the Silicon Valley generation that launched five major high-t…» |
| 27874D85 | Twilight of Democracy: The Seductive Lure of Authoritarianism | Anne Applebaum | Sinopsis con HTML («<b») | Texto plano: «The Pulitzer Prize-winning author, professor, and historian offers an expert guide to unde…» |
| BE0D3039 | Una arruga en el tiempo | Madeleine L’Engle | Sinopsis con HTML («<p») | Texto plano: «Meg Murry, su hermano pequeño Charles Wallace, y su madre se reúnen en la cocina para toma…» |
| 74C7CF96 | Under a White Sky: The Nature of the Future | Elizabeth Kolbert | Sinopsis con HTML («<p») | Texto plano: «NATIONAL BESTSELLER • The Pulitzer Prize–winning author of The Sixth Extinction **returns …» |
| 9169113A | Understanding Michael Porter: The Essential Guide to Competition and Strategy | Joan Magretta | Sinopsis con HTML («<p») | Texto plano: «Competitive advantage. The value chain. Five forces. Industry structure. Differentiation. …» |
| CB1B55AA | Understanding Social Media: How to Create a Plan for Your Business That Works | Damian Ryan | Sinopsis con HTML («<p») | Texto plano: «Understanding Social Media is the essential guide to social media for students and profess…» |
| 6C649706 | User Stories Applied: For Agile Software Development | Mike Cohn | Sinopsis con HTML («<p») | Texto plano: «Thoroughly reviewed and eagerly anticipated by the agile community, User Stories Applied o…» |
| 324C9499 | User Story Mapping | Jeff Patton | Sinopsis con HTML («<p») | Texto plano: «User story mapping is a valuable tool for software development, once you understand why an…» |
| 293E8CE9 | Value Proposition Design: How to Create Products and Services Customers Want | Alexander Osterwalder, Yves Pigneur, Gregory Bernarda, Alan Smith | Sinopsis con HTML («<p») | Texto plano: «The authors of the international bestseller Business Model Generation explain how to creat…» |
| FACDA564 | Value Stream Mapping: How to Visualize Work and Align Leadership for Organizational Transformation: How to Vi… | Karen Martin, Mike Osterling | Sinopsis con HTML («<p») | Texto plano: «The first of its kind—a Value Stream Mapping book written for those in service and office …» |
| 679ED08D | Ventaja competitiva: Creación y sostenibilidad de un rendimiento superior | Michael E. Porter | Sinopsis con HTML («<p») | Texto plano: «Ventaja competitiva, publicada en inglés en 1985 con más de treinta reimpresiones de la ed…» |
| 7E1AAE99 | Viaje a las hormigas: una historia de exploración científica | Bert Hölldobler, Edward O. Wilson | Sinopsis con HTML («<p») | Texto plano: «Casi no hay editorial que no tenga en su catalogo este apartado. A el han ido a parar los …» |
| FA76D865 | What Customers Want: Using Outcome-Driven Innovation to Create Breakthrough Products and Services | Anthony Ulwick | Sinopsis con HTML («<p») | Texto plano: «A world-renowned innovation guru explains practices that result in breakthrough innovation…» |
| B559A606 | What Got You Here Won't Get You There: How Successful People Become Even More Successful | Marshall Goldsmith, Mark Reiter | Sinopsis con HTML («<div») | Texto plano: «From Publishers Weekly Goldsmith, an executive coach to the corporate elite, pinpoints 20 …» |
| FA6B50DA | What Happened to You? | Oprah Winfrey | Sinopsis con HTML («<p») | Texto plano: «"Through this lens we can build a renewed sense of personal self-worth and ultimately reca…» |
| 8762ED02 | What I Didn't Learn in Business School: How Strategy Works in the Real World | Jay Barney, Trish Gorman Clifford | Sinopsis con HTML («<p») | Texto plano: «Meet Justin Campbell. He's a new MBA graduate who's landed a job with a strategy consultan…» |
| DAD637A4 | What is History? | E. H. Carr | Sinopsis con HTML («<p») | Texto plano: «'Not only one of our most distinguished historians but also one of the most valuable contr…» |
| 3C1A5A3F | What the Dog Saw: And Other Adventures | Malcolm Gladwell | Sinopsis con HTML («<p») | Texto plano: «The bestselling author of The Bomber Mafia focuses on "minor geniuses" and idiosyncratic b…» |
| 542D03BB | What the Heck Is EOS? | Gino Wickman | Sinopsis con HTML («<p») | Texto plano: «Has your company struggled to roll EOS out to all levels of your organization? Do your emp…» |
| A93F7347 | What Would You Do Alone in a Cage with Nothing but Cocaine?: A Philosophy of Addiction | Hanna Pickard | Sinopsis con HTML («<p») | Texto plano: «A revolutionary new paradigm for understanding addiction Why do people with addiction use …» |
| 419F7800 | What You Do Is Who You Are | Ben Horowitz | Sinopsis con HTML («<p») | Texto plano: «Ben Horowitz, a leading venture capitalist, modern management expert, and New York Times b…» |
| 187A9A4D | When Languages Die : The Extinction of the World's Languages and the Erosion of Human Knowledge: The Extincti… | K. David Harrison Assistant Professor Of Linguistics Swarthmore College | Sinopsis con HTML («<div») | Texto plano: «It is commonly agreed by linguists and anthropologists that the majority of languages spok…» |
| EA8E4818 | Where Wizards Stay Up Late: The Origins of the Internet | Katie Hafner, Matthew Lyon | Sinopsis con HTML («<div») | Texto plano: «Twenty five years ago, it didn't exist. Today, twenty million people worldwide are surfing…» |
| 4F7A6C97 | Who Says Elephants Can't Dance?: How I Turned Around IBM | Louis V. Gerstner | Sinopsis con HTML («<div») | Texto plano: «This is CEO Louis V. Gerstner Jr's memoir about the turnaround of IBM and his transformati…» |
| CC2EE9F3 | Who: The a Method for Hiring | Geoff Smart, Randy Street | Sinopsis con HTML («<p») | Texto plano: «In this instant New York Times Bestseller, Geoff Smart and Randy Street provide a simple, …» |
| 0376B0E8 | Why Greatness Cannot Be Planned_The Myth of the Objective | Kenneth O. O. Stanley, Joel Lehman | Sinopsis con HTML («<p») | Texto plano: «Why does modern life revolve around objectives? From how science is funded, to improving h…» |
| F026C403 | Why Men Earn More: The Startling Truth Behind the Pay Gap -- and What Women Can Do About It | Dr Warren Farrell | Sinopsis con HTML («<p») | Texto plano: «Controversial and exhaustively researched, gender expert Warren Farrell's latest book Why …» |
| A41FB894 | Why Nations Fail: The Origins of Power, Prosperity, and Poverty | Daron Acemoglu, James Robinson | Sinopsis con HTML («<div») | Texto plano: «Brilliant and engagingly written, Why Nations Fail *answers the question that has stumped …» |
| CA2DC6E2 | Winning (Enhanced Edition) | Jack Welch, Suzy Welch | Sinopsis con HTML («<p») | Texto plano: «A champion manager of people, Jack Welch shares the hard-earned wisdom of a storied career…» |
| 721CA719 | Wintergirls | Laurie Halse Anderson | Sinopsis con HTML («<p») | Texto plano: «“Dead girl walking,” the boys say in the halls. “Tell us your secret,” the girls whisper, …» |
| E1B10E69 | Woke, Inc. | Vivek Ramaswamy | Sinopsis con HTML («<p») | Texto plano: «A young entrepreneur makes the case that politics has no place in business, and sets out a…» |
| 109AC7DF | Wolf in Cio's Clothing | Tina Nunno | Sinopsis con HTML («<div») | Texto plano: «Machiavellians are few in number in IT. The massive pressure on CIOs continues to increase…» |
| 859DAACD | Work Rules!: Insights From Inside Google That Will Transform How You Live and Lead | Laszlo Bock | Sinopsis con HTML («<p») | Texto plano: «From the visionary head of Google's innovative People Operations comes a groundbreaking in…» |
| E3633DBD | Working Backwards | Colin Bryar | Sinopsis con HTML («<p») | Texto plano: «Working Backwards is an insider's breakdown of Amazon's approach to culture, leadership, a…» |
| D25C16E4 | Working Backwards: Insights, Stories, and Secrets From Inside Amazon | Colin Bryar, Bill Carr | Sinopsis con HTML («<p») | Texto plano: «Working Backwards is an insider's breakdown of Amazon's approach to culture, leadership, a…» |
| 46774067 | World Order: Reflections on the Character of Nations and the Course of History | Henry Kissinger | Sinopsis con HTML («<p») | Texto plano: «As Henry Kissinger observes in this magisterial book, there has never been a true world or…» |
| 51202642 | Yo que nunca supe de los hombres | Jacqueline Harpman | Sinopsis con HTML («<p») | Texto plano: «En un futuro cercano, en un planeta irreconocible, cuarenta mujeres son mantenidas en una …» |
| 127255B1 | You Are the One You've Been Waiting For: Applying Internal Family Systems to Intimate Relationships | Richard Schwartz\| Ph.D. | Sinopsis con HTML («<p») | Texto plano: «A groundbreaking approach for practicing courageous love and resilient intimacy from the c…» |
| D195C44B | You Can Just Do Things | Cate Hall | Sinopsis con HTML («<p») | Texto plano: «You've been taught success comes from careful planning, learning the ropes, and earning on…» |
| 24C81384 | Zapata y La Revolucion Mexicana | John Womack | Sinopsis con HTML («<p») | Texto plano: «At the end of the Porfiriato a movement took place, which raised an interest throughout th…» |
| 005F1265 | Zero to One: Notes on Startups, or How to Build the Future | Peter Thiel, Blake Masters | Sinopsis con HTML («<p») | Texto plano: «#1 NEW YORK TIMES BESTSELLER • “This book delivers completely new and refreshing ideas on …» |
| B87BF75A | ¡Sálvese quien pueda! | Andrés Oppenheimer | Sinopsis con HTML («<div») | Texto plano: «El 47% de los empleos será reemplazado por robots o computadoras inteligentes. ¿Quién está…» |

### SIN-2. Sinopsis con basura de descarga o prefijo pegado (3)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 34054C5B | Agile Metrics in Action: How to Measure and Improve Team Performance | Christopher Davis | Sinopsis con prefijo pegado («Summary» / «Excerpt from») | Quitar el prefijo |
| DCFA630E | Occultism for Beginners | William H. Dower | Sinopsis con basura de descarga («Downloaded from…») | Quitar; sin sinopsis hasta obtener una buena |
| 3627EC84 | Una breve estancia en el infierno | Steven L. Peck | Sinopsis con basura de descarga («Downloaded from…») | Quitar; sin sinopsis hasta obtener una buena |

### SIN-3. Sin sinopsis (131)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 2A26A9EE | "Oh Whistle, and I'll Come to you, my Lad" | James\| M. R. | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 120CADBD | (Vol. 97 No. 3) Harvard Business Review | Harvard Business Review (May-June 2019)-Ha | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| CD4C6B88 | (Vol. 97 No. 5) Harvard Business Review | Harvard Business Review (September-October | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| D6B5AE04 | 0465004836 text.qxd:0465004836 Codevilla | Trish Wilkinson | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| C619F1BA | a general introduction to the great books and to a liberal education | mortimer j. adler\| peter wolf\| robert m. hutchins | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| D5000794 | A Story of Us | Lesley Newson;Peter Richerson; | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 3B5E749B | An Introduction to Parapsychology | Kevin Brewer | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 0F50D990 | Anatomia de la Melancolia | Robert Burton | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 4B5BF246 | Aristoteles | W. David Ross | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| D6780424 | Asceticism of the Mind: Forms of Attention and Self-Transformation in Late Antique Monasticism | Inbar Graiver | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| EA2EA884 | Baile y Cochino... | José Tomás de Cuéllar | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 3E0CCC58 | Basic Economics 4th Ed | Sowell\| Thomas | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| FE4DDBAA | Cambio democrático de estructuras | Efrain Gonzalez Morfin | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 9C3CB21B | Class A Guide Through the American Status | Paul Fussell | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 23E9394D | Clave Mayor Del Rey Salomon, La | Liddell S. MacGregor Mathers | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 5F5054BD | Collected Works of C.G. Jung, Volume 7: Two Essays in Analytical Psychology | Jung\| C. G.\| Hull\| R. F.C.\| Adler\| Gerhard | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| D2DDA359 | Como Fumar Marihuana Y Tener Un Buen Viaje | Howard Becker | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 0CA67D4F | Crossed Keys | Michael Cecchetelli, Peter Grey | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| E9AC9E6F | Curso de Filosofia Oculta | Eliphas Levi | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| E8DBFE47 | Daryl Kulak Hong Li auth | The Journey to Enterprise Agility Systems Thinking Organizational Legacy-Springer Interna… | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 965EB9A3 | Diccionario tecnico Akal de cine / Akal Movie Dictionary | Ira Konigsberg | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| C3387468 | Documentos para la historia de Méjico. Tomo II. | Antonio de Robles | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| A4E3A71B | East of Eden | John Steinbeck | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| C19F36DC | El cielo y sus maravillas y el infierno de cosas vistas y oídas | Emanuel Swedenborg | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 89A0B0D2 | El morador | Daria Pietrzak | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 0E9B576F | El morador de las tinieblas | H. P. Lovecraft | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 2F06CA02 | El último samurái (Spanish Edition) | HELEN DEWITT | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 9BA7271F | EN 90 MINUTOS - PACK CIENTIFICOS 1. CURIE, EINSTEIN, BOHR HAWKING, NEWTON Y GALILEO | Paul Strathern | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| B119C4CA | En busca del dragón | Dixon\| Andy | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 1D0AA071 | Ensayos y articulos escogidos | Justo Sierra | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 9DDB9286 | Escritos sobre moralidad y eticidad | Jurgen Habermas | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| EDB9E160 | Factfulness español | Hans Rosling, Ola Rosling, Anna Rosling Rönnlund | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| F733EE5D | Familias empresariales en México: sucesión generacional y continuidad en el siglo XX | Araceli Almaraz y Luis Alfonso Ramírez | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 2007B93A | Gateway to the great books | Unknown | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| D159B651 | George Orwell | The Collected Essays\| Journalism | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| CC0900A4 | Goecia La Clave Menor Del Rey Salomon | Unknown | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 45A796B7 | Great books of the Western world | Unknown | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 04E1A4CA | Great books of the Western World. Encyclopaedia Britannica, inc., in collaboration with the University of Chi… | Hutchins\| Robert Maynard\| 1899-1977\| ed | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 24AF58E9 | Hace Falta Un Muchacho | Arturo Cuyás | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 3475CE92 | Harvard Business Review on Measuring Corporate Performance, 1998 | Robert G. Eccles | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 1F1D030C | HBR Guide to Office Politics | Dillon\| Karen | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| FC061344 | HBR's 10 Must Reads Ultimate Bpoxed Set (14 Books) | Harvard Business Review | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 6E3321E2 | Historia de la Magia | Eliphas Levi | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 750F2D1A | Historia de la vida cotidiana en Mexico s | Aurelio de los Reyes | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 5B380264 | Historia de la Vida Cotidiana en Mexico. Tomo II | Antonio Rubial Garcia (coord.) | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 667E9862 | Historia de la vida cotidiana en México: Tomo I | Pablo Escalante Gonzalbo | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 8252E656 | Historia del mundo en 47 fronteras | Jonn Elledge | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| F99E6139 | How to Fail at Almost Everything and Still Win Big: Kind of the Story of My Life | Scott Adams | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 19E3E54D | How to Invent Everything: A Survival Guide for the Stranded Time Traveler | Ryan North | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| D0BEAF95 | How to Make a New Spain | Enrique Rodríguez-Alegría | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 3019CEA4 | Hyperion 05 - Huérfanos de la Hélice | Dan Simmons | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 7C4E1B76 | Ideas Fuerza Mistica de Accion Nacional | Manuel Gomez Morin | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 87D406EA | Identidades nacionales y postnacionales | Jürgen Habermas | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| C60B8838 | Images of Organization | Gareth Morgan | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| E2C6E451 | Impro: Improvisation and the Theatre | Keith Johnstone | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 370E8732 | Influence | Cialdini\| Robert B. | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 42D989BB | Intercom on Product Management | Des Traynor | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| D7763DE1 | Juventudes fragmentadas socializacion, cl | Gonzalo Andres Saravi | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| FB79B7C5 | Killing the Dead: Vampire Epidemics from Mesopotamia to the New World | John Blair; | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| C1A18BAF | La Biblioteca De Babel | Jorge Luis Borges | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| E679B5B2 | La enciclopedia de los fantasmas | Daniel Cohen | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| D21DF8CC | La poética del espacio | Gaston Bachelard | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| E86E5B06 | La Ruina de La Casona: Novela de La Revolucion Mexicana | Estaeban Maqueo Castellanos | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| A842B914 | La vida literaria de México y la literatura mexicana durante la guerra de la independencia | Luis G. Urbina, Antonio Castro Leal (ed. lit.) | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 2F98BBAB | Las Confesiones | San Agustín | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| E6D84997 | Las Escuelas Lancasterianas en la Ciudad de Mexico | Dorthy T. Estrada | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 80C10C2D | Las Fuentes de la Civilizacion | Ellsworth Huntington | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 19638398 | Las fuerzas armadas mexicanas su funcion | Alicia Hernandez Chavez | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 3CFA75CC | Las fuerzas armadas mexicanas. Su función en el montaje de la República | Alicia Hernandez Chavez | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 8596734F | Las nuevas naciones: España y México, 1800-1850 | Jaime E. Rodríguez O. | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| C58D01A4 | Maneras de amar | Amir Levine, Rachel Heller | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| B1E8B031 | Masoneria y sociedades secretas en Mexico | Soberanes; Martinez (coords.) | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 2128822A | Mexico Tenochtitlan | Unknown | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| C7C11DD8 | Momentos estelares de la humanidad | Stefan Zweig | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| E24B0558 | Negotiation Genius | Deepak Malhotra | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| D6FA287A | Neuromante | William Gibson | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| A54E7ECC | Ni venganza ni perdón (Spanish Edition) | Fernández Menéndez\| Jorge, Scherer Ibarra\| Julio | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 6B0FF12A | Nueva historia mínima de México ilustrada | Pablo Escalante Gonzalbo\| Bernardo García Martínez\| Luis Jáuregui\| Josefina Zoraida Vá… | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| A7E7580B | Nuevo Plan Contable General Empresarial | Revista Actualidad Empresarial | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 25A9A9BC | Obvious Adams - Masters of Marketing Secrets: The Story of a Successful Marketer | Robert R. Updegraff, Dr. Robert C. Worstell | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 81AD465D | Ocultismo, Brujeria y Modas Culturales | Mircea Eliade | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| C5C0D2DE | Peopleware: Productive Projects and Teams, Third Edition (Fahad Batla's Library) | Tom DeMarco, Tim Lister | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 64707D59 | Persepolis-Vol-1-4-Spanish | Unknown | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 93465816 | Poor Charlie's Almanack The Wit and Wisdo | Zamzar | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| A6748613 | Poor Charlies Almanack The Wit and Wisdom of Charles T Munger | Zamzar | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 0D86060D | Positioning: The Battle for Your Mind | Al Ries, Jack Trout | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 3C7D77C8 | Project to Product | Mik Kersten | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| D1A53D94 | Psico cibernética: el secreto para mejorar y transformar su vida | Maxwell Maltz | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 9EA85C35 | Raise a Genius! | Laszlo Polgar | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| C128419C | Red Road from Stalingrad | Mansur Abdulin | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| DBD9527F | Reglas del desorden Habitar la metropoli | Emilio Duhau | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| B7435318 | Roald Dahls Book of Ghost Stories | Unknown | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 40F27170 | Seventy-Two Letters | Ted Chiang | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 727CC026 | Show Your Work!: 10 Ways to Share Your Creativity and Get Discovered | Kleon\| Austin | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 7612D8BB | Skunk Works | Ben R. Rich, Leo Janos | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| CFFED3BC | Slide ology The Art and Science of Creati | Nancy Duarte | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| AF298736 | Small Unit Leadership | Col. Dandridge M. Malone | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| ADA0F1BC | Soldados del Rey. El ejercito borbónico en América colonial en vísperas de la Independencia | Marchena Fernández\| Juan | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 4F426E8F | Strategy Safari | Henry Mintzberg | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 537F6BC9 | The Art of Extraordinary Confidence: Your Ultimate Path To Love, Wealth, and Freedom | Dr Aziz Gazipura PsyD | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 26737454 | The Art of Money Getting; Or, Golden Rules for Making Money | P. T. Barnum | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 88CFA775 | The Book of Bill -- Alex Hirsch -- Illustrated 2024 -- Hyperion Avenue -- 1368092209 -- 1485256db2644795f5e35… | Unknown | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| A9570281 | The Book: The Ultimate Guide to Rebuilding Civilization | Hungry Minds | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| A7A8EF8A | The Coffin of Honey | Geoffrey D. Morrison | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 4086C784 | The Culture Code: The Secrets of Highly Successful Groups | Daniel Coyle | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 9202E985 | The Gift of Fear: Survival Signals that Protect us from Violence | Gavin De Becker | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| F53474B1 | The Immersive Worlds Handbook Designing Theme Parks and -- Scott A Lukas -- First edition Waltham Massachuset… | Unknown | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 06B16CF8 | The Innovator's Dilemma: When New Technologies Cause Great Firms to Fail (Management of Innovation and Change) | Clayton M. Christensen | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 782F0A57 | The Jesuit Guide to (Almost) Everything | James Martin | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 998806D2 | The League of Extraordinary Gentlemen volume 2 | Alan Moore | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| E8B5B3F8 | The League of Extraordinary Gentlemen, Vol. 1 | Alan Moore, Kevin O'Neill | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 34922277 | The Lean Startup: How Today’s Entrepreneurs Use Continuous Innovation to Create Radically Successful Business… | Eric Ries | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| DB498420 | The Making of Prince of Persia: Journals 1985-1993 | Jordan Mechner | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 75BDF57E | The new toughness training for sports : mental, emotional, and physical conditioning from one of the world's … | Loehr\| James E | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 58CF7223 | The Orchidaceae of Mexico & Guatemala | Unknown | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| E5F1AA55 | The Product Book How to Become a Great Pr | Carlos Gonzalez de Villaumbrosia | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 0E3C599F | The Product Book: How to Become a Great Product Manager | Carlos Gonzalez de Villaumbrosia | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 697687AC | The Scaling Era: An Oral History of AI, 2019–2025 | Dwarkesh Patel\| Gavin Leech | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 081BAC90 | The Seasons of a man's life | Levinson\| Daniel J | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 7F977A07 | The Start-up of You: Adapt to the Future, Invest in Yourself, and Transform Your Career | Reid Hoffman, Ben Casnocha | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 05754713 | The Tactical Guide to Women: How Men Can Manage Risk in Dating and Marriage | Smith\| Shawn T. | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 5692E7D7 | The True Grimoire Encyclopaedia Goetica, V | Jake Stratton-Kent | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 5C08DE67 | The Wolf in CIO's Clothing: A Machiavellian Strategy for Successful IT Leadership | Tina Nunno | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 1966394B | Traction | Gino Wickman | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 99554446 | Tratado de historia de las religiones: morfología y dialéctica de lo sagrado | Mircea Eliade | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 32AEB9B9 | Treatment Plans and Interventions for Evidence-Based Psychotherapy Robert L Leahy Stephen J F Holland Lata K … | Treatment Plans, Interventions for Depression, Anxiety Disorders-Gui | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| C2376BCF | Understanding the Lean Enterprise: Strategies, Methodologies, and Principles for a More Responsive Organizati… | Andrea Chiarini\| Pauline Found\| Nicholas Rich | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| DA16C259 | Verdad y justificacion ensayos filosofico | Jurgen Habermas | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| ABC8A0DF | Vida cotidiana en la Edad Media | Julio Valdeon Baruque | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| 15501B67 | Vidas paralelas (antología) | Plutarco | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |
| E0C5D049 | Witchcraft: A Very Short Introduction | Malcolm Gaskill | Sin sinopsis | Completar desde fuente externa (no hay en el registro) |

### SIN-4. «Sinopsis» que no es sinopsis (3)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 761743DB | Nadie recuerda su propia muerte | Berenice Andrade Medina | «Sinopsis» que no es sinopsis: «LIBR12716378» | Quitar; completar desde fuente externa |
| CA62EC80 | Quick Start Guide | John Schember | «Sinopsis» que no es sinopsis: «calibre Quick Start Guide» | Quitar; completar desde fuente externa |
| 79B98C7B | The Pyramid Principle Barbara Minto Z-Library | Unknown | «Sinopsis» que no es sinopsis: «Image» | Quitar; completar desde fuente externa |

### EDT-1. Editorial vacía (153)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 120CADBD | (Vol. 97 No. 3) Harvard Business Review | Harvard Business Review (May-June 2019)-Ha | Editorial vacía | Completar desde ISBN |
| CD4C6B88 | (Vol. 97 No. 5) Harvard Business Review | Harvard Business Review (September-October | Editorial vacía | Completar desde ISBN |
| D6B5AE04 | 0465004836 text.qxd:0465004836 Codevilla | Trish Wilkinson | Editorial vacía | Completar desde ISBN |
| C619F1BA | a general introduction to the great books and to a liberal education | mortimer j. adler\| peter wolf\| robert m. hutchins | Editorial vacía | Completar desde ISBN |
| FA720267 | Armas, gérmenes y acero | Jared Diamond | Editorial vacía | Completar desde ISBN |
| FF3D20DA | Auge y caída de las grandes potencias | Paul Kennedy | Editorial vacía | Completar desde ISBN |
| 51C4CA46 | Azazel | Isaac Asimov | Editorial vacía | Completar desde ISBN |
| EA2EA884 | Baile y Cochino... | José Tomás de Cuéllar | Editorial vacía | Completar desde ISBN |
| FE4DDBAA | Cambio democrático de estructuras | Efrain Gonzalez Morfin | Editorial vacía | Completar desde ISBN |
| 9C3CB21B | Class A Guide Through the American Status | Paul Fussell | Editorial vacía | Completar desde ISBN |
| D2DDA359 | Como Fumar Marihuana Y Tener Un Buen Viaje | Howard Becker | Editorial vacía | Completar desde ISBN |
| 02DB8DC9 | Crimen y castigo (trad. Fernando Otero) | Fiódor Dostoyevski | Editorial vacía | Completar desde ISBN |
| DD77A43E | Cuentos | Fiódor Dostoyevski | Editorial vacía | Completar desde ISBN |
| E9AC9E6F | Curso de Filosofia Oculta | Eliphas Levi | Editorial vacía | Completar desde ISBN |
| 92EFFF29 | Cómo ganar amigos e influir sobre las personas | Dale Carnegie | Editorial vacía | Completar desde ISBN |
| E8DBFE47 | Daryl Kulak Hong Li auth | The Journey to Enterprise Agility Systems Thinking Organizational Legacy-Springer Interna… | Editorial vacía | Completar desde ISBN |
| D60CC052 | Data Visualization for All | Jack Dougherty, Ilya Ilyankou | Editorial vacía | Completar desde ISBN |
| C4BE2A0D | Del Paganismo Al Cristianismo. La Época De Constantino El Grande | Burckhardt Jacob | Editorial vacía | Completar desde ISBN |
| 89331972 | Dirk Gently, Agencia de investigaciones holísticas | Douglas Adams | Editorial vacía | Completar desde ISBN |
| C369CE0D | Diálogo en el infierno entre Maquiavelo y Montesquieu | Maurice Joly | Editorial vacía | Completar desde ISBN |
| C3387468 | Documentos para la historia de Méjico. Tomo II. | Antonio de Robles | Editorial vacía | Completar desde ISBN |
| 0522EA15 | Dune | Frank Herbert | Editorial vacía | Completar desde ISBN |
| A4E3A71B | East of Eden | John Steinbeck | Editorial vacía | Completar desde ISBN |
| 3F4E71D5 | Eifelheim | Michael F. Flynn | Editorial vacía | Completar desde ISBN |
| 2ED76D33 | El arte de la prudencia | Baltasar Gracián | Editorial vacía | Completar desde ISBN |
| C0CE1191 | El cantar de los Nibelungos | Anónimo | Editorial vacía | Completar desde ISBN |
| C19F36DC | El cielo y sus maravillas y el infierno de cosas vistas y oídas | Emanuel Swedenborg | Editorial vacía | Completar desde ISBN |
| 0C60794F | El corazón condenado (Hellraiser) | Clive Barker | Editorial vacía | Completar desde ISBN |
| 72824B99 | El corazón de las tinieblas [T. Sergio Pitol] | Joseph Conrad | Editorial vacía | Completar desde ISBN |
| 1E502F1B | El evangelio del mal | Patrick Graham | Editorial vacía | Completar desde ISBN |
| A2236FB2 | El federalista | Alexander Hamilton, James Madison, John Jay | Editorial vacía | Completar desde ISBN |
| C957362E | El Gatopardo | Giuseppe Tomasi di Lampedusa | Editorial vacía | Completar desde ISBN |
| 97406A75 | El guardián entre el centeno | J. D. Salinger | Editorial vacía | Completar desde ISBN |
| 507A88C6 | El hijo | Philipp Meyer | Editorial vacía | Completar desde ISBN |
| 3E1D2010 | El hombre mediocre | José Ingenieros | Editorial vacía | Completar desde ISBN |
| 94DA099A | El Mono Desnudo | Desmond Morris | Editorial vacía | Completar desde ISBN |
| 89A0B0D2 | El morador | Daria Pietrzak | Editorial vacía | Completar desde ISBN |
| 4D8B9533 | El mundo de ayer | Stefan Zweig | Editorial vacía | Completar desde ISBN |
| 961222EA | El paraíso recuperado | Hugo Bouter | Editorial vacía | Completar desde ISBN |
| 522CC78F | El Rey de Amarillo | Robert W. Chambers | Editorial vacía | Completar desde ISBN |
| 99A48536 | El ruido y la furia | William Faulkner | Editorial vacía | Completar desde ISBN |
| EF694BCB | Emilio o De la educación | Jean-Jacques Rousseau | Editorial vacía | Completar desde ISBN |
| B119C4CA | En busca del dragón | Dixon\| Andy | Editorial vacía | Completar desde ISBN |
| E25BE326 | Enciclopedia de las cosas que nunca existieron / Encyclopedia of Things that never Existed | Michael Page, Robert R. Ingpen, Juan Manuel Ibeas | Editorial vacía | Completar desde ISBN |
| 1D0AA071 | Ensayos y articulos escogidos | Justo Sierra | Editorial vacía | Completar desde ISBN |
| 6D39CFFE | Entre Dos Fuegos | Christopher Buehlman | Editorial vacía | Completar desde ISBN |
| 9DDB9286 | Escritos sobre moralidad y eticidad | Jurgen Habermas | Editorial vacía | Completar desde ISBN |
| B7AC9D05 | Fahrenheit 451 | Ray Bradbury | Editorial vacía | Completar desde ISBN |
| F733EE5D | Familias empresariales en México: sucesión generacional y continuidad en el siglo XX | Araceli Almaraz y Luis Alfonso Ramírez | Editorial vacía | Completar desde ISBN |
| 7939DD29 | Fear Is Just a Word: A Missing Daughter, a Violent Cartel, and a Mother's Quest for Vengeance | Azam Ahmed | Editorial vacía | Completar desde ISBN |
| CB9FE0CC | Feminismo pasado y presente | Camille Paglia | Editorial vacía | Completar desde ISBN |
| 2007B93A | Gateway to the great books | Unknown | Editorial vacía | Completar desde ISBN |
| D159B651 | George Orwell | The Collected Essays\| Journalism | Editorial vacía | Completar desde ISBN |
| CC0900A4 | Goecia La Clave Menor Del Rey Salomon | Unknown | Editorial vacía | Completar desde ISBN |
| 45A796B7 | Great books of the Western world | Unknown | Editorial vacía | Completar desde ISBN |
| 04E1A4CA | Great books of the Western World. Encyclopaedia Britannica, inc., in collaboration with the University of Chi… | Hutchins\| Robert Maynard\| 1899-1977\| ed | Editorial vacía | Completar desde ISBN |
| 83A0B898 | Guía del autoestopista galáctico: edición definitiva | Douglas Adams | Editorial vacía | Completar desde ISBN |
| 27151908 | Harvard Business Review Manager's Handbook: The 17 Skills Leaders Need to Stand Out | Harvard Business Review | Editorial vacía | Completar desde ISBN |
| 3475CE92 | Harvard Business Review on Measuring Corporate Performance, 1998 | Robert G. Eccles | Editorial vacía | Completar desde ISBN |
| FC061344 | HBR's 10 Must Reads Ultimate Bpoxed Set (14 Books) | Harvard Business Review | Editorial vacía | Completar desde ISBN |
| 6E3321E2 | Historia de la Magia | Eliphas Levi | Editorial vacía | Completar desde ISBN |
| 750F2D1A | Historia de la vida cotidiana en Mexico s | Aurelio de los Reyes | Editorial vacía | Completar desde ISBN |
| 5B380264 | Historia de la Vida Cotidiana en Mexico. Tomo II | Antonio Rubial Garcia (coord.) | Editorial vacía | Completar desde ISBN |
| 667E9862 | Historia de la vida cotidiana en México: Tomo I | Pablo Escalante Gonzalbo | Editorial vacía | Completar desde ISBN |
| 8252E656 | Historia del mundo en 47 fronteras | Jonn Elledge | Editorial vacía | Completar desde ISBN |
| F8FD6304 | Hombres en tiempos de oscuridad | Hannah Arendt | Editorial vacía | Completar desde ISBN |
| D0BEAF95 | How to Make a New Spain | Enrique Rodríguez-Alegría | Editorial vacía | Completar desde ISBN |
| 3019CEA4 | Hyperion 05 - Huérfanos de la Hélice | Dan Simmons | Editorial vacía | Completar desde ISBN |
| 7C4E1B76 | Ideas Fuerza Mistica de Accion Nacional | Manuel Gomez Morin | Editorial vacía | Completar desde ISBN |
| C60B8838 | Images of Organization | Gareth Morgan | Editorial vacía | Completar desde ISBN |
| E5D27F72 | Instrucciones para vivir en México | Jorge Ibargüengoitia | Editorial vacía | Completar desde ISBN |
| 42D989BB | Intercom on Product Management | Des Traynor | Editorial vacía | Completar desde ISBN |
| D7763DE1 | Juventudes fragmentadas socializacion, cl | Gonzalo Andres Saravi | Editorial vacía | Completar desde ISBN |
| 0692FF83 | La abolición del hombre | C. S. Lewis | Editorial vacía | Completar desde ISBN |
| DC4DBA51 | La canción de Aquiles | Madeline Miller | Editorial vacía | Completar desde ISBN |
| D51B3472 | La Casa En El Confin De La Tierra | William H. Hodgson | Editorial vacía | Completar desde ISBN |
| 46437545 | La conquista de México | Hugh Thomas | Editorial vacía | Completar desde ISBN |
| E15DCE6C | La cresta de Ilión | Cristina Rivera Garza | Editorial vacía | Completar desde ISBN |
| FCABF6C8 | La Edad Media, I. Bárbaros, cristianos y musulmanes | Umberto Eco | Editorial vacía | Completar desde ISBN |
| BB648508 | La Granja Groosham | Anthony Horowitz | Editorial vacía | Completar desde ISBN |
| B6996A7F | La mentalidad anticapitalista (ed. 2011) | Ludwig von Mises | Editorial vacía | Completar desde ISBN |
| 19FBCD6A | La noche de Tlatelolco | Elena Poniatowska | Editorial vacía | Completar desde ISBN |
| 08EFA0D8 | La opinión pública | Walter Lippmann | Editorial vacía | Completar desde ISBN |
| 095B2F2E | La rama dorada | James George Frazer | Editorial vacía | Completar desde ISBN |
| E86E5B06 | La Ruina de La Casona: Novela de La Revolucion Mexicana | Estaeban Maqueo Castellanos | Editorial vacía | Completar desde ISBN |
| EE917592 | La silla del águila | Carlos Fuentes | Editorial vacía | Completar desde ISBN |
| 263C1017 | La sociedad del espectáculo | Guy Debord | Editorial vacía | Completar desde ISBN |
| A842B914 | La vida literaria de México y la literatura mexicana durante la guerra de la independencia | Luis G. Urbina, Antonio Castro Leal (ed. lit.) | Editorial vacía | Completar desde ISBN |
| E6D84997 | Las Escuelas Lancasterianas en la Ciudad de Mexico | Dorthy T. Estrada | Editorial vacía | Completar desde ISBN |
| 5D4A3F75 | Las flores del mal | Charles Baudelaire | Editorial vacía | Completar desde ISBN |
| 80C10C2D | Las Fuentes de la Civilizacion | Ellsworth Huntington | Editorial vacía | Completar desde ISBN |
| 19638398 | Las fuerzas armadas mexicanas su funcion | Alicia Hernandez Chavez | Editorial vacía | Completar desde ISBN |
| 3CFA75CC | Las fuerzas armadas mexicanas. Su función en el montaje de la República | Alicia Hernandez Chavez | Editorial vacía | Completar desde ISBN |
| C1DEC122 | Las palabras y las cosas | Michel Foucault | Editorial vacía | Completar desde ISBN |
| 8B4FCD77 | Las venas abiertas de América Latina | Eduardo Galeano | Editorial vacía | Completar desde ISBN |
| 63BF7C27 | Lo siniestro | Sigmund Freud | Editorial vacía | Completar desde ISBN |
| 4D279B8B | Los hombres son de Marte, las mujeres son de Venus | John Gray | Editorial vacía | Completar desde ISBN |
| 8E3529E3 | Los Pueblos de la Tierra Media | J. R. R. Tolkien | Editorial vacía | Completar desde ISBN |
| 206ADBF4 | Malleus Maleficarum | Heinrich Institoris, Jakob Sprenger | Editorial vacía | Completar desde ISBN |
| D6B45CAD | Manuscrito encontrado en Zaragoza | Jan Potocki | Editorial vacía | Completar desde ISBN |
| B1E8B031 | Masoneria y sociedades secretas en Mexico | Soberanes; Martinez (coords.) | Editorial vacía | Completar desde ISBN |
| A92E0C2F | Meridiano de Sangre | Cormac McCarthy | Editorial vacía | Completar desde ISBN |
| 21772434 | Mero Cristianismo | C. S. Lewis | Editorial vacía | Completar desde ISBN |
| 2128822A | Mexico Tenochtitlan | Unknown | Editorial vacía | Completar desde ISBN |
| BCEE83A4 | Nadie me verá llorar | Cristina Rivera Garza | Editorial vacía | Completar desde ISBN |
| D6FA287A | Neuromante | William Gibson | Editorial vacía | Completar desde ISBN |
| 557D4E7C | No es medianoche quien quiere | António Lobo Antunes | Editorial vacía | Completar desde ISBN |
| 7C7EC9C0 | No hay mal que por bien no venga | Kate Bowler | Editorial vacía | Completar desde ISBN |
| 3ADEC281 | Noticias del Imperio | Fernando del Paso | Editorial vacía | Completar desde ISBN |
| A7E7580B | Nuevo Plan Contable General Empresarial | Revista Actualidad Empresarial | Editorial vacía | Completar desde ISBN |
| DDD2C5FB | On Savage Shores: How Indigenous Americans Discovered Europe | Caroline Dodds Pennock | Editorial vacía | Completar desde ISBN |
| 138FF3A2 | Ontología del Lenguaje | Rafael Echeverría | Editorial vacía | Completar desde ISBN |
| 64707D59 | Persepolis-Vol-1-4-Spanish | Unknown | Editorial vacía | Completar desde ISBN |
| 93465816 | Poor Charlie's Almanack The Wit and Wisdo | Zamzar | Editorial vacía | Completar desde ISBN |
| A6748613 | Poor Charlies Almanack The Wit and Wisdom of Charles T Munger | Zamzar | Editorial vacía | Completar desde ISBN |
| CB63E9B6 | Problemas de legitimación en el capitalismo tardío | Jürgen Habermas | Editorial vacía | Completar desde ISBN |
| 1BE5755C | Pórtico | Frederik Pohl | Editorial vacía | Completar desde ISBN |
| CA62EC80 | Quick Start Guide | John Schember | Editorial vacía | Completar desde ISBN |
| 9EA85C35 | Raise a Genius! | Laszlo Polgar | Editorial vacía | Completar desde ISBN |
| DBD9527F | Reglas del desorden Habitar la metropoli | Emilio Duhau | Editorial vacía | Completar desde ISBN |
| B7435318 | Roald Dahls Book of Ghost Stories | Unknown | Editorial vacía | Completar desde ISBN |
| 40F27170 | Seventy-Two Letters | Ted Chiang | Editorial vacía | Completar desde ISBN |
| 33AEAA53 | Siddhartha | Hermann Hesse | Editorial vacía | Completar desde ISBN |
| CFFED3BC | Slide ology The Art and Science of Creati | Nancy Duarte | Editorial vacía | Completar desde ISBN |
| ADA0F1BC | Soldados del Rey. El ejercito borbónico en América colonial en vísperas de la Independencia | Marchena Fernández\| Juan | Editorial vacía | Completar desde ISBN |
| 4D84164A | Sí… ¡de acuerdo! | Roger Fisher, William Ury | Editorial vacía | Completar desde ISBN |
| BDDC19B5 | Terror y utopía | Karl Schlögel | Editorial vacía | Completar desde ISBN |
| 26737454 | The Art of Money Getting; Or, Golden Rules for Making Money | P. T. Barnum | Editorial vacía | Completar desde ISBN |
| 88CFA775 | The Book of Bill -- Alex Hirsch -- Illustrated 2024 -- Hyperion Avenue -- 1368092209 -- 1485256db2644795f5e35… | Unknown | Editorial vacía | Completar desde ISBN |
| A9570281 | The Book: The Ultimate Guide to Rebuilding Civilization | Hungry Minds | Editorial vacía | Completar desde ISBN |
| F53474B1 | The Immersive Worlds Handbook Designing Theme Parks and -- Scott A Lukas -- First edition Waltham Massachuset… | Unknown | Editorial vacía | Completar desde ISBN |
| 998806D2 | The League of Extraordinary Gentlemen volume 2 | Alan Moore | Editorial vacía | Completar desde ISBN |
| E8B5B3F8 | The League of Extraordinary Gentlemen, Vol. 1 | Alan Moore, Kevin O'Neill | Editorial vacía | Completar desde ISBN |
| DB498420 | The Making of Prince of Persia: Journals 1985-1993 | Jordan Mechner | Editorial vacía | Completar desde ISBN |
| 34587FD9 | The New Gold Standard: 5 Leadership Principles for Creating a Legendary Customer Experience Courtesy of the R… | Joseph A. Michelli | Editorial vacía | Completar desde ISBN |
| 75BDF57E | The new toughness training for sports : mental, emotional, and physical conditioning from one of the world's … | Loehr\| James E | Editorial vacía | Completar desde ISBN |
| 58CF7223 | The Orchidaceae of Mexico & Guatemala | Unknown | Editorial vacía | Completar desde ISBN |
| E5F1AA55 | The Product Book How to Become a Great Pr | Carlos Gonzalez de Villaumbrosia | Editorial vacía | Completar desde ISBN |
| 0E3C599F | The Product Book: How to Become a Great Product Manager | Carlos Gonzalez de Villaumbrosia | Editorial vacía | Completar desde ISBN |
| 79B98C7B | The Pyramid Principle Barbara Minto Z-Library | Unknown | Editorial vacía | Completar desde ISBN |
| 081BAC90 | The Seasons of a man's life | Levinson\| Daniel J | Editorial vacía | Completar desde ISBN |
| 5692E7D7 | The True Grimoire Encyclopaedia Goetica, V | Jake Stratton-Kent | Editorial vacía | Completar desde ISBN |
| D1EDE390 | Tierra americana | Jeanine Cummins | Editorial vacía | Completar desde ISBN |
| F066C49E | Trainspotting | Irvine Welsh | Editorial vacía | Completar desde ISBN |
| 32AEB9B9 | Treatment Plans and Interventions for Evidence-Based Psychotherapy Robert L Leahy Stephen J F Holland Lata K … | Treatment Plans, Interventions for Depression, Anxiety Disorders-Gui | Editorial vacía | Completar desde ISBN |
| E4430B78 | Un antropólogo en Marte | Oliver Sacks | Editorial vacía | Completar desde ISBN |
| C2376BCF | Understanding the Lean Enterprise: Strategies, Methodologies, and Principles for a More Responsive Organizati… | Andrea Chiarini\| Pauline Found\| Nicholas Rich | Editorial vacía | Completar desde ISBN |
| DA16C259 | Verdad y justificacion ensayos filosofico | Jurgen Habermas | Editorial vacía | Completar desde ISBN |
| ABC8A0DF | Vida cotidiana en la Edad Media | Julio Valdeon Baruque | Editorial vacía | Completar desde ISBN |
| 15501B67 | Vidas paralelas (antología) | Plutarco | Editorial vacía | Completar desde ISBN |
| 19842527 | Vigilar y castigar | Michel Foucault | Editorial vacía | Completar desde ISBN |
| BFB84442 | Yo creí en Hitler | Baldur von Schirach | Editorial vacía | Completar desde ISBN |
| A1E22508 | ¿El fin de la Historia? y otros ensayos | Francis Fukuyama | Editorial vacía | Completar desde ISBN |

### ID-1. Sin identificadores (2)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 3019CEA4 | Hyperion 05 - Huérfanos de la Hélice | Dan Simmons | Sin identificadores (ISBN ni otro) | Buscar por título y autor |
| 3627EC84 | Una breve estancia en el infierno | Steven L. Peck | Sin identificadores (ISBN ni otro) | Buscar por título y autor |

### ID-2. ISBN con formato inválido (3)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 5B4AF32D | Nuestra parte de noche | Mariana Enriquez | ISBN con formato inválido «1125246» (largo 7) | Corregir ISBN o quitarlo |
| 7ECEBB26 | The Product Manager's Handbook | Linda Gorchels | ISBN con formato inválido «007177341X» (largo 10) | Corregir ISBN o quitarlo |
| 721CA719 | Wintergirls | Laurie Halse Anderson | ISBN con formato inválido «067001110X» (largo 10) | Corregir ISBN o quitarlo |

### GEN-1. Sin géneros (355)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 120CADBD | (Vol. 97 No. 3) Harvard Business Review | Harvard Business Review (May-June 2019)-Ha | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| CD4C6B88 | (Vol. 97 No. 5) Harvard Business Review | Harvard Business Review (September-October | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| D6B5AE04 | 0465004836 text.qxd:0465004836 Codevilla | Trish Wilkinson | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| C5078C3B | 7 Powers: The Foundations of Business Strategy | Hamilton Helmer | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 08400114 | A Good Man Is Hard to Find and Other Stories | Flannery O'Connor | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| D5000794 | A Story of Us | Lesley Newson;Peter Richerson; | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| C36BCA9E | Accelerate | Forsgren PhD | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 07FDC55F | Agentes del imperio | Noel Malcolm | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 276BE118 | All Marketers Are Liars : The Underground Classic That Explains How Marketing Really Works--And Why Authentic… | Seth Godin | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 32848ABB | American Awakening | Joshua Mitchell | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 7F1FDCF8 | Amp It Up | Frank Slootman | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| A0742D83 | Amplitud (Range) | David Epstein | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| E5B14F4F | An Anxious Age | Joseph Bottum | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 3B5E749B | An Introduction to Parapsychology | Kevin Brewer | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 0F50D990 | Anatomia de la Melancolia | Robert Burton | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| F730EF1E | Angel Down: A Novel | Daniel Kraus | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 39516B6C | Anxious People: A Novel | Fredrik Backman | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 4B5BF246 | Aristoteles | W. David Ross | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| D6780424 | Asceticism of the Mind: Forms of Attention and Self-Transformation in Late Antique Monasticism | Inbar Graiver | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 0D317146 | Ask Your Developer | Jeff Lawson | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 0BC999A8 | Atomic Habits: Tiny Changes, Remarkable Results: An Easy & Proven Way to Build Good Habits & Break Bad Ones | James Clear | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 720D2242 | Automate the Boring Stuff With Python: Practical Programming for Total Beginners | Al Sweigart | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 0B1D06C2 | B07QT9QR41 (NF) | Gene Kim | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| E2A41135 | Bad Blood: Secrets and Lies in a Silicon Valley Startup | John Carreyrou | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 6F1B284B | Bad Dreams in the Night | Adam Ellis | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 222BF49D | Barking Up the Wrong Tree | Eric Barker | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 3E0CCC58 | Basic Economics 4th Ed | Sowell\| Thomas | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 8F15893A | Basic Economics, Fourth Edition: A Common Sense Guide to the Economy | Thomas Sowell | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 9E95A565 | Blood Gun Money | Ioan Grillo | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| AB282968 | Blueprint: The Evolutionary Origins of a Good Society | Nicholas A. Christakis, James H. Fowler | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 0E5DC526 | Boom: Bubbles and the End of Stagnation | Byrne Hobart, Tobias Huber | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| D7F07689 | Bucareli 158 | José Manuel Cuéllar Moreno | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 829020E6 | Built to Last | Jim Collins | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| C341441F | Burn: New Research Blows the Lid Off How We Really Burn Calories, Lose Weight, and Stay Healthy | Herman Pontzer PhD | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| EC41463C | Business and Competitive Analysis: Effective Application of New and Classic Methods | Craig S. Fleisher, Babette E. Bensoussan | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| FE4DDBAA | Cambio democrático de estructuras | Efrain Gonzalez Morfin | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 457B59F5 | Carlos Slim | Diego Osorno | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| B4CC4A50 | Chaos | Tom O'Neill, Dan Piepenbring | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 9C3CB21B | Class A Guide Through the American Status | Paul Fussell | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 072F3565 | Class: A Guide Through the American Status System | Paul Fussell | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 23E9394D | Clave Mayor Del Rey Salomon, La | Liddell S. MacGregor Mathers | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 61C9AFAF | Click Here | Alex Schultz | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 0DB35A49 | Colin Wilson's 'Occult Trilogy': A Guide for Students | Colin Stanley | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 5F5054BD | Collected Works of C.G. Jung, Volume 7: Two Essays in Analytical Psychology | Jung\| C. G.\| Hull\| R. F.C.\| Adler\| Gerhard | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 538238DB | Collected Works of C.G. Jung, Volume 9 (Part 2). | C. G. Jung | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| D2DDA359 | Como Fumar Marihuana Y Tener Un Buen Viaje | Howard Becker | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| DAEC8743 | Company of One | Paul Jarvis | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| F6C8F0FC | Compendium Maleficarum | Francesco Maria Guazzo, E. Allen Ashwin, Montague Summers | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 9BE4FF58 | Continuous Delivery: Reliable Software Releases Through Build, Test, and Deployment Automation | Jez Humble, David Farley | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 717958B0 | Corporate Turnaround Artistry: Fix Any Business in 100 Days | Jeff Sands | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 449FC431 | Creative Selection | Ken Kocienda | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| DA5BDADD | Creativity, Inc.: Overcoming the Unseen Forces That Stand in the Way of True Inspiration | Ed Catmull, Amy Wallace | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 0CA67D4F | Crossed Keys | Michael Cecchetelli, Peter Grey | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| E9AC9E6F | Curso de Filosofia Oculta | Eliphas Levi | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 9BCE719B | Cynical Theories | Helen Pluckrose;James A. Lindsay; | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| E8DBFE47 | Daryl Kulak Hong Li auth | The Journey to Enterprise Agility Systems Thinking Organizational Legacy-Springer Interna… | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| D54B08FB | Data Science From Scratch | Joel Grus | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| D60CC052 | Data Visualization for All | Jack Dougherty, Ilya Ilyankou | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 1674B647 | Dataclysm | Christian Rudder | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 88815D92 | De cero a uno. Cómo inventar el futuro | Peter Thiel | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 63FF4B56 | Dedicated: The Case for Commitment in an Age of Infinite Browsing | Pete Davis | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| C4BE2A0D | Del Paganismo Al Cristianismo. La Época De Constantino El Grande | Burckhardt Jacob | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 04E9D3DB | Del paganismo al cristianismo: la época de Constantino el Grande | Jacob Burckhardt | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 1C3953DF | DERECHO DE REPLICA | Carlos Ahumada | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| DA56EDC5 | Diecinueve garras y un pájaro oscuro | Agustina Bazterrica | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| C3387468 | Documentos para la historia de Méjico. Tomo II. | Antonio de Robles | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| EFF37A37 | Double Your Profits | Bob Fifer | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 79D160F9 | Drive: The Surprising Truth About What Motivates Us | Daniel H. Pink | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| A4E3A71B | East of Eden | John Steinbeck | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 4EC9E745 | Ego Is the Enemy | Ryan Holiday | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| C0CE1191 | El cantar de los Nibelungos | Anónimo | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| C19F36DC | El cielo y sus maravillas y el infierno de cosas vistas y oídas | Emanuel Swedenborg | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 1E502F1B | El evangelio del mal | Patrick Graham | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| C957362E | El Gatopardo | Giuseppe Tomasi di Lampedusa | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 94DA099A | El Mono Desnudo | Desmond Morris | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 89A0B0D2 | El morador | Daria Pietrzak | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 0E9B576F | El morador de las tinieblas | H. P. Lovecraft | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 552D9765 | El poder de los mercados: Entendiendo su Mensaje | Roberto Ruarte | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| DCA9AA79 | El siglo soviético. Arqueologia de un mundo perdido | Karl Schlögel | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 2F06CA02 | El último samurái (Spanish Edition) | HELEN DEWITT | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 366CB502 | Elegant Defense, An: The Extraordinary New Science of the Immune System: A Tale in Four Lives | Matt Richtel | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 9BA7271F | EN 90 MINUTOS - PACK CIENTIFICOS 1. CURIE, EINSTEIN, BOHR HAWKING, NEWTON Y GALILEO | Paul Strathern | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| E25BE326 | Enciclopedia de las cosas que nunca existieron / Encyclopedia of Things that never Existed | Michael Page, Robert R. Ingpen, Juan Manuel Ibeas | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 1D0AA071 | Ensayos y articulos escogidos | Justo Sierra | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 6D39CFFE | Entre Dos Fuegos | Christopher Buehlman | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 9DDB9286 | Escritos sobre moralidad y eticidad | Jurgen Habermas | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| EACFF298 | Execution : The Discipline of Getting Things Done | Larry Bossidy | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| A3766ADA | Execution Excellence: Making Strategy Work Using the Balanced Scorecard | Sanjiv Anand | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 36002D35 | Experimentation Works | Stefan H. Thomke | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| EDB9E160 | Factfulness español | Hans Rosling, Ola Rosling, Anna Rosling Rönnlund | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| F733EE5D | Familias empresariales en México: sucesión generacional y continuidad en el siglo XX | Araceli Almaraz y Luis Alfonso Ramírez | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 7939DD29 | Fear Is Just a Word: A Missing Daughter, a Violent Cartel, and a Mother's Quest for Vengeance | Azam Ahmed | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 3B6FD171 | Filth Eaters | Ito Romo | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| CD114852 | Financial Literacy for Managers | Richard Lambert | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 3FF3A16D | Fire & Blood | T. R. Fehrenbach | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 37E9A716 | For a Left Populism | Chantal Mouffe | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 1AFA8D2A | Founder vs Investor | Elizabeth Joy Zalman | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| CBD57944 | Frightful Folklore of North America | Mike Bass | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 679246CB | From Bacteria to Bach and Back | Daniel C. Dennett | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| D159B651 | George Orwell | The Collected Essays\| Journalism | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| CC0900A4 | Goecia La Clave Menor Del Rey Salomon | Unknown | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| F5A12C94 | Good to Great | Jim Collins | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| E3054300 | Great Applications for Business School | Paul Bodine | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 10A26A99 | Grit | Angela Duckworth | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 27151908 | Harvard Business Review Manager's Handbook: The 17 Skills Leaders Need to Stand Out | Harvard Business Review | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 3475CE92 | Harvard Business Review on Measuring Corporate Performance, 1998 | Robert G. Eccles | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| FB4E2428 | HBR 20-Minute Manager Boxed Set | Harvard Business Review | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 1F1D030C | HBR Guide to Office Politics | Dillon\| Karen | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 46CE42DA | HBR's 10 Must Reads on Emotional Intelligence (with featured article "What Makes a Leader?" by Daniel Goleman… | Harvard Business Review | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| FC061344 | HBR's 10 Must Reads Ultimate Bpoxed Set (14 Books) | Harvard Business Review | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 6E3321E2 | Historia de la Magia | Eliphas Levi | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 750F2D1A | Historia de la vida cotidiana en Mexico s | Aurelio de los Reyes | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 5B380264 | Historia de la Vida Cotidiana en Mexico. Tomo II | Antonio Rubial Garcia (coord.) | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 667E9862 | Historia de la vida cotidiana en México: Tomo I | Pablo Escalante Gonzalbo | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 9E81969A | Historia de Mexico | Lucas Alaman | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 8252E656 | Historia del mundo en 47 fronteras | Jonn Elledge | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| F49DD80C | Historia económica general de México: de la colonia a nuestros días | Sandra Kuntz Ficker | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| AD726DDC | How Big Things Get Done: The Surprising Factors That Determine the Fate of Every Project, from Home Renovatio… | Bent Flyvbjerg, Dan Gardner | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| A88D7D8E | How to Build a Dinosaur: The New Science of Reverse Evolution | James Gorman | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 19141C77 | How to Change Your Mind: What the New Science of Psychedelics Teaches Us About Consciousness, Dying, Addictio… | Michael Pollan | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| F99E6139 | How to Fail at Almost Everything and Still Win Big: Kind of the Story of My Life | Scott Adams | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 19E3E54D | How to Invent Everything: A Survival Guide for the Stranded Time Traveler | Ryan North | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 5E80FBAA | How to Lead in Product Management: Practices to Align Stakeholders, Guide Development Teams, and Create Value… | Pichler\| Roman | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| D0BEAF95 | How to Make a New Spain | Enrique Rodríguez-Alegría | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| F0EEF51C | How to Measure Anything | Douglas W. Hubbard | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 9CC46318 | How to Not Die Alone: The Surprising Science That Will Help You Find Love | Logan Ury | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| B37E8066 | Humor, Seriously: Why Humor Is a Secret Weapon in Business and Life (And how anyone can harness it. Even you.) | Jennifer Aaker, Naomi Bagdonas | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 7918C405 | I See Satan Fall Like Lightning | Rene Girard, James G. Williams | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 7C4E1B76 | Ideas Fuerza Mistica de Accion Nacional | Manuel Gomez Morin | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| EE2CCE75 | If You're an Egalitarian, How Come You're So Rich? | G. A. Cohen | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| C60B8838 | Images of Organization | Gareth Morgan | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| E2C6E451 | Impro: Improvisation and the Theatre | Keith Johnstone | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 0C3C1086 | Impromptu: Amplifying Our Humanity Through AI | Reid Hoffman | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 370E8732 | Influence | Cialdini\| Robert B. | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| D2A1751F | INSPIRED: How to Create Tech Products Customers Love | Marty Cagan | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 42D989BB | Intercom on Product Management | Des Traynor | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| F8DD156E | Investing 101 | Michele Cagan | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| D7763DE1 | Juventudes fragmentadas socializacion, cl | Gonzalo Andres Saravi | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| FB79B7C5 | Killing the Dead: Vampire Epidemics from Mesopotamia to the New World | John Blair; | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 9C426DCA | Know Thyself | Stephen M Fleming | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 784B18A2 | Kubark: Counterintelligence Interrogation | Central Intelligence Agency (cia) Staff | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| FA4C3CB7 | La Castañeda | Cristina Rivera Garza | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 74074A12 | La empresa E-Myth | Michael E. Gerber | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| E679B5B2 | La enciclopedia de los fantasmas | Daniel Cohen | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| F9EF7C75 | La gran historia de todo | David Christian | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| D21DF8CC | La poética del espacio | Gaston Bachelard | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| E86E5B06 | La Ruina de La Casona: Novela de La Revolucion Mexicana | Estaeban Maqueo Castellanos | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 004A9F2B | La Sociedad por la Preservación de los Kaiju | John Scalzi | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| A842B914 | La vida literaria de México y la literatura mexicana durante la guerra de la independencia | Luis G. Urbina, Antonio Castro Leal (ed. lit.) | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| E6D84997 | Las Escuelas Lancasterianas en la Ciudad de Mexico | Dorthy T. Estrada | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 80C10C2D | Las Fuentes de la Civilizacion | Ellsworth Huntington | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 19638398 | Las fuerzas armadas mexicanas su funcion | Alicia Hernandez Chavez | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 3CFA75CC | Las fuerzas armadas mexicanas. Su función en el montaje de la República | Alicia Hernandez Chavez | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 8596734F | Las nuevas naciones: España y México, 1800-1850 | Jaime E. Rodríguez O. | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| C1DEC122 | Las palabras y las cosas | Michel Foucault | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 3CE500D2 | Leadership Strategy and Tactics | Jocko Willink | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 4D3ABC3B | Leonardo da Vinci | Walter Isaacson | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 4A92A179 | Lights Out | Thomas Gryta | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| E61D4DCC | Los alquimistas | Neil Irwin | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 9A3B23C9 | Made in America | Sam Walton | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 0A3345A3 | Made to Stick | Chip Heath | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| BA8AB133 | Main Street Millionaire: How to Make Extraordinary Wealth Buying Ordinary Businesses | Codie Sanchez | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 32687837 | Making Work Visible | Dominica DeGrandis | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 290B0E6F | Man's Search for Meaning | Viktor Frankl | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| D712E316 | Management 3.0; Leading Agile Developers, Developing Agile Leaders | Jurgen Appelo | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| C58D01A4 | Maneras de amar | Amir Levine, Rachel Heller | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| B1E8B031 | Masoneria y sociedades secretas en Mexico | Soberanes; Martinez (coords.) | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 83FC88C6 | Mastering Bitcoin | Andreas M. Antonopoulos | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| D686F9F0 | Mastering Ethereum | Andreas M. Antonopoulos, Gavin Wood Ph. D. | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 0CFAD30F | Mephistopheles: The Devil in the Modern World | Jeffrey Burton Russell | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 2128822A | Mexico Tenochtitlan | Unknown | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 86B16782 | Mind Fixers | Anne Harrington | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| F6BD860D | Mindset: The New Psychology of Success (Updated Edition) | Carol S. Dweck | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| C7C11DD8 | Momentos estelares de la humanidad | Stefan Zweig | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 761743DB | Nadie recuerda su propia muerte | Berenice Andrade Medina | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| E24B0558 | Negotiation Genius | Deepak Malhotra | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 09C5819D | Never Split the Difference: Negotiating as if Your Life Depended on It | Chris Voss | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| A54E7ECC | Ni venganza ni perdón (Spanish Edition) | Fernández Menéndez\| Jorge, Scherer Ibarra\| Julio | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 5B4AF32D | Nuestra parte de noche | Mariana Enriquez | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 6B0FF12A | Nueva historia mínima de México ilustrada | Pablo Escalante Gonzalbo\| Bernardo García Martínez\| Luis Jáuregui\| Josefina Zoraida Vá… | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| A7E7580B | Nuevo Plan Contable General Empresarial | Revista Actualidad Empresarial | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 25A9A9BC | Obvious Adams - Masters of Marketing Secrets: The Story of a Successful Marketer | Robert R. Updegraff, Dr. Robert C. Worstell | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| F4051B40 | Occultism and Modern Science | T. Konstantin Oesterreich | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| DCFA630E | Occultism for Beginners | William H. Dower | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 81AD465D | Ocultismo, Brujeria y Modas Culturales | Mircea Eliade | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| DDD2C5FB | On Savage Shores: How Indigenous Americans Discovered Europe | Caroline Dodds Pennock | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 8AC04E5B | Organizational Behavior: Managing People and Organizations | Ricky W. Griffin | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 98BBA7DC | Outliers | Malcolm Gladwell | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| C5C0D2DE | Peopleware: Productive Projects and Teams, Third Edition (Fahad Batla's Library) | Tom DeMarco, Tim Lister | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| BC2AD8E5 | Permission Marketing™ | Godin\| Seth | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 64707D59 | Persepolis-Vol-1-4-Spanish | Unknown | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 855B9E5B | Playing to Win: How Strategy Really Works | A. G. Lafley, Roger L. Martin | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 449F6D9E | Poor Charlie's Almanack | Charles T. Munger | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 93465816 | Poor Charlie's Almanack The Wit and Wisdo | Zamzar | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 19E5E687 | Poor Charlie's Almanack: The Wit and Wisdom of Charles T Munger | Charles T. Munger | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| A6748613 | Poor Charlies Almanack The Wit and Wisdom of Charles T Munger | Zamzar | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 327D8DAB | Poor Charlie’s Almanack: The Essential Wit and Wisdom of Charles T. Munger | Charles T. Munger, Peter D. Kaufman, Warren Buffett, John Collison | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 0D86060D | Positioning: The Battle for Your Mind | Al Ries, Jack Trout | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| F5FAC58A | Possession Demoniacal and Other | Traugott Konstantin Oesterreich | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| DAD310B8 | Post Corona: From Crisis to Opportunity | Scott Galloway | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| FD854FD6 | Practical Occultism | H P Blavatsky | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| DC9896AB | Practical Statistics for Data Scientists: 50+ Essential Concepts Using R and Python | Peter Bruce, Peter C. Bruce, Andrew Bruce, Peter Gedeck | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| CB63E9B6 | Problemas de legitimación en el capitalismo tardío | Jürgen Habermas | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 3C7D77C8 | Project to Product | Mik Kersten | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| D1A53D94 | Psico cibernética: el secreto para mejorar y transformar su vida | Maxwell Maltz | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 4DCFC784 | Psych | Paul Bloom | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 72041AC8 | Quest for Community | Robert Nisbet | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| CA62EC80 | Quick Start Guide | John Schember | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| EB32F978 | Radical Candor | Kim Scott | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 9EA85C35 | Raise a Genius! | Laszlo Polgar | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 7B4A6B41 | Range: Why Generalists Triumph in a Specialized World | David Epstein | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| AC56A9CA | Real Freedom for All: What | Philippe Van Parijs | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| C128419C | Red Road from Stalingrad | Mansur Abdulin | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| DBD9527F | Reglas del desorden Habitar la metropoli | Emilio Duhau | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 3F27B282 | Reglas del desorden: Habitar la metropoli | Emilio Duhau, Angela Giglia | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| DC072E3F | Reglas para un caballero | Ethan Hawke | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 69E3D0B9 | Roald Dahl's Book of Ghost Stories | Roald Dahl | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| B7435318 | Roald Dahls Book of Ghost Stories | Unknown | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 8EDD68D8 | SAFe 5.0 Distilled: Achieving Business Agility with the Scaled Agile Framework | Richard Knaster, Dean Leffingwell | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 110ED3E6 | Same as Ever: A Guide to What Never Changes | Morgan Housel | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 0D12A030 | Scaling People: Tactics for Management and Company Building | Claire Hughes Johnson | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 6B642C4A | Scaling Up | Verne Harnish | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| E6F6193E | Search Inside Yourself | Chade-Meng Tan | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| BA0A1E67 | Secrets of Sand Hill Road: Venture Capital and How to Get It | Scott Kupor | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 0DF49009 | Seeing Like a State: How Certain Schemes to Improve the Human Condition Have Failed | James C. Scott | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 727CC026 | Show Your Work!: 10 Ways to Share Your Creativity and Get Discovered | Kleon\| Austin | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 2E9384A1 | Skin in the Game: Hidden Asymmetries in Daily Life | Nassim Nicholas Taleb | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 7612D8BB | Skunk Works | Ben R. Rich, Leo Janos | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| CFFED3BC | Slide ology The Art and Science of Creati | Nancy Duarte | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| AF298736 | Small Unit Leadership | Col. Dandridge M. Malone | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| BE91FC19 | Small Unit Leadership: A Commonsense Approach | Dandridge M. Malone | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 450E60D9 | Sociologia de La Religion | Max Weber | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| F36E4A65 | Somme | Peter Hart | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 43979F87 | SPIN Selling | Neil Rackham | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 4F440D4C | Sprint: How to Solve Big Problems and Test New Ideas in Just Five Days | Jake Knapp, John Zeratsky, Braden Kowitz, Dan Bittner | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 82DCE8D1 | Staff Engineer: Leadership Beyond the Management Track | Will Larson | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 84D60BF2 | Stealing Fire: How Silicon Valley, the Navy SEALs, and Maverick Scientists Are Revolutionizing the Way We Liv… | Steven Kotler, Jamie Wheal | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| FEC84478 | Stop Doing That Sh*t | Gary John Bishop | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 88FDFF26 | Strategy Maps: Converting Intangible Assets Into Tangible Outcomes | Robert S. Kaplan, David P. Norton | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 4F426E8F | Strategy Safari | Henry Mintzberg | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 3AC26198 | Systems Thinking, Second Edition: Managing Chaos and Complexity: A Platform for Designing Business Architectu… | Jamshid Gharajedaghi | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 9E64E25E | Talent | Tyler Cowen | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| A3DE36A2 | Textos escogidos | Ignacio Manuel Altamirano | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| EE83641A | The Advantage: Why Organizational Health Trumps Everything Else in Business | Patrick M. Lencioni | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| FB2BB419 | The Almanack of Naval Ravikant: A Guide to Wealth and Happiness | Eric Jorgenson | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| C6E3A5F7 | The Amazon Way: 14 Leadership Principles Behind the World's Most Disruptive Company | John Rossman | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 537F6BC9 | The Art of Extraordinary Confidence: Your Ultimate Path To Love, Wealth, and Freedom | Dr Aziz Gazipura PsyD | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 0B9DB1A6 | The Benedict Option | Rod Dreher | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 8FF9C7C8 | The Big Leap | Gay Hendricks\| PhD | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 16E43397 | The Body Keeps the Score: Brain, Mind, and Body in the Healing of Trauma | Bessel van Der Kolk M. D. | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 88CFA775 | The Book of Bill -- Alex Hirsch -- Illustrated 2024 -- Hyperion Avenue -- 1368092209 -- 1485256db2644795f5e35… | Unknown | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 4E86D9E3 | The Book of Elon: A Guide to Purpose and Success | Jorgenson\| Eric | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| A9570281 | The Book: The Ultimate Guide to Rebuilding Civilization | Hungry Minds | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 7DAA58B8 | The Choice | Edith Eva Eger | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| A7A8EF8A | The Coffin of Honey | Geoffrey D. Morrison | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 71A3E25C | The Cold Start Problem | Andrew Chen | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| B4D475B2 | The Complete Persepolis | Satrapi Marjane | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 4086C784 | The Culture Code: The Secrets of Highly Successful Groups | Daniel Coyle | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| D6119214 | The Culture Map | Erin Meyer | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| C8BC007B | The Daily Laws: 366 Meditations on Power, Seduction, Mastery, Strategy, and Human Nature | Robert Greene | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| BA9BC901 | The Deficit Myth | Stephanie Kelton | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 375674EC | The Dip: A Little Book That Teaches You When to Quit | Seth Godin | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 0B3B6A85 | The E-Myth Revisited: Why Most Small Businesses Don't Work and What to Do About It | Michael E. Gerber | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 9292DD84 | The Effective Executive | Peter F. Drucker | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 81826308 | The Elephant in the Brain: Hidden Motives in Everyday Life | Kevin Simler, Robin Hanson | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 65DD82D7 | The End of History and the Last Man | Francis Fukuyama | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| B4496E94 | The Fifth Discipline Fieldbook | Peter Senge, Et Al | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 698540CD | The Five Dysfunctions of a Team, Enhanced Edition: A Leadership Fable (J-B Lencioni Series) | Patrick M. Lencioni | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 28B9DC0F | The Fourth Turning | William Strauss | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 68F5DD1B | The Future of the Professions: How Technology Will Transform the Work of Human Experts | Richard Susskind, Daniel Susskind | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 9202E985 | The Gift of Fear: Survival Signals that Protect us from Violence | Gavin De Becker | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 980A6AD8 | The Goodness Paradox: The Strange Relationship Between Virtue and Violence in Human Evolution | Richard Wrangham | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 8D18FBDC | The Great CEO Within: The Tactical Guide to Company Building | Matt Mochary | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 5C2ED02D | The Great Game of Business, Expanded and Updated | Jack Stack | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 654AA986 | The Harvard Business Review Family Business Handbook | Josh Baron, Rob Lachenauer | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| F53474B1 | The Immersive Worlds Handbook Designing Theme Parks and -- Scott A Lukas -- First edition Waltham Massachuset… | Unknown | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 0C9A5037 | The Inevitable | Kevin Kelly | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| B40A1667 | The Innovator's Dilemma: When New Technologies Cause Great Firms to Fail | Clayton M. Christensen | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 06B16CF8 | The Innovator's Dilemma: When New Technologies Cause Great Firms to Fail (Management of Innovation and Change) | Clayton M. Christensen | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 9B554D2E | The Jamaica Kollection of the Shante Dream Arkive | Marcia Douglas | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 782F0A57 | The Jesuit Guide to (Almost) Everything | James Martin | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| E8B5B3F8 | The League of Extraordinary Gentlemen, Vol. 1 | Alan Moore, Kevin O'Neill | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 34922277 | The Lean Startup: How Today’s Entrepreneurs Use Continuous Innovation to Create Radically Successful Business… | Eric Ries | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| FB08D931 | The Lessons of History | Will Durant | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 9CF7C147 | The Making of a Manager: What to Do When Everyone Looks to You | Julie Zhuo | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| DB498420 | The Making of Prince of Persia: Journals 1985-1993 | Jordan Mechner | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 0B876DB8 | The Manager's Path: A Guide for Tech Leaders Navigating Growth and Change | Camille Fournier | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| ECBFD7B1 | The Mating Mind | Geoffrey Miller | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| ABF1DB4D | The Medium and the Light: Reflections on Religion | Marshall McLuhan | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 16CE0083 | The Meritocracy Trap: How America's Foundational Myth Feeds Inequality, Dismantles the Middle Class, and Devo… | Daniel Markovits | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 95D83C54 | The Motive | Patrick M. Lencioni | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 34587FD9 | The New Gold Standard: 5 Leadership Principles for Creating a Legendary Customer Experience Courtesy of the R… | Joseph A. Michelli | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 74DC88C8 | The Occult: A History | Colin Wilson | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 58CF7223 | The Orchidaceae of Mexico & Guatemala | Unknown | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| AC92E46A | The Organization Man | William H. Whyte | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| DF45F212 | The Origin of Consciousness in the Breakdown of the Bicameral Mind | Julian Jaynes | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 8782EE6F | The Origins of Creativity | Edward O. Wilson | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 62056F79 | The Origins of Efficiency | Brian Potter | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 76FC5967 | The Power of Story: Rewrite Your Destiny in Business and in Life | Jim Loehr | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 45C92431 | The Price of Tomorrow: Why Deflation Is the Key to an Abundant Future | Jeff Booth | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 0B83ACC2 | The Principles of Product Development Flow: Second Generation Lean Product Development | Donald G Reinertsen | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| E5F1AA55 | The Product Book How to Become a Great Pr | Carlos Gonzalez de Villaumbrosia | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 0E3C599F | The Product Book: How to Become a Great Product Manager | Carlos Gonzalez de Villaumbrosia | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 7ECEBB26 | The Product Manager's Handbook | Linda Gorchels | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 6A1CCD0C | The Right It | Alberto Savoia | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| C23F020C | The Rise and Fall of the Third Reich: A History of Nazi Germany | William L. Shirer | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 697687AC | The Scaling Era: An Oral History of AI, 2019–2025 | Dwarkesh Patel\| Gavin Leech | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 84E26068 | The Scrum Field Guide: Practical Advice for Your First Year (Agile Software Development Series) | Mitch Lacey | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 4E455CCA | The Second Mountain: The Quest for a Moral Life | David Brooks | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 896E0B84 | The Secret Life of Groceries | Benjamin Lorr | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| A64F7A55 | The Social Leap | William von Hippel | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 7F977A07 | The Start-up of You: Adapt to the Future, Invest in Yourself, and Transform Your Career | Reid Hoffman, Ben Casnocha | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| BBB09BBD | The Startup Way | Eric Ries | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 3FC0A422 | The Strategy of Conflict | Thomas C. Schelling | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 29AE7576 | The Sweaty Startup | Nick Huber | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| D9987A92 | The Systems Bible: The Beginner's Guide to Systems Large and Small : Being the Third Edition of Systemantics | John Gall | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 05754713 | The Tactical Guide to Women: How Men Can Manage Risk in Dating and Marriage | Smith\| Shawn T. | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 3EA99BF7 | The Tao of Physics | Fritjof Capra | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 92F1B939 | The Time Traveller's Almanac | Ann VanderMeer | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 5692E7D7 | The True Grimoire Encyclopaedia Goetica, V | Jake Stratton-Kent | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 32AD6C30 | The WEIRDest People in the World | Joseph Henrich | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 5C08DE67 | The Wolf in CIO's Clothing: A Machiavellian Strategy for Successful IT Leadership | Tina Nunno | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| EB0A3277 | Things Hidden Since the Foundation of the World | René Girard, Stephen Bann, Michael Metteer | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 0175BFB0 | Think Julia | Ben Lauwens, Allen B. Downey | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 5E1EFEC0 | Thinking in Systems: A Primer | Donella H. Meadows | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| BC2347B2 | Thinking Physics: Understandable Practical Reality | Lewis Carroll Epstein | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 6EBA9804 | This Explains Everything | John Brockman | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 40126EFA | This Is Service Design Doing: Applying Service Design Thinking in the Real World | Marc Stickdorn, Markus Hormess, Adam Lawrence, Jakob Schneider | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 1966394B | Traction | Gino Wickman | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 32AEB9B9 | Treatment Plans and Interventions for Evidence-Based Psychotherapy Robert L Leahy Stephen J F Holland Lata K … | Treatment Plans, Interventions for Depression, Anxiety Disorders-Gui | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| D2672AD2 | Trillion Dollar Coach | Eric Schmidt | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 438F6379 | Troublemakers | Leslie Berlin | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 27874D85 | Twilight of Democracy: The Seductive Lure of Authoritarianism | Anne Applebaum | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 9169113A | Understanding Michael Porter: The Essential Guide to Competition and Strategy | Joan Magretta | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| C2376BCF | Understanding the Lean Enterprise: Strategies, Methodologies, and Principles for a More Responsive Organizati… | Andrea Chiarini\| Pauline Found\| Nicholas Rich | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 324C9499 | User Story Mapping | Jeff Patton | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| DA16C259 | Verdad y justificacion ensayos filosofico | Jurgen Habermas | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 7E1AAE99 | Viaje a las hormigas: una historia de exploración científica | Bert Hölldobler, Edward O. Wilson | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| ABC8A0DF | Vida cotidiana en la Edad Media | Julio Valdeon Baruque | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 15501B67 | Vidas paralelas (antología) | Plutarco | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| FA76D865 | What Customers Want: Using Outcome-Driven Innovation to Create Breakthrough Products and Services | Anthony Ulwick | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| FA6B50DA | What Happened to You? | Oprah Winfrey | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| DAD637A4 | What is History? | E. H. Carr | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 542D03BB | What the Heck Is EOS? | Gino Wickman | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| A93F7347 | What Would You Do Alone in a Cage with Nothing but Cocaine?: A Philosophy of Addiction | Hanna Pickard | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 419F7800 | What You Do Is Who You Are | Ben Horowitz | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| EA8E4818 | Where Wizards Stay Up Late: The Origins of the Internet | Katie Hafner, Matthew Lyon | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| F026C403 | Why Men Earn More: The Startling Truth Behind the Pay Gap -- and What Women Can Do About It | Dr Warren Farrell | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| E0C5D049 | Witchcraft: A Very Short Introduction | Malcolm Gaskill | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| E1B10E69 | Woke, Inc. | Vivek Ramaswamy | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 109AC7DF | Wolf in Cio's Clothing | Tina Nunno | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| E3633DBD | Working Backwards | Colin Bryar | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| D195C44B | You Can Just Do Things | Cate Hall | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| 24C81384 | Zapata y La Revolucion Mexicana | John Womack | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |
| B87BF75A | ¡Sálvese quien pueda! | Andrés Oppenheimer | Sin géneros | Sin género hasta completar desde fuente externa (no se puede deducir del registro) |

### GEN-2. Géneros en inglés o crudos de internet (616)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 2A26A9EE | "Oh Whistle, and I'll Come to you, my Lad" | James\| M. R. | Géneros en inglés o crudos de internet: Fiction · Horror | «Ficción» |
| CE64E86B | 1 Kilo de cultura general | Florence Braunstein, Jean-François Pépin | Géneros en inglés o crudos de internet: Referencia · Historia · Ciencias sociales · Filosofía · Arte … | «Filosofía · Política y sociedad» |
| 0C8DA03B | 100+ Management Models: How to Understand and Apply the World's Most Powerful Business Tools | Fons Trompenaars, Piet-Hein Coebergh | Géneros en inglés o crudos de internet: Business & Economics · Management · Decision-Making & Problem Solving · Strategic Planning · Management Science | «Negocios y economía» |
| 8FE3F8B5 | 101 Essays That Will Change The Way You Think | Brianna Wiest | Géneros en inglés o crudos de internet: Philosophy · inspirational · Psychology · Self-Help | «Filosofía · Psicología · Desarrollo personal» |
| 0FCDE81F | 12 reglas para vivir | Jordan Peterson | Géneros en inglés o crudos de internet: Ensayo · Ciencias sociales · Psicología | «Psicología · Política y sociedad · Ensayo» |
| 3E6A7FFF | 12 Rules for Life: An Antidote to Chaos | Jordan B. Peterson | Géneros en inglés o crudos de internet: Self-Help · Personal Growth · Happiness · Success · Self-Management … | «Psicología · Desarrollo personal · Filosofía» |
| 8C5E8A97 | 1491: Una nueva historia de las Américas antes de Colón | Charles C. Mann | Géneros en inglés o crudos de internet: Divulgación · Historia · Crónica · Referencia | «Ciencia» |
| F7DDF604 | 1493: Uncovering the New World Columbus Created | Charles C. Mann | Géneros en inglés o crudos de internet: History · Americas (North; Central; South; West Indies) · Expeditions & Discoveries · United States · Colonial Period (1600-1775) | Ningún género reconocible: dejar sin género |
| 2D2F3A2C | A Billion Wicked Thoughts: What the Internet Tells Us About Sexual Relationships | Ogi Ogas, Sai Gaddam | Géneros en inglés o crudos de internet: Psychology · Human Sexuality · Interpersonal Relations · Self-Help · Sexual Instruction | «Psicología · Desarrollo personal» |
| 6C936073 | A Dark Muse: A History of the Occult | Gary Lachman | Géneros en inglés o crudos de internet: Gnostic Dementia · 21st Century · Occult History · Amazon.com · Retail … | «Historia» |
| C619F1BA | a general introduction to the great books and to a liberal education | mortimer j. adler\| peter wolf\| robert m. hutchins | Géneros en inglés o crudos de internet: https://archive.org/details/generalintroduct0000mort | Ningún género reconocible: dejar sin género |
| CFF1E97F | A Philosophy of Software Design | John Ousterhout | Géneros en inglés o crudos de internet: software complexity · computer programming · interface vs. implementation · modular decomposition · abstraction … | «Tecnología» |
| 973D6590 | A Popular History of Witchcraft | Montague Summers | Géneros en inglés o crudos de internet: Body; Mind & Spirit · Witchcraft · Religion · Wicca · Paganism & Neo-Paganism | «Religión y espiritualidad» |
| 48045F67 | Accelerate: Building Strategic Agility for a Faster-Moving World | John P. Kotter | Géneros en inglés o crudos de internet: Business & Economics · Leadership · Organizational Development · Strategic Planning | «Negocios y economía» |
| 570566B8 | Accelerate: The Science of Lean Software and DevOps: Building and Scaling High Performing Technology Organiza… | Nicole Forsgren Phd, Jez Humble, Gene Kim | Géneros en inglés o crudos de internet: Business & Economics · Information Management · Industries · Computers & Information Technology · Computers … | «Tecnología · Negocios y economía» |
| DDF58261 | Acting With Power: Why We Are More Powerful Than We Believe | Deborah Gruenfeld | Géneros en inglés o crudos de internet: Psychology | «Psicología» |
| E6E5879B | Actionable Agile Metrics for Predictability: An Introduction | Daniel S. Vacanti | Géneros en inglés o crudos de internet: Business & Economics · Management | «Negocios y economía» |
| C5790462 | Adapt: Why Success Always Starts With Failure | Tim Harford | Géneros en inglés o crudos de internet: Social Science · Sociology · General | «Política y sociedad» |
| 8BFA8AC1 | Adiós a Berlín | Christopher Isherwood | Géneros en inglés o crudos de internet: Novela · Realista | «Ficción» |
| 607965BE | Advanced Analytics With R and Tableau | Jen Stirrup, Ruben Oliva Ramos | Géneros en inglés o crudos de internet: Computers · Data Science · General · Data Visualization · Business & Productivity Software … | «Negocios y economía · Tecnología» |
| E6A9A3B1 | Against the Gods: The Remarkable Story of Risk | Peter L. Bernstein | Géneros en inglés o crudos de internet: Business & Economics · Investments & Securities · Portfolio Management · Economic History · Finance … | «Negocios y economía» |
| 34054C5B | Agile Metrics in Action: How to Measure and Improve Team Performance | Christopher Davis | Géneros en inglés o crudos de internet: Computers · Software Development & Engineering · General · Data Science · Database Administration & Management … | «Negocios y economía · Tecnología» |
| 271F89FE | Agile Project Management: Creating Innovative Products | Jim Highsmith | Géneros en inglés o crudos de internet: Business & Money · Management & Leadership · Quality Control & Management · Agile · Computers & Technology … | «Negocios y economía · Tecnología» |
| E6C1B41B | Al filo del agua | Agustín Yáñez | Géneros en inglés o crudos de internet: Novela · Realista | «Ficción» |
| 94E8CABE | Algunas memorias de mis tiempos | Guillermo Prieto | Géneros en inglés o crudos de internet: Young Adult Nonfiction · Biography & Autobiography · Political | «Biografía y memorias» |
| B60093B5 | Amar lo que es | Byron Katie, Stephen Mitchell | Géneros en inglés o crudos de internet: Autoayuda · Divulgación · Salud y bienestar | «Desarrollo personal · Ciencia» |
| 15EF89A2 | An Elegant Puzzle: Systems of Engineering Management | Will Larson | Géneros en inglés o crudos de internet: Leadership · BUSINESS & ECONOMICS / BUS041000 - Management · Technology & Engineering · Industries · Computers … | «Negocios y economía · Tecnología» |
| E668E720 | An Encyclopaedia of Occultism | Lewis Spence | Géneros en inglés o crudos de internet: Nonfiction · Social Sciences · Religion & Spirituality · New Age · Reference … | «Religión y espiritualidad» |
| 7C21D075 | Analysis Without Paralysis: 12 Tools to Make Better Strategic Decisions | Babette E. Bensoussan, Craig S. Fleisher | Géneros en inglés o crudos de internet: Business & Economics · Production & Operations Management · Statistics · Computers · Software Development & Engineering … | «Negocios y economía · Tecnología» |
| 3B2C9228 | Antifragile: Things That Gain From Disorder | Nassim Nicholas Taleb | Géneros en inglés o crudos de internet: Business & Economics · Investments & Securities · Stocks · Philosophy · Movements … | «Filosofía · Negocios y economía» |
| 4F0E90A6 | Antología universal del relato fantástico | Jacobo Siruela, M. R. James, Lord Dunsany, Naiyer Masud, Danilo Kiš, Robert Aickman, Rosa… | Géneros en inglés o crudos de internet: Fantástico · Terror · Relato | «Fantasía · Cuento» |
| 11318B11 | Arcana Coelestia, Volume 1 (Annotated Edition) | Emanuel Swedenborg | Géneros en inglés o crudos de internet: General · Biblical Commentary · Biblical Criticism & Interpretation · Christianity · Old Testament … | «Religión y espiritualidad» |
| 52F2956E | Are Your Lights On?: How to Figure Out What the Problem Really Is | Donald C. Gause, Gerald M. Weinberg | Géneros en inglés o crudos de internet: Nonfiction | «No ficción» |
| FA720267 | Armas, gérmenes y acero | Jared Diamond | Géneros en inglés o crudos de internet: Ciencias sociales | «Política y sociedad» |
| 244302BD | Axiomático | Greg Egan | Géneros en inglés o crudos de internet: Relato · Ciencia ficción | «Ciencia ficción · Cuento» |
| 51C4CA46 | Azazel | Isaac Asimov | Géneros en inglés o crudos de internet: Fantástico | «Fantasía» |
| 16AD9C56 | Aztecs | Inga Clendinnen | Géneros en inglés o crudos de internet: History | Ningún género reconocible: dejar sin género |
| EA2EA884 | Baile y Cochino... | José Tomás de Cuéllar | Géneros en inglés o crudos de internet: Novela | «Ficción» |
| DE005773 | Bankable Business Plans | Edward G. Rogoff | Géneros en inglés o crudos de internet: Business & Economics · Strategic Planning · General · Small Business · Business & Economics/Corporate Finance … | «Negocios y economía» |
| 490AE5BB | Bankable Business Plans: Second Edition | Edward G. Rogoff | Géneros en inglés o crudos de internet: Business & Economics · New Business Enterprises · Strategic Planning | «Negocios y economía» |
| D815C1BE | Become a Python Data Analyst | Alvaro Fuentes | Géneros en inglés o crudos de internet: COM062000 - COMPUTERS / Data Modeling and Design · COM018000 - COMPUTERS / Data Processing · COM021030 - COMPUTERS / Databases / Data Mining | «Tecnología» |
| 289AF04F | Being Mortal: Medicine and What Matters in the End | Atul Gawande | Géneros en inglés o crudos de internet: Social Science · Death & Dying · Medical · Health Policy · Terminal Care | «Política y sociedad» |
| 9B46AF79 | Beyond the Occult: A Twenty Years' Research Into the Paranormal | Colin Wilson | Géneros en inglés o crudos de internet: Beyond the Occult | Ningún género reconocible: dejar sin género |
| FB4502CB | Big Data MBA: Driving Business Strategies With Data Science | Bill Schmarzo | Géneros en inglés o crudos de internet: Computers & Technology · Databases & Big Data · Data Mining | «Tecnología» |
| 31CAD0E4 | Born to Be Good: The Science of a Meaningful Life | Dacher Keltner | Géneros en inglés o crudos de internet: Science · Life Sciences · Evolution · Philosophy · Good & Evil | «Ciencia · Filosofía» |
| 16703CAB | Bowling Alone: Revised and Updated: The Collapse and Revival of American Community | Robert D. Putnam | Géneros en inglés o crudos de internet: History · Social History · Political Science · Public Policy · General … | «Historia · Política y sociedad» |
| 93C0940C | Breve historia del mundo | Ernst H. Gombrich | Géneros en inglés o crudos de internet: Divulgación · Historia | «Ciencia» |
| 3A1A1B8A | Brevísima historia del tiempo | Stephen Hawking, Leonard Mlodinow | Géneros en inglés o crudos de internet: Divulgación · Ciencias exactas | «Ciencia» |
| 49504498 | Brevísima Relación de la Destrucción de Las Indias: Colegida Por el Obispo Don Fray Bartolomé de Las Casas o … | Fray Bartolomé de las Casas | Géneros en inglés o crudos de internet: History · Latin America · General | Ningún género reconocible: dejar sin género |
| 5CF0BF26 | Built to Sell: Creating a Business That Can Thrive Without You | John Warrillow | Géneros en inglés o crudos de internet: Success · Business & Economics · Entrepreneurship · Self-Help · Personal Growth … | «Desarrollo personal · Negocios y economía» |
| F7540B05 | Business Adventures: Twelve Classic Tales From the World of Wall Street | John Brooks | Géneros en inglés o crudos de internet: Business & Economics · Management · Corporate & Business History · Commerce | «Negocios y economía» |
| 88887682 | Business Model Generation: A Handbook for Visionaries, Game Changers, and Challengers | Alexander Osterwalder, Yves Pigneur | Géneros en inglés o crudos de internet: Business & Economics · General · Entrepreneurship · Management | «Negocios y economía» |
| 932005F5 | Capital in the Twenty-First Century | Thomas Piketty, Arthur Goldhammer | Géneros en inglés o crudos de internet: Business & Economics · Economic History · Economics · Comparative · Development … | «Negocios y economía · Política y sociedad» |
| BB96994C | Change by Design, Revised and Updated: How Design Thinking Transforms Organizations and Inspires Innovation | Tim Brown | Géneros en inglés o crudos de internet: Business & Economics · Decision-Making & Problem Solving · Entrepreneurship · Organizational Behavior | «Negocios y economía» |
| 65F8F9B2 | Cita con Rama | Arthur C. Clarke | Géneros en inglés o crudos de internet: spanish · Ciencia ficción · nebula | «Ciencia ficción» |
| 445E875A | Clash!: How to Thrive in a Multicultural World | Hazel Rose Markus, Alana Conner | Géneros en inglés o crudos de internet: Social Science · Sociology · General · Psychology · Social Psychology … | «Psicología · Política y sociedad» |
| 4B7DB9D4 | Classics: A Very Short Introduction | Mary Beard, John Henderson | Géneros en inglés o crudos de internet: Literary Collections · Ancient & Classical · Literary Criticism | Ningún género reconocible: dejar sin género |
| 5F27919A | Codes of the Underworld: How Criminals Communicate | Diego Gambetta | Géneros en inglés o crudos de internet: Social Science · Criminology · Political Science · Public Policy · Social Services & Welfare | «Política y sociedad · Ciencia» |
| 14CF0038 | Cognitive Gadgets: The Cultural Evolution of Thinking | Cecilia Heyes | Géneros en inglés o crudos de internet: Psychology · Evolutionary Psychology · Cognitive Psychology & Cognition · Developmental · General … | «Psicología · Ciencia» |
| 7BF8B24E | Collected Essays, Journalism and Letters, Vol. 1: An Age Like This, 1920-40 | George Orwell | Géneros en inglés o crudos de internet: Biographies & Memoirs · Memoirs · Literature & Fiction · Essays & Correspondence · Letters & Correspondence … | «Biografía y memorias · Ensayo» |
| AC38E5B2 | Coming Apart: The State of White America, 1960-2010 | Charles Murray | Géneros en inglés o crudos de internet: Social Science · Ethnic Studies · General · Social Classes & Economic Disparity · History … | «Política y sociedad» |
| D08FB845 | Communicating Data With Tableau | Ben Jones | Géneros en inglés o crudos de internet: Computers · Data Modeling & Design | «Tecnología» |
| EEAFDADC | Como un ladrón en pleno día: El Poder en la Era de la Poshumanidad | Slavoj Žižek | Géneros en inglés o crudos de internet: Literary Collections · Essays | «Ensayo» |
| C35394F7 | Competing Against Luck: The Story of Innovation and Customer Choice | Clayton M. Christensen, Taddy Hall, Karen Dillon, David S. Duncan | Géneros en inglés o crudos de internet: Business & Economics · Research & Development · Industries · Service · Education … | «Negocios y economía» |
| 6310A88F | Competitive Strategy: Techniques for Analyzing Industries and Competitors | Michael E. Porter | Géneros en inglés o crudos de internet: Business & Economics · Management Science · Industries · General · Economics … | «Negocios y economía» |
| 506A7613 | Complexity: The Emerging Science at the Edge of Order and Chaos | M. Mitchell Waldrop | Géneros en inglés o crudos de internet: Science · Physics · General · System Theory · History | «Ciencia» |
| 53F35C8B | Concept of the Corporation | Peter Drucker | Géneros en inglés o crudos de internet: Business & Economics · General · Organizational Behavior | «Negocios y economía» |
| 8C378BA1 | Consider the Lobster: And Other Essays | David Foster Wallace | Géneros en inglés o crudos de internet: Criticism · Literature: Classics · Literary Collections · General · Literary Criticism … | «Clásicos · Ensayo» |
| 16900F57 | Contacto | Carl Sagan | Géneros en inglés o crudos de internet: Spanish: Adult Fiction · spanish · Science Fiction - Space Opera · Life on other planets · Human-alien encounters … | «Ciencia ficción» |
| B7DF2E61 | Crazy for God: How I Grew Up as One of the Elect, Helped Found the Religious Right, and Lived to Take All (Or… | Frank Schaeffer | Géneros en inglés o crudos de internet: Religion · Christian Ministry · Evangelism · Biography & Autobiography · Religious … | «Biografía y memorias · Historia · Política y sociedad» |
| 02DB8DC9 | Crimen y castigo (trad. Fernando Otero) | Fiódor Dostoyevski | Géneros en inglés o crudos de internet: Psicológico · Novela | «Ficción» |
| 59F49B93 | Crucial Conversations Skills | Kerry Patterson, Joseph Grenny, Ron McMillan, Al Switzler | Géneros en inglés o crudos de internet: Business & Economics · Training · Management | «Negocios y economía» |
| E37887A9 | Cryptoassets: The Innovative Investor's Guide to Bitcoin and Beyond | Chris Burniske, Jack Tatar | Géneros en inglés o crudos de internet: Business & Economics · Personal Finance · Investing · General | «Negocios y economía» |
| DD77A43E | Cuentos | Fiódor Dostoyevski | Géneros en inglés o crudos de internet: Psicológico · Realista | Ningún género reconocible: dejar sin género |
| 85E4D933 | Cuentos de fantasmas | M. R. James | Géneros en inglés o crudos de internet: Fantástico · Terror · Relato | «Fantasía · Cuento» |
| 7749143D | Cuentos de terror | AA. VV. | Géneros en inglés o crudos de internet: Relato · Terror | «Cuento» |
| F0202BBE | Cuentos maravillosos | Hermann Hesse | Géneros en inglés o crudos de internet: Relato · Fantástico | «Cuento · Fantasía» |
| F5571537 | Culto secreto y otros relatos | Algernon Blackwood | Géneros en inglés o crudos de internet: Relato · Terror | «Cuento» |
| D802A1F1 | Customer Relationship Management | V. Kumar | Géneros en inglés o crudos de internet: Business & Economics · Marketing · General | «Negocios y economía» |
| 5D4C1F02 | Customer Relationship Management: Concept, Strategy, and Tools | V. Kumar, Werner Reinartz | Géneros en inglés o crudos de internet: Business & Economics · Advertising & Promotion · Management · Marketing · General … | «Negocios y economía» |
| BFACF35B | Cómo detectar mentiras - Una guía para utilizar en el trabajo, la política y la familia | Paul Ekman | Géneros en inglés o crudos de internet: Comunicación · Psicología · Ensayo | «Psicología · Ensayo» |
| 92EFFF29 | Cómo ganar amigos e influir sobre las personas | Dale Carnegie | Géneros en inglés o crudos de internet: Autoayuda · Manuales y cursos | «Desarrollo personal» |
| D0191F22 | Daily Rituals How Artists Work | Mason Currey | Géneros en inglés o crudos de internet: Non-fiction · Biography · Writing · Art · History | «Biografía y memorias» |
| CF1418DD | Data Analysis With Open Source Tools: A Hands-On Guide for Programmers and Data Scientists | Philipp K. Janert | Géneros en inglés o crudos de internet: Computers · Mathematical & Statistical Software · Data Science · Data Analytics · Languages … | «Tecnología» |
| D0BB6895 | Data Science for Business | Foster Provost, Tom Fawcett | Géneros en inglés o crudos de internet: COMPUTERS / Data Modeling & Design | «Tecnología» |
| 71C4C9C3 | Data Strategy: How to Profit From a World of Big Data, Analytics and Artificial Intelligence | Bernard Marr | Géneros en inglés o crudos de internet: Business & Economics · Decision-Making & Problem Solving · Computers · Data Science · Data Analytics … | «Negocios y economía · Tecnología» |
| 3EA7F429 | Debate sobre el liberalismo político | Jürgen Habermas, John Rawls | Géneros en inglés o crudos de internet: Philosophy · General · Political · Social · Social Science … | «Política y sociedad · Filosofía» |
| 63579D19 | Deberías hablar con alguien | Lori Gottlieb | Géneros en inglés o crudos de internet: Crónica · Psicología · Biografía · Ciencias sociales | «Biografía y memorias · Psicología · Política y sociedad» |
| 2EAFB082 | Deja de ser tú | Joe Dispenza | Géneros en inglés o crudos de internet: Divulgación · Autoayuda · Espiritualidad · Ciencias naturales · Psicología … | «Psicología · Desarrollo personal · Religión y espiritualidad» |
| 2364F4A1 | Delivering Happiness: A Path to Profits, Passion, and Purpose | Tony Hsieh | Géneros en inglés o crudos de internet: BUS041000 · Business & Economics · Workplace Culture · Customer Relations · Entrepreneurship … | «Negocios y economía» |
| CFA7F8B6 | Democracy's Discontent: A New Edition for Our Perilous Times | Michael J. Sandel | Géneros en inglés o crudos de internet: History · United States · General · Philosophy · Political … | «Historia · Filosofía · Política y sociedad» |
| A9EF2714 | Devil Take the Hindmost: A History of Financial Speculation | Edward Chancellor | Géneros en inglés o crudos de internet: Business & Economics · Economic History · Economics · Theory · Investments & Securities … | «Negocios y economía» |
| 965EB9A3 | Diccionario tecnico Akal de cine / Akal Movie Dictionary | Ira Konigsberg | Géneros en inglés o crudos de internet: Arts & Photography · Performing Arts · Reference · Education & Reference · Humanities | «Arte» |
| 240180F7 | Dickon el Diablo y otros relatos extraordinarios | Joseph Sheridan Le Fanu | Géneros en inglés o crudos de internet: Relato · Terror | «Cuento» |
| 89331972 | Dirk Gently, Agencia de investigaciones holísticas | Douglas Adams | Géneros en inglés o crudos de internet: Ciencia ficción · Policial | «Ciencia ficción» |
| C369CE0D | Diálogo en el infierno entre Maquiavelo y Montesquieu | Maurice Joly | Géneros en inglés o crudos de internet: Ciencias sociales · Didáctico | «Política y sociedad» |
| D251F6CA | Dogma y ritual de la alta magia | Eliphas Levi | Géneros en inglés o crudos de internet: Divulgación · Otros | «Ciencia» |
| 2ED76D33 | El arte de la prudencia | Baltasar Gracián | Géneros en inglés o crudos de internet: Filosofía · Clásico · Ensayo · Lang:es | «Filosofía · Ensayo · Clásicos» |
| 976E0C00 | El bosque oscuro | Liu Cixin | Géneros en inglés o crudos de internet: Novela · Ciencia ficción | «Ciencia ficción» |
| AF94DCC5 | El castillo ambulante | Diana Wynne Jones | Géneros en inglés o crudos de internet: Novela · Fantástico · Aventuras · Juvenil | «Ficción · Fantasía · Aventura» |
| D56503AE | El castillo de los Cárpatos | Jules Verne | Géneros en inglés o crudos de internet: Novela · Terror | «Ficción» |
| E2605188 | El choque de civilizaciones: y la reconfiguración del orden mundial | Samuel P. Huntington | Géneros en inglés o crudos de internet: Political Science · History & Theory · International Relations · General · Social Science … | «Política y sociedad» |
| 8DB7B980 | El clamor de los bosques | Richard Powers | Géneros en inglés o crudos de internet: Novela · Otros | «Ficción» |
| 0C60794F | El corazón condenado (Hellraiser) | Clive Barker | Géneros en inglés o crudos de internet: Terror y Sobrenatural | Ningún género reconocible: dejar sin género |
| 72824B99 | El corazón de las tinieblas [T. Sergio Pitol] | Joseph Conrad | Géneros en inglés o crudos de internet: Drama | Ningún género reconocible: dejar sin género |
| 2F6297C0 | El culto de la brujería en Europa Occidental | Margaret A. Murray | Géneros en inglés o crudos de internet: Ensayo · Espiritualidad · Historia | «Religión y espiritualidad · Ensayo» |
| 367A8378 | El exorcista | William Peter Blatty | Géneros en inglés o crudos de internet: Novela · Terror | «Ficción» |
| BD734B97 | El Extranjero | Albert Camus | Géneros en inglés o crudos de internet: Fiction · General · Action & Adventure · Literary Collections | «Aventura» |
| 629A9C57 | El fin de la infancia | Arthur C. Clarke | Géneros en inglés o crudos de internet: Novela · Ciencia ficción | «Ciencia ficción» |
| 85992821 | El fin de la muerte | Liu Cixin | Géneros en inglés o crudos de internet: Novela · Ciencia ficción | «Ciencia ficción» |
| 87A8252D | El futuro de la naturaleza humana: ¿Hacia una eugenesia liberal? | Jürgen Habermas | Géneros en inglés o crudos de internet: Social Science · Sociology · General · Philosophy | «Política y sociedad · Filosofía» |
| 03C78817 | El gran dios Pan y otros relatos de terror sobrenatural | Arthur Machen | Géneros en inglés o crudos de internet: Terror · Relato | «Cuento» |
| 97406A75 | El guardián entre el centeno | J. D. Salinger | Géneros en inglés o crudos de internet: Drama | Ningún género reconocible: dejar sin género |
| 507A88C6 | El hijo | Philipp Meyer | Géneros en inglés o crudos de internet: Aventuras | «Aventura» |
| 86A87322 | El Hobbit anotado | J. R. R. Tolkien, Douglas A. Anderson | Géneros en inglés o crudos de internet: Novela · Fantástico | «Ficción · Fantasía» |
| C370790A | El hombre en busca de sentido | Victor Frankl | Géneros en inglés o crudos de internet: Crónica · Memorias · Ensayo · Psicología | «Biografía y memorias · Psicología · Ensayo» |
| D119F408 | El hombre en el castillo | Philip K. Dick | Géneros en inglés o crudos de internet: Novela · Ciencia ficción | «Ciencia ficción» |
| 44375047 | El hombre que amaba a los perros | Leonardo Padura | Géneros en inglés o crudos de internet: Novela · Histórico | «Ficción» |
| 150D45D5 | El horror de Dunwich (ilustrado) | H. P. Lovecraft | Géneros en inglés o crudos de internet: Relato · Terror | «Cuento» |
| EE56009C | El horror según Lovecraft | AA. VV. | Géneros en inglés o crudos de internet: Relato · Fantástico · Terror | «Cuento · Fantasía» |
| 55613B77 | El horror según Lovecraft (vol. II) | M. R. James, Walter De la Mare, Lord Dunsany, Hanns Heinz Ewers, M. P. Shiel, Clark Ashto… | Géneros en inglés o crudos de internet: Fantástico · Terror · Relato | «Fantasía · Cuento» |
| 4EB72EEE | El Imperio Romano | Isaac Asimov | Géneros en inglés o crudos de internet: Divulgación · Historia | «Ciencia» |
| 5E20B9D3 | El juego de Ender | Orson Scott Card | Géneros en inglés o crudos de internet: spanish · Ciencia ficción · hugo · nebula | «Ciencia ficción» |
| A64CE08F | El Kybalion | Tres Iniciados | Géneros en inglés o crudos de internet: Divulgación · Filosofía · Espiritualidad | «Filosofía · Religión y espiritualidad · Ciencia» |
| 0ECDC957 | El libro de los Cuentos Perdidos I | J. R. R. Tolkien | Géneros en inglés o crudos de internet: Novela · Fantástico | «Ficción · Fantasía» |
| CD273240 | El lobo-hombre y otros relatos | Boris Vian | Géneros en inglés o crudos de internet: Ficción · Relato · Otros | «Ficción · Cuento» |
| 4D8B9533 | El mundo de ayer | Stefan Zweig | Géneros en inglés o crudos de internet: Autobiografía | «Biografía y memorias» |
| 21B6CF2C | El médico | Noah Gordon | Géneros en inglés o crudos de internet: Novela · Histórico | «Ficción» |
| 95BE5ADD | El nacimiento de Estados Unidos | Isaac Asimov | Géneros en inglés o crudos de internet: Historia · Divulgación | «Ciencia» |
| 6C638DCF | El optimista racional | Matt Ridley | Géneros en inglés o crudos de internet: Ensayo · Ciencias sociales | «Política y sociedad · Ensayo» |
| BEBABE75 | El orador | Marco Tulio Cicerón, Cicerón | Géneros en inglés o crudos de internet: Language Arts & Disciplines · Linguistics · General · Literary Collections · Ancient & Classical | Ningún género reconocible: dejar sin género |
| 793293E3 | El Padrino | Mario Puzo | Géneros en inglés o crudos de internet: fenix_81 busca mas libros en taringa.net | Ningún género reconocible: dejar sin género |
| 961222EA | El paraíso recuperado | Hugo Bouter | Géneros en inglés o crudos de internet: El jardín de Dios en las Sagradas Escrituras | Ningún género reconocible: dejar sin género |
| 8FBB1BB5 | El problema de los Tres Cuerpos | Liu Cixin | Géneros en inglés o crudos de internet: Novela · Ciencia ficción | «Ciencia ficción» |
| 522CC78F | El Rey de Amarillo | Robert W. Chambers | Géneros en inglés o crudos de internet: Terror y Sobrenatural | Ningún género reconocible: dejar sin género |
| 99A48536 | El ruido y la furia | William Faulkner | Géneros en inglés o crudos de internet: Drama | Ningún género reconocible: dejar sin género |
| 1C4516D9 | El Silmarillion | J. R. R. Tolkien | Géneros en inglés o crudos de internet: Novela · Fantástico | «Ficción · Fantasía» |
| 72023205 | El sopor de los anillos | The Harvard Lampoon | Géneros en inglés o crudos de internet: Novela · Fantástico · Humor | «Ficción · Fantasía» |
| CC38D775 | El terror y otros relatos de lo extraño | Arthur Machen | Géneros en inglés o crudos de internet: Terror · Relato | «Cuento» |
| 3E64233A | El Ultimo Anillo | Kiril Yeskov | Géneros en inglés o crudos de internet: sf_fantasy | Ningún género reconocible: dejar sin género |
| A9F964F1 | El universo en una cáscara de nuez | Stephen Hawking | Géneros en inglés o crudos de internet: Divulgación · Ciencias naturales | «Ciencia» |
| CC207107 | El valle perdido | Algernon Blackwood | Géneros en inglés o crudos de internet: Relato · Fantástico | «Cuento · Fantasía» |
| 63F49C93 | El verdadero creyente | Eric Hoffer | Géneros en inglés o crudos de internet: Ensayo Filosofia | «Filosofía · Ensayo» |
| 66F38846 | El Wendigo y otros relatos extraños y macabros | Algernon Blackwood | Géneros en inglés o crudos de internet: Relato · Terror | «Cuento» |
| 92945ED3 | Elon Musk | Ashlee Vance | Géneros en inglés o crudos de internet: Crónica · Memorias | «Biografía y memorias» |
| EF694BCB | Emilio o De la educación | Jean-Jacques Rousseau | Géneros en inglés o crudos de internet: Filosofía · Padres e hijos · Psicología | «Filosofía · Psicología» |
| 9870A3CC | Emperor of Rome: Ruling the Ancient Roman World | Mary Beard | Géneros en inglés o crudos de internet: History · General · Ancient · Rome | Ningún género reconocible: dejar sin género |
| 28E39711 | EMPOWERED: Ordinary People, Extraordinary Products: Ordinary People, Extraordinary Products | Marty Cagan | Géneros en inglés o crudos de internet: Business & Economics · Management · Leadership · Technology & Engineering · Project Management | «Negocios y economía» |
| B119C4CA | En busca del dragón | Dixon\| Andy | Géneros en inglés o crudos de internet: Dragons; Fantasy games; Spanish language materials; Dragones; Juegos de fantasía · https://archive.org/details/enbuscadeldragon0000dixo | Ningún género reconocible: dejar sin género |
| A56507B0 | En costas extrañas | Tim Powers | Géneros en inglés o crudos de internet: Novela · Fantástico | «Ficción · Fantasía» |
| BCE75178 | En las montañas de la locura (trad. Miguel Temprano García) | H. P. Lovecraft | Géneros en inglés o crudos de internet: Novela · Terror | «Ficción» |
| 22B4EB9C | EntreLeadership: 20 Years of Practical Business Wisdom From the Trenches | Dave Ramsey | Géneros en inglés o crudos de internet: Business & Economics · General · Entrepreneurship · Management · Personal Finance … | «Negocios y economía» |
| 4B845755 | Esa horrible fortaleza | C. S. Lewis | Géneros en inglés o crudos de internet: Ciencia ficción · Novela | «Ciencia ficción» |
| 4C531AF5 | Escape Velocity (Enhanced Edition): Free Your Company's Future From the Pull of the Past | Geoffrey A. Moore | Géneros en inglés o crudos de internet: Business & Economics · Development · Business Development · Sustainable Development · Decision-Making & Problem Solving … | «Negocios y economía» |
| 73D7A0C0 | Escaping the Build Trap: How Effective Product Management Creates Real Value | Melissa Perri | Géneros en inglés o crudos de internet: Business & Economics · Production & Operations Management · New Business Enterprises · Project Management · Computers … | «Negocios y economía» |
| 839023C6 | Espejismo | Hugh Howey | Géneros en inglés o crudos de internet: Novela · Ciencia ficción | «Ciencia ficción» |
| 7E637B33 | Essentialism: The Disciplined Pursuit of Less | Greg McKeown | Géneros en inglés o crudos de internet: Business & Economics · Personal Success · Self-Help · Personal Growth · Success … | «Desarrollo personal · Negocios y economía» |
| 9E266CD0 | Ethos y Polis: Bases para la reconstrucción de la filosofía política | Alfredo Cruz Prados | Géneros en inglés o crudos de internet: Philosophy · Political | «Filosofía» |
| D7E73C50 | Exit, Voice, and Loyalty: Responses to Decline in Firms, Organizations, and States | Albert O. Hirschman | Géneros en inglés o crudos de internet: Business & Economics · Economics · General | «Negocios y economía» |
| CF518F2C | Exponential Organizations: Why New Organizations Are Ten Times Better, Faster, and Cheaper Than Yours (And Wh… | Salim Ismail | Géneros en inglés o crudos de internet: Business & Economics · Management · Entrepreneurship · Development · General | «Negocios y economía» |
| 829DB89A | Extreme Ownership: How U.S. Navy SEALs Lead and Win | Jocko Willink, Leif Babin | Géneros en inglés o crudos de internet: Business & Economics · Leadership | «Negocios y economía» |
| FE22A111 | Fausto | Fausto (tr. H. Cortes) [12894] (r1.4) [epu | Géneros en inglés o crudos de internet: Teatro · Drama · Filosófico · Poesía | «Poesía · Teatro · Filosofía» |
| D9DC0B41 | Feel the Fear... And Do It Anyway: Dynamic Techniques for Turning Fear, Indecision, and Anger Into Power, Act… | Susan Jeffers | Géneros en inglés o crudos de internet: Self-Help · Anxieties & Phobias | «Desarrollo personal» |
| 2BB5BB74 | Felices pesadillas | AA. VV. | Géneros en inglés o crudos de internet: Relato · Terror | «Cuento» |
| CB9FE0CC | Feminismo pasado y presente | Camille Paglia | Géneros en inglés o crudos de internet: Ciencias sociales | «Política y sociedad» |
| 05899DA6 | Fifth Sun: A New History of the Aztecs | CAMILLA TOWNSEND | Géneros en inglés o crudos de internet: History · Latin America · Pre-Columbian Era · General · Americas (North; Central; South; West Indies) | Ningún género reconocible: dejar sin género |
| 8AFAA344 | Financial Intelligence, Revised Edition: A Manager's Guide to Knowing What the Numbers Really Mean | Karen Berman, Joe Knight | Géneros en inglés o crudos de internet: Business & Economics · Finance · General · Personal Success · Skills | «Negocios y economía» |
| 86C319FE | Fire and Fury | Michael Wolff | Géneros en inglés o crudos de internet: Political Science · Geopolitics · Biography & Autobiography · Presidents & Heads of State · History … | «Biografía y memorias · Política y sociedad» |
| CB4D035C | First, Break All the Rules | Marcus Buckingham | Géneros en inglés o crudos de internet: Management · Leadership · Gallup · talent · strengths | «Negocios y economía» |
| 9D7DA831 | Flores para Algernon | Daniel Keyes | Géneros en inglés o crudos de internet: Ciencia ficción · Novela | «Ciencia ficción» |
| 603FD81B | Foucault en 90 minutos | Paul Strathern | Géneros en inglés o crudos de internet: Divulgación · Filosofía | «Filosofía · Ciencia» |
| 01319FF1 | Games People Play: The Psychology of Human Relationships | Eric Berne | Géneros en inglés o crudos de internet: Self-Help · Communication & Social Skills · Psychology · Interpersonal Relations · General … | «Desarrollo personal · Psicología» |
| 5EE4D4AA | Gatekeeper: The Tactical Guide to Commitment | Shawn T Smith | Géneros en inglés o crudos de internet: Family & Relationships · Marriage & Long-Term Relationships · Dating · Psychology · General … | «Psicología» |
| 2007B93A | Gateway to the great books | Unknown | Géneros en inglés o crudos de internet: https://archive.org/details/gatewaytogreatbo0002unse_x6v7 | Ningún género reconocible: dejar sin género |
| 1D642CA9 | Get a Grip: An Entrepreneurial Fable . . . Your Journey to Get Real, Get Simple, and Get Results | Gino Wickman, Mike Paton | Géneros en inglés o crudos de internet: Business & Economics · Leadership · Entrepreneurship · Workplace Culture | «Negocios y economía» |
| AD6093A7 | Get Together: How to Build a Community With Your People | Bailey Richardson, Kevin Huynh, Kai Elmer Sotto | Géneros en inglés o crudos de internet: Business & Economics · Marketing · General · Direct · E-Commerce … | «Política y sociedad · Negocios y economía» |
| 51CEA9A8 | Getting Everything You Can Out of All You've Got: 21 Ways You Can Out-Think, Out-Perform, and Out-Earn the Co… | Jay Abraham | Géneros en inglés o crudos de internet: Business & Economics · Entrepreneurship · Personal Success | «Negocios y economía» |
| CAF37940 | God's Middle Finger: Into the Lawless Heart of the Sierra Madre | Richard Grant | Géneros en inglés o crudos de internet: Travel · Special Interest · Adventure · Mexico · Biography & Autobiography … | «Biografía y memorias · Viajes» |
| B70D2438 | Good Charts Workbook: Tips, Tools, and Exercises for Making Better Data Visualizations | Scott Berinato | Géneros en inglés o crudos de internet: Business & Economics · Business Communication · Meetings & Presentations · Management · Computers … | «Negocios y economía» |
| DC12EDCA | Good Strategy/Bad Strategy: The Difference and Why It Matters | Richard Rumelt | Géneros en inglés o crudos de internet: Business & Economics · General | «Negocios y economía» |
| B184F7AA | Gramsci y Althusser | Carlos Fernández Liria | Géneros en inglés o crudos de internet: Divulgación · Filosofía | «Filosofía · Ciencia» |
| B9C80268 | Grandes estrategias | John Lewis Gaddis | Géneros en inglés o crudos de internet: Ensayo · Ciencias sociales | «Política y sociedad · Ensayo» |
| 45A796B7 | Great books of the Western world | Unknown | Géneros en inglés o crudos de internet: Anthologies · https://archive.org/details/greatbooksofwest0001unse_k0j8 | Ningún género reconocible: dejar sin género |
| 04E1A4CA | Great books of the Western World. Encyclopaedia Britannica, inc., in collaboration with the University of Chi… | Hutchins\| Robert Maynard\| 1899-1977\| ed | Géneros en inglés o crudos de internet: http://www.archive.org/details/greatbooksofwest7hutc | Ningún género reconocible: dejar sin género |
| 1B536ADE | Guía de la Biblia. Nuevo Testamento | Isaac Asimov | Géneros en inglés o crudos de internet: Histórico · fenix_81 busca mas libros en taringa.net | Ningún género reconocible: dejar sin género |
| 24AF58E9 | Hace Falta Un Muchacho | Arturo Cuyás | Géneros en inglés o crudos de internet: https://archive.org/details/hacefaltaunmucha0000artu | Ningún género reconocible: dejar sin género |
| BEE36922 | Handbook of Principles of Organizational Behavior: Indispensable Knowledge for Evidence-Based Management | Edwin Locke | Géneros en inglés o crudos de internet: Business & Economics · Wiley · Management · Organizational Behavior | «Negocios y economía» |
| 53143A88 | Harvard Business Review Entrepreneur's Handbook: Everything You Need to Launch and Grow Your New Business | Harvard Business Review | Géneros en inglés o crudos de internet: Business & Economics · Strategic Planning · Entrepreneurship · Small Business · Management | «Negocios y economía» |
| E31596B7 | HBR Guide to Data Analytics Basics for Managers (HBR Guide Series) | Harvard Business Review | Géneros en inglés o crudos de internet: Business & Economics · Decision-Making & Problem Solving · Management · Statistics · Computers … | «Negocios y economía · Tecnología» |
| 86A66EA2 | HBR Guide to Dealing With Conflict (HBR Guide Series) | Amy Gallo | Géneros en inglés o crudos de internet: Business & Economics · Conflict Resolution & Mediation · Management · Human Resources & Personnel Management · Business Communication … | «Negocios y economía» |
| AE79B36D | HBR Guide to Thinking Strategically (HBR Guide Series) | Harvard Business Review | Géneros en inglés o crudos de internet: Business & Economics · Strategic Planning · Industrial Management · Decision-Making & Problem Solving · Leadership … | «Negocios y economía» |
| F2D1A3B4 | HBR Guides Boxed Set (7 Books) (HBR Guide Series) | Harvard Business Review, Nancy Duarte | Géneros en inglés o crudos de internet: Business & Economics · Finance · General · Management · Leadership | «Negocios y economía» |
| 73E35074 | HBR Guides to Being an Effective Manager Collection (5 Books) (HBR Guide Series) | Harvard Business Review, Bryan A. Garner, Nancy Duarte | Géneros en inglés o crudos de internet: Business & Economics · Personal Success · Management · Leadership · Skills | «Negocios y economía» |
| D7C6D342 | HBR's 10 Must Reads 2018: The Definitive Management Ideas of the Year From Harvard Business Review (With Bonu… | Harvard Business Review, Michael E. Porter, Robert S. Kaplan, Daniel Kahneman, Roger L. M… | Géneros en inglés o crudos de internet: Business & Economics · Personal Success · Management · Strategic Planning · Leadership | «Negocios y economía» |
| 26B617F1 | HBR's 10 Must Reads 2019: The Definitive Management Ideas of the Year From Harvard Business Review (With Bonu… | Harvard Business Review, Joan C. Williams, Thomas H. Davenport, Michael E. Porter, Marco … | Géneros en inglés o crudos de internet: Business & Economics · Management · Leadership · Strategic Planning · Personal Success | «Negocios y economía» |
| 1E21C99C | HBR's 10 Must Reads for New Managers Collection | Harvard Business Review, Michael D. Watkins, Peter F. Drucker, W. Chan Kim, Renee A. Maub… | Géneros en inglés o crudos de internet: Business & Economics · Personal Success · Decision-Making & Problem Solving · Leadership | «Negocios y economía» |
| 1B6EC8F1 | Hegemony How-To: A Roadmap for Radicals | Jonathan Smucker | Géneros en inglés o crudos de internet: Political Science · Political Freedom · Political Ideologies · Radicalism · Social Science … | «Política y sociedad · Ciencia» |
| EE7238EF | Helter Skelter: Part One of the Shocking Manson Murders | Vincent Bugliosi | Géneros en inglés o crudos de internet: General · Serial Killers · 20th Century · Murder · True Crime … | «Policiaca» |
| EB52E8A4 | Hierarchy in the Forest: The Evolution of Egalitarian Behavior | Christopher Boehm | Géneros en inglés o crudos de internet: Science · Life Sciences · biology · Evolution · Social Science … | «Ciencia» |
| D17B601F | High Growth Handbook: Scaling Startups From 10 to 10,000 People | Elad Gil | Géneros en inglés o crudos de internet: Business & Economics · Development · Business Development · Leadership · Entrepreneurship … | «Negocios y economía» |
| F5C2CC8B | High Output Management | Andrew S. Grove | Géneros en inglés o crudos de internet: Business & Economics · Management · Leadership · Organizational Development | «Negocios y economía» |
| 63C2CA77 | High-Tech Ventures: The Guide for Entrepreneurial Success | C. Gordon Bell, John E. Mcnamara | Géneros en inglés o crudos de internet: Business & Economics · General | «Negocios y economía» |
| D283216C | Hillbilly, una elegía rural | J. D. Vance | Géneros en inglés o crudos de internet: Crónica · Memorias | «Biografía y memorias» |
| FE266E16 | Hiroshima | John Hersey | Géneros en inglés o crudos de internet: Crónica · Historia · Memorias | «Biografía y memorias» |
| D5375B30 | Historia de la conquista de México | William H. Prescott | Géneros en inglés o crudos de internet: História · América Latina | Ningún género reconocible: dejar sin género |
| 3DBEA4CF | Historia de las creencias y las ideas religiosas: de la Edad de Piedra a los misterios de Eleusis. Volumen I | Mircea Eliade | Géneros en inglés o crudos de internet: Religion · General · Buddhism · Hinduism · History … | «Religión y espiritualidad» |
| 5C2C8E19 | Historia pensamiento filosofico/cientifico, Vol. 2 | Giovanni Reale, Dario Antiseri | Géneros en inglés o crudos de internet: Humanities · Philosophy · Politics & Social Sciences | «Filosofía» |
| 479E1359 | Historias del crepúsculo y lo desconocido | Arthur Conan Doyle | Géneros en inglés o crudos de internet: Intriga · Terror · Relato | «Suspenso · Cuento» |
| 98C41125 | Hit Refresh: The Quest to Rediscover Microsoft's Soul and Imagine a Better Future for Everyone | Satya Nadella, Greg Shaw, Jill Tracie Nichols | Géneros en inglés o crudos de internet: Biography & Autobiography · Business · Business & Economics · Industries · Computers & Information Technology … | «Negocios y economía · Biografía y memorias · Tecnología» |
| DE410891 | Hitler: Ascent 1889-1939 | Volker Ullrich | Géneros en inglés o crudos de internet: Nonfiction · History: WW2 · History · to read · Biography & Autobiography … | «Biografía y memorias · Historia · Política y sociedad» |
| F8FD6304 | Hombres en tiempos de oscuridad | Hannah Arendt | Géneros en inglés o crudos de internet: Ciencias sociales | «Política y sociedad» |
| B786D1ED | Homo Deus | Yuval Noah Harari | Géneros en inglés o crudos de internet: Ensayo · Ciencias naturales · Ciencias sociales | «Política y sociedad · Ensayo · Ciencia» |
| 591BCB45 | How Finance Works: The HBR Guide to Thinking Smart About the Numbers | Mihir Desai | Géneros en inglés o crudos de internet: Business & Economics · Finance · Financial Risk Management · Strategic Planning · Accounting … | «Negocios y economía» |
| D78A73BA | How Google Works | Eric Schmidt | Géneros en inglés o crudos de internet: Business & Economics / Leadership | «Negocios y economía» |
| A2AF4A6E | How the Other Half Banks: Exclusion, Exploitation, and the Threat to Democracy | Mehrsa Baradaran | Géneros en inglés o crudos de internet: Business & Economics · Banks & Banking · Economic History · History · United States … | «Historia · Negocios y economía · Política y sociedad» |
| 2A12E97A | How the World Really Works | Vaclav Smil | Géneros en inglés o crudos de internet: Mathematics · Probability & Statistics · General · History · World … | «Ciencia · Historia · Tecnología» |
| F144A10F | How to Spot a Fascist | Umberto Eco | Géneros en inglés o crudos de internet: Politics · Philosophy · History · Writing · Fascism … | «Filosofía» |
| 27E7FDE5 | How to Trade in Stocks | Jesse Livermore | Géneros en inglés o crudos de internet: Business & Economics · Training · Management | «Negocios y economía» |
| 622D6767 | How to Win Friends and Influence People | Dale Carnegie | Géneros en inglés o crudos de internet: Self-Help · Communication & Social Skills · Psychology · Interpersonal Relations · Business & Economics … | «Psicología · Desarrollo personal · Negocios y economía» |
| AAAD1A5C | How We Got to Now: Six Innovations That Made the Modern World | Steven Johnson | Géneros en inglés o crudos de internet: Technology & Engineering · Inventions · Science · Philosophy & Social Aspects · Political Science … | «Filosofía · Ciencia · Tecnología» |
| 3BABD608 | How Will You Measure Your Life? (Harvard Business Review Classics) | Clayton M. Christensen | Géneros en inglés o crudos de internet: Business & Economics · Motivational · Personal Success · Management | «Negocios y economía» |
| B68F62B5 | Hyperion | Dan Simmons | Géneros en inglés o crudos de internet: Los cantos de Hyperion 1 | Ningún género reconocible: dejar sin género |
| 3019CEA4 | Hyperion 05 - Huérfanos de la Hélice | Dan Simmons | Géneros en inglés o crudos de internet: General Interest | Ningún género reconocible: dejar sin género |
| 87D406EA | Identidades nacionales y postnacionales | Jürgen Habermas | Géneros en inglés o crudos de internet: Political Science · Reference | «Política y sociedad» |
| 07D3F4A0 | Impact Mapping: Making a Big Impact With Software Products and Projects | Gojko Adzic | Géneros en inglés o crudos de internet: Computers · Software Development & Engineering · Systems Analysis & Design · Project Management | «Negocios y economía · Tecnología» |
| 2529A27A | Imperium | Robert Harris | Géneros en inglés o crudos de internet: Novela · Histórico | «Ficción» |
| 001CAC76 | In Search of Excellence: Lessons From America's Best-Run Companies | Thomas J. Peters, Robert H. Waterman\| Jr. | Géneros en inglés o crudos de internet: Business & Economics · Leadership · Management Science · Corporate & Business History · Management … | «Negocios y economía» |
| 3443E0EF | In Sorcery's Shadow | Paul Stoller, Cheryl Olkes | Géneros en inglés o crudos de internet: Social Science · General · Anthropology · Cultural & Social · History … | «Política y sociedad» |
| 33058CBB | Inferno | August Strindberg | Géneros en inglés o crudos de internet: Crónica · Memorias | «Biografía y memorias» |
| DF5D32C6 | Influence: The Psychology of Persuasion | Robert B. Cialdini\| Phd | Géneros en inglés o crudos de internet: Self-Help · Personal Growth · Success · Business & Economics · Consumer Behavior … | «Desarrollo personal · Negocios y economía» |
| 9341E028 | Innovation Prowess Leadership Strategies for Accelerating Growth | George S. Day | Géneros en inglés o crudos de internet: Business | Ningún género reconocible: dejar sin género |
| B50CCA79 | Inside the Mind of the Shopper: The Science of Retailing | Herb Sorensen | Géneros en inglés o crudos de internet: Business & Economics · General · Customer Relations | «Negocios y economía» |
| C49DB19B | Instant Creativity: Simple Techniques to Ignite Innovation & Problem Solving | Brian Clegg, Paul Birch | Géneros en inglés o crudos de internet: # Number Of Pages: · 2007-02-01 · 0749448679 · 186 · # … | «Negocios y economía» |
| E5D27F72 | Instrucciones para vivir en México | Jorge Ibargüengoitia | Géneros en inglés o crudos de internet: Humor · Otros | Ningún género reconocible: dejar sin género |
| 1F9FABCB | Introducción a la ciencia I. Ciencias Físicas | Isaac Asimov | Géneros en inglés o crudos de internet: fenix_81 busca mas libros en taringa.net | Ningún género reconocible: dejar sin género |
| 4092C9F0 | Introducción a la ciencia II. Ciencias Biológicas | Isaac Asimov | Géneros en inglés o crudos de internet: fenix_81 busca mas libros en taringa.net | Ningún género reconocible: dejar sin género |
| D4EA9C9E | Introducción a la literatura inglesa | Jorge Luis Borges | Géneros en inglés o crudos de internet: Divulgación · Crítica y teoría literaria | «Ciencia» |
| CD66486B | JFK: Coming of Age in the American Century, 1917-1956 | Fredrik Logevall | Géneros en inglés o crudos de internet: Biography · History · Politics | «Biografía y memorias» |
| 62AB8924 | John Silence, investigador de lo oculto | Algernon Blackwood | Géneros en inglés o crudos de internet: Fantástico · Terror · Relato | «Fantasía · Cuento» |
| 658DBDA7 | Juliano el Apóstata | Gore Vidal | Géneros en inglés o crudos de internet: Novela · Histórico | «Ficción» |
| CAAC184B | Juárez y su México | Ralph Roeder | Géneros en inglés o crudos de internet: Crónica · Historia | Ningún género reconocible: dejar sin género |
| AB82FA90 | Keeping Up With the Quants: Your Guide to Understanding and Using Analytics | Thomas H. Davenport, Jinho Kim | Géneros en inglés o crudos de internet: Business & Economics · Skills · Finance | «Negocios y economía» |
| ECFF67A3 | Key Business Analytics: The 60+ Tools Every Manager Needs to Turn Data Into Insights | Bernard Marr | Géneros en inglés o crudos de internet: Business & Economics · General · Strategic Planning · Management | «Negocios y economía» |
| EB21EA5A | Kwaidan y otras leyendas y cuentos fantásticos de Japón | Lafcadio Hearn | Géneros en inglés o crudos de internet: Terror · Relato | «Cuento» |
| C1A18BAF | La Biblioteca De Babel | Jorge Luis Borges | Géneros en inglés o crudos de internet: Science Fiction | «Ciencia ficción» |
| 8D338D76 | La Biblioteca de la Medianoche | Matt Haig | Géneros en inglés o crudos de internet: Novela · Fantástico | «Ficción · Fantasía» |
| ADDA1E65 | La broma infinita | David Foster Wallace | Géneros en inglés o crudos de internet: Novela · Drama | «Ficción» |
| 4D093B32 | La cabaña del fin del mundo | Paul Tremblay | Géneros en inglés o crudos de internet: Novela · Terror | «Ficción» |
| DC4DBA51 | La canción de Aquiles | Madeline Miller | Géneros en inglés o crudos de internet: Histórico | Ningún género reconocible: dejar sin género |
| F1B42C56 | La cartuja de Parma | Stendhal | Géneros en inglés o crudos de internet: Novela · Realista | «Ficción» |
| E0B3EDDD | La casa de las almas | Arthur Machen | Géneros en inglés o crudos de internet: Fantástico · Relato · Terror | «Fantasía · Cuento» |
| D51B3472 | La Casa En El Confin De La Tierra | William H. Hodgson | Géneros en inglés o crudos de internet: Terror y Sobrenatural | Ningún género reconocible: dejar sin género |
| BC7DBD55 | La casa en el confín de la tierra | William Hope Hodgson | Géneros en inglés o crudos de internet: Novela · Terror | «Ficción» |
| 74F265F5 | La caída del Imperio Romano | Adrian Goldsworthy | Géneros en inglés o crudos de internet: Divulgación · Historia | «Ciencia» |
| 2B94F4D1 | La ciudad que nos inventa | Héctor de Mauleón | Géneros en inglés o crudos de internet: Crónica · Historia | Ningún género reconocible: dejar sin género |
| B930D0BC | La civilización del espectáculo | Mario Vargas Llosa | Géneros en inglés o crudos de internet: Ensayo · Comunicación | «Ensayo» |
| 64510F86 | La clave secreta del Universo | Lucy Hawking, Stephen Hawking | Géneros en inglés o crudos de internet: Novela · Juvenil | «Ficción · Infantil y juvenil» |
| 137EC156 | La conciencia contada por un sapiens a un neandertal | Juan José Millás, Juan Luis Arsuaga | Géneros en inglés o crudos de internet: Science · Life Sciences · Evolution · biology | «Ciencia» |
| 8BADDBCA | La conjura de los necios | John Kennedy Toole | Géneros en inglés o crudos de internet: Novela · Humor | «Ficción» |
| 76DDD5F7 | La conquista de México | Francisco López de Gómara | Géneros en inglés o crudos de internet: Crónica · Historia | Ningún género reconocible: dejar sin género |
| 46437545 | La conquista de México | Hugh Thomas | Géneros en inglés o crudos de internet: Divulgación · Historia | «Ciencia» |
| E15DCE6C | La cresta de Ilión | Cristina Rivera Garza | Géneros en inglés o crudos de internet: Realista | Ningún género reconocible: dejar sin género |
| 9C083246 | La crisis del capital en el siglo XXI | Thomas Piketty | Géneros en inglés o crudos de internet: Ensayo · Ciencias sociales | «Política y sociedad · Ensayo» |
| 6A897902 | La democracia en América | Alexis de Tocqueville | Géneros en inglés o crudos de internet: Ensayo · Ciencias sociales | «Política y sociedad · Ensayo» |
| 7D307D7E | La edad del futuro I | Isaac Asimov | Géneros en inglés o crudos de internet: Divulgación · Ciencias exactas · Ciencias naturales | «Ciencia» |
| FC06A56E | La expedición | Stephen King | Géneros en inglés o crudos de internet: Relato · Terror | «Cuento» |
| A831FA09 | La Fatal Ignorancia: La anorexia cultural de la derecha frente al avance ideológico progresista (Spanish Edit… | Axel Kaiser | Géneros en inglés o crudos de internet: Politics | Ningún género reconocible: dejar sin género |
| 0BFDF83D | La gran transformación. Los orígenes políticos y económicos de nuestro tiempo | Karl Polanyi | Géneros en inglés o crudos de internet: Ensayo · Ciencias sociales | «Política y sociedad · Ensayo» |
| BB648508 | La Granja Groosham | Anthony Horowitz | Géneros en inglés o crudos de internet: Fantástico · Infantil | «Fantasía» |
| 96BF5E07 | La guerra de los mundos | H. G. Wells | Géneros en inglés o crudos de internet: Novela · Ciencia ficción | «Ciencia ficción» |
| 0A59E9C1 | La guerra es una estafa | Smedley D. Butler | Géneros en inglés o crudos de internet: Ensayo · Otros | «Ensayo» |
| CF3BF936 | La guerra interminable | Joe Haldeman | Géneros en inglés o crudos de internet: Novela · Ciencia ficción | «Ciencia ficción» |
| E84DE809 | La historia de tu vida | Ted Chiang | Géneros en inglés o crudos de internet: Relato · Ciencia ficción | «Ciencia ficción · Cuento» |
| F3BC44DD | La Hora de las Brujas | Anne Rice | Géneros en inglés o crudos de internet: Terror y Sobrenatural | Ningún género reconocible: dejar sin género |
| 8C7A2B6B | La maravillosa historia de Peter Schlemihl | Adelbert von Chamisso | Géneros en inglés o crudos de internet: Relato · Aventuras | «Cuento · Aventura» |
| B6996A7F | La mentalidad anticapitalista (ed. 2011) | Ludwig von Mises | Géneros en inglés o crudos de internet: Ciencias sociales · Filosofía · Psicología | «Filosofía · Psicología · Política y sociedad» |
| 08D06A5B | La meta | Eliyahu M. Goldratt, Jeff Cox | Géneros en inglés o crudos de internet: Novela · Intriga · Otros | «Ficción · Suspenso» |
| 4B339212 | La montaña mágica | Thomas Mann | Géneros en inglés o crudos de internet: Filosófico · Novela | «Ficción · Filosofía» |
| F4398D8E | La naranja mecánica | Anthony Burgess | Géneros en inglés o crudos de internet: Novela · Ciencia ficción | «Ciencia ficción» |
| 19FBCD6A | La noche de Tlatelolco | Elena Poniatowska | Géneros en inglés o crudos de internet: Otros · Histórico | Ningún género reconocible: dejar sin género |
| FB527853 | La noche en la zona M | alberto Chimal | Géneros en inglés o crudos de internet: JUVENILE FICTION / General · JUV000000 · Children’s · teenage and educational · Children’s and teenage fiction and true stories … | «Infantil y juvenil» |
| 1E5391E2 | La náusea | Jean-Paul Sartre | Géneros en inglés o crudos de internet: Novela · Filosófico | «Ficción · Filosofía» |
| 08EFA0D8 | La opinión pública | Walter Lippmann | Géneros en inglés o crudos de internet: Ciencias sociales | «Política y sociedad» |
| 07A8A32A | La presentación de la persona en la vida cotidiana | Erving Goffman | Géneros en inglés o crudos de internet: Social Science · Sociology · General | «Política y sociedad» |
| 095B2F2E | La rama dorada | James George Frazer | Géneros en inglés o crudos de internet: Ciencias sociales | «Política y sociedad» |
| 76678F41 | La razón populista | Ernesto Laclau | Géneros en inglés o crudos de internet: Ensayo · Ciencias sociales · Filosofía | «Filosofía · Política y sociedad · Ensayo» |
| C4EDC056 | La rebelión de Atlas | Ayn Rand | Géneros en inglés o crudos de internet: Filosofía · Otros | «Filosofía» |
| 6D5BA23E | La rebelión de Atlas (trad. Domingo García) | Ayn Rand | Géneros en inglés o crudos de internet: Aventuras · Ciencia ficción · Filosófico · Intriga · Romántico … | «Ciencia ficción · Aventura · Filosofía» |
| FEEA977D | La redención del tiempo | Baoshu | Géneros en inglés o crudos de internet: Ciencia ficción · Novela | «Ciencia ficción» |
| FA82DB74 | La resistencia | Ernesto Sabato | Géneros en inglés o crudos de internet: Ensayo · Otros | «Ensayo» |
| 50134E3D | La riqueza de las naciones | Adam Smith | Géneros en inglés o crudos de internet: Ensayo · Ciencias sociales | «Política y sociedad · Ensayo» |
| EE917592 | La silla del águila | Carlos Fuentes | Géneros en inglés o crudos de internet: Otros · Sátira | Ningún género reconocible: dejar sin género |
| 263C1017 | La sociedad del espectáculo | Guy Debord | Géneros en inglés o crudos de internet: Arte · Ciencias sociales · Comunicación · Filosofía | «Filosofía · Política y sociedad» |
| 7ECD8ABB | La sombra del torturador | Gene Wolfe | Géneros en inglés o crudos de internet: spanish · Ciencia ficción | «Ciencia ficción» |
| AC62261C | La sombra sobre Innsmouth | H. P. Lovecraft | Géneros en inglés o crudos de internet: Relato · Terror | «Cuento» |
| 2F98BBAB | Las Confesiones | San Agustín | Géneros en inglés o crudos de internet: vida cristiana · Espiritualidad · biografías | «Religión y espiritualidad» |
| 60D26AE4 | Las virtudes burguesas. Ética para la era del comercio | Deirdre N. McCloskey | Géneros en inglés o crudos de internet: PHILOSOPHY / Ethics & Moral Philosophy · Ethics and moral philosophy · HPQ · Philosophy · PHI005000 … | «Filosofía» |
| A0CDA108 | Lean Software Development: An Agile Toolkit: An Agile Toolkit | Mary Poppendieck, Tom Poppendieck | Géneros en inglés o crudos de internet: Computers · Software Development & Engineering · General · Project Management | «Negocios y economía · Tecnología» |
| EE4CE0BC | Learning Agile: Understanding Scrum, XP, Lean, and Kanban | Andrew Stellman, Jennifer Greene | Géneros en inglés o crudos de internet: Business & Economics · Project Management · Computers · Software Development & Engineering · General … | «Negocios y economía» |
| B85D1B63 | Learning Python | Mark Lutz, David Ascher | Géneros en inglés o crudos de internet: Computers · Languages · JavaScript · General · Programming … | «Tecnología» |
| 04709747 | Learning R: A Step-By-Step Function Guide to Data Analysis | Richard Cotton | Géneros en inglés o crudos de internet: Computers · Data Science · General · Data Analytics · Programming … | «Tecnología · Ciencia» |
| 60295A7E | Libertad real para todos: qué puede justificar al capitalismo (si hay algo que pueda hacerlo) | Philippe Van Parijs | Géneros en inglés o crudos de internet: Business & Economics · Economic History | «Negocios y economía» |
| 91B96A8F | Libro de las maravillas del mundo | Jehan de Mandeville | Géneros en inglés o crudos de internet: Relato · Aventuras · Fantástico | «Cuento · Aventura · Fantasía» |
| D67C29DE | Libros de sangre [Volúmenes I, II y III] | Clive Barker | Géneros en inglés o crudos de internet: Terror · Relato | «Cuento» |
| 3780C2BE | Living With Complexity | Donald A. Norman | Géneros en inglés o crudos de internet: Technology & Engineering · Social Aspects · MIT Press · Essays · Design | «Tecnología · Ensayo» |
| 63BF7C27 | Lo siniestro | Sigmund Freud | Géneros en inglés o crudos de internet: Psicología · Crítica y teoría literaria | «Psicología» |
| 52BD4620 | Loose-Leaf for Essentials of Negotiation | Roy J. Lewicki, Bruce Barry, David M. Saunders | Géneros en inglés o crudos de internet: Business & Economics · Negotiating | «Negocios y economía» |
| D580C5B7 | Los 7 hábitos de la gente altamente efectiva | Stephen Richards Covey | Géneros en inglés o crudos de internet: Ensayo · Autoayuda | «Desarrollo personal · Ensayo» |
| 9CCD742C | Los asesinos del emperador | Santiago Posteguillo | Géneros en inglés o crudos de internet: Novela · Histórico | «Ficción» |
| 35F765BF | Los bandidos de Río Frío | Manuel Payno | Géneros en inglés o crudos de internet: Novela · Realista | «Ficción» |
| C22037E5 | LOS BORGIA | Mario Puzo | Géneros en inglés o crudos de internet: fenix_81 busca mas libros en taringa.net | Ningún género reconocible: dejar sin género |
| 38D4FACB | Los de abajo | Mariano Azuela | Géneros en inglés o crudos de internet: Novela · Bélico | «Ficción» |
| D136A290 | Los demonios | Fiódor Dostoyevski | Géneros en inglés o crudos de internet: Novela · Realista | «Ficción» |
| 653E05FE | Los demonios de Loudun | Aldous Huxley | Géneros en inglés o crudos de internet: Novela · Histórico · Drama | «Ficción» |
| 32FA521C | Los Estados Unidos desde 1816 hasta el final de la Guerra Civil | Isaac Asimov | Géneros en inglés o crudos de internet: Divulgación · Historia | «Ciencia» |
| 4D279B8B | Los hombres son de Marte, las mujeres son de Venus | John Gray | Géneros en inglés o crudos de internet: Autoayuda · Psicología | «Psicología · Desarrollo personal» |
| E02E5D60 | Los mares grises sueñan con mi muerte | William Hope Hodgson | Géneros en inglés o crudos de internet: Relato · Fantástico · Terror | «Cuento · Fantasía» |
| 5ABDF4B4 | Los orígenes del totalitarismo | Hannah Arendt | Géneros en inglés o crudos de internet: Ensayo · Ciencias sociales | «Política y sociedad · Ensayo» |
| 00E9F55E | Los primeros 90 días | Michael D. Watkins | Géneros en inglés o crudos de internet: General · Business & Economics · Finanzas · Job Hunting · Careers | «Negocios y economía» |
| 8E3529E3 | Los Pueblos de la Tierra Media | J. R. R. Tolkien | Géneros en inglés o crudos de internet: Fantástico | «Fantasía» |
| A08A7641 | Los sauces | Algernon Blackwood | Géneros en inglés o crudos de internet: Relato · Terror | «Cuento» |
| CE16C90F | Lost Connections | Johann Hari | Géneros en inglés o crudos de internet: Psychology · Mental Health · Self-Help · Mood Disorders · Depression … | «Biografía y memorias · Psicología · Desarrollo personal» |
| 0DBDBD3E | Machine Learning With Python Cookbook: Practical Solutions From Preprocessing to Deep Learning | Chris Albon | Géneros en inglés o crudos de internet: Computers · Data Science · Data Modeling & Design · General · Data Analytics … | «Tecnología» |
| EF11AECA | Making Great Strategy: Arguing for Organizational Advantage | Glenn R. Carroll, Jesper B. Sørensen | Géneros en inglés o crudos de internet: Business & Economics · Strategic Planning · Decision-Making & Problem Solving · Leadership | «Negocios y economía» |
| 24E613C2 | Making Hispanics: How Activists, Bureaucrats, and Media Constructed a New American | G. Cristina Mora | Géneros en inglés o crudos de internet: Social Science · General · Sociology · Ethnic Studies · American … | «Política y sociedad» |
| 2B3DB0BA | Making Things Happen | Scott Berkun | Géneros en inglés o crudos de internet: COMPUTERS / Information Technology | «Tecnología» |
| EC07EC81 | Making Things Happen: Mastering Project Management | Scott Berkun | Géneros en inglés o crudos de internet: Computers · Information Technology · General · Programming · Social Aspects | «Tecnología» |
| 206ADBF4 | Malleus Maleficarum | Heinrich Institoris, Jakob Sprenger | Géneros en inglés o crudos de internet: Espiritualidad | «Religión y espiritualidad» |
| 95ED1D03 | Manage Your Day-To-Day: Build Your Routine, Find Your Focus, and Sharpen Your Creative Mind | Jocelyn K. Glei (editor), Fred Stella, Laural Merlington, Scott Belsky | Géneros en inglés o crudos de internet: Business & Investing · Management & Leadership · Leadership · Management | «Negocios y economía» |
| 744C802C | Management | Peter Drucker | Géneros en inglés o crudos de internet: Business & Economics · General · Management | «Negocios y economía» |
| E980F289 | Management 3.0: Leading Agile Developers, Developing Agile Leaders | Jurgen Appelo | Géneros en inglés o crudos de internet: Computers · Software Development & Engineering · General · Project Management | «Negocios y economía · Tecnología» |
| 4ABBDDE7 | Management Control Systems | Robert Anthony, Vijay Govindarajan | Géneros en inglés o crudos de internet: Analytical Skills · Business · Economics · Taxation · Non-fiction … | «Negocios y economía» |
| AD296F24 | Managing for Results | Peter F. Drucker | Géneros en inglés o crudos de internet: Business & Economics · Management | «Negocios y economía» |
| 6319B24C | Managing Oneself | Peter Ferdinand Drucker | Géneros en inglés o crudos de internet: Business & Economics · Management | «Negocios y economía» |
| 3B99F518 | Maniac | Benjamín Labatut | Géneros en inglés o crudos de internet: S2 | Ningún género reconocible: dejar sin género |
| D6B45CAD | Manuscrito encontrado en Zaragoza | Jan Potocki | Géneros en inglés o crudos de internet: Fantástico | «Fantasía» |
| 4C486B8F | Maxwell 2in1 (Developing the Leader W/in You/Developing Leaders Around You) | John C. Maxwell | Géneros en inglés o crudos de internet: Business & Economics · ebook · Leadership · book | «Negocios y economía» |
| 883751FF | McKinsey Mind | Ethan M. Rasiel, Paul N. Friga | Géneros en inglés o crudos de internet: Business & Economics · Training · Management | «Negocios y economía» |
| D901DCD1 | Measure What Matters: How Google, Bono, and the Gates Foundation Rock the World With OKRs | John Doerr | Géneros en inglés o crudos de internet: Business & Economics · Management · Entrepreneurship · Leadership | «Negocios y economía» |
| 5295CAE3 | Meditations | Marcus Aurelius | Géneros en inglés o crudos de internet: Philosophy · Essays · History & Surveys · Ancient & Classical · Literary Collections | «Filosofía · Ensayo» |
| A92E0C2F | Meridiano de Sangre | Cormac McCarthy | Géneros en inglés o crudos de internet: Novela | «Ficción» |
| 21772434 | Mero Cristianismo | C. S. Lewis | Géneros en inglés o crudos de internet: Espiritualidad | «Religión y espiritualidad» |
| E8E3FCF3 | Mexico as I Saw It | Alec-Tweedie | Géneros en inglés o crudos de internet: History · Latin America · Mexico | Ningún género reconocible: dejar sin género |
| 94A8425C | Models | Mark Manson | Géneros en inglés o crudos de internet: self development · how to attract women · attract women · mens dating advice | Ningún género reconocible: dejar sin género |
| 7A76008C | Montaigne | Stefan Zweig | Géneros en inglés o crudos de internet: Ensayo · Memorias | «Biografía y memorias · Ensayo» |
| 9821E031 | More Damned Lies and Statistics: How Numbers Confuse Public Issues | Joel Best | Géneros en inglés o crudos de internet: Social Science · Popular Culture · Political Science · General · History … | «Política y sociedad · Ciencia» |
| 97456A84 | My Country Right or Left 1940-1943 | George Orwell, Sonia Orwell, Ian Angus | Géneros en inglés o crudos de internet: Literature & Fiction · History & Criticism · Criticism & Theory · Movements & Periods | «Ficción» |
| 5F77159F | Mysteries: An Investigation Into the Occult, the Paranormal, and the Supernatural | Colin Wilson | Géneros en inglés o crudos de internet: Supernatural (Incl. Ghosts) · ESP (Clairvoyance; Precognition; Telepathy) · Occultism · Body; Mind & Spirit · Supernatural … | Ningún género reconocible: dejar sin género |
| 05FC26C1 | Más allá del planeta silencioso | C. S. Lewis | Géneros en inglés o crudos de internet: Ciencia ficción · Novela | «Ciencia ficción» |
| BCEE83A4 | Nadie me verá llorar | Cristina Rivera Garza | Géneros en inglés o crudos de internet: Realista | Ningún género reconocible: dejar sin género |
| 7071C7D8 | Naked Statistics: Stripping the Dread From the Data | Charles Wheelan | Géneros en inglés o crudos de internet: Mathematics · Probability & Statistics · General · Business & Economics · Statistics … | «Negocios y economía» |
| 0FD9171B | Narrativa completa, vol. I | H. P. Lovecraft | Géneros en inglés o crudos de internet: Relato · Terror | «Cuento» |
| DE322E0E | Narrativa completa, vol.II | H. P. Lovecraft | Géneros en inglés o crudos de internet: Relato · Terror | «Cuento» |
| 216CCF4D | Negotiation Genius: How to Overcome Obstacles and Achieve Brilliant Results at the Bargaining Table and Beyond | Deepak Malhotra, Max Bazerman | Géneros en inglés o crudos de internet: Business & Economics · Negotiating · Self-Help · Personal Growth · Success … | «Desarrollo personal · Negocios y economía» |
| D6FA287A | Neuromante | William Gibson | Géneros en inglés o crudos de internet: General Interest | Ningún género reconocible: dejar sin género |
| A8A2AC63 | Nexus | Yuval Noah Harari | Géneros en inglés o crudos de internet: Ensayo · Ciencias sociales | «Política y sociedad · Ensayo» |
| 8C0741DF | Niebla | Miguel de Unamuno | Géneros en inglés o crudos de internet: Novela · Drama | «Ficción» |
| BE5B559A | Night-Side of Nature Or, Ghosts and Ghost-Seers | Catherine Crowe | Géneros en inglés o crudos de internet: http://www.archive.org/details/nightsideofnatur01crowiala | Ningún género reconocible: dejar sin género |
| 557D4E7C | No es medianoche quien quiere | António Lobo Antunes | Géneros en inglés o crudos de internet: Novela · Drama | «Ficción» |
| 7C7EC9C0 | No hay mal que por bien no venga | Kate Bowler | Géneros en inglés o crudos de internet: Ensayo · Autoayuda · Memorias | «Biografía y memorias · Desarrollo personal · Ensayo» |
| 82BC1D6C | No More Mr Nice Guy: A Proven Plan for Getting What You Want in Love, Sex, and Life | Robert A. Glover | Géneros en inglés o crudos de internet: Self-Help \\| General · Masculinity · Men · Ettiquette | «Desarrollo personal» |
| D84AED31 | No pienses en un elefante: Lenguaje y debate político | George Lakoff | Géneros en inglés o crudos de internet: Language Arts & Disciplines · Linguistics · General · Sociolinguistics | Ningún género reconocible: dejar sin género |
| 8A963950 | No Rules Rules: Netflix and the Culture of Reinvention | Reed Hastings, Erin Meyer | Géneros en inglés o crudos de internet: Business & Economics · Leadership · Industries · Computers & Information Technology · Entertainment | «Negocios y economía · Tecnología» |
| 643666BF | Nonviolent Communication: A Language of Life: Life-Changing Tools for Healthy Relationships (Nonviolent Commu… | Marshall B. Rosenberg | Géneros en inglés o crudos de internet: 1. Interpersonal communication. 2. Interpersonal relations. 3. Nonviolence. | Ningún género reconocible: dejar sin género |
| 45FB1F10 | Nostromo | Joseph Conrad | Géneros en inglés o crudos de internet: Novela · Drama | «Ficción» |
| 262CE84F | Noticias De Mexico; | Joaquin Garcia Icazbalceta, Francisco Sedano, V P de A | Géneros en inglés o crudos de internet: History · General | Ningún género reconocible: dejar sin género |
| 3ADEC281 | Noticias del Imperio | Fernando del Paso | Géneros en inglés o crudos de internet: Histórico | Ningún género reconocible: dejar sin género |
| 32820B9C | Now I Know: The Revealing Stories Behind the World's Most Interesting Facts | Dan Lewis | Géneros en inglés o crudos de internet: Reference · Trivia · History · General | Ningún género reconocible: dejar sin género |
| D0A9DC18 | Nudge: Improving Decisions About Health, Wealth, and Happiness | Richard H. Thaler, Cass R. Sunstein | Géneros en inglés o crudos de internet: Business & Economics · Decision-Making & Problem Solving · Self-Help · Self-Management · General … | «Negocios y economía · Política y sociedad · Desarrollo personal» |
| BB0E8AB7 | Numbers Don't Lie: 71 Things You Need to Know About the World | Vaclav Smil | Géneros en inglés o crudos de internet: Mathematics · Probability & Statistics · General · History · World … | «Ciencia · Historia · Tecnología» |
| D98C61EE | Obras maestras, la mejor ciencia ficción del siglo XX | AA. VV. | Géneros en inglés o crudos de internet: Relato · Ciencia ficción | «Ciencia ficción · Cuento» |
| D416B52B | Occultism and Modern Science: The Proper Philosophical Consequences | Traugott Konstantin Oesterreich | Géneros en inglés o crudos de internet: Religion & Spirituality · Occult | «Religión y espiritualidad» |
| 86C6C2B1 | Ojos azules | Toni Morrison | Géneros en inglés o crudos de internet: Novela · Drama | «Ficción» |
| 27B500C2 | On Grand Strategy | John Lewis Gaddis | Géneros en inglés o crudos de internet: Business & Economics · Civilization · Decision-Making & Problem Solving · History · Leadership … | «Negocios y economía» |
| 51817998 | On Guard: Defending Your Faith With Reason and Precision | William Lane Craig | Géneros en inglés o crudos de internet: Religion · Christian Living · Spiritual Growth · Christian Theology · Apologetics … | «Religión y espiritualidad» |
| 15B4B658 | On Human Nature | Edward O. Wilson | Géneros en inglés o crudos de internet: Science | Ningún género reconocible: dejar sin género |
| C827C2B8 | Only the paranoid survive: how to exploit the crisis points that challenge every company and career | Andrew S. Grove | Géneros en inglés o crudos de internet: Industries · Decision-Making & Problem Solving · Management · Organizational Behavior · Entrepreneurship … | «Negocios y economía · Tecnología» |
| 6AF55A28 | Ortodoxia | G.k Chesterton | Géneros en inglés o crudos de internet: General · ocr: ABBYY FineReader · Philosophy · Religion · Essays | «Filosofía · Religión y espiritualidad · Ensayo» |
| 934AEA0C | Oráculo manual y arte de prudencia | Baltasar Gracián | Géneros en inglés o crudos de internet: Ensayo · Autoayuda · Espiritualidad | «Desarrollo personal · Religión y espiritualidad · Ensayo» |
| 1C4CAE80 | Outlive: The Science and Art of Longevity | Peter Attia, Bill Gifford | Géneros en inglés o crudos de internet: Health & Fitness · Longevity · Healthy Living & Personal Hygiene · Diet & Nutrition · General … | «Desarrollo personal» |
| C02E28C0 | Padre rico, padre pobre | Robert Toru Kiyosaki | Géneros en inglés o crudos de internet: Divulgación · Ciencias sociales | «Política y sociedad · Ciencia» |
| 22331671 | Palinuro de México | Fernando del Paso | Géneros en inglés o crudos de internet: Novela · Fantástico | «Ficción · Fantasía» |
| ADA69FFC | Parque Jurásico | Michael Crichton | Géneros en inglés o crudos de internet: Novela · Ciencia ficción | «Ciencia ficción» |
| FD345424 | Parte de guerra | Julio Scherer García, Carlos Monsiváis | Géneros en inglés o crudos de internet: Crónica · Historia | Ningún género reconocible: dejar sin género |
| A2BAA7EF | París en el siglo XX | Jules Verne | Géneros en inglés o crudos de internet: Novela · Ciencia ficción | «Ciencia ficción» |
| 29696284 | Pensar en sistemas | Donella Meadows | Géneros en inglés o crudos de internet: Divulgación · Otros | «Ciencia» |
| 8ABE3E26 | Permission Marketing | Seth Godin | Géneros en inglés o crudos de internet: Business & Economics · General | «Negocios y economía» |
| 36CFAFEE | Peter Drucker on the Profession of Management | Peter Ferdinand Drucker | Géneros en inglés o crudos de internet: Business & Economics · Entrepreneurship · Management · test | «Negocios y economía» |
| E2DDEC9B | Pieces of the Action | Vannevar Bush | Géneros en inglés o crudos de internet: Biography & Autobiography · Science & Technology · History · Wars & Conflicts · World War II … | «Tecnología · Biografía y memorias · Filosofía» |
| A07E6C4A | Pimp | Iceberg Slim | Géneros en inglés o crudos de internet: Crónica · Memorias | «Biografía y memorias» |
| 5E0537CD | Piranesi | Susanna Clarke | Géneros en inglés o crudos de internet: Novela · Fantástico · Intriga | «Ficción · Fantasía · Suspenso» |
| 6AE8540F | Por el camino de Swann | Marcel Proust | Géneros en inglés o crudos de internet: Novela · Drama | «Ficción» |
| 47F9A9C4 | Por qué leer los clásicos | Italo Calvino | Géneros en inglés o crudos de internet: Ensayo · Crítica y teoría literaria | «Ensayo» |
| BEB6AA12 | Power: Why Some People Have Itand Others Don't | Jeffrey Pfeffer | Géneros en inglés o crudos de internet: General · Social Science · Success in business · Business & Economics · Self-Help … | «Negocios y economía · Desarrollo personal · Política y sociedad» |
| 48F570EB | Practical Tableau: 100 Tips, Tutorials, and Strategies From a Tableau Zen Master | Ryan Sleeper | Géneros en inglés o crudos de internet: Computers · Data Science · Data Visualization · Data Modeling & Design · Business & Productivity Software … | «Negocios y economía · Tecnología» |
| EB38C895 | Pre-suasión: Un método revolucionario para influir y persuadir | Robert Cialdini | Géneros en inglés o crudos de internet: General · Business & Economics · Self-Help · Psychology · Negotiating | «Psicología · Desarrollo personal · Negocios y economía» |
| 2B65300C | Principles | Ray Dalio | Géneros en inglés o crudos de internet: Business & Economics · Personal Finance · Investing · General · Leadership | «Negocios y economía» |
| 27B3E671 | Project to Product: How to Survive and Thrive in the Age of Digital Disruption With the Flow Framework | Mik Kersten | Géneros en inglés o crudos de internet: Business & Economics · Management · Industries · Computers & Information Technology · Leadership … | «Negocios y economía · Tecnología» |
| 3796A80F | Protestantes, liberales y francmasones: Sociedades de ideas y modernidad en América Latina siglo XIX | Jean Pierre Bastian | Géneros en inglés o crudos de internet: Social Science · Freemasonry & Secret Societies · SOCIAL SCIENCE / Freemasonry & Secret Societies · SOC038000 · Society and social sciences … | «Política y sociedad · Ciencia» |
| CC69711E | Protocols | Andrew D. Huberman | Géneros en inglés o crudos de internet: Aging & Longevity · Health & Fitness | Ningún género reconocible: dejar sin género |
| 2835E650 | Proyecto Hail Mary | Andy Weir | Géneros en inglés o crudos de internet: Ciencia ficción · Novela | «Ciencia ficción» |
| 6A0804A0 | Python Data Science Handbook | Jake VanderPlas | Géneros en inglés o crudos de internet: Computers · Languages · Python · Programming · Open Source … | «Tecnología · Ciencia» |
| 9FD96624 | R Cookbook: Proven Recipes for Data Analysis, Statistics, and Graphics | Paul Teetor | Géneros en inglés o crudos de internet: Computers · Mathematical & Statistical Software · Programming · General · Data Science … | «Tecnología» |
| EC5F7122 | R in a Nutshell | Joseph Adler | Géneros en inglés o crudos de internet: Computers · Data Science · General · Data Analytics · Data Modeling & Design … | «Tecnología» |
| EB055DC5 | Ready Player One | Ernest Cline | Géneros en inglés o crudos de internet: Novela · Ciencia ficción · Juvenil | «Ciencia ficción · Infantil y juvenil» |
| 48E24EAF | Reflections on the Revolution in Europe: Immigration, Islam and the West | Christopher Caldwell | Géneros en inglés o crudos de internet: Social Science · Emigration & Immigration · History · Europe · General … | «Política y sociedad · Ciencia» |
| DC14E2FE | Relatos de ciencia ficción soviética | AA. VV. | Géneros en inglés o crudos de internet: Relato · Ciencia ficción | «Ciencia ficción · Cuento» |
| 2C966AC4 | Relatos inquietantes para chicos valientes | Erckmann-Chatrian, William F. Harvey, M. R. James, Charles Nodier, Hugh Walpole, Edward G… | Géneros en inglés o crudos de internet: Relato · Terror · Juvenil | «Cuento · Infantil y juvenil» |
| CD178567 | Reverse Innovation: Create Far From Home, Win Everywhere | Vijay Govindarajan, Chris Trimble, Indra K. Nooyi | Géneros en inglés o crudos de internet: Business & Economics · International · General · Management · Strategic Planning | «Negocios y economía» |
| A362BFC3 | Roba este libro | Abbie Hoffman | Géneros en inglés o crudos de internet: Ciencias sociales · Ensayo · Filosofía · Historia | «Filosofía · Política y sociedad · Ensayo» |
| 6F43A56F | Running Lean: Iterate from Plan A to a Plan That Works | Ash Maurya | Géneros en inglés o crudos de internet: BUSINESS & ECONOMICS / Development / Business Development | «Negocios y economía» |
| F3169B15 | Russia Against Napoleon: The Battle for Europe, 1807 to 1814 | Dominic Lieven | Géneros en inglés o crudos de internet: History · Europe · France · Russia · General … | Ningún género reconocible: dejar sin género |
| 0112828A | Sam Walton: Made in America | Sam Walton, John Huey | Géneros en inglés o crudos de internet: Biography & Autobiography · Business · Business & Economics · Industries · Retailing … | «Negocios y economía · Biografía y memorias» |
| E65C9B40 | Santa Anna of Mexico | Will Fowler | Géneros en inglés o crudos de internet: Biography & Autobiography · Military · Historical · Presidents & Heads of State · History … | «Biografía y memorias» |
| D63CF393 | Sapiens | Yuval Noah Harari | Géneros en inglés o crudos de internet: Ensayo · Ciencias naturales · Historia | «Ensayo · Ciencia» |
| 80E385D1 | Scaling for Success: People Priorities for High-Growth Organizations | T. Brad Harris | Géneros en inglés o crudos de internet: BUS030000 · Business & Economics/Human Resources & Personnel Management · BUS063000 · Business & Economics/Strategic Planning | «Negocios y economía» |
| 36F0CED1 | Schopenhauer: On the Fourfold Root of the Principle of Sufficient Reason and Other Writings: Volume 4 | Arthur Schopenhauer, David E. Cartwright, Edward E. Erdmann, Christopher Janaway | Géneros en inglés o crudos de internet: Humanities · History · Philosophy · Aesthetics · Epistemology … | «Historia · Filosofía» |
| EDEBADE0 | Schopenhauer: Parerga and Paralipomena: Volume 1: Short Philosophical Essays | Arthur Schopenhauer | Géneros en inglés o crudos de internet: Philosophy · History & Surveys · Modern · General · Literary Criticism … | «Filosofía · Ensayo» |
| 1A056AB5 | Scoring Points | Clive Humby | Géneros en inglés o crudos de internet: Business & Economics · Marketing · General | «Negocios y economía» |
| A1DE3551 | Segundo gran libro del terror | AA. VV. | Géneros en inglés o crudos de internet: Relato · Terror | «Cuento» |
| 40F27170 | Seventy-Two Letters | Ted Chiang | Géneros en inglés o crudos de internet: sf | Ningún género reconocible: dejar sin género |
| 33AEAA53 | Siddhartha | Hermann Hesse | Géneros en inglés o crudos de internet: Filosófico | «Filosofía» |
| C50A5C54 | Siempre hemos vivido en el castillo | Shirley Jackson | Géneros en inglés o crudos de internet: Novela · Drama | «Ficción» |
| 9154E616 | Silencio | Shusaku Endo | Géneros en inglés o crudos de internet: Novela · Aventuras · Histórico | «Ficción · Aventura» |
| F3D2B889 | Six Easy Pieces: Essentials of Physics Explained by Its Most Brilliant Teacher | Richard P. Feynman, Robert B. Leighton, Matthew Sands | Géneros en inglés o crudos de internet: Science · Physics · General · Essays · Mathematics | «Ciencia · Ensayo» |
| 68FE5E8E | Slack: Getting Past Burnout, Busywork, and the Myth of Total Efficiency | Tom DeMarco | Géneros en inglés o crudos de internet: Business & Economics · Development · Business Development · Decision-Making & Problem Solving · Operations Research | «Negocios y economía» |
| 5E840DA3 | Slide:ology: The Art and Science of Creating Great Presentations | Nancy Duarte | Géneros en inglés o crudos de internet: Business & Economics · General · Business Communication · Decision-Making & Problem Solving · Education … | «Negocios y economía» |
| B07C85E4 | Slim | Diego Enrique Osorno | Géneros en inglés o crudos de internet: Crónica · Memorias | «Biografía y memorias» |
| 9332D100 | Smart and Gets Things Done: Joel Spolsky's Concise Guide to Finding the Best Technical Talent | Avram Joel Spolsky | Géneros en inglés o crudos de internet: Computers · Software Development & Engineering · General · Information Technology | «Tecnología» |
| 518BA692 | Smart Retail: Winning Ideas and Strategies From the Most Successful Retailers in the World | Richard Hammond | Géneros en inglés o crudos de internet: Business & Economics · Entrepreneurship · Strategic Planning · Industries · Retailing … | «Negocios y economía» |
| AE70352C | So Good They Can't Ignore You: Why Skills Trump Passion in the Quest for Work You Love | Cal Newport | Géneros en inglés o crudos de internet: Success · Business & Economics · Self-Help · Personal Growth · Job Hunting … | «Desarrollo personal · Negocios y economía» |
| 36F006FB | Society of Mind | Marvin Minsky | Géneros en inglés o crudos de internet: Consiousness | Ningún género reconocible: dejar sin género |
| ADA0F1BC | Soldados del Rey. El ejercito borbónico en América colonial en vísperas de la Independencia | Marchena Fernández\| Juan | Géneros en inglés o crudos de internet: Soldados del Rey. El ejercito borbónico en América colonial en vísperas de la Independencia. Allan J. Kuethe · Juan Marchena F. (eds.). Universitat Jaume I. Col·lecció Amèrica · 4. ISBN: | Ningún género reconocible: dejar sin género |
| 3997CE1F | Soy leyenda | Richard Matheson | Géneros en inglés o crudos de internet: Novela · Terror | «Ficción» |
| 8A8E59FC | Spinoza en 90 minutos | Paul Strathern | Géneros en inglés o crudos de internet: Divulgación · Filosofía | «Filosofía · Ciencia» |
| 237A2EB9 | Startup CXO: A Field Guide to Scaling Up Your Company's Critical Functions and Teams | Matt Blumberg | Géneros en inglés o crudos de internet: Business & Economics · General · Personal Finance | «Negocios y economía» |
| 9010A58F | Statistics in a Nutshell | Sarah Boslaugh | Géneros en inglés o crudos de internet: Mathematics · Probability & Statistics · General | Ningún género reconocible: dejar sin género |
| 5BC24CB2 | Stealing the Corner Office: The Winning Career Strategies They'll Never Teach You in Business School | Brendan Reid | Géneros en inglés o crudos de internet: Business & Economics · Careers · General | «Negocios y economía» |
| 4A53BD5C | Storytelling With Data: A Data Visualization Guide for Business Professionals | cole nussbaumer knaflic | Géneros en inglés o crudos de internet: Mathematics · Applied · General | Ningún género reconocible: dejar sin género |
| 25A62AB8 | Strategic Human Resources: Frameworks for General Managers | James N. Baron, David M. Kreps | Géneros en inglés o crudos de internet: Business & Economics · Human Resources & Personnel Management · Management | «Negocios y economía» |
| B39452BD | Strategy Beyond the Hockey Stick: People, Probabilities, and Big Moves to Beat the Odds | Chris Bradley, Martin Hirt, Sven Smit | Géneros en inglés o crudos de internet: Business & Economics · General | «Negocios y economía» |
| A5E9730E | Strategy Safari: The Complete Guide Through the Wilds of Strategic Management | Henry Mintzberg, Bruce Ahlstrand, Joseph B. Lampel | Géneros en inglés o crudos de internet: Business & Economics · General · Strategic Planning | «Negocios y economía» |
| 375340BA | Structures: Or Why Things Don't Fall Down | J. E. Gordon | Géneros en inglés o crudos de internet: Technology & Engineering · Structural · Architecture · Reference · Science … | «Ciencia · Tecnología» |
| F1025882 | Suddenly in Charge: Managing Up, Managing Down, Succeeding All Around | Roberta Chinsky Matuson | Géneros en inglés o crudos de internet: Business & Economics · Human Resources & Personnel Management · NB Publishing · Inc. | «Negocios y economía» |
| 168EED4A | Sueños de trenes | Denis Johnson | Géneros en inglés o crudos de internet: Novela · Otros · Realista | «Ficción» |
| 89019B75 | Suma de teología | Santo Tomás de Aquino | Géneros en inglés o crudos de internet: Religion · Christian Theology · General | «Religión y espiritualidad» |
| C7E79564 | SUMMARY - Factfulness: Ten Reasons We’re Wrong About The World And Why Things Are Better Than You Think By Ha… | Shortcut Edition | Géneros en inglés o crudos de internet: Business & Economics · Personal Success · Entrepreneurship · Body; Mind & Spirit · Inspiration & Personal Growth … | «Negocios y economía» |
| 61D84356 | Super Pumped: The Battle for Uber | Mike Isaac | Géneros en inglés o crudos de internet: Business & Economics · Corporate & Business History · Industries · Transportation · Workplace Culture … | «Negocios y economía · Tecnología» |
| D4A3332D | Super Thinking | Gabriel Weinberg, Lauren McCann | Géneros en inglés o crudos de internet: Self-Development · Mental Models | Ningún género reconocible: dejar sin género |
| 55B6EFB0 | Superconsumers: A Simple, Speedy, and Sustainable Path to Superior Growth | Eddie Yoon | Géneros en inglés o crudos de internet: Business & Economics · Consumer Behavior · Strategic Planning · Customer Relations · Marketing … | «Negocios y economía» |
| 5D100F77 | Superintelligence: Paths, Dangers, Strategies | Nick Bostrom | Géneros en inglés o crudos de internet: Science · Philosophy · Non-fiction | «Filosofía» |
| CB51876A | Systems Thinking: Managing Chaos and Complexity: A Platform for Designing Business Architecture | Jamshid Gharajedaghi | Géneros en inglés o crudos de internet: Computers · Management Information Systems · Business & Productivity Software · Business Intelligence · Desktop Applications … | «Negocios y economía · Tecnología» |
| 4D84164A | Sí… ¡de acuerdo! | Roger Fisher, William Ury | Géneros en inglés o crudos de internet: Autoayuda · Ciencias sociales · Psicología | «Psicología · Desarrollo personal · Política y sociedad» |
| 6547244C | Tableau 2019.x Cookbook | Dmitry Anoshin | Géneros en inglés o crudos de internet: COM005030 - COMPUTERS / Enterprise Applications / Business Intelligence Tools · COM018000 - COMPUTERS / Data Processing · COM089000 - COMPUTERS / Data Visualization | «Tecnología» |
| 942448F1 | Tao of Charlie Munger: A Compilation of Quotes From Berkshire Hathaway's Vice Chairman on Life, Business, and… | David Clark | Géneros en inglés o crudos de internet: Business · Economics · Entrepreneurship · Finance · Investments & Securities … | «Negocios y economía» |
| 69B2CCBE | Team of Teams: New Rules of Engagement for a Complex World | Gen. Stanley McChrystal, Tantum Collins, David Silverman, Chris Fussell | Géneros en inglés o crudos de internet: Business & Economics · Leadership · Organizational Behavior · Workplace Culture | «Negocios y economía» |
| 0D3CBFD6 | Team Topologies: Organizing Business and Technology Teams for Fast Flow | Matthew Skelton, Manuel Pais | Géneros en inglés o crudos de internet: Business & Economics · Leadership · Management · Workplace Culture | «Negocios y economía» |
| 39F6FE91 | Techniques of Harassment | Victor Santoro | Géneros en inglés o crudos de internet: Entertainment · Humor · Health; Mind & Body · Self-Help · Personal Transformation … | «Desarrollo personal» |
| 3E4E03EA | Ten Lessons for a Post-Pandemic World | Fareed Zakaria | Géneros en inglés o crudos de internet: Epub3 | Ningún género reconocible: dejar sin género |
| ADD3CB36 | The 21 Irrefutable Laws of Leadership Workbook: Revised and Updated | John C. Maxwell | Géneros en inglés o crudos de internet: Religion · Leadership · Business & Economics · Christian Church · Christian Living … | «Negocios y economía · Religión y espiritualidad» |
| 04F1D577 | The 5 Levels of Leadership: Proven Steps to Maximize Your Potential | John C. Maxwell | Géneros en inglés o crudos de internet: Religion · Prayer · Self-Help · Christian Living · inspirational … | «Desarrollo personal · Religión y espiritualidad» |
| 8C682A9B | The Alliance: Managing Talent in the Networked Age | Reid Hoffman, Ben Casnocha, Chris Yeh | Géneros en inglés o crudos de internet: Business & Economics · Human Resources & Personnel Management · Management · Leadership · Organizational Development | «Negocios y economía» |
| 64F8CBA5 | The Antisocial Personalities | David T. Lykken | Géneros en inglés o crudos de internet: Psychology · General · Personality | «Psicología» |
| 169C1D29 | The Art Of Business Value - PDFDrive.com | Mark Schwartz | Géneros en inglés o crudos de internet: BUS041000 · BUS083000 | Ningún género reconocible: dejar sin género |
| 3AD5A4C8 | The Art of Doing Science and Engineering: Learning to Learn | Richard Hamming | Géneros en inglés o crudos de internet: Computers · General · Computer Science · Information Technology · Science … | «Tecnología» |
| 68A0C9EF | The Art of Money Getting: Or, Golden Rules for Making Money | P. T. Barnum | Géneros en inglés o crudos de internet: Success · Success in business | Ningún género reconocible: dejar sin género |
| 26737454 | The Art of Money Getting; Or, Golden Rules for Making Money | P. T. Barnum | Géneros en inglés o crudos de internet: Success · Success in business | Ningún género reconocible: dejar sin género |
| CA8F7B3E | The Art of Spirited Away | Hayao Miyazaki | Géneros en inglés o crudos de internet: Animation · New Subject · History & Criticism · Performing Arts · Media Tie-In … | «Cómic» |
| 8CF30809 | The Art of Worldly Wisdom | Baltasar Gracián | Géneros en inglés o crudos de internet: Philosophy · Classics · Self Help · Psychology · Politics | «Clásicos · Filosofía · Psicología» |
| 0B4AED13 | The Balanced Scorecard: Translating Strategy Into Action | Robert S. Kaplan, David P. Norton | Géneros en inglés o crudos de internet: Business & Economics · Strategic Planning · Industrial Management | «Negocios y economía» |
| 9A707BDA | The Beginning of Infinity: Explanations That Transform the World | David Deutsch | Géneros en inglés o crudos de internet: Science · Philosophy & Social Aspects · History · World · Philosophy … | «Filosofía · Ensayo» |
| 87BB2284 | The Big Score: The Billion Dollar Story of Silicon Valley | Michael S. Malone | Géneros en inglés o crudos de internet: Computers · History · Hardware · Chips & Processors · Personal Computers … | «Tecnología» |
| 30E6DEAF | The Black Swan: Second Edition: The Impact of the Highly Improbable Fragility" | Nassim Nicholas Taleb | Géneros en inglés o crudos de internet: Business & Economics · Corporate Finance · General · Decision-Making & Problem Solving · Social Science … | «Negocios y economía · Política y sociedad» |
| E6825C54 | The Book of Lists: Horror: An All-New Collection Featuring Stephen King, Eli Roth, Ray Bradbury, and More, Wi… | Amy Wallace, Del Howison, Scott Bradley | Géneros en inglés o crudos de internet: Reference · Trivia · Curiosities & Wonders · Research | Ningún género reconocible: dejar sin género |
| E4BD60F2 | The Boy Kings: A Journey Into the Heart of the Social Network | Katherine Losse | Géneros en inglés o crudos de internet: Business & Economics · General · Biography & Autobiography · Personal Memoirs · Social Science … | «Biografía y memorias · Negocios y economía · Política y sociedad» |
| E0D2A39F | The Business Book: Big Ideas Simply Explained | Dk | Géneros en inglés o crudos de internet: Business & Economics · Corporate & Business History · Workplace Culture · Organizational Behavior | «Negocios y economía» |
| 76042262 | The Business of Venture Capital: The Art of Raising a Fund, Structuring Investments, Portfolio Management, an… | Mahendra Ramsinghani | Géneros en inglés o crudos de internet: Business & Economics · Corporate Finance · Venture Capital · Investments & Securities · General … | «Negocios y economía» |
| 8FDA0DE0 | The Cathedral & the Bazaar: Musings on Linux and Open Source by an Accidental Revolutionary | Eric S. Raymond | Géneros en inglés o crudos de internet: Computers · General · Information Theory · Information Technology · Operating Systems … | «Tecnología» |
| 3A8B65D9 | The Charisma Myth: How Anyone Can Master the Art and Science of Personal Magnetism | Olivia Fox Cabane | Géneros en inglés o crudos de internet: Business & Economics · Motivational · Self-Help · Personal Growth · Success … | «Desarrollo personal · Negocios y economía» |
| 6799D12C | The Circle | Dave Eggers | Géneros en inglés o crudos de internet: Science fiction · Contemporary | «Ciencia ficción» |
| AB5FAF9B | The Complacent Class: The Self-Defeating Quest for the American Dream | Tyler Cowen | Géneros en inglés o crudos de internet: Business & Economics · Economic Conditions · Social Science · Sociology · General … | «Política y sociedad · Negocios y economía» |
| 4D71C016 | The Compound Effect | Darren Hardy | Géneros en inglés o crudos de internet: Business & Economics · Personal Success · Mentoring & Coaching · Motivational · Self-Help … | «Desarrollo personal · Negocios y economía» |
| 20060357 | The Defining Decade: Why Your Twenties Matter--And How to Make the Most of Them Now | Meg Jay | Géneros en inglés o crudos de internet: Developmental · Sociology · Social Theory · Success · Self-Help … | «Desarrollo personal · Política y sociedad · Psicología» |
| 90D6CF31 | The Design of Everyday Things: Revised and Expanded Edition | Don Norman | Géneros en inglés o crudos de internet: Design · Product · Psychology · Applied Psychology · Business & Economics … | «Psicología · Negocios y economía» |
| 0C02A379 | The Devil Within: Possession & Exorcism in the Christian West | Brian Levack | Géneros en inglés o crudos de internet: Religion · Christianity · History · Christian Theology · Angelology & Demonology … | «Religión y espiritualidad» |
| 09AE9F7F | The Dictator's Handbook: Why Bad Behavior Is Almost Always Good Politics | Bruce Bueno de Mesquita, Alastair Smith | Géneros en inglés o crudos de internet: Political Science · Political Ideologies · Fascism & Totalitarianism · Comparative Politics · Commentary & Opinion | «Política y sociedad» |
| FE34EDF3 | The Digital Transformation Playbook: Rethink Your Business for the Digital Age | David Rogers | Géneros en inglés o crudos de internet: BUS103000 · Business & Economics/Organizational Development · BUS048000 · Business & Economics/New Business Enterprises | «Negocios y economía» |
| B6C22CB6 | The Economics Book: Big Ideas Simply Explained | Dk | Géneros en inglés o crudos de internet: Business & Economics · Economic History · Reference · Economics · General … | «Negocios y economía» |
| 4C4A4FBF | The Essential Drucker | Peter F. Drucker | Géneros en inglés o crudos de internet: Business & Economics · General · Marketing · Economics | «Negocios y economía» |
| 0ACF67CB | The Everything Store: Jeff Bezos and the Age of Amazon | Brad Stone | Géneros en inglés o crudos de internet: Business & Economics · Corporate & Business History · E-Commerce · General · Entrepreneurship | «Negocios y economía» |
| A8BF8856 | The Execution Premium: Linking Strategy to Operations for Competitive Advantage | Robert S. Kaplan, David P. Norton | Géneros en inglés o crudos de internet: Business & Economics · Management | «Negocios y economía» |
| 3DE37F72 | The Expanded and Annotated My Life and Work: Henry Ford's Universal Code for World-Class Success | William A. Levinson, Henry Ford, Samuel Crowther | Géneros en inglés o crudos de internet: Business & Economics · Quality Control · Industries · Manufacturing | «Negocios y economía» |
| 12598710 | The Fast Forward MBA in Project Management | Eric Verzuh | Géneros en inglés o crudos de internet: Business & Economics · Project Management · General · Management | «Negocios y economía» |
| BF79B420 | The First 90 Days, Updated and Expanded: Proven Strategies for Getting Up to Speed Faster and Smarter | Michael Watkins | Géneros en inglés o crudos de internet: Business & Economics · Careers · General · Leadership · Management | «Negocios y economía» |
| 5E564F6E | The Future of Management | Gary Hamel, Bill Breen | Géneros en inglés o crudos de internet: Business & Economics · Management | «Negocios y economía» |
| 2B99A363 | The Great Conversation: The Substance of a Liberal Education | Robert Maynard 1899- Hutchins | Géneros en inglés o crudos de internet: Education · Philosophy; Theory & Social Aspects · Literary Collections · Essays · http://archive.org/details/greatconversatio00hutc | «Filosofía · Ensayo» |
| CD1590C8 | The Great Mental Models: General Thinking Concepts | Rhiannon Beaubien, Shane Parrish | Géneros en inglés o crudos de internet: Business & Economics · Decision-Making & Problem Solving · Skills · Reference · Personal & Practical Guides | «Negocios y economía» |
| 230D0747 | The Greatest Salesman in the World | Og Mandino | Géneros en inglés o crudos de internet: Business & Economics · Motivational · Self-Help · Personal Growth · General … | «Desarrollo personal · Negocios y economía · Religión y espiritualidad» |
| 5AAC6ABC | The Handbook of Conflict Resolution: Theory and Practice | Peter T. Coleman, Morton Deutsch, Eric C. Marcus | Géneros en inglés o crudos de internet: Business & Economics · Management · General | «Negocios y economía» |
| 1717BC77 | The Hard Thing About Hard Things: Building a Business When There Are No Easy Answers | Ben Horowitz | Géneros en inglés o crudos de internet: Business & Economics · Management · Leadership · Decision-Making & Problem Solving · Motivational … | «Desarrollo personal · Negocios y economía» |
| 8AB7FF7E | The Haunting (La guarida) | Shirley Jackson | Géneros en inglés o crudos de internet: Novela · Terror | «Ficción» |
| 1287FE96 | The History of Witchcraft and Demonology | Montague Summers | Géneros en inglés o crudos de internet: History · General | Ningún género reconocible: dejar sin género |
| 25DD7C80 | The Inclusion of the Other: Studies in Political Theory | Jürgen Habermas, Ciaran P. Cronin, Pablo de de Greiff | Géneros en inglés o crudos de internet: New & Used Textbooks · Humanities · Philosophy · Social Sciences · Political Science … | «Política y sociedad · Filosofía» |
| 53A1D13C | The Invincible Company: How to Constantly Reinvent Your Organization With Inspiration From the World's Best B… | Alexander Osterwalder, Yves Pigneur, Alan Smith, Frederic Etiemble | Géneros en inglés o crudos de internet: Business & Economics · Management · Entrepreneurship · Leadership · General | «Negocios y economía» |
| 4BE8986B | The Jesuit Guide to (Almost) Everything: A Spirituality for Real Life | James Martin | Géneros en inglés o crudos de internet: Religion · Christian Living · Spiritual Growth · Spirituality · Christianity … | «Religión y espiritualidad» |
| 084ADA8B | The Journey to Enterprise Agility: Systems Thinking and Organizational Legacy | Daryl Kulak, Hong Li | Géneros en inglés o crudos de internet: Business & Economics · Information Management · Computers · Business & Productivity Software · General … | «Negocios y economía · Tecnología» |
| 139DFF0E | The Language of Creation: Cosmic Symbolism in Genesis: A Commentary | Matthieu Pageau | Géneros en inglés o crudos de internet: iPad Books | Ningún género reconocible: dejar sin género |
| CFC1B4D7 | The Leadership Challenge: How to Make Extraordinary Things Happen in Organizations | James M. Kouzes, Barry Z. Posner | Géneros en inglés o crudos de internet: Business & Economics · Leadership · Management · Personal Success · General | «Negocios y economía» |
| 998806D2 | The League of Extraordinary Gentlemen volume 2 | Alan Moore | Géneros en inglés o crudos de internet: https: · archive.org · details · leagueofextraord0000moor_j9s2 | Ningún género reconocible: dejar sin género |
| 19E75F53 | The Lean Startup: How Today's Entrepreneurs Use Continuous Innovation to Create Radically Successful Business… | Eric Ries | Géneros en inglés o crudos de internet: Business & Economics · Entrepreneurship · New Business Enterprises · Management | «Negocios y economía» |
| E92C7DD3 | The Listening Society: A Metamodern Guide to Politics, Book One | Hanzi Freinacht | Géneros en inglés o crudos de internet: Politics · Philosophy · Self-Help · Non-fiction · Metamodernism | «Filosofía · Desarrollo personal» |
| 014916A1 | The Medici | Paul Strathern | Géneros en inglés o crudos de internet: History · Europe · Italy · General | Ningún género reconocible: dejar sin género |
| ACFD46AC | The Millionaire Fastlane: Crack the Code to Wealth and Live Rich for a Lifetime | MJ DeMarco | Géneros en inglés o crudos de internet: Business & Economics · Entrepreneurship · Motivational · New Business Enterprises · Personal Finance … | «Negocios y economía · Desarrollo personal» |
| C458EDCE | The Mind of the Strategist | Kenichi Ohmae | Géneros en inglés o crudos de internet: Business & Investing · Management & Leadership · Systems & Planning | «Negocios y economía» |
| DA18BF60 | The Mom Test: How to Talk to Customers & Learn if Your Business Is a Good Idea When Everyone Is Lying to You | Rob Fitzpatrick | Géneros en inglés o crudos de internet: Business & Economics · Entrepreneurship · Sales & Selling · General | «Negocios y economía» |
| EAA45D4B | The Mountain Is You: Transforming Self-Sabotage Into Self-Mastery | Brianna Wiest | Géneros en inglés o crudos de internet: General · Self-Help · Self Help | «Desarrollo personal» |
| 2FDE4D85 | The New Annotated H. P. Lovecraft | H. P. Lovecraft | Géneros en inglés o crudos de internet: Novela · Terror | «Ficción» |
| B336ED99 | The New Dictionary of Cultural Literacy | Eric Donald Hirsch, Joseph F. Kett, James S. Trefil | Géneros en inglés o crudos de internet: History · United States · 21st Century · Reference · Dictionaries … | Ningún género reconocible: dejar sin género |
| 1C9ADEBD | The New Gold Standard: 5 Leadership Principles for Creating a Legendary Customer Experience Courtesy of the R… | Joseph Michelli | Géneros en inglés o crudos de internet: Business & Money · Biography & History · Company Profiles · Business Culture · Motivation & Self-Improvement … | «Negocios y economía» |
| 75BDF57E | The new toughness training for sports : mental, emotional, and physical conditioning from one of the world's … | Loehr\| James E | Géneros en inglés o crudos de internet: Physical education and training -- Psychological aspects; Physical fitness -- Psychological aspects; Stress management; Mental discipline · https://archive.org/details/newtoughnesstrai0000loeh | «Negocios y economía» |
| 4A1D2F31 | The Origins of Political Order: From Prehuman Times to the French Revolution | Francis Fukuyama | Géneros en inglés o crudos de internet: Political Science · History & Theory · History · World | «Historia · Política y sociedad» |
| C039E1CA | The Oxford Handbook of Witchcraft in Early Modern Europe and Colonial America | Brian P. Levack | Géneros en inglés o crudos de internet: 978–0–19–957816–0 - The Oxford Handbook of Witchcraft in Early Modern Europe and Colonial America | Ningún género reconocible: dejar sin género |
| FC65EE3E | The Parasitic Mind: How Infectious Ideas Are Killing Common Sense | Gad Saad | Géneros en inglés o crudos de internet: Political Science · Political Ideologies · Conservatism & Liberalism · Psychology · Psychopathology … | «Psicología · Política y sociedad» |
| E7941F0C | The Philosophy Book: Big Ideas Simply Explained | Dk | Géneros en inglés o crudos de internet: Philosophy · General · History & Surveys · Individual Philosophers · Movements … | «Filosofía» |
| BBDF74D9 | The Phoenix Project: A Novel About IT, DevOps, and Helping Your Business Win | Gene Kim, Kevin Behr, George Spafford | Géneros en inglés o crudos de internet: Fiction · Business | «Ficción» |
| 4F893707 | The Power of Now: A Guide to Spiritual Enlightenment | Eckhart Tolle | Géneros en inglés o crudos de internet: Body; Mind & Spirit · Inspiration & Personal Growth · Spirituality · General | «Desarrollo personal · Religión y espiritualidad» |
| F76314C6 | The Product Manager's Handbook 4/E | Linda Gorchels | Géneros en inglés o crudos de internet: Business & Economics · Marketing · General | «Negocios y economía» |
| AAF6DC9D | The Psychology Book: Big Ideas Simply Explained | Dk | Géneros en inglés o crudos de internet: Psychology · History · Reference · Social Psychology | «Psicología» |
| 9D71DC95 | The Psychology of Money: Timeless Lessons on Wealth, Greed, and Happiness | Morgan Housel | Géneros en inglés o crudos de internet: Business & Economics · Personal Finance · General · Investing | «Negocios y economía» |
| 79B98C7B | The Pyramid Principle Barbara Minto Z-Library | Unknown | Géneros en inglés o crudos de internet: Image | Ningún género reconocible: dejar sin género |
| 6BCCC1BA | The Rational Optimist: How Prosperity Evolves | Matt Ridley | Géneros en inglés o crudos de internet: Business & Economics · Entrepreneurship · Science · Research & Methodology · Technology & Engineering … | «Negocios y economía · Tecnología» |
| 91770896 | The Red Book: Liber Novus | Carl G. Jung | Géneros en inglés o crudos de internet: Psychology · Movements · Jungian | «Psicología» |
| 7A252ED4 | The Red Queen: Sex and the Evolution of Human Nature | Matt Ridley | Géneros en inglés o crudos de internet: Science · Sociology · History · Psychology | «Psicología · Política y sociedad» |
| 04257B09 | The Reflective Practitioner: How Professionals Think in Action | Schon\| Donald A. | Géneros en inglés o crudos de internet: Psychology · General | «Psicología» |
| 3CE58E0E | The Rise and Fall of American Growth: The U.S. Standard of Living since the Civil War (The Princeton Economic… | Robert J. Gordon | Géneros en inglés o crudos de internet: Business & Money · Economics · Development & Growth · Economic Conditions · Economic History … | «Historia · Negocios y economía · Biografía y memorias» |
| 64751B74 | The Rise and Fall of the Third Chimpanzee | Jared M. Diamond | Géneros en inglés o crudos de internet: sci_biology | «Ciencia» |
| DB887A05 | The Rise of the Meritocracy | Michael Young | Géneros en inglés o crudos de internet: Social Science · Sociology · General · Education · Health & Fitness … | «Política y sociedad» |
| B22CCA46 | The Science Book: Big Ideas Simply Explained | Dk | Géneros en inglés o crudos de internet: Science · History · Research & Methodology · Reference · General | Ningún género reconocible: dejar sin género |
| B772BE60 | The Score Takes Care of Itself: My Philosophy of Leadership | Bill Walsh, Steve Jamison, Craig Walsh | Géneros en inglés o crudos de internet: Business & Economics · Leadership · Biography & Autobiography · Sports | «Biografía y memorias · Negocios y economía» |
| 081BAC90 | The Seasons of a man's life | Levinson\| Daniel J | Géneros en inglés o crudos de internet: http://www.archive.org/details/seasonsofmanslif00levirich | Ningún género reconocible: dejar sin género |
| 1D3EF9D1 | The Seasons of a Man's Life: The Groundbreaking 10-Year Study That Was the Basis for Passages! | Daniel J. Levinson | Géneros en inglés o crudos de internet: Reference · Healthy Living & Personal Hygiene · http://www.archive.org/details/seasonsofmanslif00levirich · Men's Health · Health & Fitness | Ningún género reconocible: dejar sin género |
| ACAD4855 | The Self-Made Billionaire Effect: How Extreme Producers Create Massive Value | John Sviokla, Mitch Cohen | Géneros en inglés o crudos de internet: Business & Economics · Personal Success · Organizational Behavior · Management | «Negocios y economía» |
| E01839F5 | The Self-Taught Programmer: The Definitive Guide to Programming Professionally | Cory Althoff | Géneros en inglés o crudos de internet: Computers · Languages · General · Programming · Reference … | «Tecnología» |
| DF4A5CCD | The Social Leap: The New Evolutionary Science of Who We Are, Where We Come From, and What Makes Us Happy | William von Hippel | Géneros en inglés o crudos de internet: Psychology · Social Psychology · Science · Life Sciences · Evolution … | «Ciencia · Psicología» |
| 82480E7A | The Square and the Tower: Networks, Hierarchies and the Struggle for Global Power | Niall Ferguson | Géneros en inglés o crudos de internet: Business & Economics · Money & Monetary Policy · History · Social History · World … | «Historia · Negocios y economía» |
| FF478AE0 | The Startup of You (Revised and Updated): Adapt, Take Risks, Grow Your Network, and Transform Your Career | Reid Hoffman, Ben Casnocha | Géneros en inglés o crudos de internet: Business & Economics · Personal Success · Careers · General · Entrepreneurship | «Negocios y economía» |
| 1739CA03 | The Startup Owner's Manual: The Step-By-Step Guide for Building a Great Company | Steve Blank, Bob Dorf | Géneros en inglés o crudos de internet: Business & Economics · Entrepreneurship · General · Leadership · Personal Finance | «Negocios y economía» |
| AF0C457F | The Status Game: On Social Position and How We Use It | Will Storr | Géneros en inglés o crudos de internet: Psychology · Social Psychology · Emotions · Social Science · Anthropology … | «Psicología · Política y sociedad · Filosofía» |
| 63AADB28 | The Strategy-Focused Organization: How Balanced Scorecard Companies Thrive in the New Business Environment | Robert S. Kaplan, Norton P. David Kaplan S. Robert, Robert Steven Kaplan, David P. Norton | Géneros en inglés o crudos de internet: Business & Economics · Entrepreneurship · Strategic Planning · Leadership | «Negocios y economía» |
| C3700963 | The Supernatural Omnibus | Montague Summers | Géneros en inglés o crudos de internet: Fiction · Ghost · Horror · Literary Criticism · Horror & Supernatural | «Terror» |
| C238D911 | The Superorganism: The Beauty Elegance and Strangeness of Insect Societies | Bert Holldobler, Edward O Wilson | Géneros en inglés o crudos de internet: Science · Life Sciences · Developmental Biology | «Ciencia» |
| D952BD25 | The Theory of the Business (Harvard Business Review Classics) | Peter F. Drucker | Géneros en inglés o crudos de internet: Business & Economics · Organizational Behavior · Management · Strategic Planning | «Negocios y economía» |
| F1E31B7E | The Toyota Way: 14 Management Principles From the World's Greatest Manufacturer | Jeffrey K. Liker | Géneros en inglés o crudos de internet: Business & Economics · Decision-Making & Problem Solving | «Negocios y economía» |
| 696D1F27 | The True Believer: Thoughts on the Nature of Mass Movements | Eric Hoffer | Géneros en inglés o crudos de internet: Social Science · Sociology · Social Theory · Violence in Society · Philosophy … | «Política y sociedad · Filosofía» |
| 2BF45BF7 | The Ultimate Resource 2 | Julian Lincoln Simon | Géneros en inglés o crudos de internet: Business & Economics · Economics · General | «Negocios y economía» |
| E0A10828 | The Vampire, His Kith and Kin: A Critical Edition | Montague Summers | Géneros en inglés o crudos de internet: History · General | Ningún género reconocible: dejar sin género |
| 0315EAEE | The Witch-Hunt in Early Modern Europe | Brian P. Levack | Géneros en inglés o crudos de internet: History · General · Europe · Modern · 17th Century … | Ningún género reconocible: dejar sin género |
| FE620269 | The Witchcraft Sourcebook | Brian P. Levack | Géneros en inglés o crudos de internet: Americas · Europe · Occult · Magic · Religion & Spirituality … | «Religión y espiritualidad» |
| E25ADE17 | The Zombie Survival Guide: Complete Protection From the Living Dead | Max Brooks | Géneros en inglés o crudos de internet: Parodies · Humor · Zombies · Form · General | Ningún género reconocible: dejar sin género |
| 7633BBDD | The Zombie Survival Guide: Recorded Attacks | Max Brooks, Ibraim Roberson | Géneros en inglés o crudos de internet: Comics & Graphic Novels · Dystopian · Horror · Humor · Form … | «Distopía · Cómic» |
| 80EFAA3F | There Is No Antimemetics Division | qntm | Géneros en inglés o crudos de internet: Fiction · Science fiction · General | «Ciencia ficción» |
| 74B92895 | Thinking, Fast and Slow | Daniel Kahneman | Géneros en inglés o crudos de internet: Psychology · Cognitive Psychology & Cognition · Business & Economics · Decision-Making & Problem Solving | «Psicología · Negocios y economía» |
| B510FA77 | This Is Service Design Thinking: Basics - Tools - Cases | Marc Stickdorn, Jakob Schneider | Géneros en inglés o crudos de internet: EBC Converted | Ningún género reconocible: dejar sin género |
| 0F13539A | Thomas Becket: Warrior, Priest, Rebel | John Guy | Géneros en inglés o crudos de internet: Biography & Autobiography · Historical · History · Europe · Great Britain … | «Biografía y memorias · Religión y espiritualidad» |
| D1EDE390 | Tierra americana | Jeanine Cummins | Géneros en inglés o crudos de internet: Aventuras · Intriga | «Aventura · Suspenso» |
| 5606F930 | Tim Gunn's Fashion Bible: The Fascinating History of Everything in Your Closet | Tim Gunn, Ada Calhoun | Géneros en inglés o crudos de internet: Design · Fashion & Accessories · Crafts & Hobbies · Fashion · Reference … | Ningún género reconocible: dejar sin género |
| E1C057E1 | Todo Sherlock Holmes | Arthur Conan Doyle | Géneros en inglés o crudos de internet: Intriga · Novela · Policial | «Ficción · Suspenso» |
| 53ECD84A | Tolkien: Atlas de la Tierra Media | Karen Wynn Fonstad | Géneros en inglés o crudos de internet: Referencia · Diccionarios y enciclopedias | Ningún género reconocible: dejar sin género |
| 5446E878 | Tomorrow's Lawyers: An Introduction to Your Future | Richard Susskind | Géneros en inglés o crudos de internet: Law · General · Educational Law & Legislation · Computer & Internet · Science … | «Filosofía» |
| B3375B6C | Toyota Production System: Beyond Large-Scale Production | Taiichi Ohno | Géneros en inglés o crudos de internet: Business & Economics · Quality Control · Medical · Health Care Delivery | «Negocios y economía» |
| B5E68E9E | Traction: Get a Grip on Your Business | Gino Wickman | Géneros en inglés o crudos de internet: Business & Economics · Production & Operations Management · Leadership · Entrepreneurship | «Negocios y economía» |
| F066C49E | Trainspotting | Irvine Welsh | Géneros en inglés o crudos de internet: Relato | «Cuento» |
| 99554446 | Tratado de historia de las religiones: morfología y dialéctica de lo sagrado | Mircea Eliade | Géneros en inglés o crudos de internet: ocr: ABBYY FineReader 8.0 Professional Edition | Ningún género reconocible: dejar sin género |
| BC2CBA04 | Tratado sobre los vampiros | Augustin Calmet | Géneros en inglés o crudos de internet: Ensayo · Espiritualidad | «Religión y espiritualidad · Ensayo» |
| 4FEF952B | Trilogía Fundación (Ed. ilustrada) | Isaac Asimov | Géneros en inglés o crudos de internet: Novela · Ciencia ficción | «Ciencia ficción» |
| B2851BE4 | Tristes trópicos | Claude Lévi-Strauss | Géneros en inglés o crudos de internet: Ensayo · Ciencias sociales | «Política y sociedad · Ensayo» |
| 6BD665EA | Triumphs of Experience: The Men of the Harvard Grant Study | George E. Vaillant | Géneros en inglés o crudos de internet: Psychology · Developmental · General · Research & Methodology · Science … | «Psicología» |
| E4430B78 | Un antropólogo en Marte | Oliver Sacks | Géneros en inglés o crudos de internet: Psicología · Salud y bienestar | «Psicología» |
| AED0ED2A | Un fuego sobre el abismo | Vernor Vinge | Géneros en inglés o crudos de internet: spanish · Ciencia ficción · hugo | «Ciencia ficción» |
| E6A47C72 | Un puente sobre el Drina | Ivo Andric | Géneros en inglés o crudos de internet: Novela · Histórico | «Ficción» |
| BE0D3039 | Una arruga en el tiempo | Madeleine L’Engle | Géneros en inglés o crudos de internet: Novela · Ciencia ficción · Juvenil | «Ciencia ficción · Infantil y juvenil» |
| 3627EC84 | Una breve estancia en el infierno | Steven L. Peck | Géneros en inglés o crudos de internet: Speculative | Ningún género reconocible: dejar sin género |
| FC18CA1E | Una tierra prometida | Barack Obama | Géneros en inglés o crudos de internet: Crónica · Memorias | «Biografía y memorias» |
| 74C7CF96 | Under a White Sky: The Nature of the Future | Elizabeth Kolbert | Géneros en inglés o crudos de internet: Science · Environmental Science · Nature · Environmental Conservation & Protection · Global Warming & Climate Change | «Ciencia» |
| CB1B55AA | Understanding Social Media: How to Create a Plan for Your Business That Works | Damian Ryan | Géneros en inglés o crudos de internet: Business & Economics · Marketing · General · E-Commerce · Digital Marketing … | «Negocios y economía» |
| 6C649706 | User Stories Applied: For Agile Software Development | Mike Cohn | Géneros en inglés o crudos de internet: Computers · Software Development & Engineering · General | «Tecnología» |
| E86B47FB | Valis | Philip K. Dick | Géneros en inglés o crudos de internet: spanish · Ciencia ficción | «Ciencia ficción» |
| 293E8CE9 | Value Proposition Design: How to Create Products and Services Customers Want | Alexander Osterwalder, Yves Pigneur, Gregory Bernarda, Alan Smith | Géneros en inglés o crudos de internet: Business & Economics · General · Entrepreneurship · Technology & Engineering · Industrial Design … | «Negocios y economía · Tecnología» |
| FACDA564 | Value Stream Mapping: How to Visualize Work and Align Leadership for Organizational Transformation: How to Vi… | Karen Martin, Mike Osterling | Géneros en inglés o crudos de internet: Business & Economics · General | «Negocios y economía» |
| 679ED08D | Ventaja competitiva: Creación y sostenibilidad de un rendimiento superior | Michael E. Porter | Géneros en inglés o crudos de internet: Business & Economics · General · Project Management | «Negocios y economía» |
| A3043A88 | Vida y destino | Vasili Grossman | Géneros en inglés o crudos de internet: Novela · Drama | «Ficción» |
| 19842527 | Vigilar y castigar | Michel Foucault | Géneros en inglés o crudos de internet: Ciencias sociales | «Política y sociedad» |
| B559A606 | What Got You Here Won't Get You There: How Successful People Become Even More Successful | Marshall Goldsmith, Mark Reiter | Géneros en inglés o crudos de internet: Finance · Business | «Negocios y economía» |
| 8762ED02 | What I Didn't Learn in Business School: How Strategy Works in the Real World | Jay Barney, Trish Gorman Clifford | Géneros en inglés o crudos de internet: Business & Economics · Strategic Planning | «Negocios y economía» |
| 16116018 | What Money Can't Buy: The Moral Limits of Markets | Michael Sandel | Géneros en inglés o crudos de internet: Philosophy · Political | «Filosofía» |
| 3C1A5A3F | What the Dog Saw: And Other Adventures | Malcolm Gladwell | Géneros en inglés o crudos de internet: Journalism · Business & Economics · Literature - Classics · Literary Collections · Literature: Classics … | «Clásicos · Psicología · Política y sociedad» |
| 187A9A4D | When Languages Die : The Extinction of the World's Languages and the Erosion of Human Knowledge: The Extincti… | K. David Harrison Assistant Professor Of Linguistics Swarthmore College | Géneros en inglés o crudos de internet: Language Arts & Disciplines · Linguistics · General | Ningún género reconocible: dejar sin género |
| 4F7A6C97 | Who Says Elephants Can't Dance?: How I Turned Around IBM | Louis V. Gerstner | Géneros en inglés o crudos de internet: Business & Economics · General · Collins Business · ISBN-13: 9780060523800 | «Negocios y economía» |
| CC2EE9F3 | Who: The a Method for Hiring | Geoff Smart, Randy Street | Géneros en inglés o crudos de internet: Management · Fiction · Human Resources & Personnel Management · General · Business & Economics … | «Ficción» |
| 0376B0E8 | Why Greatness Cannot Be Planned_The Myth of the Objective | Kenneth O. O. Stanley, Joel Lehman | Géneros en inglés o crudos de internet: Computers · Intelligence (AI) & Semantics · Non-fiction · Information Technology | «Tecnología» |
| A41FB894 | Why Nations Fail: The Origins of Power, Prosperity, and Poverty | Daron Acemoglu, James Robinson | Géneros en inglés o crudos de internet: Non-fiction · Social Science · General · Poverty · Political Science … | «Política y sociedad · Negocios y economía · Ciencia» |
| 445CD50F | Wicked. Memorias de una bruja mala | Gregory Maguire | Géneros en inglés o crudos de internet: Novela · Fantástico · Humor | «Ficción · Fantasía» |
| CA2DC6E2 | Winning (Enhanced Edition) | Jack Welch, Suzy Welch | Géneros en inglés o crudos de internet: Business & Economics · Management · Leadership · Motivational · Entrepreneurship … | «Negocios y economía» |
| 721CA719 | Wintergirls | Laurie Halse Anderson | Géneros en inglés o crudos de internet: Juvenile Fiction · Action & Adventure · General | «Aventura · Infantil y juvenil» |
| 859DAACD | Work Rules!: Insights From Inside Google That Will Transform How You Live and Lead | Laszlo Bock | Géneros en inglés o crudos de internet: Leadership · Technology & Engineering · Business & Economics · Management · Business & Economics / Management … | «Negocios y economía · Tecnología» |
| D25C16E4 | Working Backwards: Insights, Stories, and Secrets From Inside Amazon | Colin Bryar, Bill Carr | Géneros en inglés o crudos de internet: General · Leadership · 单本图书 · Business & Economics · E-Commerce … | «Negocios y economía» |
| 46774067 | World Order: Reflections on the Character of Nations and the Course of History | Henry Kissinger | Géneros en inglés o crudos de internet: Political Science · Geopolitics · Intergovernmental Organizations · Political Ideologies · Democracy … | «Política y sociedad» |
| BFB84442 | Yo creí en Hitler | Baldur von Schirach | Géneros en inglés o crudos de internet: Divulgación · Historia · Memorias | «Biografía y memorias · Ciencia» |
| 51202642 | Yo que nunca supe de los hombres | Jacqueline Harpman | Géneros en inglés o crudos de internet: Novela · Drama · Ciencia ficción | «Ciencia ficción» |
| 80F595D0 | Yo, robot | Isaac Asimov | Géneros en inglés o crudos de internet: Relato · Ciencia ficción | «Ciencia ficción · Cuento» |
| 127255B1 | You Are the One You've Been Waiting For: Applying Internal Family Systems to Intimate Relationships | Richard Schwartz\| Ph.D. | Géneros en inglés o crudos de internet: FAM000000 FAMILY & RELATIONSHIPS / General · PSY017000 PSYCHOLOGY / Interpersonal Relations | «Psicología» |
| 005F1265 | Zero to One: Notes on Startups, or How to Build the Future | Peter Thiel, Blake Masters | Géneros en inglés o crudos de internet: Business & Economics · Entrepreneurship · Small Business · Political Science · Public Policy … | «Negocios y economía · Política y sociedad» |
| F778B3CA | ¿Cuánta tierra necesita un hombre? | Lev Nikoláievich Tolstói | Géneros en inglés o crudos de internet: Relato · Filosófico · Infantil | «Cuento · Filosofía» |
| A1E22508 | ¿El fin de la Historia? y otros ensayos | Francis Fukuyama | Géneros en inglés o crudos de internet: Ciencias sociales | «Política y sociedad» |
| C68919C1 | ¿Sueñan los androides con ovejas eléctricas? | Philip K. Dick | Géneros en inglés o crudos de internet: Novela · Ciencia ficción | «Ciencia ficción» |
| 1E39CEFB | Árbol de humo | Denis Johnson | Géneros en inglés o crudos de internet: Novela · Bélico | «Ficción» |

### GEN-3. Basura en géneros (URL, códigos, metadatos) (66)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| 6C936073 | A Dark Muse: A History of the Occult | Gary Lachman | Basura en géneros: Amazon.com | Quitar; dejar «Historia» |
| C619F1BA | a general introduction to the great books and to a liberal education | mortimer j. adler\| peter wolf\| robert m. hutchins | Basura en géneros: https://archive.org/details/generalintroduct0000mort | Quitar; no queda género reconocible |
| 34054C5B | Agile Metrics in Action: How to Measure and Improve Team Performance | Christopher Davis | Basura en géneros: Tools | Quitar; dejar «Negocios y economía · Tecnología» |
| 15EF89A2 | An Elegant Puzzle: Systems of Engineering Management | Will Larson | Basura en géneros: BUSINESS & ECONOMICS / BUS041000 - Management · COMPUTERS / Software Development & Engineering / COM051430 - | Quitar; dejar «Negocios y economía · Tecnología» |
| D815C1BE | Become a Python Data Analyst | Alvaro Fuentes | Basura en géneros: COM062000 - COMPUTERS / Data Modeling and Design · COM018000 - COMPUTERS / Data Processing · COM021030 - COMPUTERS / Databases / Data Mining | Quitar; dejar «Tecnología» |
| 65F8F9B2 | Cita con Rama | Arthur C. Clarke | Basura en géneros: spanish | Quitar; dejar «Ciencia ficción» |
| 16900F57 | Contacto | Carl Sagan | Basura en géneros: spanish | Quitar; dejar «Ciencia ficción» |
| 2364F4A1 | Delivering Happiness: A Path to Profits, Passion, and Purpose | Tony Hsieh | Basura en géneros: BUS041000 | Quitar; dejar «Negocios y economía» |
| 2ED76D33 | El arte de la prudencia | Baltasar Gracián | Basura en géneros: Lang:es | Quitar; dejar «Filosofía · Ensayo · Clásicos» |
| 5E20B9D3 | El juego de Ender | Orson Scott Card | Basura en géneros: spanish | Quitar; dejar «Ciencia ficción» |
| 793293E3 | El Padrino | Mario Puzo | Basura en géneros: fenix_81 busca mas libros en taringa.net | Quitar; no queda género reconocible |
| 3E64233A | El Ultimo Anillo | Kiril Yeskov | Basura en géneros: sf_fantasy | Quitar; no queda género reconocible |
| B119C4CA | En busca del dragón | Dixon\| Andy | Basura en géneros: Dragons; Fantasy games; Spanish language materials; Dragones · https://archive.org/details/enbuscadeldragon0000dixo | Quitar; no queda género reconocible |
| 2007B93A | Gateway to the great books | Unknown | Basura en géneros: https://archive.org/details/gatewaytogreatbo0002unse_x6v7 | Quitar; no queda género reconocible |
| AD6093A7 | Get Together: How to Build a Community With Your People | Bailey Richardson, Kevin Huynh, Kai Elmer Sotto | Basura en géneros: Direct | Quitar; dejar «Política y sociedad · Negocios y economía» |
| 45A796B7 | Great books of the Western world | Unknown | Basura en géneros: https://archive.org/details/greatbooksofwest0001unse_k0j8 | Quitar; no queda género reconocible |
| 04E1A4CA | Great books of the Western World. Encyclopaedia Britannica, inc., in collaboration with the University of Chi… | Hutchins\| Robert Maynard\| 1899-1977\| ed | Basura en géneros: http://www.archive.org/details/greatbooksofwest7hutc | Quitar; no queda género reconocible |
| 1B536ADE | Guía de la Biblia. Nuevo Testamento | Isaac Asimov | Basura en géneros: fenix_81 busca mas libros en taringa.net | Quitar; no queda género reconocible |
| 24AF58E9 | Hace Falta Un Muchacho | Arturo Cuyás | Basura en géneros: https://archive.org/details/hacefaltaunmucha0000artu | Quitar; no queda género reconocible |
| EE7238EF | Helter Skelter: Part One of the Shocking Manson Murders | Vincent Bugliosi | Basura en géneros: en | Quitar; dejar «Policiaca» |
| DE410891 | Hitler: Ascent 1889-1939 | Volker Ullrich | Basura en géneros: to read · on kindle | Quitar; dejar «Biografía y memorias · Historia · Política y sociedad» |
| C49DB19B | Instant Creativity: Simple Techniques to Ignite Innovation & Problem Solving | Brian Clegg, Paul Birch | Basura en géneros: # Number Of Pages: · 2007-02-01 · 0749448679 · 186 … | Quitar; dejar «Negocios y economía» |
| 1F9FABCB | Introducción a la ciencia I. Ciencias Físicas | Isaac Asimov | Basura en géneros: fenix_81 busca mas libros en taringa.net | Quitar; no queda género reconocible |
| 4092C9F0 | Introducción a la ciencia II. Ciencias Biológicas | Isaac Asimov | Basura en géneros: fenix_81 busca mas libros en taringa.net | Quitar; no queda género reconocible |
| FB527853 | La noche en la zona M | alberto Chimal | Basura en géneros: JUV000000 · Children’s and teenage fiction and true stories · YF | Quitar; dejar «Infantil y juvenil» |
| 7ECD8ABB | La sombra del torturador | Gene Wolfe | Basura en géneros: spanish | Quitar; dejar «Ciencia ficción» |
| 60D26AE4 | Las virtudes burguesas. Ética para la era del comercio | Deirdre N. McCloskey | Basura en géneros: HPQ · PHI005000 | Quitar; dejar «Filosofía» |
| C22037E5 | LOS BORGIA | Mario Puzo | Basura en géneros: fenix_81 busca mas libros en taringa.net | Quitar; no queda género reconocible |
| 3B99F518 | Maniac | Benjamín Labatut | Basura en géneros: S2 | Quitar; no queda género reconocible |
| BE5B559A | Night-Side of Nature Or, Ghosts and Ghost-Seers | Catherine Crowe | Basura en géneros: http://www.archive.org/details/nightsideofnatur01crowiala | Quitar; no queda género reconocible |
| 643666BF | Nonviolent Communication: A Language of Life: Life-Changing Tools for Healthy Relationships (Nonviolent Commu… | Marshall B. Rosenberg | Basura en géneros: 1. Interpersonal communication. 2. Interpersonal relations. | Quitar; no queda género reconocible |
| 51817998 | On Guard: Defending Your Faith With Reason and Precision | William Lane Craig | Basura en géneros: Adult | Quitar; dejar «Religión y espiritualidad» |
| 6AF55A28 | Ortodoxia | G.k Chesterton | Basura en géneros: ocr: ABBYY FineReader | Quitar; dejar «Filosofía · Religión y espiritualidad · Ensayo» |
| 36CFAFEE | Peter Drucker on the Profession of Management | Peter Ferdinand Drucker | Basura en géneros: test | Quitar; dejar «Negocios y economía» |
| 3796A80F | Protestantes, liberales y francmasones: Sociedades de ideas y modernidad en América Latina siglo XIX | Jean Pierre Bastian | Basura en géneros: SOCIAL SCIENCE / Freemasonry & Secret Societies · SOC038000 · JFSV1 | Quitar; dejar «Política y sociedad · Ciencia» |
| 6F43A56F | Running Lean: Iterate from Plan A to a Plan That Works | Ash Maurya | Basura en géneros: BUSINESS & ECONOMICS / Development / Business Development | Quitar; dejar «Negocios y economía» |
| 0112828A | Sam Walton: Made in America | Sam Walton, John Huey | Basura en géneros: Remainders/Promotional | Quitar; dejar «Negocios y economía · Biografía y memorias» |
| 80E385D1 | Scaling for Success: People Priorities for High-Growth Organizations | T. Brad Harris | Basura en géneros: BUS030000 · Business & Economics/Human Resources & Personnel Management · BUS063000 | Quitar; dejar «Negocios y economía» |
| 40F27170 | Seventy-Two Letters | Ted Chiang | Basura en géneros: sf | Quitar; no queda género reconocible |
| ADA0F1BC | Soldados del Rey. El ejercito borbónico en América colonial en vísperas de la Independencia | Marchena Fernández\| Juan | Basura en géneros: Soldados del Rey. El ejercito borbónico en América colonial  · Juan Marchena F. (eds.). Universitat Jaume I. Col·lecció Amè · 4. ISBN: | Quitar; no queda género reconocible |
| 375340BA | Structures: Or Why Things Don't Fall Down | J. E. Gordon | Basura en géneros: Structural | Quitar; dejar «Ciencia · Tecnología» |
| F1025882 | Suddenly in Charge: Managing Up, Managing Down, Succeeding All Around | Roberta Chinsky Matuson | Basura en géneros: NB Publishing · Inc. | Quitar; dejar «Negocios y economía» |
| 6547244C | Tableau 2019.x Cookbook | Dmitry Anoshin | Basura en géneros: COM005030 - COMPUTERS / Enterprise Applications / Business I · COM018000 - COMPUTERS / Data Processing · COM089000 - COMPUTERS / Data Visualization | Quitar; dejar «Tecnología» |
| 942448F1 | Tao of Charlie Munger: A Compilation of Quotes From Berkshire Hathaway's Vice Chairman on Life, Business, and… | David Clark | Basura en géneros: Quotations | Quitar; dejar «Negocios y economía» |
| 04F1D577 | The 5 Levels of Leadership: Proven Steps to Maximize Your Potential | John C. Maxwell | Basura en géneros: BUS000000 | Quitar; dejar «Desarrollo personal · Religión y espiritualidad» |
| 169C1D29 | The Art Of Business Value - PDFDrive.com | Mark Schwartz | Basura en géneros: BUS041000 · BUS083000 | Quitar; no queda género reconocible |
| CA8F7B3E | The Art of Spirited Away | Hayao Miyazaki | Basura en géneros: New Subject | Quitar; dejar «Cómic» |
| 20060357 | The Defining Decade: Why Your Twenties Matter--And How to Make the Most of Them Now | Meg Jay | Basura en géneros: PSY039000 | Quitar; dejar «Desarrollo personal · Política y sociedad · Psicología» |
| FE34EDF3 | The Digital Transformation Playbook: Rethink Your Business for the Digital Age | David Rogers | Basura en géneros: BUS103000 · Business & Economics/Organizational Development · BUS048000 | Quitar; dejar «Negocios y economía» |
| 2B99A363 | The Great Conversation: The Substance of a Liberal Education | Robert Maynard 1899- Hutchins | Basura en géneros: http://archive.org/details/greatconversatio00hutc | Quitar; dejar «Filosofía · Ensayo» |
| 139DFF0E | The Language of Creation: Cosmic Symbolism in Genesis: A Commentary | Matthieu Pageau | Basura en géneros: iPad Books | Quitar; no queda género reconocible |
| 998806D2 | The League of Extraordinary Gentlemen volume 2 | Alan Moore | Basura en géneros: https: · archive.org · details | Quitar; no queda género reconocible |
| 75BDF57E | The new toughness training for sports : mental, emotional, and physical conditioning from one of the world's … | Loehr\| James E | Basura en géneros: Physical education and training -- Psychological aspects; Ph · https://archive.org/details/newtoughnesstrai0000loeh | Quitar; dejar «Negocios y economía» |
| C039E1CA | The Oxford Handbook of Witchcraft in Early Modern Europe and Colonial America | Brian P. Levack | Basura en géneros: 978–0–19–957816–0 - The Oxford Handbook of Witchcraft in Ear | Quitar; no queda género reconocible |
| E7941F0C | The Philosophy Book: Big Ideas Simply Explained | Dk | Basura en géneros: gnv64 | Quitar; dejar «Filosofía» |
| 79B98C7B | The Pyramid Principle Barbara Minto Z-Library | Unknown | Basura en géneros: Image | Quitar; no queda género reconocible |
| 64751B74 | The Rise and Fall of the Third Chimpanzee | Jared M. Diamond | Basura en géneros: sci_biology | Quitar; dejar «Ciencia» |
| 081BAC90 | The Seasons of a man's life | Levinson\| Daniel J | Basura en géneros: http://www.archive.org/details/seasonsofmanslif00levirich | Quitar; no queda género reconocible |
| 1D3EF9D1 | The Seasons of a Man's Life: The Groundbreaking 10-Year Study That Was the Basis for Passages! | Daniel J. Levinson | Basura en géneros: http://www.archive.org/details/seasonsofmanslif00levirich | Quitar; no queda género reconocible |
| B510FA77 | This Is Service Design Thinking: Basics - Tools - Cases | Marc Stickdorn, Jakob Schneider | Basura en géneros: EBC Converted | Quitar; no queda género reconocible |
| 99554446 | Tratado de historia de las religiones: morfología y dialéctica de lo sagrado | Mircea Eliade | Basura en géneros: ocr: ABBYY FineReader 8.0 Professional Edition | Quitar; no queda género reconocible |
| AED0ED2A | Un fuego sobre el abismo | Vernor Vinge | Basura en géneros: spanish | Quitar; dejar «Ciencia ficción» |
| E86B47FB | Valis | Philip K. Dick | Basura en géneros: spanish | Quitar; dejar «Ciencia ficción» |
| 4F7A6C97 | Who Says Elephants Can't Dance?: How I Turned Around IBM | Louis V. Gerstner | Basura en géneros: ISBN-13: 9780060523800 | Quitar; dejar «Negocios y economía» |
| D25C16E4 | Working Backwards: Insights, Stories, and Secrets From Inside Amazon | Colin Bryar, Bill Carr | Basura en géneros: 单本图书 | Quitar; dejar «Negocios y economía» |
| 127255B1 | You Are the One You've Been Waiting For: Applying Internal Family Systems to Intimate Relationships | Richard Schwartz\| Ph.D. | Basura en géneros: FAM000000 FAMILY & RELATIONSHIPS / General · PSY017000 PSYCHOLOGY / Interpersonal Relations | Quitar; dejar «Psicología» |

### GEN-4. Más de 3 géneros (279)

| ID | Título | Autor | Qué está mal | Qué debería decir |
|---|---|---|---|---|
| CE64E86B | 1 Kilo de cultura general | Florence Braunstein, Jean-François Pépin | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Filosofía · Política y sociedad |
| 0C8DA03B | 100+ Management Models: How to Understand and Apply the World's Most Powerful Business Tools | Fons Trompenaars, Piet-Hein Coebergh | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 8FE3F8B5 | 101 Essays That Will Change The Way You Think | Brianna Wiest | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Filosofía · Psicología · Desarrollo personal |
| 3E6A7FFF | 12 Rules for Life: An Antidote to Chaos | Jordan B. Peterson | 11 géneros (la app muestra hasta 3) | Dejar los 3 principales: Psicología · Desarrollo personal · Filosofía |
| 8C5E8A97 | 1491: Una nueva historia de las Américas antes de Colón | Charles C. Mann | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Ciencia |
| F7DDF604 | 1493: Uncovering the New World Columbus Created | Charles C. Mann | 5 géneros (la app muestra hasta 3) | Dejar 3 |
| 2D2F3A2C | A Billion Wicked Thoughts: What the Internet Tells Us About Sexual Relationships | Ogi Ogas, Sai Gaddam | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Psicología · Desarrollo personal |
| 6C936073 | A Dark Muse: A History of the Occult | Gary Lachman | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Historia |
| CFF1E97F | A Philosophy of Software Design | John Ousterhout | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Tecnología |
| 973D6590 | A Popular History of Witchcraft | Montague Summers | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Religión y espiritualidad |
| 48045F67 | Accelerate: Building Strategic Agility for a Faster-Moving World | John P. Kotter | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 570566B8 | Accelerate: The Science of Lean Software and DevOps: Building and Scaling High Performing Technology Organiza… | Nicole Forsgren Phd, Jez Humble, Gene Kim | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Tecnología · Negocios y economía |
| 607965BE | Advanced Analytics With R and Tableau | Jen Stirrup, Ruben Oliva Ramos | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Tecnología |
| E6A9A3B1 | Against the Gods: The Remarkable Story of Risk | Peter L. Bernstein | 8 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 34054C5B | Agile Metrics in Action: How to Measure and Improve Team Performance | Christopher Davis | 20 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Tecnología |
| 271F89FE | Agile Project Management: Creating Innovative Products | Jim Highsmith | 11 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Tecnología |
| 15EF89A2 | An Elegant Puzzle: Systems of Engineering Management | Will Larson | 13 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Tecnología |
| E668E720 | An Encyclopaedia of Occultism | Lewis Spence | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Religión y espiritualidad |
| 7C21D075 | Analysis Without Paralysis: 12 Tools to Make Better Strategic Decisions | Babette E. Bensoussan, Craig S. Fleisher | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Tecnología |
| 3B2C9228 | Antifragile: Things That Gain From Disorder | Nassim Nicholas Taleb | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Filosofía · Negocios y economía |
| 11318B11 | Arcana Coelestia, Volume 1 (Annotated Edition) | Emanuel Swedenborg | 8 géneros (la app muestra hasta 3) | Dejar los 3 principales: Religión y espiritualidad |
| 75B70A8A | Arte, percepción y realidad | Ernst H. Gombrich, Julian Hochberg, Max Black | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Filosofía · Psicología · Ensayo |
| DE005773 | Bankable Business Plans | Edward G. Rogoff | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 289AF04F | Being Mortal: Medicine and What Matters in the End | Atul Gawande | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Política y sociedad |
| 31CAD0E4 | Born to Be Good: The Science of a Meaningful Life | Dacher Keltner | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Ciencia · Filosofía |
| 16703CAB | Bowling Alone: Revised and Updated: The Collapse and Revival of American Community | Robert D. Putnam | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Historia · Política y sociedad |
| 5CF0BF26 | Built to Sell: Creating a Business That Can Thrive Without You | John Warrillow | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Desarrollo personal · Negocios y economía |
| F7540B05 | Business Adventures: Twelve Classic Tales From the World of Wall Street | John Brooks | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 88887682 | Business Model Generation: A Handbook for Visionaries, Game Changers, and Challengers | Alexander Osterwalder, Yves Pigneur | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 932005F5 | Capital in the Twenty-First Century | Thomas Piketty, Arthur Goldhammer | 10 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Política y sociedad |
| BB96994C | Change by Design, Revised and Updated: How Design Thinking Transforms Organizations and Inspires Innovation | Tim Brown | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 445E875A | Clash!: How to Thrive in a Multicultural World | Hazel Rose Markus, Alana Conner | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Psicología · Política y sociedad |
| 5F27919A | Codes of the Underworld: How Criminals Communicate | Diego Gambetta | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Política y sociedad · Ciencia |
| 14CF0038 | Cognitive Gadgets: The Cultural Evolution of Thinking | Cecilia Heyes | 12 géneros (la app muestra hasta 3) | Dejar los 3 principales: Psicología · Ciencia |
| 7BF8B24E | Collected Essays, Journalism and Letters, Vol. 1: An Age Like This, 1920-40 | George Orwell | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Biografía y memorias · Ensayo |
| AC38E5B2 | Coming Apart: The State of White America, 1960-2010 | Charles Murray | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Política y sociedad |
| C35394F7 | Competing Against Luck: The Story of Innovation and Customer Choice | Clayton M. Christensen, Taddy Hall, Karen Dillon, David S. Duncan | 8 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 6310A88F | Competitive Strategy: Techniques for Analyzing Industries and Competitors | Michael E. Porter | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 506A7613 | Complexity: The Emerging Science at the Edge of Order and Chaos | M. Mitchell Waldrop | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Ciencia |
| 8C378BA1 | Consider the Lobster: And Other Essays | David Foster Wallace | 8 géneros (la app muestra hasta 3) | Dejar los 3 principales: Clásicos · Ensayo |
| 16900F57 | Contacto | Carl Sagan | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Ciencia ficción |
| B7DF2E61 | Crazy for God: How I Grew Up as One of the Elect, Helped Found the Religious Right, and Lived to Take All (Or… | Frank Schaeffer | 10 géneros (la app muestra hasta 3) | Dejar los 3 principales: Biografía y memorias · Historia · Política y sociedad |
| E37887A9 | Cryptoassets: The Innovative Investor's Guide to Bitcoin and Beyond | Chris Burniske, Jack Tatar | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 5D4C1F02 | Customer Relationship Management: Concept, Strategy, and Tools | V. Kumar, Werner Reinartz | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| D0191F22 | Daily Rituals How Artists Work | Mason Currey | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Biografía y memorias |
| CF1418DD | Data Analysis With Open Source Tools: A Hands-On Guide for Programmers and Data Scientists | Philipp K. Janert | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Tecnología |
| 71C4C9C3 | Data Strategy: How to Profit From a World of Big Data, Analytics and Artificial Intelligence | Bernard Marr | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Tecnología |
| 3EA7F429 | Debate sobre el liberalismo político | Jürgen Habermas, John Rawls | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Política y sociedad · Filosofía |
| 63579D19 | Deberías hablar con alguien | Lori Gottlieb | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Biografía y memorias · Psicología · Política y sociedad |
| 2EAFB082 | Deja de ser tú | Joe Dispenza | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Psicología · Desarrollo personal · Religión y espiritualidad |
| 2364F4A1 | Delivering Happiness: A Path to Profits, Passion, and Purpose | Tony Hsieh | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| CFA7F8B6 | Democracy's Discontent: A New Edition for Our Perilous Times | Michael J. Sandel | 10 géneros (la app muestra hasta 3) | Dejar los 3 principales: Historia · Filosofía · Política y sociedad |
| A9EF2714 | Devil Take the Hindmost: A History of Financial Speculation | Edward Chancellor | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 965EB9A3 | Diccionario tecnico Akal de cine / Akal Movie Dictionary | Ira Konigsberg | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Arte |
| 2ED76D33 | El arte de la prudencia | Baltasar Gracián | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Filosofía · Ensayo · Clásicos |
| AF94DCC5 | El castillo ambulante | Diana Wynne Jones | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Ficción · Fantasía · Aventura |
| E2605188 | El choque de civilizaciones: y la reconfiguración del orden mundial | Samuel P. Huntington | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Política y sociedad |
| BD734B97 | El Extranjero | Albert Camus | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Aventura |
| 87A8252D | El futuro de la naturaleza humana: ¿Hacia una eugenesia liberal? | Jürgen Habermas | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Política y sociedad · Filosofía |
| C370790A | El hombre en busca de sentido | Victor Frankl | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Biografía y memorias · Psicología · Ensayo |
| 5E20B9D3 | El juego de Ender | Orson Scott Card | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Ciencia ficción |
| BEBABE75 | El orador | Marco Tulio Cicerón, Cicerón | 5 géneros (la app muestra hasta 3) | Dejar 3 |
| 9870A3CC | Emperor of Rome: Ruling the Ancient Roman World | Mary Beard | 4 géneros (la app muestra hasta 3) | Dejar 3 |
| 28E39711 | EMPOWERED: Ordinary People, Extraordinary Products: Ordinary People, Extraordinary Products | Marty Cagan | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 22B4EB9C | EntreLeadership: 20 Years of Practical Business Wisdom From the Trenches | Dave Ramsey | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 4C531AF5 | Escape Velocity (Enhanced Edition): Free Your Company's Future From the Pull of the Past | Geoffrey A. Moore | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 73D7A0C0 | Escaping the Build Trap: How Effective Product Management Creates Real Value | Melissa Perri | 8 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 7E637B33 | Essentialism: The Disciplined Pursuit of Less | Greg McKeown | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Desarrollo personal · Negocios y economía |
| CF518F2C | Exponential Organizations: Why New Organizations Are Ten Times Better, Faster, and Cheaper Than Yours (And Wh… | Salim Ismail | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| FE22A111 | Fausto | Fausto (tr. H. Cortes) [12894] (r1.4) [epu | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Poesía · Teatro · Filosofía |
| 05899DA6 | Fifth Sun: A New History of the Aztecs | CAMILLA TOWNSEND | 5 géneros (la app muestra hasta 3) | Dejar 3 |
| 8AFAA344 | Financial Intelligence, Revised Edition: A Manager's Guide to Knowing What the Numbers Really Mean | Karen Berman, Joe Knight | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 86C319FE | Fire and Fury | Michael Wolff | 11 géneros (la app muestra hasta 3) | Dejar los 3 principales: Biografía y memorias · Política y sociedad |
| CB4D035C | First, Break All the Rules | Marcus Buckingham | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 01319FF1 | Games People Play: The Psychology of Human Relationships | Eric Berne | 11 géneros (la app muestra hasta 3) | Dejar los 3 principales: Desarrollo personal · Psicología |
| 5EE4D4AA | Gatekeeper: The Tactical Guide to Commitment | Shawn T Smith | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Psicología |
| 1D642CA9 | Get a Grip: An Entrepreneurial Fable . . . Your Journey to Get Real, Get Simple, and Get Results | Gino Wickman, Mike Paton | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| AD6093A7 | Get Together: How to Build a Community With Your People | Bailey Richardson, Kevin Huynh, Kai Elmer Sotto | 9 géneros (la app muestra hasta 3) | Dejar los 3 principales: Política y sociedad · Negocios y economía |
| CAF37940 | God's Middle Finger: Into the Lawless Heart of the Sierra Madre | Richard Grant | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Biografía y memorias · Viajes |
| B70D2438 | Good Charts Workbook: Tips, Tools, and Exercises for Making Better Data Visualizations | Scott Berinato | 8 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| BEE36922 | Handbook of Principles of Organizational Behavior: Indispensable Knowledge for Evidence-Based Management | Edwin Locke | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 53143A88 | Harvard Business Review Entrepreneur's Handbook: Everything You Need to Launch and Grow Your New Business | Harvard Business Review | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| E31596B7 | HBR Guide to Data Analytics Basics for Managers (HBR Guide Series) | Harvard Business Review | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Tecnología |
| 86A66EA2 | HBR Guide to Dealing With Conflict (HBR Guide Series) | Amy Gallo | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| AE79B36D | HBR Guide to Thinking Strategically (HBR Guide Series) | Harvard Business Review | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| F2D1A3B4 | HBR Guides Boxed Set (7 Books) (HBR Guide Series) | Harvard Business Review, Nancy Duarte | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 73E35074 | HBR Guides to Being an Effective Manager Collection (5 Books) (HBR Guide Series) | Harvard Business Review, Bryan A. Garner, Nancy Duarte | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| D7C6D342 | HBR's 10 Must Reads 2018: The Definitive Management Ideas of the Year From Harvard Business Review (With Bonu… | Harvard Business Review, Michael E. Porter, Robert S. Kaplan, Daniel Kahneman, Roger L. M… | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 26B617F1 | HBR's 10 Must Reads 2019: The Definitive Management Ideas of the Year From Harvard Business Review (With Bonu… | Harvard Business Review, Joan C. Williams, Thomas H. Davenport, Michael E. Porter, Marco … | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 1E21C99C | HBR's 10 Must Reads for New Managers Collection | Harvard Business Review, Michael D. Watkins, Peter F. Drucker, W. Chan Kim, Renee A. Maub… | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 1B6EC8F1 | Hegemony How-To: A Roadmap for Radicals | Jonathan Smucker | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Política y sociedad · Ciencia |
| EE7238EF | Helter Skelter: Part One of the Shocking Manson Murders | Vincent Bugliosi | 8 géneros (la app muestra hasta 3) | Dejar los 3 principales: Policiaca |
| EB52E8A4 | Hierarchy in the Forest: The Evolution of Egalitarian Behavior | Christopher Boehm | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Ciencia |
| D17B601F | High Growth Handbook: Scaling Startups From 10 to 10,000 People | Elad Gil | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| F5C2CC8B | High Output Management | Andrew S. Grove | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 3DBEA4CF | Historia de las creencias y las ideas religiosas: de la Edad de Piedra a los misterios de Eleusis. Volumen I | Mircea Eliade | 8 géneros (la app muestra hasta 3) | Dejar los 3 principales: Religión y espiritualidad |
| 98C41125 | Hit Refresh: The Quest to Rediscover Microsoft's Soul and Imagine a Better Future for Everyone | Satya Nadella, Greg Shaw, Jill Tracie Nichols | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Biografía y memorias · Tecnología |
| DE410891 | Hitler: Ascent 1889-1939 | Volker Ullrich | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Biografía y memorias · Historia · Política y sociedad |
| 591BCB45 | How Finance Works: The HBR Guide to Thinking Smart About the Numbers | Mihir Desai | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| A2AF4A6E | How the Other Half Banks: Exclusion, Exploitation, and the Threat to Democracy | Mehrsa Baradaran | 9 géneros (la app muestra hasta 3) | Dejar los 3 principales: Historia · Negocios y economía · Política y sociedad |
| 2A12E97A | How the World Really Works | Vaclav Smil | 20 géneros (la app muestra hasta 3) | Dejar los 3 principales: Ciencia · Historia · Tecnología |
| F144A10F | How to Spot a Fascist | Umberto Eco | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Filosofía |
| 622D6767 | How to Win Friends and Influence People | Dale Carnegie | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Psicología · Desarrollo personal · Negocios y economía |
| AAAD1A5C | How We Got to Now: Six Innovations That Made the Modern World | Steven Johnson | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Filosofía · Ciencia · Tecnología |
| 3BABD608 | How Will You Measure Your Life? (Harvard Business Review Classics) | Clayton M. Christensen | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 07D3F4A0 | Impact Mapping: Making a Big Impact With Software Products and Projects | Gojko Adzic | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Tecnología |
| 001CAC76 | In Search of Excellence: Lessons From America's Best-Run Companies | Thomas J. Peters, Robert H. Waterman\| Jr. | 9 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 3443E0EF | In Sorcery's Shadow | Paul Stoller, Cheryl Olkes | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Política y sociedad |
| DF5D32C6 | Influence: The Psychology of Persuasion | Robert B. Cialdini\| Phd | 8 géneros (la app muestra hasta 3) | Dejar los 3 principales: Desarrollo personal · Negocios y economía |
| C49DB19B | Instant Creativity: Simple Techniques to Ignite Innovation & Problem Solving | Brian Clegg, Paul Birch | 12 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| ECFF67A3 | Key Business Analytics: The 60+ Tools Every Manager Needs to Turn Data Into Insights | Bernard Marr | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 137EC156 | La conciencia contada por un sapiens a un neandertal | Juan José Millás, Juan Luis Arsuaga | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Ciencia |
| FB527853 | La noche en la zona M | alberto Chimal | 8 géneros (la app muestra hasta 3) | Dejar los 3 principales: Infantil y juvenil |
| 6D5BA23E | La rebelión de Atlas (trad. Domingo García) | Ayn Rand | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Ciencia ficción · Aventura · Filosofía |
| 263C1017 | La sociedad del espectáculo | Guy Debord | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Filosofía · Política y sociedad |
| 60D26AE4 | Las virtudes burguesas. Ética para la era del comercio | Deirdre N. McCloskey | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Filosofía |
| A0CDA108 | Lean Software Development: An Agile Toolkit: An Agile Toolkit | Mary Poppendieck, Tom Poppendieck | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Tecnología |
| EE4CE0BC | Learning Agile: Understanding Scrum, XP, Lean, and Kanban | Andrew Stellman, Jennifer Greene | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| B85D1B63 | Learning Python | Mark Lutz, David Ascher | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Tecnología |
| 04709747 | Learning R: A Step-By-Step Function Guide to Data Analysis | Richard Cotton | 13 géneros (la app muestra hasta 3) | Dejar los 3 principales: Tecnología · Ciencia |
| 3780C2BE | Living With Complexity | Donald A. Norman | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Tecnología · Ensayo |
| 00E9F55E | Los primeros 90 días | Michael D. Watkins | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| CE16C90F | Lost Connections | Johann Hari | 13 géneros (la app muestra hasta 3) | Dejar los 3 principales: Biografía y memorias · Psicología · Desarrollo personal |
| 0DBDBD3E | Machine Learning With Python Cookbook: Practical Solutions From Preprocessing to Deep Learning | Chris Albon | 10 géneros (la app muestra hasta 3) | Dejar los 3 principales: Tecnología |
| EF11AECA | Making Great Strategy: Arguing for Organizational Advantage | Glenn R. Carroll, Jesper B. Sørensen | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 24E613C2 | Making Hispanics: How Activists, Bureaucrats, and Media Constructed a New American | G. Cristina Mora | 9 géneros (la app muestra hasta 3) | Dejar los 3 principales: Política y sociedad |
| EC07EC81 | Making Things Happen: Mastering Project Management | Scott Berkun | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Tecnología |
| 95ED1D03 | Manage Your Day-To-Day: Build Your Routine, Find Your Focus, and Sharpen Your Creative Mind | Jocelyn K. Glei (editor), Fred Stella, Laural Merlington, Scott Belsky | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| E980F289 | Management 3.0: Leading Agile Developers, Developing Agile Leaders | Jurgen Appelo | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Tecnología |
| 4ABBDDE7 | Management Control Systems | Robert Anthony, Vijay Govindarajan | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 4C486B8F | Maxwell 2in1 (Developing the Leader W/in You/Developing Leaders Around You) | John C. Maxwell | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| D901DCD1 | Measure What Matters: How Google, Bono, and the Gates Foundation Rock the World With OKRs | John Doerr | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 5295CAE3 | Meditations | Marcus Aurelius | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Filosofía · Ensayo |
| 94A8425C | Models | Mark Manson | 4 géneros (la app muestra hasta 3) | Dejar 3 |
| 9821E031 | More Damned Lies and Statistics: How Numbers Confuse Public Issues | Joel Best | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Política y sociedad · Ciencia |
| 97456A84 | My Country Right or Left 1940-1943 | George Orwell, Sonia Orwell, Ian Angus | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Ficción |
| 5F77159F | Mysteries: An Investigation Into the Occult, the Paranormal, and the Supernatural | Colin Wilson | 6 géneros (la app muestra hasta 3) | Dejar 3 |
| 7071C7D8 | Naked Statistics: Stripping the Dread From the Data | Charles Wheelan | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 216CCF4D | Negotiation Genius: How to Overcome Obstacles and Achieve Brilliant Results at the Bargaining Table and Beyond | Deepak Malhotra, Max Bazerman | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Desarrollo personal · Negocios y economía |
| 82BC1D6C | No More Mr Nice Guy: A Proven Plan for Getting What You Want in Love, Sex, and Life | Robert A. Glover | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Desarrollo personal |
| D84AED31 | No pienses en un elefante: Lenguaje y debate político | George Lakoff | 4 géneros (la app muestra hasta 3) | Dejar 3 |
| 8A963950 | No Rules Rules: Netflix and the Culture of Reinvention | Reed Hastings, Erin Meyer | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Tecnología |
| 32820B9C | Now I Know: The Revealing Stories Behind the World's Most Interesting Facts | Dan Lewis | 4 géneros (la app muestra hasta 3) | Dejar 3 |
| D0A9DC18 | Nudge: Improving Decisions About Health, Wealth, and Happiness | Richard H. Thaler, Cass R. Sunstein | 8 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Política y sociedad · Desarrollo personal |
| BB0E8AB7 | Numbers Don't Lie: 71 Things You Need to Know About the World | Vaclav Smil | 20 géneros (la app muestra hasta 3) | Dejar los 3 principales: Ciencia · Historia · Tecnología |
| 27B500C2 | On Grand Strategy | John Lewis Gaddis | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 51817998 | On Guard: Defending Your Faith With Reason and Precision | William Lane Craig | 10 géneros (la app muestra hasta 3) | Dejar los 3 principales: Religión y espiritualidad |
| C827C2B8 | Only the paranoid survive: how to exploit the crisis points that challenge every company and career | Andrew S. Grove | 15 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Tecnología |
| 6AF55A28 | Ortodoxia | G.k Chesterton | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Filosofía · Religión y espiritualidad · Ensayo |
| 1C4CAE80 | Outlive: The Science and Art of Longevity | Peter Attia, Bill Gifford | 8 géneros (la app muestra hasta 3) | Dejar los 3 principales: Desarrollo personal |
| 36CFAFEE | Peter Drucker on the Profession of Management | Peter Ferdinand Drucker | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| E2DDEC9B | Pieces of the Action | Vannevar Bush | 11 géneros (la app muestra hasta 3) | Dejar los 3 principales: Tecnología · Biografía y memorias · Filosofía |
| BEB6AA12 | Power: Why Some People Have Itand Others Don't | Jeffrey Pfeffer | 11 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Desarrollo personal · Política y sociedad |
| 48F570EB | Practical Tableau: 100 Tips, Tutorials, and Strategies From a Tableau Zen Master | Ryan Sleeper | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Tecnología |
| EB38C895 | Pre-suasión: Un método revolucionario para influir y persuadir | Robert Cialdini | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Psicología · Desarrollo personal · Negocios y economía |
| 2B65300C | Principles | Ray Dalio | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 27B3E671 | Project to Product: How to Survive and Thrive in the Age of Digital Disruption With the Flow Framework | Mik Kersten | 11 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Tecnología |
| 3796A80F | Protestantes, liberales y francmasones: Sociedades de ideas y modernidad en América Latina siglo XIX | Jean Pierre Bastian | 10 géneros (la app muestra hasta 3) | Dejar los 3 principales: Política y sociedad · Ciencia |
| 6A0804A0 | Python Data Science Handbook | Jake VanderPlas | 11 géneros (la app muestra hasta 3) | Dejar los 3 principales: Tecnología · Ciencia |
| 9FD96624 | R Cookbook: Proven Recipes for Data Analysis, Statistics, and Graphics | Paul Teetor | 8 géneros (la app muestra hasta 3) | Dejar los 3 principales: Tecnología |
| EC5F7122 | R in a Nutshell | Joseph Adler | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Tecnología |
| 48E24EAF | Reflections on the Revolution in Europe: Immigration, Islam and the West | Christopher Caldwell | 9 géneros (la app muestra hasta 3) | Dejar los 3 principales: Política y sociedad · Ciencia |
| CD178567 | Reverse Innovation: Create Far From Home, Win Everywhere | Vijay Govindarajan, Chris Trimble, Indra K. Nooyi | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| A362BFC3 | Roba este libro | Abbie Hoffman | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Filosofía · Política y sociedad · Ensayo |
| F3169B15 | Russia Against Napoleon: The Battle for Europe, 1807 to 1814 | Dominic Lieven | 8 géneros (la app muestra hasta 3) | Dejar 3 |
| 0112828A | Sam Walton: Made in America | Sam Walton, John Huey | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Biografía y memorias |
| E65C9B40 | Santa Anna of Mexico | Will Fowler | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Biografía y memorias |
| 80E385D1 | Scaling for Success: People Priorities for High-Growth Organizations | T. Brad Harris | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 36F0CED1 | Schopenhauer: On the Fourfold Root of the Principle of Sufficient Reason and Other Writings: Volume 4 | Arthur Schopenhauer, David E. Cartwright, Edward E. Erdmann, Christopher Janaway | 10 géneros (la app muestra hasta 3) | Dejar los 3 principales: Historia · Filosofía |
| EDEBADE0 | Schopenhauer: Parerga and Paralipomena: Volume 1: Short Philosophical Essays | Arthur Schopenhauer | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Filosofía · Ensayo |
| F3D2B889 | Six Easy Pieces: Essentials of Physics Explained by Its Most Brilliant Teacher | Richard P. Feynman, Robert B. Leighton, Matthew Sands | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Ciencia · Ensayo |
| 68FE5E8E | Slack: Getting Past Burnout, Busywork, and the Myth of Total Efficiency | Tom DeMarco | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 5E840DA3 | Slide:ology: The Art and Science of Creating Great Presentations | Nancy Duarte | 20 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 9332D100 | Smart and Gets Things Done: Joel Spolsky's Concise Guide to Finding the Best Technical Talent | Avram Joel Spolsky | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Tecnología |
| 518BA692 | Smart Retail: Winning Ideas and Strategies From the Most Successful Retailers in the World | Richard Hammond | 9 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| AE70352C | So Good They Can't Ignore You: Why Skills Trump Passion in the Quest for Work You Love | Cal Newport | 8 géneros (la app muestra hasta 3) | Dejar los 3 principales: Desarrollo personal · Negocios y economía |
| 375340BA | Structures: Or Why Things Don't Fall Down | J. E. Gordon | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Ciencia · Tecnología |
| F1025882 | Suddenly in Charge: Managing Up, Managing Down, Succeeding All Around | Roberta Chinsky Matuson | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| C7E79564 | SUMMARY - Factfulness: Ten Reasons We’re Wrong About The World And Why Things Are Better Than You Think By Ha… | Shortcut Edition | 9 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 61D84356 | Super Pumped: The Battle for Uber | Mike Isaac | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Tecnología |
| 55B6EFB0 | Superconsumers: A Simple, Speedy, and Sustainable Path to Superior Growth | Eddie Yoon | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| CB51876A | Systems Thinking: Managing Chaos and Complexity: A Platform for Designing Business Architecture | Jamshid Gharajedaghi | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Tecnología |
| 942448F1 | Tao of Charlie Munger: A Compilation of Quotes From Berkshire Hathaway's Vice Chairman on Life, Business, and… | David Clark | 9 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 69B2CCBE | Team of Teams: New Rules of Engagement for a Complex World | Gen. Stanley McChrystal, Tantum Collins, David Silverman, Chris Fussell | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 0D3CBFD6 | Team Topologies: Organizing Business and Technology Teams for Fast Flow | Matthew Skelton, Manuel Pais | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 39F6FE91 | Techniques of Harassment | Victor Santoro | 8 géneros (la app muestra hasta 3) | Dejar los 3 principales: Desarrollo personal |
| ADD3CB36 | The 21 Irrefutable Laws of Leadership Workbook: Revised and Updated | John C. Maxwell | 10 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Religión y espiritualidad |
| 04F1D577 | The 5 Levels of Leadership: Proven Steps to Maximize Your Potential | John C. Maxwell | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Desarrollo personal · Religión y espiritualidad |
| 8C682A9B | The Alliance: Managing Talent in the Networked Age | Reid Hoffman, Ben Casnocha, Chris Yeh | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 3AD5A4C8 | The Art of Doing Science and Engineering: Learning to Learn | Richard Hamming | 10 géneros (la app muestra hasta 3) | Dejar los 3 principales: Tecnología |
| CA8F7B3E | The Art of Spirited Away | Hayao Miyazaki | 9 géneros (la app muestra hasta 3) | Dejar los 3 principales: Cómic |
| 8CF30809 | The Art of Worldly Wisdom | Baltasar Gracián | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Clásicos · Filosofía · Psicología |
| 9A707BDA | The Beginning of Infinity: Explanations That Transform the World | David Deutsch | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Filosofía · Ensayo |
| 87BB2284 | The Big Score: The Billion Dollar Story of Silicon Valley | Michael S. Malone | 9 géneros (la app muestra hasta 3) | Dejar los 3 principales: Tecnología |
| 30E6DEAF | The Black Swan: Second Edition: The Impact of the Highly Improbable Fragility" | Nassim Nicholas Taleb | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Política y sociedad |
| E6825C54 | The Book of Lists: Horror: An All-New Collection Featuring Stephen King, Eli Roth, Ray Bradbury, and More, Wi… | Amy Wallace, Del Howison, Scott Bradley | 4 géneros (la app muestra hasta 3) | Dejar 3 |
| E4BD60F2 | The Boy Kings: A Journey Into the Heart of the Social Network | Katherine Losse | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Biografía y memorias · Negocios y economía · Política y sociedad |
| E0D2A39F | The Business Book: Big Ideas Simply Explained | Dk | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 76042262 | The Business of Venture Capital: The Art of Raising a Fund, Structuring Investments, Portfolio Management, an… | Mahendra Ramsinghani | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 8FDA0DE0 | The Cathedral & the Bazaar: Musings on Linux and Open Source by an Accidental Revolutionary | Eric S. Raymond | 11 géneros (la app muestra hasta 3) | Dejar los 3 principales: Tecnología |
| 3A8B65D9 | The Charisma Myth: How Anyone Can Master the Art and Science of Personal Magnetism | Olivia Fox Cabane | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Desarrollo personal · Negocios y economía |
| AB5FAF9B | The Complacent Class: The Self-Defeating Quest for the American Dream | Tyler Cowen | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Política y sociedad · Negocios y economía |
| 4D71C016 | The Compound Effect | Darren Hardy | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Desarrollo personal · Negocios y economía |
| 20060357 | The Defining Decade: Why Your Twenties Matter--And How to Make the Most of Them Now | Meg Jay | 12 géneros (la app muestra hasta 3) | Dejar los 3 principales: Desarrollo personal · Política y sociedad · Psicología |
| 90D6CF31 | The Design of Everyday Things: Revised and Expanded Edition | Don Norman | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Psicología · Negocios y economía |
| 0C02A379 | The Devil Within: Possession & Exorcism in the Christian West | Brian Levack | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Religión y espiritualidad |
| 09AE9F7F | The Dictator's Handbook: Why Bad Behavior Is Almost Always Good Politics | Bruce Bueno de Mesquita, Alastair Smith | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Política y sociedad |
| FE34EDF3 | The Digital Transformation Playbook: Rethink Your Business for the Digital Age | David Rogers | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| B6C22CB6 | The Economics Book: Big Ideas Simply Explained | Dk | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 4C4A4FBF | The Essential Drucker | Peter F. Drucker | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 0ACF67CB | The Everything Store: Jeff Bezos and the Age of Amazon | Brad Stone | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 3DE37F72 | The Expanded and Annotated My Life and Work: Henry Ford's Universal Code for World-Class Success | William A. Levinson, Henry Ford, Samuel Crowther | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 12598710 | The Fast Forward MBA in Project Management | Eric Verzuh | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| BF79B420 | The First 90 Days, Updated and Expanded: Proven Strategies for Getting Up to Speed Faster and Smarter | Michael Watkins | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 2B99A363 | The Great Conversation: The Substance of a Liberal Education | Robert Maynard 1899- Hutchins | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Filosofía · Ensayo |
| CD1590C8 | The Great Mental Models: General Thinking Concepts | Rhiannon Beaubien, Shane Parrish | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 230D0747 | The Greatest Salesman in the World | Og Mandino | 8 géneros (la app muestra hasta 3) | Dejar los 3 principales: Desarrollo personal · Negocios y economía · Religión y espiritualidad |
| 1717BC77 | The Hard Thing About Hard Things: Building a Business When There Are No Easy Answers | Ben Horowitz | 11 géneros (la app muestra hasta 3) | Dejar los 3 principales: Desarrollo personal · Negocios y economía |
| 25DD7C80 | The Inclusion of the Other: Studies in Political Theory | Jürgen Habermas, Ciaran P. Cronin, Pablo de de Greiff | 11 géneros (la app muestra hasta 3) | Dejar los 3 principales: Política y sociedad · Filosofía |
| 53A1D13C | The Invincible Company: How to Constantly Reinvent Your Organization With Inspiration From the World's Best B… | Alexander Osterwalder, Yves Pigneur, Alan Smith, Frederic Etiemble | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 4BE8986B | The Jesuit Guide to (Almost) Everything: A Spirituality for Real Life | James Martin | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Religión y espiritualidad |
| 084ADA8B | The Journey to Enterprise Agility: Systems Thinking and Organizational Legacy | Daryl Kulak, Hong Li | 9 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Tecnología |
| CFC1B4D7 | The Leadership Challenge: How to Make Extraordinary Things Happen in Organizations | James M. Kouzes, Barry Z. Posner | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 998806D2 | The League of Extraordinary Gentlemen volume 2 | Alan Moore | 4 géneros (la app muestra hasta 3) | Dejar 3 |
| 19E75F53 | The Lean Startup: How Today's Entrepreneurs Use Continuous Innovation to Create Radically Successful Business… | Eric Ries | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| E92C7DD3 | The Listening Society: A Metamodern Guide to Politics, Book One | Hanzi Freinacht | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Filosofía · Desarrollo personal |
| 014916A1 | The Medici | Paul Strathern | 4 géneros (la app muestra hasta 3) | Dejar 3 |
| ACFD46AC | The Millionaire Fastlane: Crack the Code to Wealth and Live Rich for a Lifetime | MJ DeMarco | 11 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Desarrollo personal |
| DA18BF60 | The Mom Test: How to Talk to Customers & Learn if Your Business Is a Good Idea When Everyone Is Lying to You | Rob Fitzpatrick | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| B336ED99 | The New Dictionary of Cultural Literacy | Eric Donald Hirsch, Joseph F. Kett, James S. Trefil | 6 géneros (la app muestra hasta 3) | Dejar 3 |
| 1C9ADEBD | The New Gold Standard: 5 Leadership Principles for Creating a Legendary Customer Experience Courtesy of the R… | Joseph Michelli | 20 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 4A1D2F31 | The Origins of Political Order: From Prehuman Times to the French Revolution | Francis Fukuyama | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Historia · Política y sociedad |
| FC65EE3E | The Parasitic Mind: How Infectious Ideas Are Killing Common Sense | Gad Saad | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Psicología · Política y sociedad |
| E7941F0C | The Philosophy Book: Big Ideas Simply Explained | Dk | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Filosofía |
| 4F893707 | The Power of Now: A Guide to Spiritual Enlightenment | Eckhart Tolle | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Desarrollo personal · Religión y espiritualidad |
| AAF6DC9D | The Psychology Book: Big Ideas Simply Explained | Dk | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Psicología |
| 9D71DC95 | The Psychology of Money: Timeless Lessons on Wealth, Greed, and Happiness | Morgan Housel | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 6BCCC1BA | The Rational Optimist: How Prosperity Evolves | Matt Ridley | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Tecnología |
| 7A252ED4 | The Red Queen: Sex and the Evolution of Human Nature | Matt Ridley | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Psicología · Política y sociedad |
| 3CE58E0E | The Rise and Fall of American Growth: The U.S. Standard of Living since the Civil War (The Princeton Economic… | Robert J. Gordon | 10 géneros (la app muestra hasta 3) | Dejar los 3 principales: Historia · Negocios y economía · Biografía y memorias |
| DB887A05 | The Rise of the Meritocracy | Michael Young | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Política y sociedad |
| B22CCA46 | The Science Book: Big Ideas Simply Explained | Dk | 5 géneros (la app muestra hasta 3) | Dejar 3 |
| B772BE60 | The Score Takes Care of Itself: My Philosophy of Leadership | Bill Walsh, Steve Jamison, Craig Walsh | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Biografía y memorias · Negocios y economía |
| 1D3EF9D1 | The Seasons of a Man's Life: The Groundbreaking 10-Year Study That Was the Basis for Passages! | Daniel J. Levinson | 5 géneros (la app muestra hasta 3) | Dejar 3 |
| ACAD4855 | The Self-Made Billionaire Effect: How Extreme Producers Create Massive Value | John Sviokla, Mitch Cohen | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| E01839F5 | The Self-Taught Programmer: The Definitive Guide to Programming Professionally | Cory Althoff | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Tecnología |
| DF4A5CCD | The Social Leap: The New Evolutionary Science of Who We Are, Where We Come From, and What Makes Us Happy | William von Hippel | 15 géneros (la app muestra hasta 3) | Dejar los 3 principales: Ciencia · Psicología |
| 82480E7A | The Square and the Tower: Networks, Hierarchies and the Struggle for Global Power | Niall Ferguson | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Historia · Negocios y economía |
| FF478AE0 | The Startup of You (Revised and Updated): Adapt, Take Risks, Grow Your Network, and Transform Your Career | Reid Hoffman, Ben Casnocha | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 1739CA03 | The Startup Owner's Manual: The Step-By-Step Guide for Building a Great Company | Steve Blank, Bob Dorf | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| AF0C457F | The Status Game: On Social Position and How We Use It | Will Storr | 13 géneros (la app muestra hasta 3) | Dejar los 3 principales: Psicología · Política y sociedad · Filosofía |
| 63AADB28 | The Strategy-Focused Organization: How Balanced Scorecard Companies Thrive in the New Business Environment | Robert S. Kaplan, Norton P. David Kaplan S. Robert, Robert Steven Kaplan, David P. Norton | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| C3700963 | The Supernatural Omnibus | Montague Summers | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Terror |
| D952BD25 | The Theory of the Business (Harvard Business Review Classics) | Peter F. Drucker | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 696D1F27 | The True Believer: Thoughts on the Nature of Mass Movements | Eric Hoffer | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Política y sociedad · Filosofía |
| 0315EAEE | The Witch-Hunt in Early Modern Europe | Brian P. Levack | 8 géneros (la app muestra hasta 3) | Dejar 3 |
| FE620269 | The Witchcraft Sourcebook | Brian P. Levack | 11 géneros (la app muestra hasta 3) | Dejar los 3 principales: Religión y espiritualidad |
| E25ADE17 | The Zombie Survival Guide: Complete Protection From the Living Dead | Max Brooks | 5 géneros (la app muestra hasta 3) | Dejar 3 |
| 7633BBDD | The Zombie Survival Guide: Recorded Attacks | Max Brooks, Ibraim Roberson | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Distopía · Cómic |
| 74B92895 | Thinking, Fast and Slow | Daniel Kahneman | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Psicología · Negocios y economía |
| 0F13539A | Thomas Becket: Warrior, Priest, Rebel | John Guy | 9 géneros (la app muestra hasta 3) | Dejar los 3 principales: Biografía y memorias · Religión y espiritualidad |
| 5606F930 | Tim Gunn's Fashion Bible: The Fascinating History of Everything in Your Closet | Tim Gunn, Ada Calhoun | 6 géneros (la app muestra hasta 3) | Dejar 3 |
| 5446E878 | Tomorrow's Lawyers: An Introduction to Your Future | Richard Susskind | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Filosofía |
| B3375B6C | Toyota Production System: Beyond Large-Scale Production | Taiichi Ohno | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| B5E68E9E | Traction: Get a Grip on Your Business | Gino Wickman | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 6BD665EA | Triumphs of Experience: The Men of the Harvard Grant Study | George E. Vaillant | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Psicología |
| 74C7CF96 | Under a White Sky: The Nature of the Future | Elizabeth Kolbert | 5 géneros (la app muestra hasta 3) | Dejar los 3 principales: Ciencia |
| CB1B55AA | Understanding Social Media: How to Create a Plan for Your Business That Works | Damian Ryan | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 293E8CE9 | Value Proposition Design: How to Create Products and Services Customers Want | Alexander Osterwalder, Yves Pigneur, Gregory Bernarda, Alan Smith | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Tecnología |
| 3C1A5A3F | What the Dog Saw: And Other Adventures | Malcolm Gladwell | 18 géneros (la app muestra hasta 3) | Dejar los 3 principales: Clásicos · Psicología · Política y sociedad |
| 4F7A6C97 | Who Says Elephants Can't Dance?: How I Turned Around IBM | Louis V. Gerstner | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| CC2EE9F3 | Who: The a Method for Hiring | Geoff Smart, Randy Street | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Ficción |
| 0376B0E8 | Why Greatness Cannot Be Planned_The Myth of the Objective | Kenneth O. O. Stanley, Joel Lehman | 4 géneros (la app muestra hasta 3) | Dejar los 3 principales: Tecnología |
| A41FB894 | Why Nations Fail: The Origins of Power, Prosperity, and Poverty | Daron Acemoglu, James Robinson | 10 géneros (la app muestra hasta 3) | Dejar los 3 principales: Política y sociedad · Negocios y economía · Ciencia |
| CA2DC6E2 | Winning (Enhanced Edition) | Jack Welch, Suzy Welch | 8 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 859DAACD | Work Rules!: Insights From Inside Google That Will Transform How You Live and Lead | Laszlo Bock | 8 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Tecnología |
| D25C16E4 | Working Backwards: Insights, Stories, and Secrets From Inside Amazon | Colin Bryar, Bill Carr | 7 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía |
| 46774067 | World Order: Reflections on the Character of Nations and the Course of History | Henry Kissinger | 11 géneros (la app muestra hasta 3) | Dejar los 3 principales: Política y sociedad |
| 005F1265 | Zero to One: Notes on Startups, or How to Build the Future | Peter Thiel, Blake Masters | 6 géneros (la app muestra hasta 3) | Dejar los 3 principales: Negocios y economía · Política y sociedad |

## Libros repetidos

Criterios automáticos: mismo ISBN (seguro), mismo título base y autor, o mismo título con autor escrito distinto (revisar). Las ediciones distintas (p. ej. «Poor Charlie's Almanack» en 2006 y 2023) pueden ser libros diferentes o versiones del mismo; no se borró ni fusionó nada.

| Criterio | ID | Título | Autor | Formato · idioma · año | calibre_id |
|---|---|---|---|---|---|
| mismo título y autor (edición o formato distinto) | D51B3472 | La Casa En El Confin De La Tierra | William H. Hodgson | epub · es · 2009-12-12 | 1038 |
| mismo título y autor (edición o formato distinto) | BC7DBD55 | La casa en el confín de la tierra | William Hope Hodgson | epub · es · 1908 | 529 |
| mismo título y autor (edición o formato distinto) | 34587FD9 | The New Gold Standard: 5 Leadership Principles for Creating a Legendary Customer Experien… | Joseph A. Michelli | pdf · en · 2008-07-26 | 34 |
| mismo título y autor (edición o formato distinto) | 1C9ADEBD | The New Gold Standard: 5 Leadership Principles for Creating a Legendary Customer Experien… | Joseph Michelli | pdf · en · 2008-07-02 | 752 |
| mismo título y autor (edición o formato distinto) | 19E5E687 | Poor Charlie's Almanack: The Wit and Wisdom of Charles T Munger | Charles T. Munger | pdf · en · 2006-11-15 | 90 |
| mismo título y autor (edición o formato distinto) | 327D8DAB | Poor Charlie’s Almanack: The Essential Wit and Wisdom of Charles T. Munger | Charles T. Munger, Peter D. Kaufman, Warren Buffett, John C… | epub · en · 2023-11-14 | 430 |
| mismo título y autor (edición o formato distinto) | 449F6D9E | Poor Charlie's Almanack | Charles T. Munger | epub · en · 2023-09-09 | 950 |
| mismo título y autor (edición o formato distinto) | F4051B40 | Occultism and Modern Science | T. Konstantin Oesterreich | pdf · en · 2012-10-30 | 97 |
| mismo título y autor (edición o formato distinto) | D416B52B | Occultism and Modern Science: The Proper Philosophical Consequences | Traugott Konstantin Oesterreich | pdf · en · 2001-10-15 | 765 |
| mismo título y autor (edición o formato distinto) | EC07EC81 | Making Things Happen: Mastering Project Management | Scott Berkun | pdf · en · 2008-03-25 | 116 |
| mismo título y autor (edición o formato distinto) | 2B3DB0BA | Making Things Happen | Scott Berkun | epub · en · 2008-07-14 | 478 |
| mismo título y autor (edición o formato distinto) | D802A1F1 | Customer Relationship Management | V. Kumar | pdf · en · 2012-11-19 | 198 |
| mismo título y autor (edición o formato distinto) | 5D4C1F02 | Customer Relationship Management: Concept, Strategy, and Tools | V. Kumar, Werner Reinartz | pdf · en · 2012-05-01 | 777 |
| mismo título y autor (edición o formato distinto) | D25C16E4 | Working Backwards: Insights, Stories, and Secrets From Inside Amazon | Colin Bryar, Bill Carr | epub · en · 2021-02-10 | 233 |
| mismo título y autor (edición o formato distinto) | E3633DBD | Working Backwards | Colin Bryar | epub · en · — | 856 |
| mismo ISBN | B5E68E9E | Traction: Get a Grip on Your Business | Gino Wickman | epub · en · 2012-04-04 | 265 |
| mismo ISBN | 1966394B | Traction | Gino Wickman | epub · en · — | 861 |
| mismo título y autor (edición o formato distinto) | E25ADE17 | The Zombie Survival Guide: Complete Protection From the Living Dead | Max Brooks | epub · en · 2003-09-16 | 276 |
| mismo título y autor (edición o formato distinto) | 7633BBDD | The Zombie Survival Guide: Recorded Attacks | Max Brooks, Ibraim Roberson | epub · en · 2010-10-06 | 278 |
| mismo título y autor (edición o formato distinto) | 19E75F53 | The Lean Startup: How Today's Entrepreneurs Use Continuous Innovation to Create Radically… | Eric Ries | epub · en · 2011-09-13 | 323 |
| mismo título y autor (edición o formato distinto) | 34922277 | The Lean Startup: How Today’s Entrepreneurs Use Continuous Innovation to Create Radically… | Eric Ries | epub · en · 2011-09-13 | 871 |
| mismo ISBN | 4BE8986B | The Jesuit Guide to (Almost) Everything: A Spirituality for Real Life | James Martin | epub · en · 2010-03-10 | 324 |
| mismo ISBN | 782F0A57 | The Jesuit Guide to (Almost) Everything | James Martin | epub · en · — | 872 |
| mismo ISBN | B40A1667 | The Innovator's Dilemma: When New Technologies Cause Great Firms to Fail | Clayton M. Christensen | epub · en · 1997-05-02 | 326 |
| mismo ISBN | 06B16CF8 | The Innovator's Dilemma: When New Technologies Cause Great Firms to Fail (Management of I… | Clayton M. Christensen | epub · en · 2013-10-22 | 873 |
| posible tomo o edición distinta: revisar | 36F0CED1 | Schopenhauer: On the Fourfold Root of the Principle of Sufficient Reason and Other Writin… | Arthur Schopenhauer, David E. Cartwright, Edward E. Erdmann… | epub · en · 2012-11-12 | 403 |
| posible tomo o edición distinta: revisar | EDEBADE0 | Schopenhauer: Parerga and Paralipomena: Volume 1: Short Philosophical Essays | Arthur Schopenhauer | epub · en · 2014-02-07 | 404 |
| mismo título y autor (edición o formato distinto) | 27B3E671 | Project to Product: How to Survive and Thrive in the Age of Digital Disruption With the F… | Mik Kersten | epub · en · 2018-10-16 | 422 |
| mismo título y autor (edición o formato distinto) | 3C7D77C8 | Project to Product | Mik Kersten | epub · en · 2018-11-20 | 885 |
| mismo ISBN | 216CCF4D | Negotiation Genius: How to Overcome Obstacles and Achieve Brilliant Results at the Bargai… | Deepak Malhotra, Max Bazerman | epub · en · 2007-09-26 | 461 |
| mismo ISBN | E24B0558 | Negotiation Genius | Deepak Malhotra | epub · en · 2007-09-25 | 894 |
| posible tomo o edición distinta: revisar | D712E316 | Management 3.0; Leading Agile Developers, Developing Agile Leaders | Jurgen Appelo | epub · en · 2010-12-28 | 474 |
| posible tomo o edición distinta: revisar | E980F289 | Management 3.0: Leading Agile Developers, Developing Agile Leaders | Jurgen Appelo | pdf · en · 2010-12-28 | 766 |
| mismo título y autor (edición o formato distinto) | C4EDC056 | La rebelión de Atlas | Ayn Rand | epub · es · 1957 | 510 |
| mismo título y autor (edición o formato distinto) | 6D5BA23E | La rebelión de Atlas (trad. Domingo García) | Ayn Rand | epub · es · 1957-10-10 | 904 |
| mismo título y autor (edición o formato distinto) | 570566B8 | Accelerate: The Science of Lean Software and DevOps: Building and Scaling High Performing… | Nicole Forsgren Phd, Jez Humble, Gene Kim | epub · en · 2018-03-27 | 731 |
| mismo título y autor (edición o formato distinto) | C36BCA9E | Accelerate | Forsgren PhD | epub · en · — | 941 |
| mismo ISBN | A5E9730E | Strategy Safari: The Complete Guide Through the Wilds of Strategic Management | Henry Mintzberg, Bruce Ahlstrand, Joseph B. Lampel | epub · en · 2020-07-08 | 789 |
| mismo ISBN | 4F426E8F | Strategy Safari | Henry Mintzberg | epub · en · — | 881 |
| posible tomo o edición distinta: revisar | DF4A5CCD | The Social Leap: The New Evolutionary Science of Who We Are, Where We Come From, and What… | William von Hippel | epub · en · 2018-11-14 | 791 |
| posible tomo o edición distinta: revisar | A64F7A55 | The Social Leap | William von Hippel | epub · en · 2018-10-04 | 868 |
| mismo título y autor (edición o formato distinto) | 26737454 | The Art of Money Getting; Or, Golden Rules for Making Money | P. T. Barnum | epub · en · 2005-07-02 | 803 |
| mismo título y autor (edición o formato distinto) | 68A0C9EF | The Art of Money Getting: Or, Golden Rules for Making Money | P. T. Barnum | epub · en · 2016-05-19 | 876 |
| mismo título y autor (edición o formato distinto) | BE91FC19 | Small Unit Leadership: A Commonsense Approach | Dandridge M. Malone | epub · en · 1983-06-02 | 828 |
| mismo título y autor (edición o formato distinto) | AF298736 | Small Unit Leadership | Col. Dandridge M. Malone | epub · en · 2009-05-27 | 886 |
| mismo título y autor (edición o formato distinto) | 490AE5BB | Bankable Business Plans: Second Edition | Edward G. Rogoff | pdf · en · 2010-07-15 | 829 |
| mismo título y autor (edición o formato distinto) | DE005773 | Bankable Business Plans | Edward G. Rogoff | epub · en · 2007-07-15 | 830 |
| mismo título; autor escrito distinto: revisar | 1D3EF9D1 | The Seasons of a Man's Life: The Groundbreaking 10-Year Study That Was the Basis for Pass… | Daniel J. Levinson | pdf · en · 1986-05-13 | 27 |
| mismo título; autor escrito distinto: revisar | 081BAC90 | The Seasons of a man's life | Levinson\| Daniel J | pdf · None · — | 838 |
| mismo título; autor escrito distinto: revisar | EE56009C | El horror según Lovecraft | AA. VV. | epub · es · 1988 | 633 |
| mismo título; autor escrito distinto: revisar | 55613B77 | El horror según Lovecraft (vol. II) | M. R. James, Walter De la Mare, Lord Dunsany, Hanns Heinz E… | epub · es · 1988 | 924 |
| mismo título; autor escrito distinto: revisar | 76DDD5F7 | La conquista de México | Francisco López de Gómara | epub · es · 1552 | 811 |
| mismo título; autor escrito distinto: revisar | 46437545 | La conquista de México | Hugh Thomas | epub · es · 2020-09-29 | 813 |
| mismo título y autor; revisar (ya es el mismo libro en español y en otra escritura) | 04E9D3DB | Del paganismo al cristianismo: la época de Constantino el Grande | Jacob Burckhardt | pdf · es · 1996-11-15 | 194 |
| mismo título y autor; revisar (ya es el mismo libro en español y en otra escritura) | C4BE2A0D | Del Paganismo Al Cristianismo. La Época De Constantino El Grande | Burckhardt Jacob | pdf · None · — | 776 |
| mismo título y autor (edición distinta): revisar | DBD9527F | Reglas del desorden Habitar la metropoli | Emilio Duhau | pdf · None · 2012-02-27 | 83 |
| mismo título y autor (edición distinta): revisar | 3F27B282 | Reglas del desorden: Habitar la metropoli | Emilio Duhau, Angela Giglia | pdf · es · 2008-01-02 | 761 |
| mismo título y autor (formato distinto): revisar | 26737454 | The Art of Money Getting; Or, Golden Rules for Making Money | P. T. Barnum | epub · en · 2005-07-02 | 803 |
| mismo título y autor (formato distinto): revisar | 68A0C9EF | The Art of Money Getting: Or, Golden Rules for Making Money | P. T. Barnum | epub · en · 2016-05-19 | 876 |
| mismo título: posible duplicado (Made in America, Sam Walton): revisar | 0112828A | Sam Walton: Made in America | Sam Walton, John Huey | epub · en · 1993-06-02 | 410 |
| mismo título: posible duplicado (Made in America, Sam Walton): revisar | 9A3B23C9 | Made in America | Sam Walton | epub · es · 2018-09-18 | 897 |

Fuera de la biblioteca (excluidos del conteo): `3F414D46` (Rayuela, fusionada), `D9AE78AB` (Rayuela, `_deleted`), `5E71869E` (Fundación), `630D8EC8` (Sin título), `D7EC3FF1` (Ciencia/Ficción antología), `295DF9C7` (Dune), `AF90ADDD` (Una breve estancia en el infierno, papelera), `61DE5A0C` y `6FE78391` (La ladrona de libros, papelera), `D84CBBC4` (Dune: tomo diez, papelera).

## Limpieza final: los 15 libros, los dudosos leídos y portadas (14 dic 2026, cuarta pasada)

Fer aprobó «de acuerdo a tu recomendación» la página de 15 libros (A1–A13, C1–C2). Respaldo previo de `registro/` y de `cover.jpg` y `metadata.opf` de cada carpeta tocada en `/tmp/limpieza-respaldo/`. Los cambios van en un registro nuevo, `C0FFEE14-1A2B-4C3D-8E9F-14DEC2026AAA.jsonl` (un nodo propio), hechos con `Book.changes(from:clock:)` después de `MetadataCleaner.clean(manual: true)` y `ChangeLog.append`, con el reloj por encima de todo lo anterior; `metadata.opf` se reescribe con `CalibreOPF.write`, como en la app. Las carpetas no se movieron: «Ordenar» las pone con el nombre nuevo. Releído con LectoraCore: 979 libros vivos, 0 con autor «Unknown».

**Los dudosos, leídos del archivo:**

- A3 (58CF7223): las primeras páginas del PDF (escaneo sin texto, 133 págs.) traen la dedicatoria a la reina Adelaida firmada «James Bateman». → «The Orchidaceae of Mexico and Guatemala», James Bateman.
- A4 (CC0900A4): el prefacio dice que la traducción la empezó S. L. MacGregor Mathers y la terminó Aleister Crowley. → «Goecia: la clave menor del rey Salomón», Mathers y Crowley.
- A5 (2128822A): la portada dice «Era nuestra herencia una red de agujeros. La caída de México-Tenochtitlan», Jaime Montell; créditos: INEHRM, 2021, ISBN 978-607-549-245-2. No era «La conquista de México Tenochtitlan».
- A11 (C7E79564): no es un resumen. El EPUB es el libro completo (83 mil palabras; Sceptre/Hodder & Stoughton, 2018, ISBN 978-1-4736-3748-1). La sinopsis, los géneros y el identificador de Google eran del resumen de Shortcut Edition: se quitaron. → «Factfulness…», Hans Rosling, Ola Rosling y Anna Rosling Rönnlund. Es la edición en inglés; la española (EDB9E160) sigue aparte.

| Código | Libro | Antes | Después |
|---|---|---|---|
| A1 | 2007B93A | Gateway to the great books — Unknown | Gateway to the Great Books — Robert M. Hutchins, Mortimer J. Adler (Encyclopaedia Britannica, 1963) |
| A2 | 45A796B7 | Great books of the Western world — Unknown | Great Books of the Western World — Hutchins, Adler (Encyclopaedia Britannica, 2.ª ed. 1990) |
| A3 | 58CF7223 | The Orchidaceae of Mexico & Guatemala — Unknown | The Orchidaceae of Mexico and Guatemala — James Bateman |
| A4 | CC0900A4 | Goecia La Clave Menor Del Rey Salomon — Unknown | Goecia: la clave menor del rey Salomón — S. L. MacGregor Mathers, Aleister Crowley |
| A5 | 2128822A | Mexico Tenochtitlan — Unknown | Era nuestra herencia una red de agujeros: la caída de México-Tenochtitlan — Jaime Montell (INEHRM, 2021) |
| A6 | B7435318 | Roald Dahls Book of Ghost Stories — Unknown | Roald Dahl's Book of Ghost Stories — Roald Dahl |
| A7 | 64707D59 | Persépolis (Vol. 1-4) — Unknown | Persépolis (vol. 1–4) — Marjane Satrapi |
| A8 | FE22A111 | Fausto — «Fausto (tr. H. Cortes)…» | Fausto — Johann Wolfgang von Goethe |
| A9 | 32AEB9B9 | Treatment Plans… (título con autores) — «Treatment Plans»… | Treatment Plans and Interventions for Depression and Anxiety Disorders — Leahy, Holland, McGinn (Guilford, ISBN 9781609186494) |
| A10 | A6748613 y 93465816 | Poor Charlies Almanack… — Zamzar | Poor Charlie's Almanack: The Wit and Wisdom of Charles T. Munger — Charles T. Munger |
| A11 | C7E79564 | SUMMARY - Factfulness… — Shortcut Edition | Factfulness… — Hans Rosling y otros (Sceptre, 2018) |
| A12 | 187A9A4D | When Languages Die: … — K. David Harrison Assistant Professor… | When Languages Die — K. David Harrison |
| A13 | B1E8B031 | Masoneria y sociedades secretas en Mexico — Soberanes, Martinez | Masonería y sociedades secretas en México — José Luis Soberanes Fernández, Carlos Francisco Martínez Moreno (UNAM, 2018, ISBN 9786073007559) |
| C1 | 0B1D06C2 | B07QT9QR41 (NF) | The Unicorn Project |
| C2 | D6B5AE04 | 0465004836 text.qxd… — Trish Wilkinson | Advice to War Presidents: A Remedial Course in Statecraft — Angelo M. Codevilla (Basic Books, ISBN 9780465004836) |

De paso: B4D475B2 «Satrapi Marjane» → «Marjane Satrapi»; 36F0CED1 decía «On the Fourfold Root…» pero el EPUB es «Parerga and Paralipomena: Volume 2» (Cambridge, ISBN 978-0-521-87185-3, trad. Adrian Del Caro y Christopher Janaway): se corrigió título, autores, ISBN y año, y se quitó la sinopsis del otro libro.

**Portadas:** se revisaron las 979. Ninguna falta; 71 miden menos de 400 px de ancho. OpenLibrary (por ISBN o título y autor exactos) dio 59 candidatas, pero casi todas del mismo tamaño o más chicas: ninguna era claramente mejor, no se usó ninguna. Google Books respondió «cuota diaria agotada». De las 36 que son EPUB se sacó la portada de adentro: 9 más grandes, y vistas una por una solo 3 eran la misma obra y mejores: E6E5879B (333 → 1501 px), 6BCCC1BA (330 → 520 px, la de su edición) y 36F0CED1 (la portada correcta de Parerga). Las otras 6 eran portadillas de texto o de otro diseño. Se escribieron en `cover.jpg` como la app (JPEG 0.88) con su `metadata.opf`.

**Datos agregados (OpenLibrary por ISBN, solo si el ISBN del registro coincide):** 13 editoriales y 14 años en 20 libros (más los de los 18 de arriba: 8 editoriales, 7 años, 7 ISBN). Se descartó 34587FD9 porque su ISBN es de un audiolibro (Brilliance Audio). Sinopsis y géneros: OpenLibrary no tiene nada para los ISBN nuevos y Google no respondió.

**Origen corregido (`MetadataCleaner`, prueba `testConverterAndJobTitleAreNotAuthors`):** el programa que convirtió el archivo («Zamzar», «calibre», «Microsoft Word»…) ya no queda como autor, y el cargo pegado al nombre («… Assistant Professor Of Linguistics …») se quita.

**Queda sin resolver:** 62 portadas chicas sin una mejor segura (los PDF no se re-renderizaron: su primera página escaneada casi siempre se ve peor que la portada actual); portadas genéricas de Calibre no se detectaron a máquina; 132 sin editorial y 50 sin fecha; A3, A4, A6 y A10 sin editorial ni año seguros; los dos «Poor Charlie's Almanack» (A6748613, 93465816) y los dos de Roald Dahl (B7435318, 69E3D0B9) son repetidos que decide Fer.

**Repetidos juntados (Fer, 14 dic 2026: «Sí, junta los dos pares»):** como `LibraryStore.merge` (datos con `DuplicateFinder.merged`, lápida `_deleted` y `merged_into` en el nodo `C0FFEE14-…`). Los dos pares eran el mismo PDF (mismo tamaño y páginas), así que no hubo formato que pasar; la carpeta sobrante fue a `.lectora/borrados/<id>/` (recuperable). Respaldo en `/tmp/limpieza-respaldo/fusion/`.

- «Poor Charlie's Almanack»: se queda A6748613; 93465816 juntado en él. Sigue aparte 449F6D9E (EPUB de Stripe Press, 2023), que es otra edición.
- «Roald Dahl's Book of Ghost Stories»: se queda 69E3D0B9 (con ISBN, editorial, sinopsis y géneros); B7435318 juntado en él.

Releído con LectoraCore: 977 libros vivos; 93465816 y B7435318 ya no salen.
- Tercera copia (Fer: «Sí, júntala también»): A6748613 se juntó en 449F6D9E, que se queda por tener mejores datos (Stripe Press 2023, ISBN 9781578643660, sinopsis, géneros, portada grande) y ya traía EPUB, AZW3 y el mismo PDF (byte por byte). El PDF repetido va a `.lectora/borrados/A6748613-…/`; la carpeta «Zamzar» desapareció. Respaldo en `/tmp/limpieza-respaldo/fusion-2/`. Releído: 976 libros vivos.
