import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class LatexOperatorNameTests: XCTestCase {
    private let namesInTheSwiftMathTable: Set<String> = [
        "sin", "cos", "tan", "arcsin", "arccos", "arctan",
        "sinh", "cosh", "tanh", "arcsinh", "arccosh", "arctanh",
        "log", "ln"
    ]

    func testEveryFunctionOnTheKeyboardBecomesAnOperatorSwiftMathKnows() {
        var typed: Set<String> = []
        var unknown: [String] = []
        let keys = KeyboardPage.allCases.flatMap { $0.pageRows.flatMap { $0 } }
        for label in keys.flatMap({ [$0.label] + $0.variants }) {
            var editor = MathEditor()
            editor.input(KeyMap.editorKey(for: label))
            for case let .function(name, _, _) in editor.expression {
                typed.insert(name)
                let operatorName = LatexOperatorName.forFunction(name)
                if !namesInTheSwiftMathTable.contains(operatorName) { unknown.append(label) }
            }
        }
        XCTAssertTrue(typed.isSuperset(of: ["asin", "asinh", "acosh", "atanh"]), "\(typed.sorted())")
        XCTAssertEqual(unknown, [])
    }
}
