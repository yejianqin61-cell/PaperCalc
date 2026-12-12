import XCTest
@testable import PaperCalcUI

final class LinearSystemModelTests: XCTestCase {
    func testClearCurrentPreservesOtherDraftAndPrecision() {
        var model = LinearSystemModel()
        model.setDisplayPrecision(20)
        model.setValue("2", row: 0, column: 0)
        model.setDimension(3)
        for (i, row) in [["1", "0", "0", "1"], ["0", "1", "0", "2"], ["0", "0", "1", "3"]].enumerated() {
            for (j, value) in row.enumerated() { model.setValue(value, row: i, column: j) }
        }
        model.solve()
        XCTAssertNotNil(model.result)
        model.clearCurrent()
        XCTAssertEqual(model.rows, Array(repeating: Array(repeating: "", count: 4), count: 3))
        XCTAssertNil(model.result)
        XCTAssertNil(model.invalidCell)
        XCTAssertFalse(model.canToggleFormat)
        XCTAssertEqual(model.displayPrecision, 20)
        model.setDimension(2)
        XCTAssertEqual(model.value(row: 0, column: 0), "2")
        model.setDimension(3)
        XCTAssertEqual(model.rows, Array(repeating: Array(repeating: "", count: 4), count: 3))
    }
    func testSwitchingDimensionsPreservesBothDraftsAndClearsResult() {
        var model = LinearSystemModel()
        for (i, row) in [["1", "1", "5"], ["1", "-1", "1"]].enumerated() {
            for (j, value) in row.enumerated() { model.setValue(value, row: i, column: j) }
        }
        model.solve()
        XCTAssertEqual(model.result, "x = 3，y = 2")
        model.setDimension(3)
        XCTAssertNil(model.result)
        model.setValue("1/", row: 0, column: 0)
        model.setValue("-0.5", row: 2, column: 3)
        model.setDimension(2)
        XCTAssertEqual(model.rows, [["1", "1", "5"], ["1", "-1", "1"]])
        XCTAssertEqual(model.value(row: 2, column: 3), "")
        XCTAssertNil(model.result)
        model.solve()
        XCTAssertEqual(model.result, "x = 3，y = 2")
        model.setDimension(3)
        XCTAssertEqual(model.rows[0][0], "1/")
        XCTAssertEqual(model.rows[2][3], "-0.5")
        XCTAssertNil(model.result)
    }
    func testFractionResultsToggleAndPrecision() {
        var model = LinearSystemModel()
        for (i, row) in [["3", "0", "1"], ["0", "6", "-1"]].enumerated() {
            for (j, value) in row.enumerated() { model.setValue(value, row: i, column: j) }
        }
        model.solve()
        XCTAssertEqual(model.result, "x = 1/3，y = -1/6")
        XCTAssertTrue(model.canToggleFormat)
        model.toggleFormat()
        XCTAssertEqual(model.result, "x ≈ 0.3333333333，y ≈ -0.1666666667")
        model.setDisplayPrecision(15)
        XCTAssertEqual(model.result, "x ≈ 0.333333333333333，y ≈ -0.166666666666667")
        model.setDisplayPrecision(30)
        XCTAssertEqual(model.result, "x ≈ 0.333333333333333333333333333333，y ≈ -0.166666666666666666666666666667")
        model.setDisplayPrecision(31)
        XCTAssertEqual(model.displayPrecision, 30)
        model.toggleFormat()
        XCTAssertEqual(model.result, "x = 1/3，y = -1/6")
        model.toggleFormat()
        model.setValue("2", row: 0, column: 2)
        XCTAssertNil(model.result)
        XCTAssertFalse(model.canToggleFormat)
        XCTAssertFalse(model.isShowingDecimal)
    }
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
        XCTAssertEqual(model.invalidCell?.row, 0)
        XCTAssertEqual(model.invalidCell?.column, 0)
        model.setValue("0.5", row: 0, column: 0)
        model.setValue("1/0", row: 1, column: 2)
        model.solve()
        XCTAssertEqual(model.invalidCell?.row, 1)
        XCTAssertEqual(model.invalidCell?.column, 2)
    }
    func testPastedCoefficientsThroughModel() {
        var model = LinearSystemModel()
        for (i, row) in [[" +1 ", " 0 ", " +1/2 "], [" 0 ", " +1 ", " -0.5 "]].enumerated() {
            for (j, value) in row.enumerated() { model.setValue(value, row: i, column: j) }
        }
        model.solve()
        XCTAssertEqual(model.result, "x = 1/2，y = -1/2")
        XCTAssertNil(model.invalidCell)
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
        XCTAssertEqual(model.invalidCell?.row, 0)
        XCTAssertEqual(model.invalidCell?.column, 0)
        model.setValue("1", row: 0, column: 0)
        XCTAssertNil(model.invalidCell)
        model.solve()
        XCTAssertEqual(model.invalidCell?.column, 1)
        model.setDimension(3)
        XCTAssertNil(model.result)
        XCTAssertNil(model.invalidCell)
        XCTAssertEqual(model.rows.count, 3)
        for (i, row) in [["1", "0", "0", "1"], ["0", "1", "0", "2"], ["0", "0", "1", "3"]].enumerated() {
            for (j, value) in row.enumerated() { model.setValue(value, row: i, column: j) }
        }
        model.solve()
        XCTAssertEqual(model.result, "x = 1，y = 2，z = 3")
        model.setDimension(2)
        XCTAssertEqual(model.rows, [["1", "", ""], ["", "", ""]])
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
        XCTAssertEqual(model.invalidCell?.row, 0)
        XCTAssertEqual(model.invalidCell?.column, 0)
        XCTAssertEqual(model.cellErrorMessage, "此数值超出支持范围")
        model.setValue("1", row: 0, column: 0)
        XCTAssertNil(model.cellErrorMessage)
    }
    func testIntermediateOverflowIsNotAttributedToAField() {
        var model = LinearSystemModel()
        for (i, row) in [["1", "3037000500", "0"], ["3037000500", "1", "0"]].enumerated() {
            for (j, value) in row.enumerated() { model.setValue(value, row: i, column: j) }
        }
        model.solve()
        XCTAssertEqual(model.result, "计算超出支持范围")
        XCTAssertNil(model.invalidCell)
        XCTAssertNil(model.cellErrorMessage)
    }

    func testSettingUnchangedValuePreservesSolvedResultAndDecimalMode() {
        var model = LinearSystemModel()
        model.setDisplayPrecision(15)
        for (i, row) in [["3", "0", "1"], ["0", "6", "1"]].enumerated() {
            for (j, value) in row.enumerated() { model.setValue(value, row: i, column: j) }
        }
        model.solve()
        XCTAssertEqual(model.result, "x = 1/3，y = 1/6")
        model.toggleFormat()
        XCTAssertEqual(model.result, "x ≈ 0.333333333333333，y ≈ 0.166666666666667")
        model.setValue("1", row: 1, column: 2)
        XCTAssertEqual(model.result, "x ≈ 0.333333333333333，y ≈ 0.166666666666667")
        XCTAssertTrue(model.isShowingDecimal)
        model.setDisplayPrecision(30)
        XCTAssertEqual(model.result, "x ≈ 0.333333333333333333333333333333，y ≈ 0.166666666666666666666666666667")
    }
}
