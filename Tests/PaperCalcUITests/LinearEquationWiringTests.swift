import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class LinearEquationWiringTests: XCTestCase {
    func testSameBaseExponentialEquationFromKeyboard() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run {
            for key in ["eˣ", "x", "→", "方程＝", "eˣ", "2", "→", "="] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationResult == "x = 2" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = 2", "snapshot: \(model.snapshot)") }
    }

    func testNonintegerExponentialRootIsNotReportedAsNoSolution() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run {
            for key in ["2", "xⁿ", "x", "→", "方程＝", "3", "="] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationResult == "暂不支持此算式" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "暂不支持此算式")
        }
    }
    func testIntegerExponentialEquationFromKeyboard() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run {
            for key in ["2", "xⁿ", "x", "→", "方程＝", "8", "="] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationResult == "x = 3" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = 3", "snapshot: \(model.snapshot)") }
    }

    func testAbsoluteEquationNegativeTargetFromKeyboard() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run {
            for key in ["|x|", "x", "|x|", "方程＝", "(−)", "1", "="] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationResult == "无实数解" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "无实数解", "snapshot: \(model.snapshot)") }
    }
    func testAbsoluteEquationFromKeyboard() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run {
            for key in ["|x|", "x", "−", "2", "|x|", "方程＝", "5", "="] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationResult == "x = -3, 7" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = -3, 7", "snapshot: \(model.snapshot)") }
    }

    func testSquareRootEquationRejectsNegativeTargetThroughModel() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run {
            for key in ["√", "x", "→", "方程＝", "(−)", "2", "="] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationResult == "无实数解" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "无实数解", "snapshot: \(model.snapshot)") }
    }
    func testSquareRootEquationFromKeyboard() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run {
            for key in ["√", "x", "+", "1", "→", "方程＝", "2", "="] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationResult == "x = 3" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = 3", "snapshot: \(model.snapshot)") }
    }

    func testLinearRationalEquationFromKeyboardAndHistory() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let history = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: history) }
        await MainActor.run {
            for key in ["▭/▭", "x", "−", "1", "→", "x", "−", "2", "→", "方程＝", "0", "="] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationResult == "x = 1" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = 1", "snapshot: \(model.snapshot)") }
        let saved = try history.load()
        XCTAssertEqual(saved.count, 1)
        XCTAssertEqual(saved.first?.result, "x = 1")
    }
    func testZeroNumeratorRationalEquationFromKeyboard() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run {
            for key in ["0", "▭/▭", "x", "−", "2", "→", "方程＝", "0", "="] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationResult == "无穷多解（x ≠ 2）" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "无穷多解（x ≠ 2）", "snapshot: \(model.snapshot)") }
    }
    func testLinearRationalWithParenthesizedNumeratorFromKeyboard() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run {
            for key in ["(", "x", "−", "1", ")", "▭/▭", "x", "−", "2", "→", "方程＝", "0", "="] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationResult == "x = 1" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = 1", "snapshot: \(model.snapshot)") }
    }
    func testLinearRationalExcludedRootFromKeyboard() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run {
            for key in ["▭/▭", "x", "−", "1", "→", "x", "−", "1", "→", "方程＝", "0", "="] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationResult == "无实数解" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "无实数解") }
    }
    func testLinearRationalEquationThroughCalculatorModel() async throws {
        let x = FormulaNode.variable("x")
        let fraction = FormulaNode.fraction([x, .operatorSymbol("-"), .number("1")], [x, .operatorSymbol("-"), .number("2")])
        let snapshot = EditorSnapshot(expression: [fraction, .operatorSymbol("="), .number("0")], cursor: Cursor())
        let entry = CalculationHistoryEntry(snapshot: snapshot, formulaText: "(x-1)/(x-2)=0", result: "", angleUnit: "DEG", displayPrecision: 10)
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run { model.restoreHistory(entry); model.sendKey("=") }
        await waitForCalculationState { model.calculationResult == "x = 1" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = 1") }
    }

    func testMixedLargeDecimalEquationThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, _ in
                expression == "((5*x)+(0)-(1000))" ? ["200"] : []
            })
        }
        await MainActor.run { for key in ["0", ".", "5", "x", "=", "1", "0", "0", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = 200" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = 200") }
    }
    func testWholeSideParenthesesThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, _ in
                expression == "((2*x)+(1)-(5))" ? ["2"] : []
            })
        }
        await MainActor.run { for key in ["(", "2", "x", "+", "1", ")", "=", "5", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = 2" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = 2") }
    }
    func testWrappedScaledParenthesesThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, _ in
                expression == "((2)*x+(2))-((0)*x+(6))" ? ["2"] : []
            })
        }
        await MainActor.run { for key in ["(", "2", "(", "x", "+", "1", ")", ")", "=", "6", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = 2" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = 2") }
    }
    func testNestedConstantDivisionThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, _ in
                expression == "((3/2)*x+(0))-((0)*x+(3))" ? ["2"] : []
            })
        }
        await MainActor.run { for key in ["x", "+", "(", "x", "/", "2", ")", "=", "3", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = 2" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = 2") }
    }
    func testConstantDenominatorEquationThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, _ in
                expression == "((1/2)*x+(0))-((0)*x+(3))" ? ["6"] : []
            })
        }
        await MainActor.run { for key in ["x", "/", "2", "=", "3", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = 6" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = 6") }
    }
    func testNestedScaledGroupThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, _ in
                expression == "((3)*x+(2))-((0)*x+(8))" ? ["2"] : []
            })
        }
        await MainActor.run { for key in ["x", "+", "(", "2", "(", "x", "+", "1", ")", ")", "=", "8", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = 2" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = 2") }
    }
    func testScaledParenthesesThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, _ in
                expression == "((2)*x+(2))-((0)*x+(6))" ? ["2"] : []
            })
        }
        await MainActor.run { for key in ["2", "(", "x", "+", "1", ")", "=", "6", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = 2" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = 2")
            XCTAssertTrue(model.equationExplanation?.first?.contains("展开") == true)
        }
    }
    func testQuadraticNumericRootOrderPersistsInDecimalView() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, _ in
                expression == "((9)*x**2+(-36)*x+(20))" ? ["10/3", "2/3"] : []
            })
        }
        let x = FormulaNode.variable("x")
        let snapshot = EditorSnapshot(expression: [.number("9"), .power([x], [.number("2")]), .operatorSymbol("-"), .number("36"), x, .operatorSymbol("+"), .number("20"), .operatorSymbol("="), .number("0")], cursor: Cursor())
        let entry = CalculationHistoryEntry(snapshot: snapshot, formulaText: "9x²-36x+20=0", result: "", angleUnit: "DEG", displayPrecision: 10)
        await MainActor.run { model.restoreHistory(entry); model.sendKey("=") }
        await waitForCalculationState { model.calculationResult == "x = 2/3, 10/3" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = 2/3, 10/3")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "x ≈ 0.6666666667, 3.333333333")
        }
    }
    func testQuadraticTwoRootsToggleDecimalAndKeepHistory() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let history = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, _ in
                expression == "((9)*x**2+(0)*x+(-1))" ? ["1/3", "-1/3"] : []
            }, historyStore: history)
        }
        let x = FormulaNode.variable("x")
        let snapshot = EditorSnapshot(expression: [.number("9"), .power([x], [.number("2")]), .operatorSymbol("="), .number("1")], cursor: Cursor())
        let entry = CalculationHistoryEntry(snapshot: snapshot, formulaText: "9x²=1", result: "", angleUnit: "DEG", displayPrecision: 10)
        await MainActor.run { model.restoreHistory(entry); model.sendKey("=") }
        await waitForCalculationState { model.calculationResult == "x = -1/3, 1/3" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = -1/3, 1/3")
            XCTAssertTrue(model.canToggleCalculationFormat)
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "x ≈ -0.3333333333, 0.3333333333")
            XCTAssertNotNil(model.equationExplanation)
            model.setDisplayPrecision(15)
            XCTAssertEqual(model.calculationResult, "x ≈ -0.333333333333333, 0.333333333333333")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "x = -1/3, 1/3")
        }
        XCTAssertEqual(try history.load().first?.result, "x = -1/3, 1/3")
    }
    func testQuadraticDoubleRootTogglesDecimalAndKeepsExplanation() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let history = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, _ in
                expression == "((9)*x**2+(-6)*x+(1))" ? ["1/3"] : []
            }, historyStore: history)
        }
        let x = FormulaNode.variable("x")
        let snapshot = EditorSnapshot(expression: [.number("9"), .power([x], [.number("2")]), .operatorSymbol("-"), .number("6"), x, .operatorSymbol("+"), .number("1"), .operatorSymbol("="), .number("0")], cursor: Cursor())
        let entry = CalculationHistoryEntry(snapshot: snapshot, formulaText: "9x²-6x+1=0", result: "", angleUnit: "DEG", displayPrecision: 10)
        await MainActor.run { model.restoreHistory(entry); model.sendKey("=") }
        await waitForCalculationState { model.calculationResult == "x = 1/3" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = 1/3")
            XCTAssertTrue(model.canToggleCalculationFormat)
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "x ≈ 0.3333333333")
            XCTAssertNotNil(model.equationExplanation)
            model.setDisplayPrecision(15)
            XCTAssertEqual(model.calculationResult, "x ≈ 0.333333333333333")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "x = 1/3")
        }
        XCTAssertEqual(try history.load().first?.result, "x = 1/3")
    }
    func testSquareFreeQuadraticRootsThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, _ in
                expression == "((1)*x**2+(0)*x+(-2))" ? ["sqrt(2)", "-sqrt(2)"] : []
            })
        }
        await MainActor.run { for key in ["x", "x²", "=", "2", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = -sqrt(2), sqrt(2)" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = -sqrt(2), sqrt(2)")
            XCTAssertTrue(model.canToggleCalculationFormat)
            XCTAssertNotNil(model.equationExplanation)
            model.setDisplayPrecision(10)
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "x ≈ -1.414213562, 1.414213562")
            XCTAssertNotNil(model.equationExplanation)
            model.setDisplayPrecision(30)
            XCTAssertEqual(model.calculationResult, "x ≈ -1.41421356237309504880168872421, 1.41421356237309504880168872421")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "x = -sqrt(2), sqrt(2)")
        }
    }
    func testQuadraticEquationThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, _ in
                expression == "((1)*x**2+(0)*x+(-4))" ? ["2", "-2"] : []
            })
        }
        await MainActor.run { for key in ["x", "x²", "=", "4", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = -2, 2" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = -2, 2")
            XCTAssertTrue(model.equationExplanation?.contains { $0.contains("Δ = b² − 4ac = 16") } == true)
        }
    }
    func testFourDigitCoefficientThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, variable in
                XCTAssertEqual(expression, "((9999*x)+(0)-(1))")
                XCTAssertEqual(variable, "x")
                return ["1/9999"]
            })
        }
        await MainActor.run { for key in ["9", "9", "9", "9", "x", "=", "1", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = 1/9999" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = 1/9999")
            XCTAssertNotNil(model.equationExplanation)
        }
    }
    func testDecimalCoefficientThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, _ in expression == "((5*x)+(10)-(20))" ? ["2"] : [] })
        }
        await MainActor.run { for key in ["0", ".", "5", "x", "+", "1", "=", "2", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = 2" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = 2")
            XCTAssertTrue(model.equationExplanation?.first?.contains("乘以 10") == true)
        }
    }
    func testFractionalRootSwitchesFormatWithoutLosingExplanationOrHistory() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let history = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["1/3"] }, historyStore: history) }
        await MainActor.run { for key in ["3", "x", "=", "1", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = 1/3" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = 1/3")
            XCTAssertTrue(model.canToggleCalculationFormat)
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "x ≈ 0.3333333333")
            XCTAssertEqual(model.equationExplanation?.count, 3)
            model.setDisplayPrecision(15)
            XCTAssertEqual(model.calculationResult, "x ≈ 0.333333333333333")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "x = 1/3")
            model.toggleCalculationFormat()
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "x = 1/3")
            XCTAssertFalse(model.isShowingDecimal)
            for key in ["AC", "ANS", "+", "1", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "4/3")
        }
        XCTAssertTrue(try history.load().contains { $0.result == "x = 1/3" })
    }
    func testScalarLeftDegenerateExplanationThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in
                XCTFail("degenerate equations must not reach the solver")
                return []
            })
        }
        for (keys, expected, scaled) in [
            (["3", "方程＝", "0", "x", "+", "3", "="], "无穷多解", false),
            (["3", "方程＝", "0", "x", "+", "4", "="], "无解", false),
            (["0", ".", "2", "5", "方程＝", "0", "x", "+", "0", ".", "2", "5", "="], "无穷多解", true),
            (["0", ".", "2", "5", "方程＝", "0", "x", "+", "0", ".", "5", "0", "="], "无解", true)
        ] {
            await MainActor.run {
                model.sendKey("AC")
                for key in keys { model.sendKey(key) }
            }
            try await Task.sleep(for: .milliseconds(100))
            await MainActor.run {
                XCTAssertEqual(model.calculationResult, expected)
                let steps = model.equationExplanation ?? []
                XCTAssertEqual(steps.count, scaled ? 5 : 4)
                if scaled { XCTAssertTrue(steps.first?.contains("乘以 100") == true) }
                XCTAssertTrue(steps.dropFirst(scaled ? 1 : 0).first?.contains("交换") == true)
            }
        }
    }
    func testExplicitRelationAllowsScalarLeftWithoutChangingEquals() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, _ in expression == "((2*x)+(1)-(3))" ? ["1"] : [] })
        }
        await MainActor.run {
            for key in ["3", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "3")
            model.sendKey("AC")
            for key in ["3", "方程＝", "1", "+", "2", "x", "="] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationResult == "x = 1" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = 1"); XCTAssertEqual(model.equationExplanation?.count, 4) }
    }
    func testLeftConstantFirstThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, _ in expression == "((2*x)+(3)-(7))" ? ["2"] : [] })
        }
        await MainActor.run { for key in ["3", "+", "2", "x", "=", "7", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = 2" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = 2"); XCTAssertEqual(model.equationExplanation?.count, 3) }
    }
    func testRightConstantFirstThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, _ in
                expression == "((2*x)+(1)-((-1*x)+(3)))" ? ["2/3"] : []
            })
        }
        await MainActor.run { for key in ["2", "x", "+", "1", "=", "3", "−", "x", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = 2/3" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = 2/3"); XCTAssertEqual(model.equationExplanation?.count, 3) }
    }
    func testLateEquationResultCannotReplaceNewFormula() async throws {
        let started = expectation(description: "equation started")
        let returned = expectation(description: "old equation returned")
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in
                started.fulfill()
                try? await Task.sleep(for: .milliseconds(200))
                returned.fulfill()
                return ["1/2"]
            })
        }
        await MainActor.run { for key in ["2", "x", "+", "3", "=", "4", "="] { model.sendKey(key) } }
        await fulfillment(of: [started], timeout: 2)
        await MainActor.run { for key in ["AC", "3"] { model.sendKey(key) } }
        await fulfillment(of: [returned], timeout: 2)
        await waitForCalculationState { model.calculationPreview == "3" }
        await MainActor.run { XCTAssertEqual(model.calculationPreview, "3"); XCTAssertNil(model.calculationResult); XCTAssertNil(model.equationExplanation) }
    }

    func testTimedOutEquationIsNotStored() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let history = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let returned = expectation(description: "timed-out solver returned")
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in
                try? await Task.sleep(for: .seconds(1))
                returned.fulfill()
                return ["1/2"]
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(2), timeout: .milliseconds(20)), historyStore: history)
        }
        await MainActor.run { for key in ["2", "x", "+", "3", "=", "4", "="] { model.sendKey(key) } }
        await fulfillment(of: [returned], timeout: 2)
        await waitForCalculationState { model.calculationResult == "计算超时" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "计算超时"); XCTAssertNil(model.equationExplanation) }
        XCTAssertTrue(try history.load().isEmpty)
    }

    func testEquationHistoryRestoresAndResolves() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let history = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["1/2"] }, historyStore: history) }
        await MainActor.run { for key in ["2", "x", "+", "3", "=", "4", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        let entry = try XCTUnwrap(history.load().first)
        XCTAssertEqual(entry.result, "x = 1/2")
        await MainActor.run { model.sendKey("AC"); model.restoreHistory(entry); model.sendKey("=") }
        await waitForCalculationState { model.calculationResult == "x = 1/2" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = 1/2"); XCTAssertEqual(model.equationExplanation?.count, 3) }
    }
    func testVariablesOnBothSidesThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, _ in
                expression == "((2*x)+(1)-((1*x)+(3)))" ? ["2"] : []
            })
        }
        await MainActor.run { for key in ["2", "x", "+", "1", "=", "x", "+", "3", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = 2" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = 2"); XCTAssertEqual(model.equationExplanation?.count, 3) }
    }

    func testEqualCoefficientsClassifiedWithoutSolver() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in XCTFail("equal coefficients must not reach solver"); return [] }) }
        await MainActor.run { for key in ["x", "+", "1", "=", "x", "+", "1", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "无穷多解" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "无穷多解"); XCTAssertEqual(model.equationExplanation?.count, 3); XCTAssertFalse(model.canToggleCalculationFormat) }
    }
    func testTwoDigitDecimalEquationThroughEditor() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, _ in
            return expression == "((1250*x)+(0)-(2500))" ? ["2"] : []
        }) }
        await MainActor.run { for key in ["1", "2", ".", "5", "0", "x", "=", "2", "5", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = 2" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = 2")
            XCTAssertTrue(model.equationExplanation?.first?.contains("乘以 100") == true)
        }
    }
    func testHundredthsEquationThroughEditor() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, _ in
            XCTAssertEqual(expression, "((25*x)+(100)-(200))")
            return ["4"]
        }) }
        await MainActor.run { for key in ["0", ".", "2", "5", "x", "+", "1", "=", "2", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = 4" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = 4")
            XCTAssertTrue(model.equationExplanation?.first?.contains("乘以 100") == true)
        }
    }
    func testTwoDigitEquationThroughEditor() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["-2"] }) }
        await MainActor.run { for key in ["1", "2", "x", "+", "3", "4", "=", "1", "0", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = -2" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = -2"); XCTAssertEqual(model.equationExplanation?.count, 3) }
    }
    func testZeroCoefficientShowsCorrectClassificationAndSteps() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in XCTFail("zero coefficient must not reach polynomial solver"); return [] }) }
        await MainActor.run { for key in ["0", "x", "+", "2", "=", "2", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "无穷多解" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "无穷多解")
            XCTAssertEqual(model.equationExplanation?.count, 3)
            model.sendKey("AC")
            for key in ["0", "x", "+", "2", "=", "3", "="] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationResult == "无解" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "无解"); XCTAssertEqual(model.equationExplanation?.count, 3) }
    }
    func testImplicitCoefficientThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["3"] })
        }
        await MainActor.run { for key in ["x", "=", "3", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = 3" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = 3"); XCTAssertEqual(model.equationExplanation?.count, 3); XCTAssertFalse(model.canToggleCalculationFormat) }
    }
    func testEquationInputSolutionAndExplanation() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, variable in
                XCTAssertEqual(expression, "((2*x)+(3)-(4))")
                XCTAssertEqual(variable, "x")
                return ["1/2"]
            })
        }
        await MainActor.run { for key in ["2", "x", "+", "3", "=", "4", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = 1/2" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = 1/2")
            XCTAssertEqual(model.equationExplanation?.count, 3)
            model.sendKey("AC")
            XCTAssertNil(model.equationExplanation)
        }
    }

    func testWrongKernelRootIsRejected() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["2"] }) }
        await MainActor.run { for key in ["2", "x", "+", "3", "=", "4", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "暂不支持此算式" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "暂不支持此算式"); XCTAssertNil(model.equationExplanation) }
    }
}
