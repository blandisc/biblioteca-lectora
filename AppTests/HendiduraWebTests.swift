import LectoraCore
import WebKit
import XCTest

/// Ejecuta el extractor real sobre el DOM de WebKit. Solo se simula el paginador del EPUB.
@MainActor
final class HendiduraWebTests: XCTestCase {
    private func ejecutar(_ ejemplo: String) async throws -> [String: Any] {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let lector = try String(contentsOf: raiz.appendingPathComponent("App/Resources/Reader/reader.js"), encoding: .utf8)
        func bloque(_ desde: String, hasta: String) throws -> String {
            let inicio = try XCTUnwrap(lector.range(of: desde))
            let fin = try XCTUnwrap(lector.range(of: hasta, range: inicio.upperBound..<lector.endIndex))
            return String(lector[inicio.lowerBound..<fin.lowerBound])
        }
        let extractor = try bloque("const slitBlocks =", hasta: "const hasLines =")
        let siguiente = try bloque("async slitNextSection()", hasta: "\n    },") + "\n    }"
        let movimiento = try bloque("let navigation = null", hasta: "// Lo que sigue deslizándose")
        let enlaces = try bloque("// Captura antes de que foliate", hasta: "// Los toques se resuelven")
        let progreso = try bloque("moved: moved &&", hasta: "\n    })")
        let anclaje = try bloque("async anchor(", hasta: "    setStyle(partial)")
        let vista = WKWebView()
        let codigo = """
        const view = new EventTarget()
        const crear = html => new DOMParser().parseFromString(html, 'text/html')
        let entrada = {index: 0, doc: crear('<p>Inicio</p>')}
        view.renderer = { getContents: () => [entrada] }
        function inicio() {
            const punto = entrada.doc.createRange()
            punto.setStart(entrada.doc.body, 0)
            return punto
        }
        \(extractor)
        \(movimiento)
        function registrar(doc) {
            const movingBookmark = false, draggedBookmark = false, annotationTapped = false
            \(enlaces)
        }
        const guarda = () => ({ \(progreso) }).moved
        let searchToken = 0
        const respuestas = []
        const post = (type, data) => respuestas.push({type, ...data})
        const lector = { \(anclaje) \(siguiente) }
        \(ejemplo)
        """
        let valor = try await vista.callAsyncJavaScript(codigo, contentWorld: .page)
        return try XCTUnwrap(valor as? [String: Any])
    }

