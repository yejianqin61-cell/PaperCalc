#if canImport(SwiftMath) && canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import XCTest
import MathEditorCore
import SwiftMath
@testable import PaperCalcUI

final class FormulaSerializationTests: XCTestCase {
    func testEveryFunctionKeyBuildsAnOperatorThatSwiftMathCanSerialize() async {
        await MainActor.run {
            let labels = ["sin", "cos", "tan", "sin⁻¹", "cos⁻¹", "tan⁻¹", "sinh", "cosh", "tanh",
                          "sinh⁻¹", "cosh⁻¹", "tanh⁻¹", "log", "ln", "∫", "Σ"]
            let unserializable = labels.filter { label in
                var editor = MathEditor()
                editor.input(KeyMap.editorKey(for: label))
                return SnapshotToMathList.convert(editor.snapshot).mathList.atoms.contains { atom in
                    atom.type == .largeOperator && MTMathAtomFactory.latexSymbolName(for: atom) == nil
                }
            }
            XCTAssertEqual(unserializable, [])
        }
    }
}
#endif
