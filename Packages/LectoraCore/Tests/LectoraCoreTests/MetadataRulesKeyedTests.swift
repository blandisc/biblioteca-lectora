import LectoraCore
import XCTest

/// Las reglas por clave: lo que usa la biblioteca para guardar solo lo que cambió.
final class MetadataRulesKeyedTests: XCTestCase {
    func testKeyedRoundTripsAndSortsEachList() {
        let zola = MetadataRules.Rule(from: "Zola", to: "Émile Zola")
        let alas = MetadataRules.Rule(from: "alas", to: "Leopoldo Alas")
        let tag = MetadataRules.Rule(from: "Fiction", to: "Novela")
        let rules = MetadataRules(authors: [zola, alas], tags: [tag])
        XCTAssertEqual(Set(rules.keyed.keys), ["autor:\(zola.id)", "autor:\(alas.id)", "etiqueta:\(tag.id)"])
        let back = MetadataRules(keyed: rules.keyed)
        XCTAssertEqual(back.authors, [alas, zola], "Autores en orden alfabético")
        XCTAssertEqual(back.tags, [tag])
    }

    func testAnAuthorAndATagWithTheSameIDDoNotCollide() {
        let id = UUID()
        let rules = MetadataRules(authors: [.init(id: id, from: "a", to: "b")], tags: [.init(id: id, from: "c", to: "d")])
        XCTAssertEqual(rules.keyed.count, 2)
        XCTAssertEqual(MetadataRules(keyed: rules.keyed), rules)
    }
}
