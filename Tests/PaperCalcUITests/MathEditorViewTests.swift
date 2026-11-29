import XCTest
import MathEditorCore
import PaperCalcUI

#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftMath

@MainActor
final class MathEditorViewTests: XCTestCase {

    // Case 1: fraction([3], [x, +, 1]) converts to LaTeX equivalent to \frac{3}{x+1}
    func testCase1_SnapshotFractionConvertsToExpectedLaTeX() {
        let snapshot = EditorSnapshot(
            expression: [
                .fraction(
                    [.number("3")],
                    [.variable("x"), .operatorSymbol("+"), .number("1")]
                )
            ],
            cursor: Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 3)
        )

        let converted = SnapshotToMathList.convert(snapshot)
        let latex = MTMathListBuilder.mathListToString(converted.mathList)
        XCTAssertEqual(latex, #"\frac{3}{x+1}"#)
    }

    // Case 2: Empty denominator with cursor in denominator sits below numerator and is marked empty + active
    func testCase2_EmptyDenominatorBelowNumeratorAndMarkedEmptyActive() {
        let numPath = [CursorPath(atom: 0, slot: .numerator)]
        let denPath = [CursorPath(atom: 0, slot: .denominator)]
        let snapshot = EditorSnapshot(
            expression: [.fraction([.number("3")], [])],
            cursor: Cursor(path: denPath, position: 0)
        )

        let converted = SnapshotToMathList.convert(snapshot)
        let label = MTMathUILabel(frame: CGRect(x: 0, y: 0, width: 360, height: 150))
        label.fontSize = 34
        label.contentInsets = MTEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
        label.mathList = converted.mathList
        label.ensureDisplayLayout()

        let overlay = CellOverlayModel.resolve(converted: converted, snapshot: snapshot, in: label)
        guard let numCell = overlay.cell(at: numPath),
              let denCell = overlay.cell(at: denPath) else {
            XCTFail("Expected resolved numerator and denominator cells")
            return
        }

        XCTAssertLessThan(numCell.rect.maxY, denCell.rect.minY)
        XCTAssertTrue(denCell.isEmpty)
        XCTAssertTrue(denCell.isActive)
        XCTAssertTrue(denCell.drawsDashedBorder)
        XCTAssertTrue(denCell.drawsActiveBackground)
    }

    // Case 3: Non-empty numerator without cursor draws no border
    func testCase3_NonEmptyInactiveNumeratorHasNoBorder() {
        let numPath = [CursorPath(atom: 0, slot: .numerator)]
        let denPath = [CursorPath(atom: 0, slot: .denominator)]
        let snapshot = EditorSnapshot(
            expression: [.fraction([.number("3")], [])],
            cursor: Cursor(path: denPath, position: 0)
        )

        let converted = SnapshotToMathList.convert(snapshot)
        let label = MTMathUILabel(frame: CGRect(x: 0, y: 0, width: 360, height: 150))
        label.fontSize = 34
        label.mathList = converted.mathList
        label.ensureDisplayLayout()

        let overlay = CellOverlayModel.resolve(converted: converted, snapshot: snapshot, in: label)
        guard let numCell = overlay.cell(at: numPath) else {
            XCTFail("Expected numerator cell")
            return
        }

        XCTAssertFalse(numCell.isEmpty)
        XCTAssertFalse(numCell.isActive)
        XCTAssertFalse(numCell.drawsDashedBorder)
        XCTAssertFalse(numCell.drawsSolidBorder)
        XCTAssertFalse(numCell.drawsActiveBackground)
    }
}
#endif
