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

    // M1 P3-01 Case 4: Power, indexed radical, and base/natural logarithms resolve distinct SwiftMath cell rects
    func testPhase3PowerRadicalAndLogResolveCellOverlays() async {
        let basePath = [CursorPath(atom: 0, slot: .base)]
        let expPath = [CursorPath(atom: 0, slot: .exponent)]
        let idxPath = [CursorPath(atom: 2, slot: .index)]
        let radPath = [CursorPath(atom: 2, slot: .radicand)]
        let logBasePath = [CursorPath(atom: 4, slot: .base)]
        let logArgPath = [CursorPath(atom: 4, slot: .argument)]
        let lnArgPath = [CursorPath(atom: 6, slot: .argument)]

        let (latex, overlay) = await MainActor.run {
            let snapshot = EditorSnapshot(
                expression: [
                    .power([.variable("x")], []),
                    .operatorSymbol("+"),
                    .radical(index: [], radicand: [.number("8")]),
                    .operatorSymbol("+"),
                    .log(base: [], argument: [.number("8")]),
                    .operatorSymbol("+"),
                    .log(base: nil, argument: [.variable("x")])
                ],
                cursor: Cursor(path: expPath, position: 0)
            )
            let converted = SnapshotToMathList.convert(snapshot)
            let label = MTMathUILabel(frame: CGRect(x: 0, y: 0, width: 520, height: 160))
            label.fontSize = 34
            label.mathList = converted.mathList
            label.ensureDisplayLayout()
            return (
                MTMathListBuilder.mathListToString(converted.mathList),
                CellOverlayModel.resolve(converted: converted, snapshot: snapshot, in: label)
            )
        }

        XCTAssertTrue(latex.contains("ln"))
        XCTAssertTrue(latex.contains("log"))

        guard let baseCell = overlay.cell(at: basePath),
              let expCell = overlay.cell(at: expPath),
              let idxCell = overlay.cell(at: idxPath),
              let radCell = overlay.cell(at: radPath),
              let logBaseCell = overlay.cell(at: logBasePath),
              let logArgCell = overlay.cell(at: logArgPath),
              let lnArgCell = overlay.cell(at: lnArgPath) else {
            XCTFail("Expected all power, radical, and log structured cells to resolve")
            return
        }

        XCTAssertTrue(expCell.isEmpty && expCell.isActive)
        XCTAssertGreaterThanOrEqual(expCell.rect.minX, baseCell.rect.minX)
        XCTAssertLessThan(expCell.rect.midY, baseCell.rect.midY)

        XCTAssertTrue(idxCell.isEmpty)
        XCTAssertFalse(radCell.isEmpty)
        XCTAssertLessThan(idxCell.rect.minX, radCell.rect.minX)

        XCTAssertTrue(logBaseCell.isEmpty)
        XCTAssertLessThan(logBaseCell.rect.minX, logArgCell.rect.minX)
        XCTAssertGreaterThan(lnArgCell.rect.width, 0)
    }

    // M1 P3-01 Case 5: Integral, sum, derivative, and ghost abs resolve non-overlapping limits, body, and ghost close
    func testPhase3IntegralSumDerivativeAndGhostAbsResolveCellOverlays() async {
        let intLower = [CursorPath(atom: 0, slot: .lower)]
        let intUpper = [CursorPath(atom: 0, slot: .upper)]
        let intBody = [CursorPath(atom: 0, slot: .body)]
        let sumLower = [CursorPath(atom: 2, slot: .lower)]
        let sumUpper = [CursorPath(atom: 2, slot: .upper)]
        let sumBody = [CursorPath(atom: 2, slot: .body)]
        let derivBody = [CursorPath(atom: 4, slot: .body)]
        let absContent = [CursorPath(atom: 6, slot: .content)]

        let (latex, ghostCount, overlay) = await MainActor.run {
            let snapshot = EditorSnapshot(
                expression: [
                    .integral(lower: [], upper: [], body: [.variable("x")], variable: "x"),
                    .operatorSymbol("+"),
                    .sum(lower: [], upper: [], body: []),
                    .operatorSymbol("+"),
                    .derivative(variable: "x", body: []),
                    .operatorSymbol("+"),
                    .abs([], close: .ghost)
                ],
                cursor: Cursor(path: absContent, position: 0)
            )
            let converted = SnapshotToMathList.convert(snapshot)
            let label = MTMathUILabel(frame: CGRect(x: 0, y: 0, width: 640, height: 180))
            label.fontSize = 34
            label.mathList = converted.mathList
            label.ensureDisplayLayout()
            return (
                MTMathListBuilder.mathListToString(converted.mathList),
                converted.ghostParens.count,
                CellOverlayModel.resolve(converted: converted, snapshot: snapshot, in: label)
            )
        }

        XCTAssertTrue(latex.contains("dx"))
        XCTAssertEqual(ghostCount, 1)

        guard let iLow = overlay.cell(at: intLower),
              let iUp = overlay.cell(at: intUpper),
              let iBody = overlay.cell(at: intBody),
              let sLow = overlay.cell(at: sumLower),
              let sUp = overlay.cell(at: sumUpper),
              let sBody = overlay.cell(at: sumBody),
              let dBody = overlay.cell(at: derivBody),
              let aContent = overlay.cell(at: absContent) else {
            XCTFail("Expected integral, sum, derivative, and abs cells to resolve")
            return
        }

        XCTAssertLessThan(iUp.rect.maxY, iLow.rect.minY, "Integral upper limit must sit above lower limit without overlap")
        XCTAssertLessThan(sUp.rect.maxY, sLow.rect.minY, "Sum upper limit must sit above lower limit without overlap")
        XCTAssertGreaterThan(iBody.rect.width, 0)
        XCTAssertTrue(sBody.isEmpty)
        XCTAssertTrue(dBody.isEmpty)
        XCTAssertTrue(aContent.isEmpty && aContent.isActive)
    }
}
#endif
