// Ejecutar con node scripts/prueba-hendidura.cjs. Solo se carga el extractor local del lector.
const fs = require('node:fs')
const assert = require('node:assert/strict')
const vm = require('node:vm')
const source = fs.readFileSync(__dirname + '/../App/Resources/Reader/reader.js', 'utf8')
const extract = vm.runInNewContext(
    source.slice(source.indexOf('const slitBlocks'), source.indexOf('const slitOffsetOf')) + ';slitTextOf',
    { NodeFilter: { SHOW_TEXT: 4, SHOW_ELEMENT: 1 }, Node: { ELEMENT_NODE: 1 } })
const item = (tagName, textContent) => ({ nodeType: 1, tagName, textContent, contains: () => false })
const text = data => ({ nodeType: 3, data })
const nodes = [item('FIGURE', 'Portada'), text('Luz ✦ 🌞'), item('ASIDE', 'Uno'), item('ASIDE', 'Dos'), text('Fin')]
const doc = { createTreeWalker: () => ({ nextNode: () => nodes.shift() }) }
const result = extract({ startContainer: { ownerDocument: doc }, intersectsNode: () => true })
assert.deepEqual([...result.notes], ['Portada', 'Uno\n\nDos'])
assert.deepEqual([...result.markers], [result.text.indexOf('✦'), result.text.lastIndexOf('✦')])
assert.equal(result.text.split('✦').length, 4)
console.log('Imagen inicial, estrella impresa y dos notas consecutivas verificadas.')
