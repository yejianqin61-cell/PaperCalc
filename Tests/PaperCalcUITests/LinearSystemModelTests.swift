import XCTest
@testable import PaperCalcUI

final class LinearSystemModelTests: XCTestCase {
    func testDecimalCoefficientsThroughModel() {
        var model = LinearSystemModel()
        for (i, row) in [["0.5", "1", "1"], ["1", "-0.5", "0"]].enumerated() {
            for (j, value) in row.enumerated() { model.setValue(value, row: i, column: j) }
        }
        model.solve()
        XCTAssertEqual(model.result, "x = 2/5，y = 4/5")
        model.setValue("0.1.2", row: 0, column: 0)
        model.solve()
        XCTAssertEqual(model.result, "请输入整数、小数或分数，分母不能为零")
    }
    func testSolveAndEditingInvalidatesResult() {
        var model = LinearSystemModel()
        for (i, row) in [["1", "1", "5"], ["1", "-1", "1"]].enumerated() {
            for (j, value) in row.enumerated() { model.setValue(value, row: i, column: j) }
        }
        model.solve()
        XCTAssertEqual(model.result, "x = 3，y = 2")
        model.setValue("2", row: 1, column: 2)
        XCTAssertNil(model.result)
        model.solve()
        XCTAssertEqual(model.result, "x = 7/2，y = 3/2")
    }
    func testDimensionAndErrors() {
        var model = LinearSystemModel()
        model.solve()
        XCTAssertEqual(model.result, "请输入整数、小数或分数，分母不能为零")
        model.setDimension(3)
        XCTAssertNil(model.result)
        XCTAssertEqual(model.rows.count, 3)
        for (i, row) in [["1", "0", "0", "1"], ["0", "1", "0", "2"], ["0", "0", "1", "3"]].enumerated() {
            for (j, value) in row.enumerated() { model.setValue(value, row: i, column: j) }
        }
        model.solve()
        XCTAssertEqual(model.result, "x = 1，y = 2，z = 3")
        model.setDimension(2)
        XCTAssertEqual(model.rows, [["", "", ""], ["", "", ""]])
        XCTAssertNil(model.result)
    }
    func testSingularAndOverflow() {
        var model = LinearSystemModel()
        for (i, row) in [["1", "1", "2"], ["2", "2", "4"]].enumerated() {
            for (j, value) in row.enumerated() { model.setValue(value, row: i, column: j) }
        }
        model.solve(); XCTAssertEqual(model.result, "无穷多解")
        model.setValue("5", row: 1, column: 2)
        model.solve(); XCTAssertEqual(model.result, "无解")
        model.setValue("999999999999999999999999", row: 0, column: 0)
        model.solve(); XCTAssertEqual(model.result, "计算超出支持范围")
    }
}
