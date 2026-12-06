import Foundation

struct Scenario {
    let name: String
    let snapshot: EditorSnapshot
    let degrees: Bool
    let iterations: Int
}

let ordinary = EditorSnapshot(expression: [.number("1"), .operatorSymbol("+"), .number("2"), .operatorSymbol("*"), .number("3")], cursor: Cursor())
var wide: [FormulaNode] = []
for index in 0..<2000 {
    if index > 0 { wide.append(.operatorSymbol("+")) }
    wide.append(.number("1"))
}
let tangent = FormulaNode.function("tan", [.variable("pi"), .operatorSymbol("/"), .number("2"), .operatorSymbol("+"), .number("1")], close: .real)
let manyTangents = EditorSnapshot(expression: Array(repeating: tangent, count: 500), cursor: Cursor())
let fractionalPower = FormulaNode.power([.operatorSymbol("-"), .number("8")], [.fraction([.number("2")], [.number("6")])])
let manyFractionalPowers = EditorSnapshot(expression: Array(repeating: fractionalPower, count: 500), cursor: Cursor())
precondition(FormulaValidator.validate(manyFractionalPowers).isEmpty, "fractional-power benchmark must traverse a valid formula")
var deep: FormulaNode = .number("1")
for _ in 0..<64 { deep = .paren([deep], close: .real) }
let scenarios = [
    Scenario(name: "ordinary", snapshot: ordinary, degrees: true, iterations: 1000),
    Scenario(name: "wide-3999-nodes", snapshot: EditorSnapshot(expression: wide, cursor: Cursor()), degrees: true, iterations: 100),
    Scenario(name: "500-radian-tangents", snapshot: manyTangents, degrees: false, iterations: 100),
    Scenario(name: "500-reduced-fractional-powers", snapshot: manyFractionalPowers, degrees: true, iterations: 100),
    Scenario(name: "depth-limit", snapshot: EditorSnapshot(expression: [deep], cursor: Cursor()), degrees: true, iterations: 300)
]
var checksum = 0
for scenario in scenarios {
    for _ in 0..<10 { checksum += FormulaValidator.validate(scenario.snapshot, degrees: scenario.degrees).count }
    var samples: [Double] = []
    for _ in 0..<scenario.iterations {
        let start = DispatchTime.now().uptimeNanoseconds
        checksum += FormulaValidator.validate(scenario.snapshot, degrees: scenario.degrees).count
        let end = DispatchTime.now().uptimeNanoseconds
        samples.append(Double(end - start) / 1_000_000)
    }
    samples.sort()
    func percentile(_ p: Double) -> Double { samples[min(samples.count - 1, Int(Double(samples.count - 1) * p))] }
    print(String(format: "%@: n=%d p50=%.6fms p95=%.6fms p99=%.6fms max=%.6fms", scenario.name, scenario.iterations, percentile(0.50), percentile(0.95), percentile(0.99), samples.last!))
}
print("diagnostic checksum: \(checksum)")
