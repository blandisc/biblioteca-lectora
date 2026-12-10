import XCTest

/// Regla: un renglón con acciones bajo su dato deja el mismo hueco que uno sin ellas; el área de toque de 44 pt
/// no se ve como aire (bajo «Internet: …» quedaba un hueco mayor que en cualquier renglón, 10 dic 2026).
final class EspacioBajoAccionesTests: XCTestCase {
    func testFieldActionDoesNotShowItsTapTargetAsSpace() {
        let source = (try? String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Shared/Design/Components/SecondaryActions.swift"), encoding: .utf8)) ?? ""
        guard let start = source.range(of: "struct FieldAction: View") else { return XCTFail("Falta FieldAction") }
        let body = source[start.lowerBound...].prefix(1500)
        XCTAssertTrue(body.contains(".padding(.vertical, -Theme.Space.fieldActionBleed)"), "FieldAction se mete en su renglón")
        XCTAssertTrue(body.contains(".frame(minHeight: Theme.Size.tapTarget)"), "y sigue midiendo un dedo")
    }

    func testSmallActionsUnderAFieldAreFieldActions() {
        let editor = (try? String(contentsOf: DesignRulesTests.root.appendingPathComponent("App/Shared/Screens/MetadataEditorView.swift"), encoding: .utf8)) ?? ""
        XCTAssertFalse(editor.isEmpty)
        XCTAssertFalse(editor.contains("TextAction("), "Bajo un dato de Editar datos, solo FieldAction")
    }
}
