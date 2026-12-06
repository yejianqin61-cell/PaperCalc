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

    private func calculate(_ keys: [String]) throws -> String {
        var editor = MathEditor()
        for key in keys {
            editor.input(key)
        }
        return try ExactCalculation.evaluate(editor.snapshot)
    }
}
