import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class StatisticsRowWordingTests: XCTestCase {
    private func previousScreen(_ result: ExactStatistics.Result) -> [String] {
        [
            "数量：\(result.count)",
            "均值：\(result.mean)",
            "最小值：\(result.minimum)",
            "中位数：\(result.median)",
            "最大值：\(result.maximum)",
            "极差：\(result.range ?? "超出精确支持范围")",
            "总体方差：\(result.populationVariance)",
            "样本方差：\(result.sampleVariance ?? (result.count < 2 ? "至少需要两个数据" : "超出精确支持范围"))",
            "总体标准差：\(result.populationStandardDeviation ?? "根式超出精确支持范围")",
            "样本标准差：\(result.sampleStandardDeviation ?? (result.count < 2 ? "至少需要两个数据" : result.sampleVariance == nil ? "方差超出精确支持范围" : "根式超出精确支持范围"))"
        ]
    }

    private func previousScreen(_ result: ExactStatistics.PairedResult) -> [String] {
        let regression: String
        if let slope = result.slope, let intercept = result.intercept {
            regression = "回归：y = (\(slope))x + (\(intercept))"
        } else {
            regression = result.regressionOutOfRange ? "回归超出精确支持范围" : "回归不可确定：X 数据没有变化"
        }
        return [
            "数量：\(result.count)",
            "X 均值：\(result.meanX)",
            "Y 均值：\(result.meanY)",
            "总体协方差：\(result.populationCovariance)",
            "样本协方差：\(result.sampleCovariance ?? (result.count < 2 ? "至少需要两个数据" : "超出精确支持范围"))",
            regression,
            "决定系数 R²：\(result.determination ?? (result.determinationOutOfRange ? "超出支持范围" : "数据没有变化，无法计算"))",
            "Pearson 相关系数 r：\(result.correlation ?? (result.correlationOutOfRange ? "超出精确支持范围" : "数据没有变化，无法计算"))"
        ]
    }

    private var samples: [[String]] {
        var all: [[String]] = [
            ["1", "2", "3"], ["5"], ["7", "7", "7"], ["1", "2"], ["-1/3", "0.25", "10"],
            ["2500000000", "-2500000000"], ["9000000000000000000", "-9000000000000000000"],
            ["1000000007", "998244353", "1"], ["1/999999937", "999999937"], ["3037000499", "-3037000499", "0"]
        ]
        var seed: UInt64 = 7
        for _ in 0..<60 {
            var values: [String] = []
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            for _ in 0..<(1 + Int((seed >> 33) % 6)) {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                let magnitude = [10, 1000, 100_000, 3_000_000_000][Int((seed >> 40) % 4)]
                values.append(String(Int((seed >> 17) % UInt64(magnitude * 2)) - magnitude))
            }
            all.append(values)
        }
        return all
    }

    func testSingleVariableRowsReadExactlyAsThePreviousScreen() {
        var compared = 0
        for values in samples {
            guard let result = try? ExactStatistics.summarize(values) else { continue }
            let rows = StatisticsRows.rows(for: result)
            XCTAssertEqual(rows.map(\.spoken), previousScreen(result), "\(values)")
            XCTAssertEqual(Set(rows.map(\.id)).count, rows.count, "\(values)")
            XCTAssertFalse(rows.contains { $0.label.isEmpty || $0.value.isEmpty }, "\(values)")
            compared += 1
        }
        XCTAssertGreaterThan(compared, 40)
    }

    func testPairedRowsReadExactlyAsThePreviousScreen() {
        var pairs: [([String], [String])] = [
            (["1", "2", "3"], ["2", "4", "6"]), (["1", "1", "1"], ["1", "2", "3"]), (["1", "2", "3"], ["5", "5", "5"]),
            (["1"], ["2"]), (["2500000000", "-2500000000"], ["1", "2"]), (["1", "2"], ["2500000000", "-2500000000"]),
            (["0", "1/999999937"], ["0", "999999937"]), (["0", "3037000499", "1"], ["3037000499", "0", "1"])
        ]
        let singles = samples
        for index in stride(from: 0, to: singles.count - 1, by: 2) {
            let count = min(singles[index].count, singles[index + 1].count)
            pairs.append((Array(singles[index].prefix(count)), Array(singles[index + 1].prefix(count))))
        }
        var compared = 0
        for (x, y) in pairs {
            guard let result = try? ExactStatistics.summarizePairs(x: x, y: y) else { continue }
            let rows = StatisticsRows.rows(for: result)
            XCTAssertEqual(rows.map(\.spoken), previousScreen(result), "\(x) \(y)")
            XCTAssertEqual(Set(rows.map(\.id)).count, rows.count, "\(x) \(y)")
            XCTAssertFalse(rows.contains { $0.label.isEmpty || $0.value.isEmpty }, "\(x) \(y)")
            compared += 1
        }
        XCTAssertGreaterThan(compared, 25)
    }
}
