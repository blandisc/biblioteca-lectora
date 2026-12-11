import Foundation
@testable import LectoraCore
import XCTest

/// El registro se lee rápido (sin `JSONDecoder`) y da exactamente lo mismo que el camino de siempre.
final class FastChangeTests: XCTestCase {
    func testFastLogReadingMatchesTheDecoder() throws {
        let node = "A1B2"
        let values: [String] = ["null", "true", "false", "0", "1", "1.5", "-3", "1796706397.5", "\"Rayuela\"",
                                "\"ñandú «cita» \\\"x\\\" \\u00e9\"", "[]", "[\"a\",1,null,true]", "{}",
                                "{\"isbn\":\"978\",\"n\":[1,{\"x\":false}]}"]
        for (index, value) in values.enumerated() {
            let line = "{\"entity\":\"book\",\"entityID\":\"\(UUID().uuidString)\",\"field\":\"title\",\"hlc\":{\"counter\":\(index),\"node\":\"\(node)\",\"wallMillis\":1796706397662},\"id\":\"\(UUID().uuidString)\",\"value\":\(value)}"
            let data = Data(line.utf8)
            let slow = try JSONDecoder().decode(Change.self, from: data)
            XCTAssertEqual(FastChange.decode(data[...]), slow, line)
        }
        // Otro orden de claves, espacios, escapes y un emoji en dos mitades (\ud83d\udcd6).
        let tricky = " { \"value\" : \"a\\n\\t\\u00f1\\ud83d\\udcd6\\/\" , \"id\":\"\(UUID().uuidString)\", \"field\":\"x\",\"hlc\":{\"node\":\"n\",\"wallMillis\":-5,\"counter\":0},\"entityID\":\"\(UUID().uuidString)\",\"entity\":\"annotation\"} "
        XCTAssertEqual(FastChange.decode(Data(tricky.utf8)[...]), try JSONDecoder().decode(Change.self, from: Data(tricky.utf8)))
        // Lo raro no se adivina: va al camino de siempre.
        let clock = "\"hlc\":{\"counter\":1.0,\"node\":\"n\",\"wallMillis\":1}"
        for odd in ["{\"entity\":\"nada\"}", "no es json", "{\"entity\":\"book\",\"entityID\":\"x\"}",
                    "{\"entity\":\"book\",\"entityID\":\"\(UUID().uuidString)\",\"field\":\"t\",\(clock),\"id\":\"\(UUID().uuidString)\",\"value\":1}",
                    "{\"a\":1,\"a\":2}", "{\"v\":01}"] {
            XCTAssertNil(FastChange.decode(Data(odd.utf8)[...]))
        }
    }
}

/// Spotlight recibe solo lo que cambió, con una huella que no cambia de un arranque a otro.
final class IndexDiffTests: XCTestCase {
    func testSpotlightOnlyGetsWhatChanged() {
        let a = IndexDiff.fingerprint(["Rayuela", "Julio Cortázar", ""])
        XCTAssertEqual(a, IndexDiff.fingerprint(["Rayuela", "Julio Cortázar", ""]))
        XCTAssertNotEqual(a, IndexDiff.fingerprint(["Rayuel", "aJulio Cortázar", ""]))
        let plan = IndexDiff.plan(old: ["b:1": 1, "b:2": 2, "n:x": 5], new: ["b:1": 1, "b:2": 3, "b:3": 4])
        XCTAssertEqual(plan.changed, ["b:2", "b:3"])
        XCTAssertEqual(plan.removed, ["n:x"])
        XCTAssertTrue(IndexDiff.plan(old: ["b:1": 1], new: ["b:1": 1]).changed.isEmpty)
    }
}