    func testVolverConservaPrimerSaltoYUsaElPasajeTrasGirar() async throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let codigo = try String(contentsOf: raiz.appendingPathComponent("App/Resources/Reader/reader.js"), encoding: .utf8)
        let inicio = try XCTUnwrap(codigo.range(of: "    scrubTo(fraction, remember)"))
        let fin = try XCTUnwrap(codigo.range(of: "    goToFraction: fraction", range: inicio.upperBound..<codigo.endIndex))
        let resultado = try await ejecutar("""
        let scrubOrigin, navigationTarget, pageCFI = 'visible', layout = 'horizontal'
        const layoutKey = () => layout, localScreen = renderer => renderer.page - 1
        view.renderer.pages = 8
        view.renderer.page = 3
        view.renderer.goTo = async target => { navigationTarget = target }
        const barra = {
            \(codigo[inicio.lowerBound..<fin.lowerBound])
            goToFraction() { entrada.index = 6; pageCFI = 'destino' },
            goTo(target) { navigationTarget = target }
        }
        barra.scrubTo(0.7, true)
        barra.scrubTo(0.8, false)
        await barra.returnFromScrub('guardado', 0)
        const { index, anchor } = navigationTarget
        pageCFI = 'antes de girar'
        barra.scrubTo(0.2, true)
        layout = 'vertical'
        await barra.returnFromScrub('guardado', 0)
        return { index, anchor, navigationTarget }
        """)
        XCTAssertEqual(resultado["index"] as? Int, 0)
        XCTAssertEqual(resultado["anchor"] as? Double, 0.4)
        XCTAssertEqual(resultado["navigationTarget"] as? String, "antes de girar")
    }

    func testAnclajeInterrumpidoRespetaBusquedaDelLector() async throws {
        let resultado = try await ejecutar("""
        let limpiezas = 0
        view.clearSearch = () => limpiezas++
        view.search = async function* () {
            searchToken++
            yield {subitems: [{cfi: 'respuesta tardía'}]}
        }
        await lector.anchor([{id: 'uno', queries: ['luz']}], 'lote')
        return {limpiezas, total: respuestas.length}
        """)
        XCTAssertEqual(resultado["limpiezas"] as? Int, 0)
        XCTAssertEqual(resultado["total"] as? Int, 0)
    }

    func testAnclajeDistingueErrorDeCitaAusente() async throws {
        let resultado = try await ejecutar("""
        view.clearSearch = () => {}
        view.search = async function* ({query}) {
            if (query === 'error') throw Error('temporal')
            if (query === 'luz') yield {subitems:[{cfi:'encontrada'}]}
            yield 'done'
        }
        await lector.anchor([{id:'uno',queries:['error']}, {id:'dos',queries:['otra']},
                             {id:'tres',queries:['luz']}], 'lote')
        return {ids: respuestas.map(r=>r.id), lotes: respuestas.map(r=>r.batch), cfi: respuestas.at(-1).cfi}
        """)
        XCTAssertEqual(resultado["ids"] as? [String], ["dos", "tres"])
        XCTAssertEqual(resultado["lotes"] as? [String], ["lote", "lote"])
        XCTAssertEqual(resultado["cfi"] as? String, "encontrada")
    }

    func testConsultarNotaFinalNoTerminaElLibro() async throws {
        let resultado = try await ejecutar("""
        const doc = crear('<a href="fin.xhtml#n" epub:type="noteref"><sup>1</sup></a><a href="fin.xhtml#b" role="doc-noteref">2</a><a href="inicio.xhtml">Volver</a>')
        registrar(doc)
        const tocar = el => el.dispatchEvent(new Event('click', { bubbles: true }))
        userMoved()
        tocar(doc.querySelector('sup'))
        const nota = guarda()
        userMoved(visitingNote)
        const ajuste = guarda()
        tocar(doc.links[2])
        const regreso = guarda()
        tocar(doc.links[1])
        const otra = guarda()
        userMoved()
        return {nota, ajuste, regreso, otra, siguiente: guarda()}
        """)
        for clave in ["nota", "ajuste", "otra"] { XCTAssertEqual(resultado[clave] as? Bool, false, clave) }
        for clave in ["regreso", "siguiente"] { XCTAssertEqual(resultado[clave] as? Bool, true, clave) }
    }

    func testLlamadasYPosicionEnAmbosModos() async throws {
        let lectura = try await ejecutar("""
        entrada.doc = crear('<img alt="Mapa"><p>✦ 🌞 Sol          azul<sup><a href="#n1">1</a></sup><br>Mar</p><aside id="n1">Nota uno</aside><aside>Nota dos</aside><p>Fin</p>')
        const punto = entrada.doc.createRange()
        const nodo = entrada.doc.querySelector('p').firstChild
        punto.setStart(nodo, nodo.data.indexOf("azul"))
        const lectura = slitFrom(punto, punto)
        const vuelta = slitRangeOf(lectura.start, lectura.start + 4)
        return {...lectura, vuelta: vuelta.toString()}
        """)
        XCTAssertEqual(lectura["vuelta"] as? String, "azul")
        XCTAssertEqual(lectura["notes"] as? [String], ["Mapa", "Nota uno\n\nNota dos"])
        let texto = try XCTUnwrap(lectura["text"] as? String)
        XCTAssertTrue(texto.contains("azul\nMar"))
        let senas = try XCTUnwrap(lectura["markers"] as? [Int])
        let inicio = try XCTUnwrap(lectura["start"] as? Int)
        for modo in Slit.Unit.allCases {
            let partes = Slit.chunks(texto, unit: modo, markers: Set(senas))
            let indice = Slit.startIndex(atOffset: inicio, in: partes, selection: true)
            XCTAssertTrue(partes[indice].text.contains("azul"))
            XCTAssertEqual(partes.filter(\.isMarker).map(\.offset), senas)
            XCTAssertEqual(partes.indices.compactMap { Slit.noteIndex(at: $0, in: partes) }, [0, 1])
        }
    }

    func testCapituloLentoIgnoraReubicacionAnterior() async throws {
        let resultado = try await ejecutar("""
        slitFrom(inicio(), null)
        view.renderer.nextSection = async () => {
            view.dispatchEvent(new Event('relocate'))
            await new Promise(resolve => setTimeout(resolve, 1700))
            entrada = {index: 2, doc: crear('<p>Capítulo siguiente</p>')}
        }
        const nuevo = await lector.slitNextSection()
        view.renderer.nextSection = async () => {}
        const fin = await lector.slitNextSection()
        return {texto: nuevo?.text ?? '', fin: fin === null}
        """)
        XCTAssertEqual(resultado["texto"] as? String, "Capítulo siguiente")
        XCTAssertEqual(resultado["fin"] as? Bool, true)
    }

    func testNoReemplazaUnaLecturaNuevaAlCompletarLaAnterior() async throws {
        let resultado = try await ejecutar("""
        slitFrom(inicio(), null)
        view.renderer.nextSection = async () => {
            entrada = {index: 1, doc: crear('<p>Otra lectura</p>')}
            slitFrom(inicio(), null)
        }
        const anterior = await lector.slitNextSection()
        return {descartada: anterior === null}
        """)
        XCTAssertEqual(resultado["descartada"] as? Bool, true)
    }
}
