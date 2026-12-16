// Puente entre foliate-js y la app nativa.
// La app llama a `window.lectora.*` y recibe eventos por `webkit.messageHandlers.lectora`.
import { makeBook } from './foliate/view.js'
import { collapse, compare } from './foliate/epubcfi.js'

const post = (type, payload = {}) =>
    window.webkit?.messageHandlers?.lectora?.postMessage({ type, ...payload })

const defaultStyle = {
    // Aire entre renglones, igual en todos los libros: el estilo del libro no le gana.
    lineHeight: 1.45,
    justify: true,
    hyphenate: true,
    fontFamily: 'Literata, Charter, Georgia, serif',
    maxInlineSize: 720,
    // Tamaño de letra relativo (1 = el del libro).
    fontScale: 1,
    // Colores del tema de la app (claro u oscuro). null = los del libro.
    textColor: null,
    linkColor: null,
    // «paginated» (de página en página) o «scrolled» (continuo, hacia abajo).
    flow: 'paginated',
    // En el iPhone la página se dobla como hoja (lo hace la app): aquí no se arrastra.
    curl: false,
    // Aire arriba y abajo de la página (px), para que el capítulo y el pie
    // queden sobre papel limpio y nunca encima del texto. Lo manda la app.
    margin: 48,
}

const getColorCSS = ({ textColor, linkColor }) => !textColor ? '' : `
    html, body { color: ${textColor} !important; background: transparent !important; }
    body *:not(a) { color: inherit !important; background-color: transparent !important; }
    a, a * { color: ${linkColor ?? textColor} !important; }
`

// En continuo, un separador «—— 24 ——» donde empieza cada página del libro.
// Va antes de un párrafo (nunca cruza el texto) y se dibuja con CSS sobre un
// atributo: no se agregan nodos al libro, así los CFI (subrayados, marcadores,
// posición) siguen apuntando al mismo lugar.
const pageMarkCSS = ({ flow, textColor }) => {
    if (flow !== 'scrolled') return ''
    const ink = textColor ? `${textColor}a6` : 'rgba(128, 128, 128, 0.8)'
    const line = textColor ? `${textColor}38` : 'rgba(128, 128, 128, 0.3)'
    return `[data-gabinete-page]::before {
        content: attr(data-gabinete-page) !important;
        display: block !important; text-align: center !important; text-indent: 0 !important;
        font: 500 0.75rem/1 -apple-system, system-ui, sans-serif !important;
        letter-spacing: 0.04em; color: ${ink} !important; margin: 1.6em 0 !important;
        background: linear-gradient(${line}, ${line}) left center / calc(50% - 2.2em) 1px no-repeat,
                    linear-gradient(${line}, ${line}) right center / calc(50% - 2.2em) 1px no-repeat !important;
    }
    body:not([data-gabinete-last])::after {
        content: 'Jala para el siguiente capítulo' !important;
        display: block !important; text-align: center !important; text-indent: 0 !important;
        font: 500 0.75rem/1 -apple-system, system-ui, sans-serif !important;
        letter-spacing: 0.04em; color: ${ink} !important; margin: 2.4em 0 6em !important;
        background: linear-gradient(${line}, ${line}) left center / calc(50% - 9em) 1px no-repeat,
                    linear-gradient(${line}, ${line}) right center / calc(50% - 9em) 1px no-repeat !important;
    }`
}

// En continuo, la marca «—— 24 ——» va donde empieza cada pantalla, con el mismo número
// que el pie (27 nov 2026): antes contaba páginas de foliate (2,400 bytes del archivo),
// y el pie decía «Pág. 3» mientras la marca de al lado decía «—— 24 ——». La marca va antes
// de un párrafo y es un atributo, no un nodo: los CFI siguen apuntando al mismo lugar.
// `sizePerPage` queda solo para estimar un libro del que aún no se mide ningún capítulo.
const sizePerPage = 2400
const pageBlocks = doc => [...doc.body.querySelectorAll('p, h1, h2, h3, h4, h5, h6, li, blockquote, pre, figure, dt, dd')]
    .filter(el => !el.parentElement?.closest('p, li, blockquote, pre, figure, dt, dd'))
// Dónde cae cada pantalla del capítulo: se mide con el capítulo ya acomodado y se rehace si
// cambia la letra, el margen o el tamaño. Devuelve si movió el texto (para volver a donde ibas).
const markScreens = (doc, index) => {
    const renderer = view?.renderer
    if (!doc?.body || !renderer) return false
    const layout = renderer.scrolled ? layoutKey() : ''
    let shifted = false
    if (doc.body.dataset.gabineteScreens !== layout) {
        doc.body.dataset.gabineteScreens = layout
        for (const el of doc.querySelectorAll('[data-gabinete-screen]')) {
            el.removeAttribute('data-gabinete-screen')
            el.removeAttribute('data-gabinete-page')
            shifted = true
        }
        const screen = renderer.size
        if (renderer.scrolled && screen > 0) {
            const origin = doc.documentElement.getBoundingClientRect().top
            const blocks = pageBlocks(doc)
            const tops = blocks.map(el => el.getBoundingClientRect().top - origin)
            // Cada marca empuja lo que sigue: se mide la primera y se suma a las demás.
            let shift = 0, mark = null, page = 0
            blocks.forEach((el, i) => {
                const here = Math.floor((tops[i] + shift) / screen)
                if (i > 0 && here > page) {
                    const before = mark === null ? el.getBoundingClientRect().height : 0
                    el.setAttribute('data-gabinete-screen', String(here))
                    el.setAttribute('data-gabinete-page', '')
                    if (mark === null) mark = Math.max(0, el.getBoundingClientRect().height - before)
                    shift += mark
                    shifted = true
                }
                page = Math.max(page, here)
            })
        }
    }
    // El número: las pantallas de los capítulos de antes más la de aquí (cambia sin mover nada).
    if (renderer.scrolled) {
        const sizes = sectionSizes()
        let before = 0
        for (let i = 0; i < index; i++) before += screensOf(sizes, i)
        for (const el of doc.querySelectorAll('[data-gabinete-screen]')) {
            el.setAttribute('data-gabinete-page', String(before + Number(el.dataset.gabineteScreen) + 1))
        }
    }
    return shifted
}

const getCSS = ({ lineHeight, justify, hyphenate, fontFamily, fontScale, flow, scrollTop, bookDesign, ink, ...colors }) => `
    html {
        color-scheme: light dark; font-size: ${Math.round(fontScale * 100)}% !important;
        /* Sin esto, WebKit en el iPhone agranda la letra en continuo (la página es
           larguísima y la «ajusta»): la letra debe ser la misma en los dos modos. */
        -webkit-text-size-adjust: 100% !important; text-size-adjust: 100% !important;
    }
    ${getColorCSS(colors)}
    ${pageMarkCSS({ flow, textColor: colors.textColor })}
    ${chapterCSS(colors)}
    ${bookDesign ? '' : `body { font-family: ${fontFamily} !important; }`}
    ${ink ? 'body { -webkit-text-stroke: 0.25px currentColor; }' : ''}
    /* Lo que eliges es del mismo color que el subrayado que deja (antes azul y luego verde, 3 dic 2026). */
    ::selection { background-color: color-mix(in srgb, ${colors.linkColor ?? 'currentColor'} 26%, transparent); }
    ${flow === 'scrolled' && scrollTop ? `body { padding-top: ${scrollTop}px !important; }` : ''}
    /* «Respetar el diseño del libro» (ES1): su letra y su aire se quedan; los colores, los nuestros. */
    ${bookDesign ? '' : `body *:not(code):not(pre):not(kbd):not(samp) { font-family: inherit !important; }
    /* El aire entre renglones es el nuestro aunque el libro ponga el suyo con
       «!important» en sus clases (p.normal…): el #id de mentira le gana a cualquier clase. */
    :root :is(p, li, blockquote, dd):not(#lectora-even) {
        line-height: ${lineHeight} !important;
    }`}
    p, li, blockquote, dd {
        text-align: ${justify ? 'justify' : 'start'};
        -webkit-hyphens: ${hyphenate ? 'auto' : 'manual'};
        hyphens: ${hyphenate ? 'auto' : 'manual'};
        -webkit-hyphenate-limit-before: 3;
        -webkit-hyphenate-limit-after: 2;
        -webkit-hyphenate-limit-lines: 2;
        hanging-punctuation: allow-end last;
        widows: 2;
    }
    /* Un título que abre el archivo sin ser el de capítulo (ese lleva su propio aire) empieza en el
       margen, como la página de al lado: con el margen de WebKit la izquierda empezaba 20 pt más abajo
       (ronda 6, B16). */
    body > :is(h1, h2, h3, h4, h5, h6):first-child:not([data-gabinete-chapter]),
    body > :first-child > :is(h1, h2, h3, h4, h5, h6):first-child:not([data-gabinete-chapter]) {
        margin-top: 0 !important;
    }
    [align="left"] { text-align: left; }
    [align="right"] { text-align: right; }
    [align="center"] { text-align: center; }
    [align="justify"] { text-align: justify; }
    pre { white-space: pre-wrap !important; }
`

let view = null
let style = { ...defaultStyle }
// El verde de lo tuyo (subrayados, notas, marcador) llega siempre de la app (Theme.Green):
// aquí no se escribe ningún color.
const highlightColor = () => style.linkColor ?? 'currentColor'

// Subrayados: CFI de rango. Se dibujan como un trazo de lápiz bajo el texto.
const highlights = new Set()
let lastSelection = null
let annotationTapped = false

const SVG_NS = 'http://www.w3.org/2000/svg'
const pencil = (rects, { color = highlightColor() } = {}) => {
    const g = document.createElementNS(SVG_NS, 'g')
    g.setAttribute('fill', 'none')
    g.setAttribute('stroke', color)
    g.setAttribute('stroke-width', '1.6')
    g.setAttribute('stroke-linecap', 'round')
    for (const { left, right, bottom } of rects) {
        const w = right - left
        if (w < 2) continue
        const y = bottom + 1
        const path = document.createElementNS(SVG_NS, 'path')
        // Un trazo apenas irregular, como hecho a mano.
        path.setAttribute('pathLength', '1')
        path.dataset.width = String(w)
        path.setAttribute('d', `M${left + 1} ${y + 0.6} C ${left + w * 0.25} ${y - 0.8}, ${left + w * 0.5} ${y + 1}, `
            + `${left + w * 0.72} ${y - 0.2} S ${right - w * 0.06} ${y + 0.4}, ${right - 1} ${y - 0.5}`)
        g.append(path)
    }
    return g
}

// Pasar de página deslizando (la página sigue al dedo y se acomoda sola),
// salvo que el sistema pida reducir el movimiento.
const reducedMotion = window.matchMedia?.('(prefers-reduced-motion: reduce)')

