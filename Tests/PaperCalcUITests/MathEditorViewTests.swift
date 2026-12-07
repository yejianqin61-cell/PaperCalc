import XCTest
import MathEditorCore
import PaperCalcUI

#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftMath

final class MathEditorViewTests: XCTestCase {

    func testOversizedFormulaConversionDoesNotTraverse() async {
        await MainActor.run {
            var deep: FormulaNode = .number("1")
            for _ in 0..<64 { deep = .paren([deep], close: .real) }
            for expression: [FormulaNode] in [[deep], Array(repeating: .number("1"), count: 4097)] {
                let converted = SnapshotToMathList.convert(EditorSnapshot(expression: expression, cursor: Cursor()))
                XCTAssertTrue(converted.mathList.atoms.isEmpty)
                XCTAssertTrue(converted.cells.isEmpty)
                XCTAssertTrue(converted.ghostParens.isEmpty)
            }
        }
    }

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

    // M1 P3-05 Case 1a: Tapping middle of linear expression lands on corresponding interior cursor slot
    func testP305Case1_TapLinearExpressionMiddleMovesCursorToTargetSlot() async {
        let (tapCursorBetweenPlusAndTwo, tapCursorStart, tapCursorEnd) = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "+", "2", "+", "3"] {
                model.sendKey(key)
            }
            let label = MTMathUILabel(frame: CGRect(x: 0, y: 0, width: 380, height: 150))
            label.fontSize = 34
            label.contentInsets = MTEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
            let converted = SnapshotToMathList.convert(model.snapshot)
            label.mathList = converted.mathList
            label.ensureDisplayLayout()

            let firstPlusRect = CellOverlayModel.atomSliceRect(
                inCellPath: [],
                atomRange: 1..<2,
                converted: converted,
                in: label
            ) ?? .zero
            let twoRect = CellOverlayModel.atomSliceRect(
                inCellPath: [],
                atomRange: 2..<3,
                converted: converted,
                in: label
            ) ?? .zero

