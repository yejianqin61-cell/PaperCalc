import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class AsyncCombinatorialTests: XCTestCase {
    func testLateRatioDecimalCannotReplaceNewFormulaOrEnterHistory() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let history = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let started = expectation(description: "decimal conversion started")
        let returned = expectation(description: "cancelled conversion returned")
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false,
                asynchronousRatioDecimal: { _, _ in
                    started.fulfill()
                    try? await Task.sleep(for: .milliseconds(200))
                    returned.fulfill()
                    return "2.5"
                },
                asynchronousExactIntegerProgram: { program in program == "#21,F,#2,/" ? "5/2" : "1" },
                calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(2)),
                historyStore: history)
        }
        await MainActor.run { for key in ["2", "1", "n!", "/", "2", "="] { model.sendKey(key) } }
        await fulfillment(of: [started], timeout: 2)
        await MainActor.run { for key in ["AC", "3"] { model.sendKey(key) } }
        await fulfillment(of: [returned], timeout: 2)
        await waitForCalculationState { model.calculationPreview != nil }
        await MainActor.run {
            XCTAssertEqual(model.calculationPreview, "3")
            XCTAssertNil(model.calculationResult)
        }
        XCTAssertTrue(try history.load().isEmpty)
    }
    func testCancelledRatioDecimalDoesNotCommitExactResult() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let history = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false,
                asynchronousRatioDecimal: { _, _ in throw CancellationError() },
                asynchronousExactIntegerProgram: { _ in "5/2" }, historyStore: history)
        }
        await MainActor.run { for key in ["2", "1", "n!", "/", "2", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "无法计算") }
        XCTAssertTrue(try history.load().isEmpty)
    }

    func testRatioDecimalFailureKeepsExactResult() async throws {
        enum DecimalFailure: Error { case expected }
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false,
                asynchronousRatioDecimal: { _, _ in throw DecimalFailure.expected },
                asynchronousExactIntegerProgram: { _ in "5/2" })
        }
        await MainActor.run { for key in ["2", "1", "n!", "/", "2", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "5/2")
            XCTAssertFalse(model.canToggleCalculationFormat)
        }
    }
    func testCompoundLargeIntegerResultIsExact() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousExactIntegerProgram: { program in
                try await Task.sleep(for: .milliseconds(30))
                return program == "#21,F,#1,+" ? "51090942171709440001" : "wrong"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["2", "1", "n!", "+", "1", "="] { model.sendKey(key) }; XCTAssertNil(model.calculationResult) }
        await waitForCalculationState { model.calculationResult == "51090942171709440001" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "51090942171709440001") }
    }

    func testIntegerRatioFactorialInLargeExpression() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false,
                asynchronousExactIntegerProgram: { program in
                    program == "#05,#10,/,#6,#3,/,F,+,#21,F,+" ? "102181884343418880005/2" : "wrong"
                }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["0", ".", "5", "+", "(", "6", "/", "3", ")", "n!", "+", "2", "1", "n!", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "102181884343418880005/2") }
    }

    func testLargeRatioSquaredUsesExactProgram() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false,
                asynchronousRatioDecimal: { _, _ in "652571092998239527342818417364254720000.25" },
                asynchronousExactIntegerProgram: { program in
                    program == "#21,F,#1,+,#2,/,#2,P" ? "2610284371992958109371273669457018880001/4" : "wrong"
                }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["(", "(", "2", "1", "n!", "+", "1", ")", "/", "2", ")", "x²", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "2610284371992958109371273669457018880001/4")
            XCTAssertTrue(model.canToggleCalculationFormat)
        }
    }

    func testLargeIntegerPlusDecimalDisplaysExactRatio() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false,
                asynchronousRatioDecimal: { _, _ in "51090942171709440001.25" },
                asynchronousExactIntegerProgram: { program in
                    program == "#21,F,#125,#100,/,+" ? "204363768686837760005/4" : "wrong"
                }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["2", "1", "n!", "+", "1", ".", "2", "5", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "204363768686837760005/4")
            model.setDisplayPrecision(30)
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "51090942171709440001.25")
        }
    }

    func testCompoundLargeRatioDisplaysAndToggles() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false,
                asynchronousRatioDecimal: { _, _ in "25545471085854720000.83333333333333333333" },
                asynchronousExactIntegerProgram: { program in
                    program == "#21,F,#1,+,#2,/,#1,#3,/,+" ? "153272826515128320005/6" : "wrong"
                }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["(", "2", "1", "n!", "+", "1", ")", "/", "2", "+", "1", "/", "3", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "153272826515128320005/6")
            XCTAssertTrue(model.canToggleCalculationFormat)
            model.setDisplayPrecision(30)
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "25545471085854720000.8333333333")
        }
    }

    func testLargeRatioRemainsAvailableWhenDecimalFails() async throws {
        enum DecimalError: Error { case failed }
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false,
                asynchronousRatioDecimal: { _, _ in throw DecimalError.failed },
                asynchronousExactIntegerProgram: { _ in "51090942171709440001/2" },
                calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["(", "2", "1", "n!", "+", "1", ")", "/", "2", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "51090942171709440001/2")
            XCTAssertFalse(model.canToggleCalculationFormat)
        }
    }

    func testLargeRatioSwitchesBetweenExactAndDecimal() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false,
                asynchronousRatioDecimal: { _, _ in "25545471085854720000.50000000000000000000" },
                asynchronousExactIntegerProgram: { _ in "51090942171709440001/2" },
                calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["(", "2", "1", "n!", "+", "1", ")", "/", "2", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "51090942171709440001/2")
            XCTAssertTrue(model.canToggleCalculationFormat)
            model.setDisplayPrecision(30)
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "25545471085854720000.5")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "51090942171709440001/2")
        }
    }

    func testLargeRatioUsesExactBackgroundProgram() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousExactIntegerProgram: { program in
                try await Task.sleep(for: .milliseconds(30))
                return program == "#21,F,#1,+,#2,/" ? "51090942171709440001/2" : "wrong"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["(", "2", "1", "n!", "+", "1", ")", "/", "2", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "51090942171709440001/2") }
    }

    func testCompoundAbsoluteValueUsesExactBackgroundProgram() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousExactIntegerProgram: { program in
                try await Task.sleep(for: .milliseconds(30))
                return program == "#21,F,N,A,#1,+" ? "51090942171709440001" : "wrong"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["abs", "-", "2", "1", "n!", "abs", "+", "1", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "51090942171709440001") }
    }

    func testCompoundModuloUsesExactBackgroundProgram() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousExactIntegerProgram: { program in
                try await Task.sleep(for: .milliseconds(30))
                return program == "#21,F,#7,M,#1,+" ? "1" : "wrong"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["2", "1", "n!", "mod", "7", "+", "1", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "1" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "1") }
    }

    func testCompoundCombinationUsesExactBackgroundProgram() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousExactIntegerProgram: { program in
                try await Task.sleep(for: .milliseconds(30))
                return program == "#100,#50,K,#1,+" ? "100891344545564193334812497257" : "wrong"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["1", "0", "0", "nCr", "5", "0", "+", "1", "="] { model.sendKey(key) }; XCTAssertNil(model.calculationResult) }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "100891344545564193334812497257") }
    }

    func testCombinationsAndPermutationsSubmitAfterBackgroundCompletion() async throws {
        for (operation, expected) in [("nCr", "combination"), ("nPr", "permutation")] {
            let (gate, release) = AsyncStream<Void>.makeStream()
            let model = await MainActor.run {
                CalculatorScreenModel(enableAnimation: false, asynchronousCombinatorial: { n, r, combination in
                    var iterator = gate.makeAsyncIterator()
                    _ = await iterator.next()
                    guard n == 100, r == 50 else { return "wrong arguments" }
                    return combination ? "combination" : "permutation"
                }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
            }
            await MainActor.run {
                for key in ["1", "0", "0", operation, "5", "0", "="] { model.sendKey(key) }
                XCTAssertNil(model.calculationResult)
            }
            await waitForCalculationState { model.isCalculationLoading }
            await MainActor.run { XCTAssertTrue(model.isCalculationLoading) }
            release.finish()
            await waitForCalculationState { model.calculationResult == expected }
            await MainActor.run { XCTAssertEqual(model.calculationResult, expected) }
        }
    }

    func testLateCombinationResultIsIgnoredAfterEditOrCancel() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousCombinatorial: { _, _, _ in
                try? await Task.sleep(for: .milliseconds(100))
                return "stale"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run {
            for key in ["1", "0", "0", "nCr", "5", "0", "=", "AC", "2"] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationPreview != nil }
        await MainActor.run { XCTAssertEqual(model.calculationPreview, "2"); XCTAssertNil(model.calculationResult) }
        await MainActor.run {
            for key in ["AC", "1", "0", "0", "nPr", "5", "0"] { model.sendKey(key) }
            model.cancelCalculation()
        }
        try await Task.sleep(for: .milliseconds(130))
        await MainActor.run { XCTAssertNil(model.calculationPreview); XCTAssertFalse(model.isCalculationLoading) }
    }

    func testStructuredOperandsAndFactorialReplacement() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousFactorial: { _ in
                try? await Task.sleep(for: .milliseconds(100))
                return "old factorial"
            }, asynchronousCombinatorial: { n, r, combination in
                guard n == 100, r == 50, combination else { return "wrong operands" }
                try await Task.sleep(for: .milliseconds(40))
                return "combination"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run {
            for key in ["2", "1", "n!", "=", "AC", "(", "5", "0", "+", "5", "0", ")", "nCr", "(", "2", "5", "+", "2", "5", ")", "="] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "combination") }
    }

    func testCombinationTimeout() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousCombinatorial: { _, _, _ in
                try? await Task.sleep(for: .milliseconds(100))
                return "late"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .milliseconds(20)))
        }
        await MainActor.run { for key in ["1", "0", "0", "nCr", "5", "0", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "计算超时") }
    }
}