const applyStyle = () => {
    const renderer = view?.renderer
    if (!renderer) return
    // Cuántas columnas caben a lo más (la Mac pide una, centrada): antes del ancho, que es el que vuelve a acomodar.
    if (style.columns && renderer.getAttribute('max-column-count') !== String(style.columns)) {
        renderer.setAttribute('max-column-count', String(style.columns))
    }
    // El pliego (iPhone, 27 nov 2026): la app dice el aire de cada lado (lo que ocupa el sistema),
    // el lomo y el renglón en letras. La caja del libro queda centrada en la ventana (en el Duo
    // abierto, su lomo cae en el pliegue), el renglón mide unas 68 letras de la letra que elegiste
    // (`measureEms`) y cada página deja medio lomo a cada lado: margen igual en todo iPhone.
    if (style.pageGap) {
        const em = 16 * (style.fontScale ?? 1)
        style.maxInlineSize = Math.round(style.measureEms * (style.measureShare ?? 1) * em) + (style.flow === 'scrolled' ? 0 : style.pageGap)
        document.body.style.boxSizing = 'border-box'
        document.body.style.padding = `${style.sideTop ?? 0}px ${style.sideTrailing ?? 0}px ${style.sideBottom ?? 0}px ${style.sideLeading ?? 0}px`
        if (renderer.getAttribute('gap') !== '0%') renderer.setAttribute('gap', '0%')
        if (renderer.getAttribute('page-gap') !== String(style.pageGap)) renderer.setAttribute('page-gap', String(style.pageGap))
    }
    // «Ancho del texto: Angosto» (AN1) acorta el renglón; en el pliego ya va en `measureEms`.
    const inline = style.pageGap ? style.maxInlineSize : Math.round(style.maxInlineSize * (style.measureShare ?? 1))
    renderer.setAttribute('max-inline-size', `${inline}px`)
    // Margen del texto fijo en puntos (no un porcentaje del ancho), igual en páginas y
    // en continuo y en cualquier iPhone. foliate lo pide como fracción: en páginas el
    // margen es la fracción del ancho; en continuo, fracción ÷ (1 − fracción).
    if (style.textMargin && !style.pageGap) {
        const m = style.textMargin / Math.max(window.innerWidth, 1)
        const g = style.flow === 'scrolled' ? m / (1 + m) : m
        const gap = `${(g * 100).toFixed(4)}%`
        if (renderer.getAttribute('gap') !== gap) {
            renderer.setAttribute('gap', gap)
            renderer.render?.()
        }
    }
    renderer.toggleAttribute('animated', !reducedMotion?.matches && !style.ink)
    renderer.toggleAttribute('no-drag', !!style.curl)
    // Arriba poco (el capítulo es chico), abajo más (el pie y el contador).
    const margin = `${style.margin}px`
    const bottom = `${style.marginBottom ?? style.margin}px`
    if (renderer.getAttribute('margin') !== margin || renderer.style.getPropertyValue('--_margin-bottom') !== bottom) {
        renderer.style.setProperty('--_margin-bottom', bottom)
        renderer.setAttribute('margin', margin)
        renderer.render?.()
    }
    // Cambiar el modo vuelve a paginar todo: solo si de verdad cambió.
    if (renderer.getAttribute('flow') !== style.flow) renderer.setAttribute('flow', style.flow)
    renderer.setStyles?.(getCSS(style))
}
reducedMotion?.addEventListener?.('change', applyStyle)
// El margen en puntos depende del ancho: al girar se recalcula.
window.addEventListener('resize', applyStyle)

// En continuo, foliate muestra un capítulo a la vez. Pasar al vecino se siente como «jalar para
// actualizar»: en la orilla sigues jalando, abajo aparece «Siguiente capítulo» y se va llenando
// (la app lo dibuja, `pull`); al llenarse, la app da un toque en la mano y, un instante después,
// pasa (al siguiente desde su principio; al anterior desde su final). Antes había que jalar dos
// veces, y el paso automático al llegar al final se trababa a media inercia (5 dic 2026).
const pullThreshold = 72
const pullSettle = 220
// Lo que tarda el aviso en irse (`Theme.Motion.ringFill`, 0.3 s).
const pullFade = 300
let selecting = false
let crossing = false
let pullShown = 0
// El nombre del capítulo al que vas, para el aviso: el primer renglón del índice de esa sección.
let sectionLabels = null
const neighborTitle = dir => {
    const book = view?.book
    if (!book?.sections || !dir) return null
    if (!sectionLabels) {
        sectionLabels = new Map()
        for (const item of flattenTOC(book.toc ?? [])) {
            const id = item.href && book.splitTOCHref ? book.splitTOCHref(item.href)?.[0] : null
            if (id != null && item.label && !sectionLabels.has(id)) sectionLabels.set(id, item.label)
        }
    }
    let index = view.lastLocation?.section?.current
    if (index == null) return null
    for (index += dir; index >= 0 && index < book.sections.length; index += dir)
        if (book.sections[index]?.linear !== 'no') return sectionLabels.get(book.sections[index].id) ?? null
    return null
}
const showPull = (dir, progress) => {
    const value = Math.round(Math.min(1, Math.max(0, progress)) * 20) / 20
    if (value === pullShown && dir === lastPullDir) return
    const title = dir && dir !== lastPullDir ? neighborTitle(dir) : undefined
    pullShown = value; lastPullDir = dir
    post('pull', title === undefined ? { dir, progress: value } : { dir, progress: value, title })
}
let lastPullDir = 0
const cross = dir => {
    if (crossing || selecting) return
    crossing = true
    fingerPull = 0; lastY = null
    post('pull', { dir, progress: 1, ready: true })
    // Si foliate no contesta, el lector no se queda trabado ni con el aviso pegado.
    const release = setTimeout(() => { crossing = false; fingerPull = 0; showPull(0, 0) }, 1500)
    // El aviso se va ANTES de que entre el capítulo nuevo: antes se desvanecía encima de sus primeros
    // renglones (Fer, 13 dic 2026: «la animación se sobrepone a ciertos contenidos y lo rompe»).
    setTimeout(() => showPull(0, 0), pullSettle)
    setTimeout(() => {
        const renderer = view?.renderer
        const go = dir > 0 ? (renderer?.nextSection?.() ?? view.next()) : (renderer?.prevSectionEnd?.() ?? view.prev())
        Promise.resolve(go).finally(() => {
            clearTimeout(release); crossing = false; fingerPull = 0; lastY = null
        })
    }, pullSettle + pullFade)
}
// Arriba cuenta también el rebote: ahí `start` mide lo estirado y no es 0.
// Un capítulo que cabe entero toca las dos orillas: decide hacia dónde va el dedo (`toward`).
const atEdge = (renderer, toward = 1) => {
    const over = renderer.overscroll ?? 0
    const top = over < 0 || renderer.start <= 2
    const bottom = over > 0 || renderer.viewSize - renderer.end <= 2
    return top && bottom ? (toward < 0 ? -1 : 1) : top ? -1 : bottom ? 1 : 0
}
// Cuánto jalas pasada la orilla: el rebote de iOS o, si no rebota, lo que avanza el dedo (con
// resistencia: la mitad).
const pullOf = (renderer, finger) => {
    const over = renderer.overscroll ?? 0
    return Math.abs(over) > Math.abs(finger) ? over : finger
}
let watchingBounce = null
let fingerPull = 0
let lastY = null
const follow = renderer => {
    if (crossing || !renderer?.scrolled) return
    const pull = pullOf(renderer, fingerPull)
    const dir = pull > 0 ? 1 : pull < 0 ? -1 : 0
    // Hacia arriba solo si hay capítulo antes; hacia abajo, si hay después.
    const progress = Math.abs(pull) / pullThreshold
    showPull(dir, dir ? progress : 0)
    if (dir && progress >= 1) cross(dir)
}
const watchBounce = renderer => {
    if (!renderer || watchingBounce === renderer) return
    watchingBounce = renderer
    renderer.addEventListener('scroll', () => follow(renderer))
}
const watchPull = doc => {
    let edgeY = null, edge = 0
    watchBounce(view?.renderer)
    doc.addEventListener('wheel', touched, { passive: true })
    doc.addEventListener('touchstart', event => {
        touched()
        const renderer = view?.renderer
        edgeY = null; edge = 0; fingerPull = 0; lastY = event.touches[0]?.screenY ?? null
        if (!renderer?.scrolled || event.touches.length > 1) return
        edge = atEdge(renderer)
        if (edge) edgeY = event.touches[0].screenY
    }, { passive: true })
    doc.addEventListener('touchmove', event => {
        const renderer = view?.renderer
        if (!renderer?.scrolled || event.touches.length > 1) return
        const y = event.touches[0].screenY
        const now = atEdge(renderer, lastY == null ? 1 : (lastY > y ? 1 : lastY < y ? -1 : edge || 1))
        lastY = y
        if (now && now !== edge) { edge = now; edgeY = event.touches[0].screenY }
        else if (!now) { edge = 0; edgeY = null; fingerPull = 0 }
        if (edgeY != null) {
            const dy = (edgeY - event.touches[0].screenY) / 2
            fingerPull = edge > 0 ? Math.max(0, dy) : Math.min(0, dy)
        }
        follow(renderer)
    }, { passive: true })
    const end = () => {
        edgeY = null; edge = 0; fingerPull = 0
        if (!crossing) showPull(0, 0)
    }
    doc.addEventListener('touchend', end, { passive: true })
    doc.addEventListener('touchcancel', end, { passive: true })
}

// Texto del rango sin los títulos (h1–h6): «Capítulo primero» no es parte de la frase.
// Si la página solo tiene un título, se usa el título.
const proseOf = range => {
    if (!range) return ''
    const fragment = range.cloneContents()
    const headings = fragment.querySelectorAll?.('h1, h2, h3, h4, h5, h6') ?? []
    const all = fragment.textContent ?? ''
    headings.forEach(heading => heading.remove())
    const prose = fragment.textContent ?? ''
    return prose.trim() ? prose : all
}

// Primeras palabras de la página, cortadas en una palabra completa.
const excerptOf = range => {
    const text = proseOf(range).replace(/\s+/g, ' ').trim()
    if (!text) return null
    if (text.length <= 160) return text
    return text.slice(0, 160).replace(/\s+\S*$/, '') + '…'
}

// Palabras de la página (para las sesiones de lectura).
const segmenter = typeof Intl.Segmenter === 'function' ? new Intl.Segmenter(undefined, { granularity: 'word' }) : null
const wordsOf = range => wordsOfText(range?.toString() ?? '')
const wordsOfText = text => {
    if (!text.trim()) return 0
    if (!segmenter) return text.trim().split(/\s+/).length
    let count = 0
    for (const part of segmenter.segment(text)) if (part.isWordLike) count++
    return count
}

