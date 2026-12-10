import XCTest

/// Regla: un campo vacío no repite su nombre adentro; el nombre ya está arriba. Si lleva pista, que diga algo
/// nuevo («Por ejemplo, 3»). «Serie» bajo «Serie» se leía como si ya estuviera lleno (10 dic 2026).
final class CampoVacioNoRepiteTests: XCTestCase {
    func testEmptyFieldDoesNotRepeatItsLabel() {
        let components = DesignRulesTests.sources("App").first { $0.path == "App/Shared/Design/Components/SecondaryActions.swift" }?
            .lines.joined(separator: "\n") ?? ""
        XCTAssertFalse(components.contains("prompt ?? label"), "LabeledField no usa su nombre como pista")
        for file in DesignRulesTests.sources("App") {
            for line in file.lines {
                guard let range = line.range(of: #"LabeledField\(label: "([^"]+)", prompt: "([^"]+)""#, options: .regularExpression) else { continue }
                let parts = line[range].split(separator: "\"")
                XCTAssertNotEqual(parts[1], parts[3], "\(file.path): la pista repite el nombre")
            }
        }
    }
}