            let betweenPoint = CGPoint(x: (firstPlusRect.maxX + twoRect.minX) / 2, y: twoRect.midY)
            let middleCursor = model.tapFormula(at: betweenPoint, in: label)
            let startCursor = model.tapFormula(at: CGPoint(x: 4, y: twoRect.midY), in: label)
            let endCursor = model.tapFormula(at: CGPoint(x: 340, y: twoRect.midY), in: label)
            return (middleCursor, startCursor, endCursor)
        }

        XCTAssertEqual(tapCursorBetweenPlusAndTwo, Cursor(path: [], position: 2))
        XCTAssertEqual(tapCursorStart, Cursor(path: [], position: 0))
        XCTAssertEqual(tapCursorEnd, Cursor(path: [], position: 5))
    }

    // M1 P3-05 Case 1b & Case 2: Tapping nested fraction numerator/denominator/empty radical index and crossing fraction boundary
    func testP305Case1And2_TapNestedCellsAndCrossFractionBoundaryInWritingOrder() async throws {
        let numPath = [CursorPath(atom: 0, slot: .numerator)]
        let denPath = [CursorPath(atom: 0, slot: .denominator)]
        let idxPath = [CursorPath(atom: 0, slot: .index)]

        let (tappedDenBetweenXAndPlus, tappedNumAfterThree, afterRightIntoDen, afterLeftBackToNum, tappedEmptyIndex, idxIsEmpty, idxWidth) = try await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["3", "▭/▭", "x", "+", "1", "→"] {
                model.sendKey(key)
            }
            let label = MTMathUILabel(frame: CGRect(x: 0, y: 0, width: 380, height: 150))
            label.fontSize = 34
            label.contentInsets = MTEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
            let converted = SnapshotToMathList.convert(model.snapshot)
            label.mathList = converted.mathList
            label.ensureDisplayLayout()
            let overlay = CellOverlayModel.resolve(converted: converted, snapshot: model.snapshot, in: label)

            let xRect = try XCTUnwrap(
                CellOverlayModel.atomSliceRect(
                    inCellPath: denPath,
                    atomRange: 0..<1,
                    converted: converted,
                    in: label
                )
            )
            let plusRect = try XCTUnwrap(
                CellOverlayModel.atomSliceRect(
                    inCellPath: denPath,
                    atomRange: 1..<2,
                    converted: converted,
                    in: label
                )
            )
            let denPoint = CGPoint(x: (xRect.maxX + plusRect.minX) / 2, y: xRect.midY)
            let denCursor = model.tapFormula(at: denPoint, in: label)

            let numCell = try XCTUnwrap(overlay.cell(at: numPath))
            let numRightPoint = CGPoint(x: numCell.rawRect.maxX, y: numCell.rawRect.midY)
            let numCursor = model.tapFormula(at: numRightPoint, in: label)

            model.sendKey("→")
            let rightSnap = model.snapshot.cursor
            model.sendKey("←")
            let leftSnap = model.snapshot.cursor

            // Empty nth-root index cell hit-test on reused MTMathUILabel
            let rootModel = CalculatorScreenModel(enableAnimation: false)
            rootModel.sendKey("ⁿ√")
            rootModel.sendKey("8")
            let rootConverted = SnapshotToMathList.convert(rootModel.snapshot)
            label.mathList = rootConverted.mathList
            label.ensureDisplayLayout()
            let rootOverlay = CellOverlayModel.resolve(converted: rootConverted, snapshot: rootModel.snapshot, in: label)
            let idxCell = try XCTUnwrap(rootOverlay.cell(at: idxPath))
            let idxCursor = rootModel.tapFormula(
                at: CGPoint(x: idxCell.rect.midX, y: idxCell.rect.midY),
                in: label
            )

            return (denCursor, numCursor, rightSnap, leftSnap, idxCursor, idxCell.isEmpty, idxCell.rect.width)
        }

        XCTAssertEqual(tappedDenBetweenXAndPlus, Cursor(path: denPath, position: 1))
        XCTAssertEqual(tappedNumAfterThree, Cursor(path: numPath, position: 1))
        XCTAssertEqual(afterRightIntoDen, Cursor(path: denPath, position: 0))
        XCTAssertEqual(afterLeftBackToNum, Cursor(path: numPath, position: 1))
        XCTAssertTrue(idxIsEmpty)
        XCTAssertGreaterThanOrEqual(idxWidth, 24)
        XCTAssertEqual(tappedEmptyIndex, Cursor(path: idxPath, position: 0))
    }

    // M1 P3-05 Cases 3 & 4: Long-pressing keyboard into trackpad mode updates cursor with drag and exits cleanly on release
    func testP305Case3And4_TrackpadDragUpdatesCursorAcrossDenominatorAndNumeratorThenEndsMode() async throws {
        let numPath = [CursorPath(atom: 0, slot: .numerator)]
        let denPath = [CursorPath(atom: 0, slot: .denominator)]

        let (kbActiveDuring, modelActiveDuring, cursorAfterLeftDrag, cursorAfterUpDrag, kbActiveAfter, modelActiveAfter) = try await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["3", "▭/▭", "x", "+", "1"] {
                model.sendKey(key)
            }
            let label = MTMathUILabel(frame: CGRect(x: 0, y: 0, width: 380, height: 150))
            label.fontSize = 34
            label.contentInsets = MTEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
            let converted = SnapshotToMathList.convert(model.snapshot)
            label.mathList = converted.mathList
            label.ensureDisplayLayout()
            let overlay = CellOverlayModel.resolve(converted: converted, snapshot: model.snapshot, in: label)

            let numCell = try XCTUnwrap(overlay.cell(at: numPath))
            let denCell = try XCTUnwrap(overlay.cell(at: denPath))

            var kbState = KeyboardInteractionState()
            kbState.beginTrackpad { event in
                model.handleTrackpad(event, in: label)
            }
            let kbActive = kbState.isTrackpadActive
            let mActive = model.isTrackpadActive

            // Drag horizontally left from denominator end (position 3) into denominator interior
            let leftDx = -Double(denCell.rect.width * 0.65)
            kbState.updateTrackpad(dx: leftDx, dy: 0) { event in
                model.handleTrackpad(event, in: label)
            }
            let afterLeft = model.snapshot.cursor

            // Drag upward from initial denominator end anchor to numerator vertical center
            let upDx = Double(numCell.rect.midX - overlay.cursorRect.midX)
            let upDy = Double(numCell.rect.midY - overlay.cursorRect.midY)
            kbState.updateTrackpad(dx: upDx, dy: upDy) { event in
                model.handleTrackpad(event, in: label)
            }
            let afterUp = model.snapshot.cursor

            // Release finger -> trackpad mode ends
            kbState.endTrackpad { event in
                model.handleTrackpad(event, in: label)
            }
            return (kbActive, mActive, afterLeft, afterUp, kbState.isTrackpadActive, model.isTrackpadActive)
        }

        XCTAssertTrue(kbActiveDuring)
        XCTAssertTrue(modelActiveDuring)
        XCTAssertEqual(cursorAfterLeftDrag.path, denPath)
        XCTAssertLessThan(cursorAfterLeftDrag.position, 3)
        XCTAssertEqual(cursorAfterUpDrag.path, numPath)
        XCTAssertFalse(kbActiveAfter)
        XCTAssertFalse(modelActiveAfter)
    }

    // T-P305-04 Cases 3 & 4: Sum lower/upper/body hit-testing and single onStateChange notification in layout-backed trackpad drag
    func testP305SumUpperLowerBodyHitTestAndTrackpadSingleNotification() async throws {
        let lowerPath = [CursorPath(atom: 0, slot: .lower)]
        let upperPath = [CursorPath(atom: 0, slot: .upper)]
        let bodyPath = [CursorPath(atom: 0, slot: .body)]

        let (tapLower, tapUpper, tapBody, jitterChanges, crossAtomChanges, endedChanges) = try await MainActor.run {
            let sumModel = CalculatorScreenModel(enableAnimation: false)
            for key in ["Σ", "1", "→", "5", "→", "k", "→"] {
                sumModel.sendKey(key)
            }
            let label = MTMathUILabel(frame: CGRect(x: 0, y: 0, width: 420, height: 180))
            label.fontSize = 34
            label.contentInsets = MTEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
            let sumConverted = SnapshotToMathList.convert(sumModel.snapshot)
            label.mathList = sumConverted.mathList
            label.ensureDisplayLayout()
            let sumOverlay = CellOverlayModel.resolve(converted: sumConverted, snapshot: sumModel.snapshot, in: label)

            let lowerCell = try XCTUnwrap(sumOverlay.cell(at: lowerPath))
            let upperCell = try XCTUnwrap(sumOverlay.cell(at: upperPath))
            let bodyCell = try XCTUnwrap(sumOverlay.cell(at: bodyPath))

            let hitLower = sumModel.tapFormula(at: CGPoint(x: lowerCell.rawRect.maxX, y: lowerCell.rawRect.midY), in: label)
            let hitUpper = sumModel.tapFormula(at: CGPoint(x: upperCell.rawRect.maxX, y: upperCell.rawRect.midY), in: label)
            let hitBody = sumModel.tapFormula(at: CGPoint(x: bodyCell.rawRect.maxX, y: bodyCell.rawRect.midY), in: label)

            let dragModel = CalculatorScreenModel(enableAnimation: false)
            for key in ["3", "▭/▭", "x", "+", "1"] {
                dragModel.sendKey(key)
            }
            let dragConverted = SnapshotToMathList.convert(dragModel.snapshot)
            label.mathList = dragConverted.mathList
            label.ensureDisplayLayout()
            let dragOverlay = CellOverlayModel.resolve(converted: dragConverted, snapshot: dragModel.snapshot, in: label)
            let denCell = try XCTUnwrap(dragOverlay.cell(at: [CursorPath(atom: 0, slot: .denominator)]))

            var notifyCount = 0
            dragModel.onStateChange = { notifyCount += 1 }
            dragModel.handleTrackpad(.began, in: label) // +1

            notifyCount = 0
            dragModel.handleTrackpad(.moved(dx: -0.2, dy: 0), in: label)
            let afterJitter = notifyCount

            notifyCount = 0
            dragModel.handleTrackpad(.moved(dx: -Double(denCell.rect.width * 0.65), dy: 0), in: label)
            let afterCrossAtom = notifyCount

            notifyCount = 0
            dragModel.handleTrackpad(.moved(dx: -Double(denCell.rect.width * 0.65), dy: 0), in: label)
            XCTAssertEqual(notifyCount, 0)

            notifyCount = 0
            dragModel.handleTrackpad(.ended, in: label)
            let afterEnded = notifyCount

            return (hitLower, hitUpper, hitBody, afterJitter, afterCrossAtom, afterEnded)
        }

        XCTAssertEqual(tapLower.path, lowerPath)
        XCTAssertEqual(tapUpper.path, upperPath)
        XCTAssertEqual(tapBody.path, bodyPath)
        XCTAssertEqual(jitterChanges, 0)
        XCTAssertEqual(crossAtomChanges, 1)
        XCTAssertEqual(endedChanges, 1)
    }

    // T-P305-05 Cases 3, 4 & 5: Reusing MTMathUILabel across fraction/radical/log/power and tapping before manual mathList assignment refreshes stale displayList while preserving fast-path placeholder colors
    func testP305ReusedLabelAndUnsyncedModelSynchronizeDisplayListForEmptySlots() async throws {
        let idxPath = [CursorPath(atom: 0, slot: .index)]
        let radPath = [CursorPath(atom: 0, slot: .radicand)]
        let logBasePath = [CursorPath(atom: 0, slot: .base)]
        let powBasePath = [CursorPath(atom: 0, slot: .base)]
        let powExpPath = [CursorPath(atom: 0, slot: .exponent)]

        let result = try await MainActor.run {
            let label = MTMathUILabel(frame: CGRect(x: 0, y: 0, width: 420, height: 180))
            label.fontSize = 34
            label.contentInsets = MTEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)

            // 1. Prime `label` with a fraction so `_displayList` caches an MTFractionDisplay
            let fracModel = CalculatorScreenModel(enableAnimation: false)
            for key in ["3", "▭/▭", "x", "+", "1"] {
                fracModel.sendKey(key)
            }
            let fracConverted = SnapshotToMathList.convert(fracModel.snapshot)
            label.mathList = fracConverted.mathList
            _ = CellOverlayModel.resolve(converted: fracConverted, snapshot: fracModel.snapshot, in: label)
            let fracDisplayID = ObjectIdentifier(try XCTUnwrap(label.displayList))

            // 2. Reuse the same `label` for dual-empty nth-root (`ⁿ√`)
            let dualEmptyRoot = CalculatorScreenModel(enableAnimation: false)
            dualEmptyRoot.sendKey("ⁿ√")
            let dualRootConverted = SnapshotToMathList.convert(dualEmptyRoot.snapshot)
            label.mathList = dualRootConverted.mathList
            let dualRootOverlay = CellOverlayModel.resolve(
                converted: dualRootConverted,
                snapshot: dualEmptyRoot.snapshot,
                in: label
            )
            let dualRootDisplay = try XCTUnwrap(label.displayList)
            let dualRootDisplayID = ObjectIdentifier(dualRootDisplay)
            let emptyIdxCell = try XCTUnwrap(dualRootOverlay.cell(at: idxPath))
            let emptyRadCell = try XCTUnwrap(dualRootOverlay.cell(at: radPath))

            // Calling atomSliceRect on the same ConvertedFormula must hit fast-path and preserve placeholder clear color
            _ = CellOverlayModel.atomSliceRect(
                inCellPath: [],
                atomRange: 0..<1,
                converted: dualRootConverted,
                in: label
            )
            let displayIDAfterSlice = ObjectIdentifier(try XCTUnwrap(label.displayList))
            let radSubDisplay = dualRootDisplay.subDisplays.compactMap { $0 as? MTRadicalDisplay }.first
            let degreePlaceholderHasClearOverride = (radSubDisplay?.degree?.subDisplays.first?.localTextColor != nil)

            let hitDualIdx = dualEmptyRoot.tapFormula(
                at: CGPoint(x: emptyIdxCell.rect.midX, y: emptyIdxCell.rect.midY),
                in: label
            )
            let hitDualRad = dualEmptyRoot.tapFormula(
                at: CGPoint(x: emptyRadCell.rect.midX, y: emptyRadCell.rect.midY),
                in: label
            )

            // 3. Reuse the same `label` for `logₐ` (empty base) and `xⁿ` (empty base + empty exponent)
            let logModel = CalculatorScreenModel(enableAnimation: false)
            for key in ["logₐ", "→", "8"] {
                logModel.sendKey(key)
            }
            let logConverted = SnapshotToMathList.convert(logModel.snapshot)
            label.mathList = logConverted.mathList
            let logOverlay = CellOverlayModel.resolve(converted: logConverted, snapshot: logModel.snapshot, in: label)
            let logBaseCell = try XCTUnwrap(logOverlay.cell(at: logBasePath))
            let hitLogBase = logModel.tapFormula(
                at: CGPoint(x: logBaseCell.rect.midX, y: logBaseCell.rect.midY),
                in: label
            )

            let powModel = CalculatorScreenModel(enableAnimation: false)
            powModel.sendKey("xⁿ")
            let powConverted = SnapshotToMathList.convert(powModel.snapshot)
            label.mathList = powConverted.mathList
            let powOverlay = CellOverlayModel.resolve(converted: powConverted, snapshot: powModel.snapshot, in: label)
            let powBaseCell = try XCTUnwrap(powOverlay.cell(at: powBasePath))
            let powExpCell = try XCTUnwrap(powOverlay.cell(at: powExpPath))
            let hitPowBase = powModel.tapFormula(
                at: CGPoint(x: powBaseCell.rect.midX, y: powBaseCell.rect.midY),
                in: label
            )
            let hitPowExp = powModel.tapFormula(
                at: CGPoint(x: powExpCell.rect.midX, y: powExpCell.rect.midY),
                in: label
            )

            // 4. Direct `tapFormula` when `label` still holds stale fraction before view representable refresh
            let refLabel = MTMathUILabel(frame: label.frame)
            refLabel.fontSize = label.fontSize
            refLabel.contentInsets = label.contentInsets
            let unsyncedRoot = CalculatorScreenModel(enableAnimation: false)
            unsyncedRoot.sendKey("ⁿ√")
            unsyncedRoot.sendKey("8")
            let unsyncedConverted = SnapshotToMathList.convert(unsyncedRoot.snapshot)
            refLabel.mathList = unsyncedConverted.mathList
            let refOverlay = CellOverlayModel.resolve(
                converted: unsyncedConverted,
                snapshot: unsyncedRoot.snapshot,
                in: refLabel
            )
            let refIdxCell = try XCTUnwrap(refOverlay.cell(at: idxPath))

            label.mathList = fracConverted.mathList
            _ = CellOverlayModel.resolve(converted: fracConverted, snapshot: fracModel.snapshot, in: label)
            let hitUnsyncedIdx = unsyncedRoot.tapFormula(
                at: CGPoint(x: refIdxCell.rect.midX, y: refIdxCell.rect.midY),
                in: label
            )

            return ReusedLabelSyncResult(
                fracDisplayID: fracDisplayID,
                dualRootDisplayID: dualRootDisplayID,
                displayIDAfterSlice: displayIDAfterSlice,
                degreePlaceholderHasClearOverride: degreePlaceholderHasClearOverride,
                emptyIdxWidth: emptyIdxCell.rect.width,
                emptyRadWidth: emptyRadCell.rect.width,
                logBaseWidth: logBaseCell.rect.width,
                powBaseWidth: powBaseCell.rect.width,
                powExpWidth: powExpCell.rect.width,
                hitDualIdx: hitDualIdx,
                hitDualRad: hitDualRad,
                hitLogBase: hitLogBase,
                hitPowBase: hitPowBase,
                hitPowExp: hitPowExp,
                hitUnsyncedIdx: hitUnsyncedIdx
            )
        }

        XCTAssertNotEqual(result.fracDisplayID, result.dualRootDisplayID)
        XCTAssertEqual(result.dualRootDisplayID, result.displayIDAfterSlice)
        XCTAssertTrue(result.degreePlaceholderHasClearOverride)
        XCTAssertGreaterThanOrEqual(result.emptyIdxWidth, 24)
        XCTAssertGreaterThanOrEqual(result.emptyRadWidth, 24)
        XCTAssertGreaterThanOrEqual(result.logBaseWidth, 24)
        XCTAssertGreaterThanOrEqual(result.powBaseWidth, 24)
        XCTAssertGreaterThanOrEqual(result.powExpWidth, 24)
        XCTAssertEqual(result.hitDualIdx, Cursor(path: idxPath, position: 0))
        XCTAssertEqual(result.hitDualRad, Cursor(path: radPath, position: 0))
        XCTAssertEqual(result.hitLogBase, Cursor(path: logBasePath, position: 0))
        XCTAssertEqual(result.hitPowBase, Cursor(path: powBasePath, position: 0))
        XCTAssertEqual(result.hitPowExp, Cursor(path: powExpPath, position: 0))
        XCTAssertEqual(result.hitUnsyncedIdx, Cursor(path: idxPath, position: 0))
    }
}

private struct ReusedLabelSyncResult: Sendable {
    let fracDisplayID: ObjectIdentifier
    let dualRootDisplayID: ObjectIdentifier
    let displayIDAfterSlice: ObjectIdentifier
    let degreePlaceholderHasClearOverride: Bool
    let emptyIdxWidth: CGFloat
    let emptyRadWidth: CGFloat
    let logBaseWidth: CGFloat
    let powBaseWidth: CGFloat
    let powExpWidth: CGFloat
    let hitDualIdx: Cursor
    let hitDualRad: Cursor
    let hitLogBase: Cursor
    let hitPowBase: Cursor
    let hitPowExp: Cursor
    let hitUnsyncedIdx: Cursor
}
#endif