// Palabras que faltan para terminar el capítulo (el archivo del libro en que
// estás): lo que queda después de la página, con la proporción de palabras por
// letra del capítulo (se cuenta una vez por capítulo, no en cada página).
const chapterText = new WeakMap()
const chapterOf = doc => {
    let known = chapterText.get(doc)
    if (!known) {
        const all = doc.body.textContent ?? ''
        known = { length: all.length, rate: all.length ? wordsOfText(all) / all.length : 0 }
        chapterText.set(doc, known)
    }
    return known
}
const chapterLeftOf = range => {
    const doc = range?.endContainer?.ownerDocument
    if (!doc?.body) return null
    const { length, rate } = chapterOf(doc)
    try {
        const rest = doc.createRange()
        rest.setStart(range.endContainer, range.endOffset)
        rest.setEnd(doc.body, doc.body.childNodes.length)
        const left = rest.toString().length
        return { words: Math.round(left * rate), done: length ? 1 - left / length : null, rate }
    } catch { return null }
}
// Palabras que faltan para terminar el libro, mientras no hay sesiones tuyas con qué
// calcularlo: las ubicaciones de foliate que quedan (~1,500 letras cada una) con la
// proporción de palabras por letra de este capítulo.
const lettersPerLocation = 1500
const bookLeftOf = (location, chapter) => {
    if (!chapter?.rate || location?.total == null || location?.current == null) return null
    return Math.round(Math.max(0, location.total - location.current - 1) * lettersPerLocation * chapter.rate)
}

// Inicio de capítulo como en un libro bien editado: el primer título del archivo
// (si abre el capítulo) va centrado, en cursiva y con un adorno, y el primer
// párrafo empieza con letra capital. Se marca con atributos y se dibuja con CSS:
// no se agregan nodos, así los CFI siguen apuntando al mismo lugar.
const isTitleLike = el => /^H[1-6]$/.test(el.tagName)
    || /tit|cap|chap|head/i.test(`${el.className} ${el.parentElement?.className ?? ''}`)
