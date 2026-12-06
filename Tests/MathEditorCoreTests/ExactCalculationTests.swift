import MathEditorCore
import XCTest

final class ExactCalculationTests: XCTestCase {
    func testAddsFractionsEnteredOnTheKeyboard() throws {
        XCTAssertEqual(try calculate(["1", "fraction", "2", "right", "+", "1", "fraction", "3"]), "5/6")
    }

    func testMultiplicationPrecedesAddition() throws {
        XCTAssertEqual(try calculate(["1", "+", "2", "*", "3"]), "7")
    }

    func testImplicitMultiplicationWithGroup() throws {
        XCTAssertEqual(try calculate(["2", "(", "3", "+", "1", ")"]), "8")
    }

    func testZeroAndEmptyDenominatorReportDifferentFailures() {
        XCTAssertThrowsError(try calculate(["1", "fraction", "0"])) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .divisionByZero)
        }
        XCTAssertThrowsError(try calculate(["1", "fraction"])) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .incomplete)
        }
    }

    func testOverflowIsReported() {
        XCTAssertThrowsError(try calculate(["9223372036854775807", "+", "1"])) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .outOfRange)
        }
    }

    func testDisplaysExactAndRoundedDecimalFromTheSameFraction() throws {
        var editor = MathEditor()
        for key in ["5", "fraction", "6"] {
            editor.input(key)
        }
        let value = try ExactCalculation.value(for: editor.snapshot)
        XCTAssertEqual(value.exact, "5/6")
        XCTAssertEqual(value.decimal, "0.8333333333")

        editor.input("ac")
        for key in ["1", "fraction", "2"] { editor.input(key) }
        XCTAssertEqual(try ExactCalculation.value(for: editor.snapshot).decimal, "0.5")
    }

    private func calculate(_ keys: [String]) throws -> String {
        var editor = MathEditor()
        for key in keys {
            editor.input(key)
        }
        return try ExactCalculation.evaluate(editor.snapshot)
    }
}
