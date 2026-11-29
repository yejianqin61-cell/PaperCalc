import XCTest
import MathEditorCore
import PaperCalcUI

#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftMath

final class MathEditorViewTests: XCTestCase {

    // Case 1: fraction([3], [x, +, 1]) converts to LaTeX equivalent to \frac{3}{x+1}
    func testCase1_SnapshotFractionConvertsToExpectedLaTeX() async {
        let latex = await MainActor.run {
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
            return MTMathListBuilder.mathListToString(converted.mathList)
        }
        XCTAssertEqual(latex, #"\frac{3}{x+1}"#)
    }

    // Case 2: Empty denominator with cursor in denominator sits below numerator and is marked empty + active
    func testCase2_EmptyDenominatorBelowNumeratorAndMarkedEmptyActive() async {
        let numPath = [CursorPath(atom: 0, slot: .numerator)]
        let denPath = [CursorPath(atom: 0, slot: .denominator)]

        let overlay = await MainActor.run {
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
            return CellOverlayModel.resolve(converted: converted, snapshot: snapshot, in: label)
        }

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
    func testCase3_NonEmptyInactiveNumeratorHasNoBorder() async {
        let numPath = [CursorPath(atom: 0, slot: .numerator)]
        let denPath = [CursorPath(atom: 0, slot: .denominator)]

        let overlay = await MainActor.run {
            let snapshot = EditorSnapshot(
                expression: [.fraction([.number("3")], [])],
                cursor: Cursor(path: denPath, position: 0)
            )
            let converted = SnapshotToMathList.convert(snapshot)
            let label = MTMathUILabel(frame: CGRect(x: 0, y: 0, width: 360, height: 150))
            label.fontSize = 34
            label.mathList = converted.mathList
            label.ensureDisplayLayout()
            return CellOverlayModel.resolve(converted: converted, snapshot: snapshot, in: label)
        }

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

    // F5 Case 5: Empty ghost parenthesis renders content cell as empty + active and tracks ghost close paren
    func testCase5_EmptyGhostParenthesisResolvesContentCellAndGhostParen() async {
        let contentPath = [CursorPath(atom: 0, slot: .content)]

        let (ghostCount, overlay) = await MainActor.run {
            let snapshot = EditorSnapshot(
                expression: [.paren([], close: .ghost)],
                cursor: Cursor(path: contentPath, position: 0)
            )
            let converted = SnapshotToMathList.convert(snapshot)
            let label = MTMathUILabel(frame: CGRect(x: 0, y: 0, width: 360, height: 150))
            label.fontSize = 34
            label.mathList = converted.mathList
            label.ensureDisplayLayout()
            let resolved = CellOverlayModel.resolve(converted: converted, snapshot: snapshot, in: label)
            return (converted.ghostParens.count, resolved)
        }

        XCTAssertEqual(ghostCount, 1)
        guard let contentCell = overlay.cell(at: contentPath) else {
            XCTFail("Expected resolved parenthesis content cell")
            return
        }
        XCTAssertTrue(contentCell.isEmpty)
        XCTAssertTrue(contentCell.isActive)
        XCTAssertTrue(contentCell.drawsDashedBorder)
        XCTAssertTrue(contentCell.drawsActiveBackground)
    }
}
#endif
