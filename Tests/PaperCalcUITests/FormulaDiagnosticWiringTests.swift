import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class FormulaDiagnosticWiringTests: XCTestCase {
    func testMissingCellCanBeLocatedAndBlocksCalculation() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "▭/▭"] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .missingOperand)
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "请补齐算式")
            model.locateFirstDiagnostic()
            XCTAssertEqual(model.snapshot.cursor.path.last?.slot, .denominator)
            model.sendKey("2")
            XCTAssertTrue(model.diagnostics.isEmpty)
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "1/2")
        }
    }
}
