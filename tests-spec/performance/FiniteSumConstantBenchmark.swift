import Foundation
@main struct Benchmark {
    static func main() throws {
        let lower: [FormulaNode] = [.variable("k"), .operatorSymbol("="), .number("1")]
        let node = FormulaNode.sum(lower: lower, upper: [.number("10000")], body: [.fraction([.number("1")], [.number("4")])])
        let snapshot = EditorSnapshot(expression: [node], cursor: Cursor())
        var timings: [Double] = []
        for _ in 0..<7 {
            let start = ContinuousClock.now
            let result = try FiniteSum.evaluate(snapshot)
            precondition(result == "2500")
            let duration = start.duration(to: .now).components
            timings.append(Double(duration.seconds) * 1000 + Double(duration.attoseconds) / 1e15)
        }
        timings.sort()
        print(String(format: "median_ms=%.4f min_ms=%.4f max_ms=%.4f", timings[3], timings[0], timings[6]))
    }
}