const markChapter = doc => {
    // Los primeros renglones cortos antes del primer párrafo de verdad son el
    // título (en muchos libros es un <p class="titulo">, no un <h1>).
    const titles = []
    let first = null
    for (const el of doc.body.querySelectorAll('h1, h2, h3, h4, h5, h6, p')) {
        if (el.parentElement?.closest('p, li, blockquote, figure')) continue
        const length = el.textContent?.trim().length ?? 0
        if (!length) continue
        if (length > 80) { first = el; break }
        titles.push(el)
        if (titles.length > 3) return
    }
    if (!first || !titles.length || !titles.some(isTitleLike)) return
    // La cursiva solo donde existe: el árabe o el hebreo inclinados a la fuerza se deforman (UX-1c).
    const upright = el => /[^\P{L}\p{Script=Latin}\p{Script=Greek}\p{Script=Cyrillic}]/u.test(el.textContent)
    titles.forEach((el, i) => el.setAttribute('data-gabinete-chapter',
        [i === 0 ? 'first' : '', i === titles.length - 1 ? 'last' : '', upright(el) ? 'upright' : ''].join(' ').trim()))
    // La capital solo en letras que no se unen y de izquierda a derecha: en árabe o hebreo,
    // apartar la primera letra rompe la palabra y la manda al otro lado (UX-1c).
    const ltr = doc.defaultView?.getComputedStyle(first).direction !== 'rtl'
    if (ltr && /^[«"“¿¡(]?[\p{Script=Latin}\p{Script=Greek}\p{Script=Cyrillic}]/u.test(first.textContent.trim())) {
        first.setAttribute('data-gabinete-drop', '')
    }
}

const chapterCSS = ({ linkColor }) => `
    [data-gabinete-chapter] {
        text-align: center !important; text-indent: 0 !important;
        font-style: italic !important; font-weight: 400 !important;
        font-size: 1.45em !important; line-height: 1.25 !important;
        margin: 0 0 0.3em !important;
    }
    [data-gabinete-chapter~="first"] { margin-top: 1em !important; }
    [data-gabinete-chapter~="upright"] { font-style: normal !important; letter-spacing: 0 !important; }
    [data-gabinete-chapter~="last"] { margin-bottom: 0 !important; padding-bottom: 1.4em !important; }
    [data-gabinete-chapter] * { font-style: inherit !important; font-weight: inherit !important; }
    [data-gabinete-chapter~="last"]::after {
        content: '❦'; display: block; font-style: normal; font-size: 0.75em;
        line-height: 1; margin-top: 0.6em; opacity: 0.5;
    }
    [data-gabinete-drop] { text-indent: 0 !important; }
    [data-gabinete-drop]::first-letter {
        float: left; font-size: 3.3em; line-height: 0.85; font-weight: 500;
        padding: 0.06em 0.08em 0 0; color: ${linkColor ?? 'currentColor'} !important;
    }
`

// El índice del libro en una lista, con la profundidad de cada entrada.
const flattenTOC = (items, depth = 0) => items.flatMap(item => [
    { label: (item.label ?? '').trim(), href: item.href ?? null, depth },
    ...flattenTOC(item.subitems ?? [], depth + 1),
])

// Búsqueda en el libro: una a la vez; la más reciente gana.
let searchToken = 0

// Cómo se llegó a la página: «jump» si fue por el índice, la barra o un enlace.
let navigation = null

// Abrir el libro no es avanzar (UX-1e): la posición se guarda hasta que tú lo mueves
// (pasar la hoja, saltar, deslizar en continuo). Antes, solo abrirlo ya decía «5 % leído».
let moved = false
// Tú moviste el libro desde el último aviso de dónde va (deslizar, pasar página, saltar). Lo que no
// viene de ti (salir de la app, girar, cambiar la letra) no cambia dónde lo dejaste (8 dic 2026).
let pushed = false
// Consultar una nota en la última hoja no termina el libro ni sustituye el punto de lectura.
let visitingNote = false
const userMoved = (note = false) => { moved = true; pushed = true; visitingNote = note }
// Lo que sigue deslizándose el texto después de soltarlo cuenta como tuyo.
const momentumWindow = 3000
// Si cambia el tamaño de la pantalla (salir de la app, girar), lo que se mueva después ya no es tuyo.
window.addEventListener('resize', () => { pushed = false; touchedAt = 0 })
let touchedAt = 0
const touched = () => { touchedAt = Date.now() }

// Páginas de pantalla (UX-1d): «Pág. N de M» cambia con cada hoja y, en continuo, con cada
// pantalla que subes (27 nov 2026: antes contaba páginas de foliate). Cada capítulo ya
// acomodado sabe cuántas pantallas mide; los demás se estiman con las letras por
// pantalla de los que sí. Se vuelve a medir si cambia el modo, la letra, el margen o el tamaño.
let screens = new Map()
let screensLayout = ''
const layoutKey = () => `${style.flow}|${window.innerWidth}x${window.innerHeight}|${style.fontFamily}|${style.fontScale}|${style.margin}|${style.marginBottom}`
const sectionSizes = () => (view?.book?.sections ?? []).map(s => s.linear != 'no' && s.size > 0 ? s.size : 0)
const screensOf = (sizes, index) => {
    if (screens.has(index)) return screens.get(index)
    let size = 0, pages = 0
    for (const [i, n] of screens) { size += sizes[i] ?? 0; pages += n }
    const perScreen = pages && size ? size / pages : sizePerPage
    return sizes[index] ? Math.max(1, Math.round(sizes[index] / perScreen)) : 0
}
// La página de pantalla (desde 1) de un lugar del libro y cuántas tiene en total: la misma
// cuenta en páginas y en continuo. `local` es la pantalla dentro del capítulo, desde 0.
const pageAt = (index, local) => {
    const sizes = sectionSizes()
    let before = 0, total = 0
    sizes.forEach((_, i) => {
        const n = screensOf(sizes, i)
        if (i < index) before += n
        total += n
    })
    const here = screensOf(sizes, index)
    const page = before + Math.min(Math.max(here, 1), local + 1)
    return { page, total: Math.max(total, page) }
}
// Lo mismo para un punto del capítulo dado como fracción (0 a 1): los resultados de buscar.
const pageAtFraction = (index, fraction) =>
    pageAt(index, Math.floor(Math.min(Math.max(fraction, 0), 1) * screensOf(sectionSizes(), index)))
// Cuántas pantallas mide el capítulo que se ve: en páginas, sus hojas; en continuo, su alto
// entre el alto de la pantalla.
const measureScreens = () => {
    const renderer = view?.renderer
    if (!renderer) return
    const layout = layoutKey()
    if (layout !== screensLayout) { screens = new Map(); screensLayout = layout }
    const contents = renderer.getContents?.()?.[0]
    if (!contents) return
    const pages = renderer.scrolled
        ? (renderer.size > 0 ? Math.ceil(renderer.viewSize / renderer.size) : 0)
        : renderer.pages - 2
    if (pages > 0) screens.set(contents.index, pages)
}
// La pantalla de ahora dentro del capítulo (desde 0).
const localScreen = renderer => {
    if (!renderer) return 0
    if (renderer.scrolled) return renderer.size > 0 ? Math.floor(renderer.start / renderer.size) : 0
    return renderer.pages > 2 ? Math.max(0, renderer.page - 1) : 0
}

// Marcadores: la app manda sus CFI y aquí se ve cuáles caen en la página visible.
// Se compara el punto del marcador con el principio y el final de la página, no
// el principio exacto: al cambiar la letra o el área visible, foliate vuelve a
// paginar y la página empieza en otro punto, pero el marcador sigue en ella.
let bookmarkCFIs = []
let pageCFI = null
const isOnPage = cfi => {
    if (!cfi || !pageCFI) return false
    try {
        const point = collapse(cfi)
        return compare(point, collapse(pageCFI)) >= 0 && compare(point, collapse(pageCFI, true)) < 0
    } catch { return false }
}
const postMarks = () => post('marks', { cfis: bookmarkCFIs.filter(isOnPage) })

// Lectura guiada (LG-B): la guía del renglón y la hendidura (HE). La app
// dibuja la penumbra; aquí se encuentran los renglones y se mueve el texto.
let lastRange = null
// Dónde lo dejaste, y solo cambia cuando tú mueves el libro: si el texto se reacomoda solo, se vuelve
// a ese punto exacto y se guarda ese, no lo que quedó a la vista. Al salir de la app iOS cambia el tamaño
// de la pantalla un instante y en continuo cada salida lo regresaba un renglón o dos (8 dic 2026).
let restingCFI = null
// «Volver» pertenece a la pantalla desde la que se arrastró. Al girar, el CFI
// guardado para sincronizar puede señalar otra línea de la página anterior.
let scrubOrigin = null
let guide = null // { top, height, pending } — dónde está la guía, en puntos de la pantalla

// Cuántas páginas se ven a la vez (dos en un pliego: el iPhone Duo abierto y acostado) y
// cuánto mide cada una: la guía va renglón por renglón en una página y luego en la otra.
const visiblePages = renderer => renderer && !renderer.scrolled ? Math.max(1, renderer.heads?.length ?? 1) : 1
// Los renglones que se ven ahora, página por página y de arriba abajo, en puntos de la pantalla.
// Con dos páginas, dos renglones a la misma altura son dos renglones, uno en cada página: antes
// se juntaban en uno y la guía iluminaba los dos a la vez.
const visibleLines = () => {
    const renderer = view?.renderer
    if (!renderer) return []
    const rects = []
    const height = window.innerHeight
    const pages = visiblePages(renderer)
    // Las páginas van dentro de la caja del libro (la app le deja aire a los lados).
    const book = view.getBoundingClientRect()
    const pageWidth = book.width / pages
    for (const { doc } of renderer.getContents()) {
        const frame = doc?.defaultView?.frameElement
        if (!frame || !doc.body) continue
        const box = frame.getBoundingClientRect()
        const walker = doc.createTreeWalker(doc.body, NodeFilter.SHOW_TEXT)
        const range = doc.createRange()
        for (let node = walker.nextNode(); node; node = walker.nextNode()) {
            if (!node.data.trim()) continue
            const parent = node.parentElement?.getBoundingClientRect()
            if (!parent || parent.bottom + box.top < 0 || parent.top + box.top > height
                || parent.right + box.left < 0 || parent.left + box.left > window.innerWidth) continue
            range.selectNodeContents(node)
            for (const r of range.getClientRects()) {
                if (r.width < 1 || r.height < 1) continue
                const top = r.top + box.top, left = r.left + box.left
                if (left < -1 || left + r.width > window.innerWidth + 1 || top < 0 || top + r.height > height) continue
                const page = Math.min(pages - 1, Math.max(0, Math.floor((left + r.width / 2 - book.left) / pageWidth)))
                rects.push({ top, bottom: top + r.height, left: book.left + page * pageWidth,
                             right: book.left + (page + 1) * pageWidth, page })
            }
        }
    }
    rects.sort((a, b) => a.page - b.page || a.top - b.top)
    const lines = []
    for (const r of rects) {
        const last = lines[lines.length - 1]
        if (last && last.page === r.page && r.top < last.bottom - (r.bottom - r.top) / 2) {
            last.top = Math.min(last.top, r.top)
            last.bottom = Math.max(last.bottom, r.bottom)
        } else lines.push({ ...r })
    }
    return lines
}

const postGuide = () => post('guide', guide ? { top: guide.top, height: guide.height, left: guide.left, right: guide.right } : {})

// En continuo el texto sube con una curva corta; la guía se queda quieta.
const glide = delta => new Promise(resolve => {
    const renderer = view?.renderer
    if (!renderer || !delta) return resolve()
    const start = performance.now(), duration = 260
    let moved = 0
    const frame = now => {
        const t = Math.min(1, (now - start) / duration)
        const target = delta * (1 - Math.pow(1 - t, 3))
        renderer.nudge(target - moved)
        moved = target
        t < 1 ? requestAnimationFrame(frame) : resolve()
    }
    requestAnimationFrame(frame)
})

// En páginas: el renglón `index` de la página (o el último si es -1).
const placeOnPage = index => {
    const lines = visibleLines()
    if (!lines.length) { guide = { ...guide, top: null }; return postGuide() }
    const line = lines[index < 0 ? lines.length - 1 : Math.min(index, lines.length - 1)]
    guide = { top: line.top, height: line.bottom - line.top, left: line.left, right: line.right, page: line.page }
    postGuide()
}

// La hendidura: el texto desde donde vas hasta el fin del capítulo.
// Entre un bloque y otro (el título del capítulo y su primera frase, dos párrafos) va un
// salto de renglón: el texto de un rango los pegaba, «Capítulo IEn un lugar…» (UX-8b). Los
// saltos de renglón del código del libro, dentro de un párrafo, cuentan como espacio; un
// <br> sí es salto (hay libros con todo el capítulo en un solo bloque partido con <br>).
// Cada pedazo recuerda dónde empieza, para volver al mismo lugar al cerrar.
const slitBlocks = /^(P|DIV|H[1-6]|LI|BLOCKQUOTE|SECTION|ARTICLE|HEADER|FOOTER|ASIDE|NAV|TR|TD|TH|DT|DD|FIGCAPTION|PRE|TABLE|UL|OL|DL|FIGURE|HR)$/
const blockOf = node => {
    for (let el = node.parentElement; el; el = el.parentElement) {
        if (slitBlocks.test(el.tagName.toUpperCase())) return el
    }
    return null
}
// NP1: una nota al pie, un aparte o una imagen no pasan por la ranura; dejan su seña ✦ en su propio
// bloque. La llamada a la nota (el numerito) se brinca sin seña: cortaría la oración.
const OPS = 'http://www.idpf.org/2007/ops'
const slitNoteKind = el => `${el.getAttributeNS?.(OPS, 'type') ?? ''} ${el.getAttribute?.('epub:type') ?? ''} ${el.getAttribute?.('role') ?? ''}`
const slitSkipped = el => {
    const tag = el.tagName.toUpperCase()
    const kind = slitNoteKind(el)
    if (/noteref/.test(kind) || (tag === 'SUP' && el.querySelector('a'))) return 'quiet'
    if (/footnote|endnote|rearnote|doc-note/.test(kind) || /^(ASIDE|IMG|FIGURE|SVG|PICTURE|VIDEO|AUDIO)$/.test(tag)) return 'marker'
    return null
}
const slitMarker = '\u2726'
// Lo que dice cada seña ✦, en orden, para abrirla al tocarla en pausa.
// Dos señas seguidas son una sola: la nota de la segunda se junta a la de la primera.
const addNote = (notes, el) => { if (notes.length) notes[notes.length - 1] = [notes.at(-1), noteOf(el)].filter(Boolean).join('\n\n') }
const noteOf = el => (el.textContent?.replace(/\s+/g, ' ').trim() || el.getAttribute?.('alt')?.trim() || '')
const slitTextOf = rest => {
    const doc = rest.startContainer.ownerDocument
    const walker = doc.createTreeWalker(doc.body, NodeFilter.SHOW_TEXT | NodeFilter.SHOW_ELEMENT)
    let text = '', block, started = false, skipping = null
    const pieces = [], notes = [], markers = []
    for (let node = walker.nextNode(); node; node = walker.nextNode()) {
        if (skipping?.contains(node)) continue
        skipping = null
        if (!rest.intersectsNode(node)) continue
        if (node.nodeType === Node.ELEMENT_NODE) {
            const skip = slitSkipped(node)
            if (skip) {
                skipping = node
                // La seña va sola, entre dos saltos, y nunca dos seguidas.
                if (skip === 'marker' && markers.at(-1) !== text.length - 2) {
                    text += (text.endsWith('\n') ? '' : '\n') + slitMarker + '\n'
                    block = null
                    markers.push(text.length - 2)
                    notes.push(noteOf(node))
                } else if (skip === 'marker') addNote(notes, node)
                continue
            }
            if (started && node.tagName.toUpperCase() === 'BR' && !text.endsWith('\n')) text += '\n'
            continue
        }
        const from = node === rest.startContainer ? rest.startOffset : 0
        const to = node === rest.endContainer ? rest.endOffset : node.data.length
        if (to <= from) continue
        const here = blockOf(node)
        if (started && here !== block && !text.endsWith('\n')) text += '\n'
        started = true
        block = here
        pieces.push({ node, from, start: text.length, length: to - from })
        text += node.data.slice(from, to).replace(/[\n\r\u2028\u2029]/g, ' ')
    }
    return { text, pieces, notes, markers }
}
// Dónde cae un punto del capítulo (nodo y posición) en el texto que se mandó.
const slitOffsetOf = (pieces, node, offset) => {
    const point = node.ownerDocument.createRange()
    point.setStart(node, offset)
    for (const p of pieces) {
        if (p.node === node) return p.start + Math.min(Math.max(0, offset - p.from), p.length)
        if (point.comparePoint(p.node, 0) >= 0) return p.start
    }
    const last = pieces.at(-1)
    return last ? last.start + last.length : 0
}
// El rango del capítulo entre dos posiciones del texto que se mandó.
const slitRangeOf = (from, to) => {
    if (!slitStart) return null
    const { pieces } = slitStart
    const at = offset => {
        const piece = pieces.findLast(p => p.start <= offset) ?? pieces[0]
        return piece && [piece.node, piece.from + Math.min(Math.max(0, offset - piece.start), piece.length)]
    }
    const a = at(from), b = at(to)
    if (!a || !b) return null
    const range = a[0].ownerDocument.createRange()
    range.setStart(...a)
    range.setEnd(...b)
    return range
}
let slitStart = null
// LR1: el capítulo entero, de su principio a su fin, para poder regresar hasta el principio (RE1).
// `start` dice dónde empezar: la palabra elegida si hay, o lo primero de la página que ves.
let pickingStart = false, picked = false
const slitFrom = (range, chosen) => {
    const doc = range?.startContainer?.ownerDocument
    if (!doc?.body) return null
    const contents = view.renderer.getContents().find(c => c.doc === doc)
    const whole = doc.createRange()
    whole.setStart(doc.body, 0)
    whole.setEnd(doc.body, doc.body.childNodes.length)
    const { text, pieces, notes, markers } = slitTextOf(whole)
    slitStart = { doc, index: contents?.index ?? 0, pieces }
    const point = chosen ?? range
    return { text, notes, markers, start: slitOffsetOf(pieces, point.startContainer, point.startOffset), chosen: !!chosen }
}

// Si el rango tiene al menos un renglón con tamaño: foliate no se mueve a uno sin renglones.
const hasLines = range => {
    try { return Array.from(range?.getClientRects?.() ?? []).some(r => r.width > 0 && r.height > 0) } catch { return false }
}

const onRelocate = ({ detail }) => {
    const { fraction, cfi, tocItem, location, range } = detail
    // Lo que leías antes de este cambio: si la letra se reacomodó, se vuelve a eso, no a lo que quedó
    // a la vista después (el libro abría cada vez un poco antes de donde lo dejaste, 8 dic 2026).
    const reading = lastRange?.startContainer?.ownerDocument === range?.startContainer?.ownerDocument ? lastRange : range
    lastRange = range
    // En páginas, al dar vuelta la hoja la guía empieza arriba (o abajo si regresaste).
    if (guide && style.flow !== 'scrolled') {
        const from = guide.pending ?? 0
        requestAnimationFrame(() => placeOnPage(from))
    }
    const chapter = chapterLeftOf(range)
    const renderer = view.renderer
    const contents = renderer?.getContents?.()?.[0]
    const index = contents?.index ?? 0
    // En continuo, si cambió la letra o el tamaño, las marcas de pantalla se rehacen y el texto
    // vuelve a donde ibas; el pie se manda con la vuelta.
    // Solo se vuelve si el pasaje tiene dónde pararse: un rango sin renglones (la letra lo dejó vacío)
    // no mueve nada, no hay vuelta que lo avise y el libro se quedaba en «Abriendo…» (8 dic 2026).
    const back = [reading, range].find(r => hasLines(r))
    const fromReader = pushed
    pushed = false
    if (fromReader) restingCFI = null
    if (renderer?.scrolled && contents?.doc && markScreens(contents.doc, index) && (restingCFI || back)) {
        if (restingCFI) {
            Promise.resolve(view.goTo(restingCFI)).catch(() => {})
            return
        }
        lastRange = back
        Promise.resolve(renderer.scrollToAnchor?.(back)).catch(() => {})
        return
    }
    measureScreens()
    if (contents?.doc) markScreens(contents.doc, index)
    const screen = pageAt(index, localScreen(renderer))
    post('relocate', {
        // foliate da NaN en secciones de dos páginas (0 ÷ 0): no se manda.
        fraction: Number.isFinite(fraction) ? fraction : null,
        cfi: restingCFI ?? cfi,
        chapter: tocItem?.label ?? null,
        chapterHref: tocItem?.href ?? null,
        // La página de pantalla (desde 0, como la ubicación de foliate) y cuántas hay.
        current: screen.page - 1,
        // Si hay página antes o después (para no doblar la hoja en la portada o al final).
        atStart: view.renderer?.atStart ?? false,
        atEnd: view.renderer?.atEnd ?? false,
        total: screen.total,
        excerpt: excerptOf(range),
        words: wordsOf(range),
        chapterLeft: chapter?.words ?? null,
        // Lo leído del capítulo (0 a 1): la rayita bajo el pie en continuo (SC-C).
        chapterDone: chapter?.done ?? null,
        bookLeft: bookLeftOf(location, chapter),
        jumped: navigation === 'jump',
        moved: moved && !visitingNote,
    })
    navigation = null
    pageCFI = cfi
    restingCFI ??= cfi
    postMarks()
}

// Renglones parejos: una letra con otra fuente (ć, ē), una llamada de nota subida o
// unas versalitas no deben separar su renglón de los demás. Lo que va dentro de la
// línea no aporta alto propio; el renglón lo da el párrafo. Se mide una vez por clase.
const evenLines = doc => {
    const seen = new Map()
    for (const el of doc.body?.querySelectorAll('span, a, sup, sub, small, i, em, b, strong') ?? []) {
        const key = `${el.localName}.${el.className}.${el.getAttribute('style') ?? ''}`
        let inline = seen.get(key)
        if (inline === undefined) {
            inline = getComputedStyle(el).display === 'inline'
            seen.set(key, inline)
        }
        if (inline) el.style.setProperty('line-height', '0', 'important')
    }
}

// En continuo, la cinta del marcador se toma con el dedo y se arrastra arriba o abajo: al soltar, el
// marcador pasa al renglón donde quedó (7 dic 2026). Un toque sin arrastrar hace lo de siempre.
const lineAt = (doc, y) => {
    const index = view?.renderer?.getContents?.().find(c => c.doc === doc)?.index
    if (index == null || !doc.caretRangeFromPoint) return null
    const body = doc.body.getBoundingClientRect()
    const lineHeight = parseFloat(doc.defaultView.getComputedStyle(doc.body).lineHeight) || 24
    for (let dy = 0; dy < lineHeight * 6; dy += lineHeight / 4) {
        const caret = doc.caretRangeFromPoint(body.left + 2, y + dy)
        const node = caret?.startContainer
        if (!node || node.nodeType !== 3 || !node.length || !node.textContent.trim()) continue
        const offset = Math.min(caret.startOffset, node.length - 1)
        const range = doc.createRange()
        range.setStart(node, offset)
        range.setEnd(node, offset + 1)
        const block = node.parentElement?.closest('p, li, blockquote, dd, div, h1, h2, h3, h4, h5, h6') ?? doc.body
        const rest = doc.createRange()
        rest.setStart(node, offset)
        rest.setEndAfter(block.lastChild ?? block)
        return { cfi: view.getCFI(index, range), excerpt: rest.toString().replace(/\s+/g, ' ').trim().slice(0, 160) }
    }
    return null
}
const moveBookmarkTo = (from, doc, y) => {
    const line = lineAt(doc, y)
    if (!line || line.cfi === from) return false
    freshBookmark = line.cfi
    post('bookmarkMoved', { from, to: line.cfi, excerpt: line.excerpt })
    return true
}
let draggedBookmark = false
// «Mover» (MK-A): el marcador que va al siguiente renglón que toques.
let movingBookmark = null
// El marcador que se quitó manteniendo el dedo: en vez de recogerse hacia arriba, la cinta cae.
let droppedBookmark = null
// Mientras el dedo tiene la cinta, el texto no se selecciona (Fernando, 7 dic 2026: arrastrarla pintaba de
// azul el libro). Al soltar, todo vuelve a como estaba; seleccionar en otra parte sigue igual.
const holdSelection = (doc, on) => {
    const root = doc.documentElement
    for (const name of ['user-select', '-webkit-user-select', '-webkit-touch-callout'])
        on ? root.style.setProperty(name, 'none', 'important') : root.style.removeProperty(name)
    if (on) doc.getSelection()?.removeAllRanges()
}
const watchBookmarkDrag = doc => {
    let grab = null
    // Medio segundo con el dedo encima, la cinta se levanta. Luego: si la arrastras, se mueve; si la
    // sueltas ahí mismo, se quita (con «Deshacer»). Antes se quitaba al levantarse y ya no se podía
    // mover después de sostenerla (Fernando, 8 dic 2026).
    const release = () => { if (grab) { clearTimeout(grab.timer); holdSelection(doc, false) } grab = null }
    doc.addEventListener('selectstart', event => { if (grab) event.preventDefault() })
    doc.addEventListener('touchstart', event => {
        release()
        grab = null
        if (!view?.renderer?.scrolled || event.touches.length > 1) return
        const t = event.touches[0]
        for (const [value, spot] of bookmarkSpots) {
            if (spot.doc !== doc || !spot.g.isConnected) continue
            // El área de toque es más grande que la cinta: el dedo cubre más que 10 puntos.
            if (Math.abs(t.clientX - spot.x) <= 22 && t.clientY >= spot.y - 12 && t.clientY <= spot.y + spot.h + 12) {
                grab = { value, spot, startY: t.clientY, moving: false }
                // Crece sobre sí misma, no sobre la esquina del dibujo: con el origen en la esquina, al
                // levantarla la cinta brincaba a media pantalla y se salía (Fernando, 9 dic 2026).
                spot.g.style.transformBox = 'fill-box'
                spot.g.style.transformOrigin = 'center'
                grab.timer = setTimeout(() => {
                    if (!grab || grab.moving || grab.value !== value) return
                    grab.pressed = true
                    draggedBookmark = true
                    // Solo la cinta crece, sobre sí misma: con el grupo entero (que lleva el hilo desde la
                    // orilla del texto) el centro quedaba a media línea y la cinta se iba a la derecha,
                    // fuera de la vista (Fernando, 9 dic 2026).
                    const ribbon = spot.g.lastElementChild
                    if (ribbon) { ribbon.style.transition = 'transform 0.15s'; ribbon.style.transform = 'scale(1.25)' }
                    post('bookmarkLift', {})
                }, 500)
                holdSelection(doc, true)
                break
            }
        }
    }, { passive: true })
    doc.addEventListener('touchmove', event => {
        if (!grab) return
        // Nunca sale de la pantalla: se detiene en la orilla de arriba o de abajo.
        // En continuo el capítulo entero es un solo marco: lo que se ve es la ventana de afuera.
        const frame = doc.defaultView.frameElement?.getBoundingClientRect()
        const seen = frame ? -frame.top : 0
        const top = seen - grab.spot.y, bottom = seen + window.innerHeight - grab.spot.y - grab.spot.h
        const dy = Math.min(bottom, Math.max(top, event.touches[0].clientY - grab.startY))
        if (!grab.moving && Math.abs(dy) < 6) return
        grab.moving = true
        clearTimeout(grab.timer)
        event.preventDefault()
        doc.getSelection()?.removeAllRanges()
        grab.dy = dy
        grab.spot.g.style.transition = ''
        grab.spot.g.style.transform = `translateY(${dy}px)`
    }, { passive: false })
    const end = () => {
        if (!grab) return
        const { value, spot, moving, dy, pressed } = grab
        release()
        spot.g.style.transition = ''
        const ribbon = spot.g.lastElementChild
        if (ribbon) { ribbon.style.transition = 'transform 0.15s'; ribbon.style.transform = '' }
        if (!moving) {
            spot.g.style.transform = ''
            // Un toque, corto o sostenido, nunca la quita: junto a la cinta salen «Mover» y «Quitar»
            // (MK-A). Sostenerla y soltarla la quitaba sin preguntar (Fernando, 9 dic 2026).
            draggedBookmark = true
            const frame = doc.defaultView.frameElement?.getBoundingClientRect()
            post('bookmarkTap', { cfi: value, y: (frame?.top ?? 0) + spot.y, h: spot.h })
            return
        }
        draggedBookmark = true
        if (!moveBookmarkTo(value, doc, spot.y + (dy ?? 0))) spot.g.style.transform = ''
    }
    doc.addEventListener('touchend', end, { passive: true })
    doc.addEventListener('touchcancel', () => {
        if (grab) { grab.spot.g.style.transform = ''; if (grab.spot.g.lastElementChild) grab.spot.g.lastElementChild.style.transform = '' }
        release()
    }, { passive: true })
}


// Libros convertidos de un PDF (Fer, 10 dic 2026): cada renglón de la página impresa quedó como un
// párrafo, y se leía como una lista. Si más de la mitad de los párrafos de un capítulo terminan a media
// oración, se enseñan seguidos: el que no termina en punto sigue en el mismo renglón; el que termina
// abre párrafo, salvo que el siguiente empiece en minúscula. Sin tocar el texto: las marcas y el avance
// (que cuentan párrafos) no se mueven.
const sentenceEnd = /[.!?…:;»"”’)\]]$/u
// «Sr.», «etc.», «pág.»: el punto no cierra la oración.
const abbreviation = /(?:^|\s)(?:Sr|Sra|Srta|Dr|Dra|Ud|Uds|etc|pág|cap|núm|vol|St|Mr|Mrs)\.$/iu
const joinBrokenLines = doc => {
    const ps = [...doc.body.querySelectorAll('p')].filter(p => !p.querySelector('img, svg, table'))
    const texts = ps.map(p => p.textContent.replace(/\s+/g, ' ').trim())
    const lines = texts.filter(Boolean)
    if (lines.length < 20) return
    const cut = lines.filter(t => !sentenceEnd.test(t)).length
    if (cut / lines.length < 0.5) return
    // Un poema, una canción o una obra en verso también termina sin punto, pero en renglones cortos y sin
    // palabra a medias: solo se junta si los renglones son largos y casi todos cortan en minúscula, coma o guion.
    const sorted = lines.map(t => t.length).sort((a, b) => a - b)
    if (sorted[Math.floor(sorted.length / 2)] < 45) return
    const midWord = lines.filter(t => /[\p{Ll},\-–]$/u.test(t)).length
    if (midWord / lines.length < 0.4) return
    ps.forEach((p, i) => {
        const text = texts[i]
        if (!text) { p.classList.add('gabinete-gap'); return }
        p.classList.add('gabinete-line')
        const next = texts.slice(i + 1).find(Boolean) ?? ''
        if (sentenceEnd.test(text) && !abbreviation.test(text) && !/^\p{Ll}/u.test(next)) p.classList.add('gabinete-end')
    })
    const css = doc.createElement('style')
    css.textContent = `p.gabinete-line { display: inline; margin: 0; text-indent: 0 }
p.gabinete-line::after { content: " " }
p.gabinete-line.gabinete-end::after { content: "\\A"; white-space: pre; display: block; height: 0.6em }
p.gabinete-gap { display: block; height: 1em; margin: 0 }`
    doc.head.append(css)
    doc.body.dataset.gabineteJoined = '1'
}

// Las imágenes que llegan después de acomodar el capítulo lo alargan: las páginas y sus marcas
// se contaban sin ellas y luego el número brincaba (14 dic 2026). Se piden todas de una vez (una
// «lazy» fuera de la vista no llegaba hasta asomarse) y, cuando llega una tarde, se vuelve a
// acomodar el capítulo desde donde vas: foliate regresa a tu pasaje y las marcas se rehacen.
const settleImages = doc => {
    const late = [...doc.querySelectorAll('img')].filter(img => {
        if (img.loading === 'lazy') img.loading = 'eager'
        return !img.complete
    })
    if (!late.length) return
    let queued = false
    const relayout = () => {
        if (queued) return
        queued = true
        requestAnimationFrame(() => {
            queued = false
            const renderer = view?.renderer
            if (!renderer || renderer.getContents?.()?.[0]?.doc !== doc) return
            delete doc.body.dataset.gabineteScreens
            renderer.render?.()
        })
    }
    for (const img of late) {
        img.addEventListener('load', relayout, { once: true })
        img.addEventListener('error', relayout, { once: true })
    }
}

let pullOutside = false
const onLoad = ({ detail: { doc, index } }) => {
    // El idioma correcto activa la separación silábica en español o inglés.
    if (!doc.documentElement.lang && view.book?.metadata?.language) {
        const lang = view.book.metadata.language
        doc.documentElement.lang = Array.isArray(lang) ? lang[0] : lang
    }
    joinBrokenLines(doc)
    // En el último capítulo no hay siguiente: sin «Jala para el siguiente capítulo».
    const sections = view.book?.sections ?? []
    if (!sections.slice(index + 1).some(section => section?.linear !== 'no')) doc.body?.setAttribute('data-gabinete-last', '')
    watchPull(doc)
    watchBookmarkDrag(doc)
    // Bajo un capítulo corto queda pantalla vacía fuera del capítulo: también ahí se jala.
    if (!pullOutside) { pullOutside = true; watchPull(document) }
    if (!style.bookDesign) evenLines(doc)
    settleImages(doc)
    // Ya acomodado el capítulo (foliate lo pinta justo después de avisar) y antes de ir a
    // donde ibas: las marcas no mueven el texto que estás leyendo.
    queueMicrotask(() => markScreens(doc, index))
    markChapter(doc)
    doc.addEventListener('selectionchange', () => {
        const selection = doc.getSelection()
        const active = !!selection && !selection.isCollapsed
        if (active !== selecting) { selecting = active; post('selecting', { active }) }
        if (!selection || selection.isCollapsed || selection.rangeCount === 0) return
        lastSelection = { doc, index, range: selection.getRangeAt(0).cloneRange() }
    })
    // Captura antes de que foliate navegue. La vuelta y los saltos normales vuelven a guardar.
    doc.addEventListener('click', event => {
        const link = event.target.closest?.('a[href]')
        if (!link || event.defaultPrevented || movingBookmark || draggedBookmark || annotationTapped) return
        const href = link.getAttribute('href')?.trim()
        if (!href || /^[a-z][a-z0-9+.-]*:|^\/\//i.test(href)) return
        navigation = 'jump'
        userMoved(/(?:^|\s)(?:doc-)?noteref(?:\s|$)/.test(slitNoteKind(link)))
    }, true)
    // Los toques se resuelven aquí y no con vistas nativas encima, para que el
    // toque largo llegue al texto y se pueda seleccionar.
    doc.addEventListener('click', event => {
        if (annotationTapped) { annotationTapped = false; return }
        if (draggedBookmark) { draggedBookmark = false; return }
        if (movingBookmark) {
            event.preventDefault()
            const from = movingBookmark
            movingBookmark = null
            if (!moveBookmarkTo(from, doc, event.clientY)) post('bookmarkMoveEnded', {})
            return
        }
        // HR1: «toca desde dónde empezar»: la palabra que tocas es el principio de la hendidura.
        if (pickingStart) {
            // Esperando dónde empezar, el toque nunca pasa la página (antes, fuera del texto, la pasaba).
            event.preventDefault()
            const range = pickedWord(doc, event.clientX, event.clientY)
            if (!range) return
            pickingStart = false
            lastSelection = { doc, index, range }
            picked = true
            post('slitPick', {})
            return
        }
        if (event.defaultPrevented || event.target.closest?.('a')) return
        const selection = doc.getSelection()
        if (selection && !selection.isCollapsed) return
        const frame = doc.defaultView?.frameElement
        const offset = frame?.getBoundingClientRect().left ?? 0
        post('tap', { x: (event.clientX + offset) / window.innerWidth })
    })
}

// HR1: la palabra que tocaste, desde su principio. El punto exacto caía a media palabra («pos» de
// «tiempos») o en el aire entre renglones; ahora se busca el texto más cercano en un radio de
// dedo y se recorre hasta el principio de su palabra (8 dic 2026).
const pickedWord = (doc, x, y) => {
    if (!doc.caretRangeFromPoint) return null
    const offsets = [[0, 0], [0, -8], [0, 8], [-8, 0], [8, 0], [0, -16], [0, 16], [-16, 0], [16, 0]]
    for (const [dx, dy] of offsets) {
        const caret = doc.caretRangeFromPoint(x + dx, y + dy)
        const node = caret?.startContainer
        if (node?.nodeType !== 3 || !/\S/.test(node.data)) continue
        let at = Math.min(caret.startOffset, node.data.length)
        // Justo detrás de una palabra («candor,|»: el dedo tocó su final o su coma), esa palabra; en un
        // espacio entre dos, la que sigue. Antes, tocar el final de una palabra empezaba en la siguiente.
        if (at > 0 && /\S/.test(node.data[at - 1])) {
            while (at > 0 && !/[\p{L}\p{N}]/u.test(node.data[at - 1]) && /\S/.test(node.data[at - 1])) at--
        } else {
            while (at < node.data.length && /\s/.test(node.data[at])) at++
        }
        while (at > 0 && /[\p{L}\p{N}'’-]/u.test(node.data[at - 1])) at--
        const range = doc.createRange()
        range.setStart(node, at)
        range.collapse(true)
        return range
    }
    return null
}

// Un subrayado recién hecho se dibuja solo, como trazo de marcador: renglón por
// renglón, de izquierda a derecha. Los que ya estaban aparecen quietos.
const freshHighlights = new Set()
const drawingPencil = (rects, options) => {
    const g = pencil(rects, options)
    // Rápido, como un marcador de verdad: cada renglón en ≤ 180 ms y todo el trazo en ≤ 360 ms.
    // Antes cada renglón tardaba hasta medio segundo, uno tras otro, y se sentía lento (3 dic 2026).
    const lines = [...g.children]
    const step = lines.length > 1 ? Math.min(60, 180 / (lines.length - 1)) : 0
    lines.forEach((path, i) => {
        const duration = Math.min(180, 90 + Number(path.dataset.width ?? 0) * 0.4)
        path.style.strokeDasharray = '1'
        path.animate([{ strokeDashoffset: 1 }, { strokeDashoffset: 0 }],
            { duration, delay: i * step, easing: 'cubic-bezier(0.25, 1, 0.5, 1)', fill: 'both' })
    })
    return g
}

// Marcador en continuo (MC-E1): un hilo en el aire entre renglones que nace casi
// invisible en la orilla del texto y se vuelve verde hasta el margen, donde se
// dobla en una cinta chica junto al renglón marcado. Va en la capa de los
// subrayados: se mueve con el texto. En páginas no se dibuja (allí la cinta de la
// esquina marca la hoja).
let freshBookmark = null
let threadCount = 0
const drawnBookmarks = new Set()
// Lo dibujado de cada marcador, para que al quitarlo se recoja en vez de desaparecer.
const bookmarkElements = new Map()
// Dónde quedó la cinta de cada marcador (en puntos de su capítulo), para tomarla con el dedo.
const bookmarkSpots = new Map()
const threadAndTab = (doc, range) => (rects, { color, animated, value }) => {
    const g = document.createElementNS(SVG_NS, 'g')
    bookmarkElements.set(value, g)
    const r = rects[0]
    if (!r) return g
    const block = (range.startContainer.nodeType === 3 ? range.startContainer.parentElement : range.startContainer) ?? doc.body
    const lineHeight = parseFloat(doc.defaultView.getComputedStyle(block).lineHeight) || r.height * 1.45
    // La orilla de arriba del renglón: justo en medio del aire con el de antes.
    const y = r.top - (lineHeight - r.height) / 2
    const body = doc.body.getBoundingClientRect()
    const width = doc.documentElement.clientWidth
    const tab = 10, x = (body.right + width) / 2, h = lineHeight * 1.25
    bookmarkSpots.set(value, { doc, g, x, y, h, tab, lineHeight })
    const id = `lectora-thread-${++threadCount}`
    const defs = document.createElementNS(SVG_NS, 'defs')
    const gradient = document.createElementNS(SVG_NS, 'linearGradient')
    gradient.id = id
    for (const [offset, opacity] of [[0, 0], [0.7, 0.55], [1, 1]]) {
        const stop = document.createElementNS(SVG_NS, 'stop')
        stop.setAttribute('offset', String(offset))
        stop.setAttribute('stop-color', color)
        stop.setAttribute('stop-opacity', String(opacity))
        gradient.append(stop)
    }
    defs.append(gradient)
    const thread = document.createElementNS(SVG_NS, 'rect')
    thread.setAttribute('x', String(body.left))
    thread.setAttribute('y', String(y - 0.5))
    thread.setAttribute('width', String(Math.max(0, x - body.left)))
    thread.setAttribute('height', '1')
    thread.setAttribute('fill', `url(#${id})`)
    const ribbon = document.createElementNS(SVG_NS, 'path')
    ribbon.setAttribute('d', `M${x - tab / 2} ${y} H${x + tab / 2} V${y + h} L${x} ${y + h * 0.84} L${x - tab / 2} ${y + h} Z`)
    ribbon.setAttribute('fill', color)
    g.append(defs, thread, ribbon)
    for (const el of [thread, ribbon]) el.style.transformBox = 'fill-box'
    thread.style.transformOrigin = 'right center'
    ribbon.style.transformOrigin = 'center top'
    if (animated) {
        // La cinta cae con un rebote corto y el hilo se dibuja hacia la izquierda.
        ribbon.animate([{ transform: 'scaleY(0)' }, { transform: 'scaleY(1)' }],
            { duration: 360, easing: 'cubic-bezier(0.3, 1.4, 0.5, 1)', fill: 'both' })
        thread.animate([{ transform: 'scaleX(0)', opacity: 0 }, { transform: 'scaleX(1)', opacity: 1 }],
            { duration: 420, delay: 120, easing: 'cubic-bezier(0.33, 1, 0.68, 1)', fill: 'both' })
    }
    return g
}
const syncBookmarkMarks = () => {
    if (!view) return
    const wanted = new Set(style.flow === 'scrolled' ? bookmarkCFIs : [])
    for (const value of [...drawnBookmarks]) {
        if (wanted.has(value)) continue
        drawnBookmarks.delete(value)
        const g = bookmarkElements.get(value)
        bookmarkElements.delete(value)
        const remove = () => { if (!drawnBookmarks.has(value)) view?.deleteAnnotation({ value }).catch?.(() => {}) }
        const [, thread, ribbon] = g?.isConnected ? g.children : []
        // Sin movimiento (Reducir movimiento o modo tinta): se va al instante.
        if (!thread || !ribbon || reducedMotion?.matches || style.ink) { if (droppedBookmark === value) droppedBookmark = null; remove(); continue }
        if (droppedBookmark === value) {
            // Quitado con el dedo: la cinta se suelta y cae, el hilo se apaga.
            droppedBookmark = null
            thread.animate([{ opacity: 1 }, { opacity: 0 }], { duration: 200, fill: 'both' })
            ribbon.animate([{ transform: 'translateY(0)', opacity: 1 }, { transform: 'translateY(48px)', opacity: 0 }],
                { duration: 320, easing: 'cubic-bezier(0.32, 0, 0.67, 0)', fill: 'both' })
                .finished.then(remove, remove)
            continue
        }
        // Al quitarlo, al revés: el hilo se recoge hacia la cinta y la cinta sube.
        thread.animate([{ transform: 'scaleX(1)', opacity: 1 }, { transform: 'scaleX(0)', opacity: 0 }],
            { duration: 280, easing: 'cubic-bezier(0.32, 0, 0.67, 0)', fill: 'both' })
        ribbon.animate([{ transform: 'scaleY(1)' }, { transform: 'scaleY(0)' }],
            { duration: 240, delay: 160, easing: 'cubic-bezier(0.32, 0, 0.67, 0)', fill: 'both' })
            .finished.then(remove, remove)
    }
    for (const value of wanted) {
        if (drawnBookmarks.has(value)) continue
        drawnBookmarks.add(value)
        view.addAnnotation({ value }).catch?.(() => {})
    }
}

const onDrawAnnotation = ({ detail: { draw, annotation, doc, range } }) => {
    if (drawnBookmarks.has(annotation?.value)) {
        const animated = freshBookmark === annotation.value && !reducedMotion?.matches
        if (animated) freshBookmark = null
        draw(threadAndTab(doc, range), { color: highlightColor(), animated, value: annotation.value })
        return
    }
    const animated = freshHighlights.delete(annotation?.value) && !reducedMotion?.matches
    draw(animated ? drawingPencil : pencil, { color: highlightColor() })
}

const onCreateOverlay = () => {
    for (const value of highlights) view.addAnnotation({ value })
    // Los marcadores de continuo también: al abrir el libro aún no había dónde dibujarlos.
    for (const value of style.flow === 'scrolled' ? bookmarkCFIs : []) {
        drawnBookmarks.add(value)
        view.addAnnotation({ value }).catch?.(() => {})
    }
}

const onShowAnnotation = ({ detail: { value } }) => {
    if (drawnBookmarks.has(value)) return
    annotationTapped = true
    post('annotation', { cfi: value })
}

// Datos de un libro para el catálogo (título, autores, serie, ISBN, portada…).
const text = x => {
    if (!x) return null
    if (typeof x === 'string') return x
    if (x.name) return text(x.name)
    const values = Object.values(x)
    return typeof values[0] === 'string' ? values[0] : null
}
const blobToDataURL = blob => new Promise((resolve, reject) => {
    const reader = new FileReader()
    reader.onload = () => resolve(reader.result)
    reader.onerror = () => reject(reader.error)
    reader.readAsDataURL(blob)
})
const findISBN = values => {
    for (const value of values) {
        const match = String(value).replace(/[-\s]/g, '').match(/(97[89]\d{10}|\d{9}[\dXx])(?!\d)/)
        if (match && (/isbn/i.test(value) || match[1].length === 13)) return match[1].toUpperCase()
    }
    return null
}
// El número del tomo, de 0 a 9999. «1e300» o un número negativo se ignoran: igual que en la
// ficha (C5, 26 nov 2026: un tomo gigante cerraba la app en cada arranque).
const seriesIndex = position => {
    const value = parseFloat(position)
    return Number.isFinite(value) && value >= 0 && value <= 9999 ? value : null
}
const extract = async url => {
    const book = await makeBook(url)
    const m = book.metadata ?? {}
    const authors = [].concat(m.author ?? []).map(text).filter(Boolean)
    let series = m.belongsTo?.series
    if (Array.isArray(series)) series = series[0]
    const identifiers = [].concat(m.identifier ?? [], m.altIdentifier ?? [])
        .map(x => typeof x === 'string' ? x : x?.value ? `${x.scheme}:${x.value}` : null)
        .filter(Boolean)
    let cover = null
    try {
        const blob = await book.getCover?.()
        if (blob) cover = await blobToDataURL(blob)
    } catch {}
    return {
        title: text(m.title),
        authors,
        language: [].concat(m.language ?? [])[0] ?? null,
        publisher: text([].concat(m.publisher ?? [])[0]),
        published: m.published ? String(m.published) : null,
        description: m.description ?? null,
        subjects: [].concat(m.subject ?? []).map(text).filter(Boolean),
        series: text(series?.name) ?? null,
        seriesIndex: seriesIndex(series?.position),
        isbn: findISBN(identifiers),
        cover,
    }
}

window.lectora = {
    extract,

    // VoiceOver: sube o baja el marcador `cfi` un renglón (`by`: -1 o 1).
    selectionLine() {
        const selection = lastSelection
        if (!selection?.range) return null
        const rect = selection.range.getClientRects()[0] ?? selection.range.getBoundingClientRect()
        const line = lineAt(selection.doc, rect.top + rect.height / 2)
        selection.doc.getSelection()?.removeAllRanges()
        if (line) freshBookmark = line.cfi
        return line
    },
    nudgeBookmark(cfi, by) {
        const spot = bookmarkSpots.get(cfi)
        if (!spot?.g.isConnected) return false
        return moveBookmarkTo(cfi, spot.doc, spot.y + by * spot.lineHeight + (by > 0 ? spot.lineHeight / 2 : -spot.lineHeight / 2))
    },
    setBookmarks(cfis) {
        bookmarkCFIs = cfis ?? []
        postMarks()
        syncBookmarkMarks()
    },
    // En continuo: el primer renglón que se lee entero `lines` renglones bajo `y`
    // (puntos desde arriba de la pantalla), para que el desvanecido no se coma el marcador. Devuelve su CFI (su primera letra) y el texto que sigue, para
    // la lista de marcadores. La próxima vez que se dibuje, el marcador entra animado.
    readingLine(y, lines = 0) {
        const renderer = view?.renderer
        if (!renderer?.scrolled) return null
        for (const { doc, index } of renderer.getContents()) {
            const frame = doc?.defaultView?.frameElement
            if (!frame || !doc.caretRangeFromPoint) continue
            const body = doc.body.getBoundingClientRect()
            const lineHeight = parseFloat(doc.defaultView.getComputedStyle(doc.body).lineHeight) || 24
            const top = y - frame.getBoundingClientRect().top + lines * lineHeight
            const step = lineHeight / 4
            for (let dy = 0; dy < step * 24; dy += step) {
                const caret = doc.caretRangeFromPoint(body.left + 2, top + dy)
                const node = caret?.startContainer
                if (!node || node.nodeType !== 3 || !node.length || !node.textContent.trim()) continue
                const offset = Math.min(caret.startOffset, node.length - 1)
                const range = doc.createRange()
                range.setStart(node, offset)
                range.setEnd(node, offset + 1)
                const rect = range.getClientRects()[0]
                if (!rect || rect.top < top - 2) continue
                const block = node.parentElement?.closest('p, li, blockquote, dd, div, h1, h2, h3, h4, h5, h6') ?? doc.body
                const rest = doc.createRange()
                rest.setStart(node, offset)
                rest.setEndAfter(block.lastChild ?? block)
                const cfi = view.getCFI(index, range)
                freshBookmark = cfi
                return { cfi, excerpt: rest.toString().replace(/\s+/g, ' ').trim().slice(0, 160) }
            }
        }
        return null
    },

    // `fraction`: sin CFI, a qué altura del libro abrir (0 a 1).
    async open(url, lastLocation, fraction) {
        searchToken++
        moved = false
        lastRange = null
        visitingNote = false
        scrubOrigin = null
        restingCFI = lastLocation || null
        pushed = false
        screens = new Map()
        view?.close?.()
        view?.remove()
        view = document.createElement('foliate-view')
        document.body.append(view)
        view.addEventListener('relocate', onRelocate)
        view.addEventListener('load', onLoad)
        view.addEventListener('draw-annotation', onDrawAnnotation)
        view.addEventListener('create-overlay', onCreateOverlay)
        view.addEventListener('show-annotation', onShowAnnotation)
        try {
            await view.open(url)
            // En continuo, deslizar con el dedo (o la rueda en la Mac) es avanzar.
            view.renderer?.addEventListener('scroll', () => { if (Date.now() - touchedAt < momentumWindow) userMoved(visitingNote) })
            // Tu letra y tus márgenes antes de la primera página: así no se dibuja dos veces.
            applyStyle()
            const atFraction = !lastLocation && fraction > 0 && fraction < 1
            try {
                await view.init({ lastLocation: lastLocation || null, showTextStart: !lastLocation && !atFraction })
                if (atFraction) await view.goToFraction(fraction)
            } catch (error) {
                // Un lugar guardado que ya no cabe en su capítulo (de antes del arreglo de capítulos en epub.js, o de otra
                // edición) tumbaba el libro con «su archivo parece dañado» aunque la página ya se veía (9 dic 2026). Se
                // vuelve a colocar desde cero en el párrafo donde ibas (el lugar sin la parte que ya no cabe).
                if (!lastLocation) throw error
                console.warn('lectora: al abrir', error)
                const paragraph = lastLocation.replace(/,.*\)$/, ')')
                restingCFI = null
                await view.init({ lastLocation: paragraph === lastLocation ? null : paragraph, showTextStart: false })
            }
            // Si el inicio que trae el libro apunta a una página fuera de su lectura (Calibre a veces
            // marca una portada que no está en el orden del libro), foliate no enseña nada y se
            // quedaba en «Abriendo el libro…»: se abre en la primera página.
            if (!view.lastLocation) await view.next()
            // El índice y lo demás, después de la primera página: armarlo antes la retrasaba.
            const { book } = view
            post('opened', {
                title: typeof book.metadata?.title === 'string'
                    ? book.metadata.title
                    : Object.values(book.metadata?.title ?? {})[0] ?? null,
                toc: flattenTOC(book.toc ?? []),
                language: [].concat(book.metadata?.language ?? [])[0] ?? null,
            })
        } catch (error) {
            post('error', { message: String(error?.message ?? error) })
        }
    },
    next: () => { userMoved(); return view?.next() },
    prev: () => { userMoved(); return view?.prev() },

    // Lectura guiada, el renglón. `anchor`: en continuo, a qué altura de la pantalla
    // (0 a 1) se queda la guía.
    async guideStart(anchor) {
        if (style.flow === 'scrolled') {
            const y = window.innerHeight * anchor
            const lines = visibleLines()
            const line = lines.find(l => l.bottom > y) ?? lines[0]
            if (!line) return
            guide = { top: y, height: line.bottom - line.top }
            postGuide()
            await glide(line.top - y)
        } else {
            guide = { top: null }
            placeOnPage(0)
        }
    },
    // Un renglón más (`dir` 1) o uno menos (-1). Al pasar del último de la página
    // pide dar vuelta la hoja; en continuo sube el texto.
    async guideStep(dir) {
        if (!guide) return
        const lines = visibleLines()
        if (style.flow === 'scrolled') {
            const current = lines.findIndex(l => l.bottom > guide.top + 1)
            const target = lines[current + dir]
            if (!target) return
            guide = { top: guide.top, height: target.bottom - target.top }
            postGuide()
            await glide(target.top - guide.top)
            return
        }
        const current = lines.findIndex(l => l.page === (guide.page ?? 0) && Math.abs(l.top - guide.top) < 2)
        const next = current + dir
        if (next >= 0 && next < lines.length) {
            const line = lines[next]
            guide = { top: line.top, height: line.bottom - line.top, left: line.left, right: line.right, page: line.page }
            return postGuide()
        }
        guide = { ...guide, pending: dir > 0 ? 0 : -1 }
        post('guideTurn', { dir })
    },
    // MK-A: el siguiente toque en el texto lleva ahí el marcador `cfi` (`null`, ya no).
    moveBookmarkOnTap(cfi) { movingBookmark = cfi },

    guideStop() {
        guide = null
        postGuide()
    },

    // La hendidura: el capítulo entero y dónde empezar (la palabra elegida o la página que ves).
    slitText() {
        if (!lastRange) return null
        const doc = lastRange.startContainer?.ownerDocument
        const chosen = (selecting || picked) && lastSelection?.doc === doc ? lastSelection.range : null
        picked = false
        return slitFrom(lastRange, chosen)
    },
    // HR1: el siguiente toque en la página elige dónde empieza la hendidura (o lo deja de esperar).
    slitPickStart(on) { pickingStart = !!on; picked = false },
    // AR2: antes de tapar la página, la oración donde empieza se marca en ella.
    slitMark(from, to) {
        const range = slitRangeOf(from, to)
        const doc = range?.startContainer?.ownerDocument
        if (!range || !doc?.defaultView?.CSS?.highlights || !doc.defaultView.Highlight) return
        if (!doc.getElementById('lectora-slit-mark')) {
            const style = doc.createElement('style')
            style.id = 'lectora-slit-mark'
            style.textContent = '::highlight(lectora-slit) { background-color: rgba(127, 127, 127, 0.3); }'
            doc.head?.append(style)
        }
        doc.getSelection()?.removeAllRanges()
        doc.defaultView.CSS.highlights.set('lectora-slit', new doc.defaultView.Highlight(range))
    },
    slitUnmark() {
        slitStart?.doc?.defaultView?.CSS?.highlights?.delete('lectora-slit')
    },
    // El siguiente capítulo, desde su principio; `null` si ya no hay.
    async slitNextSection() {
        const renderer = view?.renderer
        if (!renderer || !slitStart) return null
        // Un cambio de tamaño también manda relocate, incluso con el capítulo anterior.
        // El paginador termina su promesa al cargar y colocar la nueva sección. Swift
        // limita la espera completa y descarta el resultado si el lector cambió.
        const opening = slitStart
        await renderer.nextSection()
        if (view?.renderer !== renderer || slitStart !== opening) return null
        const contents = renderer.getContents().find(c => Number.isInteger(c.index) && c.index > opening.index)
        if (!contents?.doc?.body || contents.doc === opening.doc) return null
        const range = contents.doc.createRange()
        range.setStart(contents.doc.body, 0)
        return slitFrom(range, null)
    },
    // Al cerrar la hendidura, el libro queda donde ibas: `offset` letras después del
    // principio del texto que se mandó.
    slitGoTo(offset) {
        if (!slitStart) return
        slitStart.doc?.defaultView?.CSS?.highlights?.delete('lectora-slit')
        userMoved()
        const { index, pieces } = slitStart
        const piece = pieces.findLast(p => p.start <= offset) ?? pieces[0]
        if (!piece) return
        const range = piece.node.ownerDocument.createRange()
        range.setStart(piece.node, piece.from + Math.min(Math.max(0, offset - piece.start), piece.length))
        range.collapse(true)
        navigation = 'jump'
        return view.goTo(view.getCFI(index, range))
    },
    // Pasa de página sin animación y dice si se movió: la app ya tapó la página
    // con su foto y la va a doblar. Espera a que la nueva esté pintada.
    async turn(dir) {
        const renderer = view?.renderer
        if (!renderer) return false
        const before = pageCFI
        userMoved()
        const animated = renderer.hasAttribute('animated')
        renderer.removeAttribute('animated')
        const relocated = new Promise(resolve => {
            view.addEventListener('relocate', resolve, { once: true })
            setTimeout(resolve, 600)
        })
        const turning = dir < 0 ? view.prev() : view.next()
        await Promise.race([relocated, turning])
        if (animated) renderer.setAttribute('animated', '')
        // Que la página nueva quede pintada (sin esperar de más si la vista no pinta).
        await Promise.race([
            new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))),
            new Promise(resolve => setTimeout(resolve, 80)),
        ])
        return pageCFI !== before
    },
    // Después de cambiar de forma (páginas ↔ continuo): espera a que el libro se
    // acomode y quede pintado, o hasta `ms` si no avisa.
    async settled(ms) {
        if (!view) return
        await new Promise(resolve => {
            view.addEventListener('relocate', resolve, { once: true })
            setTimeout(resolve, ms)
        })
        await new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))
    },
    goTo: target => { navigation = 'jump'; userMoved(); return view?.goTo(target) },
    scrubTo(fraction, remember) {
        if (remember) {
            const renderer = view?.renderer
            const index = renderer?.getContents?.()?.[0]?.index
            scrubOrigin = renderer && index != null ? {
                index, cfi: pageCFI, layout: layoutKey(),
                anchor: renderer.scrolled ? null : localScreen(renderer) / Math.max(1, renderer.pages - 3)
            } : null
        }
        return this.goToFraction(fraction)
    },
    async returnFromScrub(cfi, fraction) {
        const origin = scrubOrigin
        scrubOrigin = null
        if (origin && origin.anchor != null && origin.layout === layoutKey()) {
            navigation = 'jump'
            userMoved()
            try {
                await view.renderer.goTo({ index: origin.index, anchor: origin.anchor })
                return
            } catch { /* Si se recompuso el capítulo, recuperar el pasaje por su texto. */ }
        }
        const target = origin?.cfi || cfi
        return target ? this.goTo(target) : this.goToFraction(fraction)
    },
    goToFraction: fraction => { navigation = 'jump'; userMoved(); return view?.goToFraction(fraction) },
    // Busca en todo el libro y manda los resultados (con su capítulo y el texto alrededor).
    async search(query) {
        const token = ++searchToken
        view?.clearSearch()
        const text = (query ?? '').trim()
        if (!view || text.length < 2) { post('searchResults', { query: text, results: [] }); return }
        const results = []
        // La página de cada resultado, contada como el pie del libro (`pageAt`).
        const sizes = view.book.sections.map(s => s.linear != 'no' && s.size > 0 ? s.size : 0)
        const sizeTotal = sizes.reduce((a, b) => a + b, 0) || 1
        try {
            // Lo encontrado se recuadra en el verde de la app, no en el rojo de foliate.
            const drawOptions = { color: highlightColor(), width: 1.5 }
            for await (const result of view.search({ query: text, drawOptions })) {
                if (token !== searchToken) return
                if (result === 'done') break
                if (result.progress != null) {
                    post('searchProgress', { query: text, progress: result.progress, count: results.length })
                }
                // Lo que se va encontrando llega a la app capítulo por capítulo, no hasta el final.
                const found = []
                for (const item of result.subitems ?? []) {
                    if (results.length >= 300) break
                    const before = sizes.slice(0, result.index ?? 0).reduce((a, b) => a + b, 0)
                    const at = before + (item.at ?? 0) * (sizes[result.index ?? 0] ?? 0)
                    const { page } = pageAtFraction(result.index ?? 0, item.at ?? 0)
                    const entry = {
                        cfi: item.cfi, chapter: result.label ?? '',
                        pre: item.excerpt?.pre ?? '', match: item.excerpt?.match ?? text, post: item.excerpt?.post ?? '',
                        page, fraction: at / sizeTotal,
                    }
                    results.push(entry)
                    found.push(entry)
                }
                if (found.length) post('searchFound', { query: text, results: found })
                if (results.length >= 300) break
            }
        } catch (error) {
            post('error', { message: String(error?.message ?? error) })
        }
        if (token === searchToken) post('searchResults', { query: text, results })
    },
    clearSearch() {
        searchToken++
        view?.clearSearch()
    },
    // Busca en el libro la cita de cada subrayado que llegó sin posición (de
    // Calibre o de Kindle vía Readwise) y manda dónde quedó, uno por uno. Cada uno
    // trae sus búsquedas de la más exacta a la más suelta (QuoteAnchor en LectoraCore).
    async anchor(items, batch) {
        const book = view
        const token = searchToken
        const current = () => book && book === view && token === searchToken
        for (const { id, queries } of items) {
            if (!current()) return
            let cfi = null
            let failed = false
            for (const query of queries ?? []) {
                try {
                    for await (const result of book.search({ query })) {
                        if (!current()) return
                        if (result === 'done') break
                        if (result.subitems?.[0]?.cfi) { cfi = result.subitems[0].cfi; break }
                    }
                } catch { failed = true }
                // Una búsqueda manual puede haber empezado mientras esperábamos al capítulo.
                if (!current()) return
                book.clearSearch()
                if (cfi) break
            }
            if (cfi || !failed) post('anchored', { id, cfi, batch })
        }
    },
    setStyle(partial) {
        const flowChanged = partial.flow && partial.flow !== style.flow
        style = { ...style, ...partial }
        applyStyle()
        if (partial.linkColor) for (const value of [...highlights, ...drawnBookmarks]) view?.addAnnotation({ value })
        if (flowChanged) syncBookmarkMarks()
    },
    // Devuelve la selección actual ({ cfi, text, prefix, suffix }) y la limpia.
    takeSelection() {
        if (!lastSelection || !view) return null
        const { doc, index, range } = lastSelection
        lastSelection = null
        const text = range.toString().trim()
        if (!text) return null
        const before = doc.createRange()
        before.setStart(doc.body, 0)
        before.setEnd(range.startContainer, range.startOffset)
        const after = doc.createRange()
        after.setStart(range.endContainer, range.endOffset)
        after.setEnd(doc.body, doc.body.childNodes.length)
        const cfi = view.getCFI(index, range)
        doc.getSelection()?.removeAllRanges()
        return { cfi, text, prefix: before.toString().slice(-40), suffix: after.toString().slice(0, 40) }
    },
    setHighlights(values) {
        highlights.clear()
        for (const value of values) highlights.add(value)
        for (const value of highlights) view?.addAnnotation({ value })
    },
    addHighlight(value) {
        if (!highlights.has(value)) freshHighlights.add(value)
        highlights.add(value)
        view?.addAnnotation({ value })
    },
    removeHighlight(value) {
        highlights.delete(value)
        view?.deleteAnnotation({ value })
    },
}

post('ready')
