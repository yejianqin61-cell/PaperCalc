import MathEditorCore

public struct LabeledResult: Equatable, Identifiable, Sendable {
    public let label: String
    public let value: String
    public let spoken: String

    public init(label: String, value: String, spoken: String? = nil) {
        self.label = label
        self.value = value
        self.spoken = spoken ?? "\(label)：\(value)"
    }

    public var id: String { label }
}

public enum StatisticsRows {
    private static let needsMoreData = "至少需要两个数据"
    private static let beyondExactRange = "超出精确支持范围"
    private static let beyondRootRange = "根式超出精确支持范围"
    private static let noVariation = "数据没有变化，无法计算"

    public static func rows(for result: ExactStatistics.Result) -> [LabeledResult] {
        let tooFew = result.count < 2
        let sampleDeviationFallback = tooFew
            ? needsMoreData
            : result.sampleVariance == nil ? "方差超出精确支持范围" : beyondRootRange
        return [
            LabeledResult(label: "数量", value: "\(result.count)"),
            LabeledResult(label: "均值", value: result.mean),
            LabeledResult(label: "最小值", value: result.minimum),
            LabeledResult(label: "中位数", value: result.median),
            LabeledResult(label: "最大值", value: result.maximum),
            LabeledResult(label: "极差", value: result.range ?? beyondExactRange),
            LabeledResult(label: "总体方差", value: result.populationVariance),
            LabeledResult(label: "样本方差", value: result.sampleVariance ?? (tooFew ? needsMoreData : beyondExactRange)),
            LabeledResult(label: "总体标准差", value: result.populationStandardDeviation ?? beyondRootRange),
            LabeledResult(label: "样本标准差", value: result.sampleStandardDeviation ?? sampleDeviationFallback)
        ]
    }

    public static func rows(for result: ExactStatistics.PairedResult) -> [LabeledResult] {
        let regression: LabeledResult
        if let slope = result.slope, let intercept = result.intercept {
            regression = LabeledResult(label: "回归", value: "y = (\(slope))x + (\(intercept))")
        } else {
            let reason = result.regressionOutOfRange ? beyondExactRange : "不可确定：X 数据没有变化"
            regression = LabeledResult(label: "回归", value: reason, spoken: "回归\(reason)")
        }
        return [
            LabeledResult(label: "数量", value: "\(result.count)"),
            LabeledResult(label: "X 均值", value: result.meanX),
            LabeledResult(label: "Y 均值", value: result.meanY),
            LabeledResult(label: "总体协方差", value: result.populationCovariance),
            LabeledResult(
                label: "样本协方差",
                value: result.sampleCovariance ?? (result.count < 2 ? needsMoreData : beyondExactRange)
            ),
            regression,
            LabeledResult(
                label: "决定系数 R²",
                value: result.determination ?? (result.determinationOutOfRange ? "超出支持范围" : noVariation)
            ),
            LabeledResult(
                label: "Pearson 相关系数 r",
                value: result.correlation ?? (result.correlationOutOfRange ? beyondExactRange : noVariation)
            )
        ]
    }
}
