import XCTest
@testable import PaperCalcUI

final class StatisticsRowsTests: XCTestCase {
    private func single(_ input: String) -> [LabeledResult] {
        var model = StatisticsModel()
        model.setInput(input)
        model.calculate()
        return model.result.map { StatisticsRows.rows(for: $0) } ?? []
    }

    private func paired(_ x: String, _ y: String) -> [LabeledResult] {
        var model = StatisticsModel()
        model.setMode(.paired)
        model.setInput(x)
        model.setPairedInput(y)
        model.calculate()
        return model.pairedResult.map { StatisticsRows.rows(for: $0) } ?? []
    }

    private func value(_ label: String, in rows: [LabeledResult]) -> String? {
        rows.first { $0.label == label }?.value
    }

    func testSingleVariableRowsComeInOrder() {
        let rows = single("1, 2, 3")
        XCTAssertEqual(
            rows.map(\.label),
            ["数量", "均值", "最小值", "中位数", "最大值", "极差", "总体方差", "样本方差", "总体标准差", "样本标准差"]
        )
        XCTAssertEqual(rows.prefix(8).map(\.value), ["3", "2", "1", "2", "3", "2", "2/3", "1"])
    }

    func testOneValueSaysTheSampleFiguresNeedMoreData() {
        let rows = single("5")
        XCTAssertEqual(value("样本方差", in: rows), "至少需要两个数据")
        XCTAssertEqual(value("样本标准差", in: rows), "至少需要两个数据")
    }

    func testPairedRegressionLine() {
        let rows = paired("1,2,3", "2,4,6")
        XCTAssertEqual(value("回归", in: rows), "y = (2)x + (0)")
        XCTAssertEqual(value("Pearson 相关系数 r", in: rows), "1")
    }

    func testConstantXHasNoRegression() {
        XCTAssertEqual(value("回归", in: paired("1,1,1", "1,2,3")), "不可确定：X 数据没有变化")
    }

    func testMissingRegressionIsReadWithoutASecondColon() {
        let regression = paired("1,1,1", "1,2,3").first { $0.label == "回归" }
        XCTAssertEqual(regression?.spoken, "回归不可确定：X 数据没有变化")
    }

    func testRowIsReadAsOneSentence() {
        XCTAssertEqual(LabeledResult(label: "均值", value: "2").spoken, "均值：2")
    }
}
