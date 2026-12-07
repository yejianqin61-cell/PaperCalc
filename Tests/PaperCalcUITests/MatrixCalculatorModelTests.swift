import XCTest
import PaperCalcUI

final class MatrixCalculatorModelTests: XCTestCase {
    func testFractionPivotBacktrackingThroughModel() {
        var model = MatrixCalculatorModel()
        model.setShape(.a, rows: 3, columns: 3)
        let a = "4000000007/4000000009"
        let rows = [[a, "0", "0"], ["0", "4000000037/4000000087", "0"], ["0", "0", "4000000087/4000000037"]]
        for (row, values) in rows.enumerated() {
            for (column, value) in values.enumerated() { model.setValue(value, matrix: .a, row: row, column: column) }
        }
        model.setOperation(.determinant)
        model.calculate()
        XCTAssertEqual(model.result, [[a]])
        XCTAssertNil(model.error)
    }
    func testDeterminantCancelsLargePivotsThroughModel() {
        var model = MatrixCalculatorModel()
        model.setShape(.a, rows: 4, columns: 4)
        let value = "3037000500", reciprocal = "1/3037000500"
        let rows = [[value, "0", "0", "0"], ["0", value, "0", "0"], ["0", "0", reciprocal, "0"], ["0", "0", "0", reciprocal]]
        for (row, values) in rows.enumerated() {
            for (column, value) in values.enumerated() { model.setValue(value, matrix: .a, row: row, column: column) }
        }
        model.setOperation(.determinant)
        model.calculate()
        XCTAssertEqual(model.result, [["1"]])
        XCTAssertNil(model.error)
    }
    func testLargeSingularDeterminantDisplaysZero() {
        var model = MatrixCalculatorModel()
        model.setShape(.a, rows: 3, columns: 3)
        let maximum = "9223372036854775807"
        let rows = [[maximum, "0", "0"], ["0", maximum, "0"], ["0", "0", "0"]]
        for (row, values) in rows.enumerated() {
            for (column, value) in values.enumerated() { model.setValue(value, matrix: .a, row: row, column: column) }
        }
        model.setOperation(.determinant)
        model.calculate()
        XCTAssertEqual(model.result, [["0"]])
        XCTAssertNil(model.error)
    }
    func testTraceCancellationThroughModel() {
        var model = MatrixCalculatorModel()
        model.setShape(.a, rows: 3, columns: 3)
        let values = [["9223372036854775807", "0", "0"], ["0", "1", "0"], ["0", "0", "-1"]]
        for (row, entries) in values.enumerated() {
            for (column, value) in entries.enumerated() { model.setValue(value, matrix: .a, row: row, column: column) }
        }
        model.setOperation(.trace)
        model.calculate()
        XCTAssertEqual(model.result, [["9223372036854775807"]])
        XCTAssertNil(model.error)
    }
    func testTraceThroughModelRequiresSquareAndInvalidatesResult() {
        var model = MatrixCalculatorModel()
        for (row, values) in [["1/2", "7"], ["-2", "-1/3"]].enumerated() {
            for (column, value) in values.enumerated() { model.setValue(value, matrix: .a, row: row, column: column) }
        }
        model.setOperation(.trace)
        model.calculate()
        XCTAssertEqual(model.result, [["1/6"]])
        model.setValue("2", matrix: .a, row: 0, column: 0)
        XCTAssertNil(model.result)
        model.calculate()
        XCTAssertEqual(model.result, [["5/3"]])
        model.setShape(.a, rows: 2, columns: 3)
        model.calculate()
        XCTAssertNil(model.result)
        XCTAssertEqual(model.error, "此运算要求矩阵 A 为方阵")
    }
    func testIntegerPowerInputAndErrors() {
        var model = MatrixCalculatorModel()
        for (row, values) in [["1", "1"], ["0", "1"]].enumerated() {
            for (column, value) in values.enumerated() { model.setValue(value, matrix: .a, row: row, column: column) }
        }
        model.setOperation(.power); model.setExponent("-2"); model.calculate()
        XCTAssertEqual(model.result, [["1", "-2"], ["0", "1"]])
        model.setExponent("1.5"); XCTAssertNil(model.result); model.calculate()
        XCTAssertEqual(model.error, "指数请输入 −10 至 10 的整数")
        model.setShape(.a, rows: 2, columns: 3); model.setExponent("0"); model.calculate()
        XCTAssertEqual(model.error, "此运算要求矩阵 A 为方阵")
    }
    func testScalarMultiplicationDoesNotRequireB() {
        var model = MatrixCalculatorModel()
        model.setShape(.a, rows: 1, columns: 2)
        model.setValue("1/2", matrix: .a, row: 0, column: 0)
        model.setValue("-3", matrix: .a, row: 0, column: 1)
        model.setOperation(.scale); model.setScalar("2/3"); model.calculate()
        XCTAssertEqual(model.result, [["1/3", "-2"]])
        model.setScalar("1/0"); XCTAssertNil(model.result); model.calculate()
        XCTAssertNotNil(model.error)
    }
    func testRectangularOperationsDimensionsAndDrafts() {
        var model = MatrixCalculatorModel()
        model.setShape(.a, rows: 2, columns: 3)
        model.setShape(.b, rows: 3, columns: 1)
        for (row, values) in [["1", "2", "3"], ["4", "5", "6"]].enumerated() {
            for (column, value) in values.enumerated() { model.setValue(value, matrix: .a, row: row, column: column) }
        }
        for (row, value) in ["1", "2", "3"].enumerated() { model.setValue(value, matrix: .b, row: row, column: 0) }
        model.setOperation(.multiply); model.calculate()
        XCTAssertEqual(model.result, [["14"], ["32"]])
        model.setOperation(.transpose); model.calculate()
        XCTAssertEqual(model.result, [["1", "4"], ["2", "5"], ["3", "6"]])
        model.setOperation(.rank); model.calculate()
        XCTAssertEqual(model.result, [["2"]])
        model.setOperation(.add); model.calculate()
        XCTAssertEqual(model.error, "矩阵加法要求行数和列数相同")
        model.setShape(.b, rows: 2, columns: 3)
        for row in 0..<2 { for column in 0..<3 { model.setValue("1", matrix: .b, row: row, column: column) } }
        model.calculate()
        XCTAssertEqual(model.result, [["2", "3", "4"], ["5", "6", "7"]])
        model.setOperation(.subtract); model.calculate()
        XCTAssertEqual(model.result, [["0", "1", "2"], ["3", "4", "5"]])
        model.setOperation(.determinant); model.calculate()
        XCTAssertEqual(model.error, "此运算要求矩阵 A 为方阵")
        model.setOperation(.multiply)
        model.setShape(.b, rows: 2, columns: 1); model.calculate()
        XCTAssertEqual(model.error, "矩阵乘法要求 A 的列数等于 B 的行数")
        model.setShape(.b, rows: 3, columns: 1)
        XCTAssertEqual(model.value(.b, row: 2, column: 0), "3")
        model.calculate()
        XCTAssertEqual(model.result, [["14"], ["32"]])
        model.setShape(.a, rows: 0, columns: 3)
        XCTAssertEqual(model.rowCount(.a), 2)
    }
    func testEntryCalculationSwitchingAndInvalidation() {
        var model = MatrixCalculatorModel()
        for (row, values) in [["1/2", "2"], ["3", "4"]].enumerated() {
            for (column, value) in values.enumerated() { model.setValue(value, matrix: .a, row: row, column: column) }
        }
        for (row, values) in [["1", "0"], ["0", "1"]].enumerated() {
            for (column, value) in values.enumerated() { model.setValue(value, matrix: .b, row: row, column: column) }
        }
        model.calculate()
        XCTAssertEqual(model.result, [["3/2", "2"], ["3", "5"]])
        model.setOperation(.multiply)
        XCTAssertNil(model.result)
        model.calculate()
        XCTAssertEqual(model.result, [["1/2", "2"], ["3", "4"]])
        model.setValue("not a number", matrix: .b, row: 1, column: 0)
        XCTAssertNil(model.result)
        model.calculate()
        XCTAssertEqual(model.invalidCell?.row, 1)
        XCTAssertEqual(model.invalidCell?.column, 0)
        XCTAssertEqual(model.invalidCell?.matrix, .b)
        XCTAssertNotNil(model.error)
        model.setOperation(.transpose)
        model.calculate()
        XCTAssertEqual(model.result, [["1/2", "3"], ["2", "4"]])
        XCTAssertNil(model.error)
        model.setOperation(.determinant)
        model.calculate()
        XCTAssertEqual(model.result, [["-4"]])
        model.setOperation(.inverse)
        model.calculate()
        XCTAssertEqual(model.result, [["-1", "1/2"], ["3/4", "-1/8"]])
        model.setValue("4", matrix: .a, row: 0, column: 1)
        model.setValue("8", matrix: .a, row: 1, column: 1)
        model.setValue("1", matrix: .a, row: 1, column: 0)
        model.calculate()
        XCTAssertEqual(model.error, "矩阵不可逆")
        XCTAssertNil(model.result)
    }

    func testResizeRetainsVisibleEntriesAndRejectsInvalidSizes() {
        var model = MatrixCalculatorModel()
        model.setValue("7", matrix: .a, row: 0, column: 0)
        model.setDimension(6)
        XCTAssertEqual(model.value(.a, row: 0, column: 0), "7")
        XCTAssertEqual(model.value(.a, row: 5, column: 5), "")
        model.setValue("11", matrix: .b, row: 5, column: 5)
        model.setDimension(2)
        model.setDimension(6)
        XCTAssertEqual(model.value(.b, row: 5, column: 5), "11")
        model.setDimension(7)
        XCTAssertEqual(model.dimension, 6)
        model.setDimension(1)
        model.setOperation(.transpose)
        model.calculate()
        XCTAssertEqual(model.result, [["7"]])
    }
}
