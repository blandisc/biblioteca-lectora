# Gabinete · EPUB, lectura rápida y experiencia al leer

Revisión de 1c037ae. Pruebas locales en Mac sobre el código Swift y las funciones JavaScript del lector, con entradas controladas. Falta validar en WebKit y en iPhone. Se incluyen recetas reproducibles al final.

## 1. La palabra elegida puede quedar atrás

**Reproducido en Swift.** En el modo por frases, elegir «azul» después de diez espacios en «Sol          azul mar. Fin.» abre «Fin.». El resultado esperado es «Sol azul mar.». En un EPUB, el espacio repetido puede venir de la sangría del archivo aunque la página muestre un solo espacio.

En Packages/LectoraCore/Sources/LectoraCore/Guided/Slit.swift, líneas 96–116 y 170–179, las frases juntan palabras con un espacio. El inicio se calcula con la posición del libro original, pero el final se deduce de la longitud del texto reducido. ReaderView.swift 464–470 usa el mismo cálculo para remarcar. Conservar el inicio y el final originales en unidades UTF-16 por frase. Verificar selección, resaltado y regreso con espacios, tabulaciones, acentos y caracteres de dos unidades, tanto por frase como por palabra.

## 2. Una estrella del libro puede abrir la nota equivocada

**Reproducido por componentes.** El extractor de App/Resources/Reader/reader.js 695–735 conserva una estrella ornamental ✦ y agrega otra por la nota. Recibimos dos estrellas y una sola nota. Slit.swift 29–39 cuenta ambas como llamadas. SlitScreen.swift 668–672 asignaría la nota al adorno y la llamada verdadera quedaría vacía. La prueba usa un recorrido de nodos simulado. La interacción por toque queda por comprobar.

Enviar la posición exacta de cada llamada junto con su contenido. Verificar un capítulo con estrellas de imprenta, dos notas seguidas y una ilustración al comienzo. Esta última tampoco recibió señal en la prueba, porque el extractor exige haber empezado a leer texto.

## 3. El tiempo restante se recalcula leyendo todo el capítulo

**Medición de Swift optimizado en Mac.** SlitScreen.swift 545–550 pide los minutos restantes al dibujar el avance. Slit.swift 220–225 recalcula el ritmo sobre todo el capítulo y después vuelve a recorrer lo pendiente. Coste medio de diez consultas al principio de un capítulo sintético, a 250 palabras por minuto.

| Palabras | Preparar palabras y ritmo | Una consulta de tiempo restante |
|---:|---:|---:|
| 1 000 | 2,1 ms | 0,60 ms |
| 10 000 | 18,6 ms | 6,25 ms |
| 50 000 | 86,8 ms | 31,35 ms |

El caso extremo excede por sí solo los 16,7 ms de un cuadro a 60 Hz. Es una medición del cálculo aislado. Falta medir los cuadros de la pantalla real. Preparar sumas de tiempo restante al cambiar capítulo, velocidad o unidad y leerlas por índice. Comparar todas las posiciones con el cálculo actual para no alterar los redondeos.

## 4. Un retraso puede parecer el final del libro

**Hipótesis por inspección.** reader.js 1523–1536 espera hasta 1,5 segundos por el capítulo siguiente. Si la vista sigue en el anterior, devuelve un resultado vacío. ReaderController.swift 338–348 también devuelve vacío por error y SlitScreen.swift 643–652 sale del modo de lectura en ambos casos. Probar capítulo lento, capítulo solo de imágenes y final real. Ante error debe conservarse la posición y poder volver a intentar.

## Prueba de aceptación entre Mac y iPhone

1. Usar un Gabinete de prueba aislado y un EPUB con índice, ilustración tardía, nota y párrafo de espacios repetidos. Registrar versión, dispositivo y texto de referencia.
2. En Mac seleccionar «azul», cambiar de frase a palabra, pausar, abrir la nota y volver al libro. Verificar que la palabra quede visible y la llamada corresponda a la nota.
3. Guardar un subrayado, cerrar y abrir en el iPhone tras sincronizar. Comparar fragmento y capítulo, porque el número de página varía con la letra. Repetir en sentido contrario.
4. Desconectar solo el entorno de prueba, editar una nota en ambos equipos, reconectar y comprobar que ambas ediciones sean recuperables. Repetir con la app en segundo plano.
5. Con VoiceOver, letra máxima, movimiento reducido y orientación horizontal comprobar que se anuncien controles y progreso, se pueda pausar y salir, y ninguna palabra pierda el foco. En Duo simulado repetir al plegar. Registrar fallos por separado de los equipos físicos.

## Reproducción desde la raíz del proyecto

Primero, cálculo Swift aislado con optimización. El programa crea y retira sus propios archivos temporales.

```sh
cd Packages/LectoraCore; D=$(mktemp -d); cat > $D/main.swift <<'SW'
import Foundation
let book = "Sol          azul mar. Fin."
let chunks = Slit.chunks(book, unit:.phrase)
print(chunks.map{$0.text})
let selected = Slit.startIndex(atOffset:13, in:chunks,selection:true)
print(selected,chunks[selected].text)
let symbols = Slit.chunks("Parte\n✦\nMás\n✦\nFin",unit:.word)
print(symbols.indices.compactMap { Slit.noteIndex(at:$0,in:symbols) })
for n in [200,2000,10000] {
 let t=String(repeating:"En el jardín había árboles. ", count:n)
 let before=Date()
 let c=Slit.chunks(t,unit:.word)
 let s=Slit.pacing(c,wordsPerMinute:250)
 let prepared = Date().timeIntervalSince(before)
 let start = Date()
 let sums=(0..<10).map { Slit.minutesLeft(after:$0,in:c,wordsPerMinute:250) }
 print(c.count,s,prepared,Date().timeIntervalSince(start)/10,sums.first!)
}
SW
swiftc -O Sources/LectoraCore/Guided/Slit.swift "$D/main.swift" -o "$D/check" && "$D/check"; unlink "$D/main.swift"; unlink "$D/check"; rmdir "$D"
```

Después, extractor del lector con nodos sintéticos. La tercera entrada explora estilos dentro del cuerpo. Su presencia en un EPUB real depende del procesamiento previo del libro.

```sh
node <<'JS'
const r=require('fs').readFileSync('App/Resources/Reader/reader.js','utf8')
const NodeFilter={SHOW_TEXT:4,SHOW_ELEMENT:1}, Node={ELEMENT_NODE:1}
const elem=(tagName,textContent)=>({nodeType:1,tagName,textContent,contains:()=>false})
const t=data=>({nodeType:3,data})
const parse=eval(r.slice(r.indexOf('const slitBlocks'),r.indexOf('const slitOffsetOf'))+';slitTextOf')
for(const nodes of [[t('Parte ✦ Más'),elem('ASIDE','Nota real'),t('Fin')],[elem('FIGURE','Inicio ilustrado'),t('Texto')],[t('A'),elem('STYLE','p { color: blue; }'),t('p { color: blue; }'),t('B')]]){
 const d={createTreeWalker:()=>({nextNode:()=>nodes.shift()})}
 const {text,notes}=parse({startContainer:{ownerDocument:d},intersectsNode:()=>true})
 console.log(JSON.stringify({text,notes}))
}
JS
```
