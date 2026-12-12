import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class FormulaReadableTextTests: XCTestCase {
    func testPlainArithmetic() {
        expect([n("123"), plus, n("456")], "123+456")
    }

    func testCompoundDenominatorIsParenthesised() {
        expect([.fraction([n("3")], [x, plus, n("1")])], "3/(x+1)")
    }

    func testSumOfSimpleFractions() {
        expect([.fraction([n("1")], [n("3")]), plus, .fraction([n("1")], [n("6")])], "1/3+1/6")
    }

    func testEmptyDenominatorShowsABox() {
        expect([.fraction([n("3")], [])], "3/□")
    }

    func testSquareRoots() {
        expect([.radical(index: nil, radicand: [n("2")])], "√2")
        expect([.radical(index: nil, radicand: [x, plus, n("1")])], "√(x+1)")
    }

    func testCubeRoot() {
        expect([.radical(index: [n("3")], radicand: [n("8")])], "3√(8)")
    }

    func testPowers() {
        expect([.power([x], [n("2")])], "x^2")
        expect([.power([x], [.variable("n"), plus, n("1")])], "x^(n+1)")
    }

    func testFunctionAbsoluteValueAndLogarithm() {
        expect([.function("sin", [n("30")], close: .real)], "sin(30)")
        expect([.abs([x], close: .real)], "|x|")
        expect([.log(base: [n("2")], argument: [n("8")])], "log_2(8)")
    }

    func testEveryEmptySlotShowsABox() {
        expect([.fraction([], [n("2")])], "□/2")
        expect([.fraction([], [])], "□/□")
        expect([.power([x], [])], "x^□")
        expect([.power([], [n("2")])], "□^2")
        expect([.function("sin", [], close: .ghost)], "sin(□)")
        expect([.abs([], close: .ghost)], "|□|")
        expect([.paren([], close: .ghost)], "(□)")
        expect([.log(base: [], argument: [n("8")])], "log_□(8)")
        expect([.log(base: [n("2")], argument: [])], "log_2(□)")
        expect([.radical(index: [], radicand: [n("8")])], "□√(8)")
    }

    func testEmptySquareRootShowsABox() {
        let text = FormulaReadableText.text(for: [.radical(index: nil, radicand: [])])
        XCTAssertTrue(text == "√□" || text == "√(□)", text)
    }

    func testEmptyCalculusSlotsShowBoxes() {
        let formulas: [FormulaNode] = [
            .integral(lower: [], upper: [], body: [], variable: "x"),
            .sum(lower: [], upper: [], body: []),
            .derivative(variable: "x", body: [])
        ]
        for formula in formulas {
            let text = FormulaReadableText.text(for: [formula])
            XCTAssertTrue(text.contains("□"), text)
        }
    }

    func testCompoundNumeratorAndDenominatorAreParenthesised() {
        expect([.fraction([x, plus, n("1")], [n("2")])], "(x+1)/2")
        expect([.fraction([.operatorSymbol("-"), n("3")], [n("4")])], "(-3)/4")
        expect([.fraction([.fraction([n("1")], [n("2")])], [n("3")])], "(1/2)/3")
        expect([.fraction([n("1")], [.fraction([n("2")], [n("3")])])], "1/(2/3)")
        expect([.fraction([n("1")], [.power([x], [n("2")])])], "1/(x^2)")
        expect([.fraction([.radical(index: nil, radicand: [n("2")])], [n("2")])], "(√2)/2")
    }

    func testCompoundBaseAndExponentAreParenthesised() {
        expect([.power([.fraction([n("1")], [n("2")])], [n("2")])], "(1/2)^2")
        expect([.power([x], [.fraction([n("1")], [n("2")])])], "x^(1/2)")
        expect([.power([.power([x], [n("2")])], [n("3")])], "(x^2)^3")
        expect([.power([x], [.power([.variable("y")], [n("2")])])], "x^(y^2)")
        expect([.power([x], [.operatorSymbol("-"), n("1")])], "x^(-1)")
        expect([.power([x, plus, n("1")], [n("2")])], "(x+1)^2")
    }

    func testAtomicOperandsStayBare() {
        let group = FormulaNode.paren([x, plus, n("1")], close: .real)
        expect([.fraction([n("1.5")], [n("20")])], "1.5/20")
        expect([.fraction([.variable("π")], [n("2")])], "π/2")
        expect([.fraction([group], [n("2")])], "(x+1)/2")
        expect([.fraction([n("3")], [.abs([x], close: .real)])], "3/|x|")
        expect([.fraction([n("1")], [.function("sin", [x], close: .real)])], "1/sin(x)")
        expect([.power([group], [n("2")])], "(x+1)^2")
        expect([.power([.abs([x], close: .real)], [n("2")])], "|x|^2")
        expect([.power([.function("cos", [x], close: .real)], [n("2")])], "cos(x)^2")
    }

    func testUnclosedBracketsReadLikeClosedOnes() {
        expect([.function("sin", [n("30")], close: .ghost)], "sin(30)")
        expect([.abs([x], close: .ghost)], "|x|")
        expect([.paren([x, plus, n("1")], close: .ghost)], "(x+1)")
        expect([.paren([x, plus, n("1")], close: .real)], "(x+1)")
    }

    func testFractionsKeepTheirGroupingInsideAFraction() {
        let sum: [FormulaNode] = [.fraction([n("1")], [n("3")]), plus, .fraction([n("1")], [n("6")])]
        expect([.fraction(sum, [n("2")])], "(1/3+1/6)/2")
    }

    func testRootsOfCompoundRadicands() {
        let half = FormulaNode.fraction([n("1")], [n("2")])
        expect([.radical(index: nil, radicand: [half])], "√(1/2)")
        expect([.radical(index: [n("3")], radicand: [half])], "3√(1/2)")
        expect([.radical(index: [n("3")], radicand: [x, plus, n("1")])], "3√(x+1)")
    }

    func testCompoundArguments() {
        expect([.function("sin", [x, plus, n("1")], close: .real)], "sin(x+1)")
        expect([.function("tanh", [.fraction([n("1")], [n("2")])], close: .real)], "tanh(1/2)")
        expect([.log(base: [n("10")], argument: [x, plus, n("1")])], "log_10(x+1)")
    }

    func testFormulasTypedInTheEditor() {
        expect(typed(["1", "2", "3", "+", "4", "5", "6"]), "123+456")
        expect(typed(["3", "fraction", "x", "+", "1"]), "3/(x+1)")
        expect(typed(["3", "fraction"]), "3/□")
        expect(typed(["x", "pow", "n", "+", "1"]), "x^(n+1)")
        expect(typed(["sqrt", "2"]), "√2")
        expect(typed(["sin", "3", "0"]), "sin(30)")
        expect(typed(["abs", "x"]), "|x|")
        expect(typed(["log_a", "2", "right", "8"]), "log_2(8)")
    }

    func testLogarithmWithoutABaseHasNoEmptyBaseSlot() {
        let text = FormulaReadableText.text(for: [.log(base: nil, argument: [n("8")])])
        XCTAssertTrue(text.hasSuffix("(8)"), text)
        XCTAssertFalse(text.contains("□"), text)
        XCTAssertFalse(text.contains("_"), text)
    }

    func testEmptyFormula() {
        let text = FormulaReadableText.text(for: [])
        XCTAssertTrue(text.isEmpty || text == "□", text)
    }

    func testEveryNodeKindKeepsAllOfItsContent() {
        let nodes: [FormulaNode] = [
            n("101"),
            .variable("y"),
            plus,
            .fraction([n("102")], [n("103")]),
            .power([n("104")], [n("105")]),
            .radical(index: [n("106")], radicand: [n("107")]),
            .log(base: [n("108")], argument: [n("109")]),
            .integral(lower: [n("110")], upper: [n("111")], body: [n("112")], variable: "t"),
            .sum(lower: [n("113")], upper: [n("114")], body: [n("115")]),
            .derivative(variable: "u", body: [n("116")]),
            .function("sinh", [n("117")], close: .real),
            .paren([n("118")], close: .real),
            .abs([n("119")], close: .real)
        ]
        for node in nodes {
            let text = FormulaReadableText.text(for: [node])
            XCTAssertFalse(text.isEmpty, "\(node)")
            XCTAssertTrue(isReadable(text), text)
        }
        let combined = FormulaReadableText.text(for: nodes)
        for value in 101...119 {
            XCTAssertTrue(combined.contains(String(value)), "missing \(value) in \(combined)")
        }
        XCTAssertTrue(combined.contains("y"), combined)
        XCTAssertTrue(combined.contains("sinh"), combined)
    }

    func testDeeplyNestedFractionsKeepEveryGroup() {
        var nodes: [FormulaNode] = [n("1")]
        for _ in 0..<60 { nodes = [.fraction(nodes, [n("2")])] }
        let text = FormulaReadableText.text(for: nodes)
        XCTAssertEqual(text.filter { $0 == "/" }.count, 60)
        XCTAssertEqual(text.filter { $0 == "(" }.count, 59)
        XCTAssertTrue(isReadable(text), text)
    }

    func testRandomFormulasStayReadable() {
        var builder = RandomFormulaBuilder(state: 20261210)
        var failures: [String] = []
        for _ in 0..<400 {
            builder.reset()
            let nodes = builder.sequence()
            let text = FormulaReadableText.text(for: nodes)
            let keepsNumbers = builder.numbers.allSatisfy { text.contains($0) }
            let boxesMatch = text.contains("□") == builder.hasEmptySlot
            if !isReadable(text) || !keepsNumbers || (!nodes.isEmpty && !boxesMatch) {
                failures.append("\(nodes) -> \(text)")
            }
        }
        XCTAssertTrue(failures.isEmpty, "\(failures.count) bad texts, first: \(failures.prefix(3))")
    }

    func testNaturalLogarithmIsNamed() {
        expect([.log(base: nil, argument: [n("8")])], "ln(8)")
    }

    func testStructuresNextToEachOtherShowAMultiplication() {
        expect([.radical(index: nil, radicand: [n("2")]), n("3")], "√2×3")
        expect([.fraction([n("1")], [n("3")]), n("2")], "1/3×2")
        expect([.power([x], [n("2")]), n("3")], "x^2×3")
        expect([n("3"), .radical(index: nil, radicand: [x, plus, n("1")])], "3×√(x+1)")
        expect([n("2"), .fraction([n("1")], [n("3")])], "2×1/3")
        expect([n("2"), .radical(index: [n("3")], radicand: [n("8")])], "2×3√(8)")
        expect([n("2"), .power([n("3")], [n("2")])], "2×3^2")
    }

    func testOrdinaryImpliedMultiplicationStaysBare() {
        expect([n("2"), x], "2x")
        expect([n("2"), .power([x], [n("2")])], "2x^2")
        expect([n("2"), .paren([x, plus, n("1")], close: .real)], "2(x+1)")
        expect([n("2"), .function("sin", [x], close: .real)], "2sin(x)")
    }

    private var x: FormulaNode { .variable("x") }

    private var plus: FormulaNode { .operatorSymbol("+") }

    private func n(_ text: String) -> FormulaNode { .number(text) }

    private func typed(_ keys: [String]) -> [FormulaNode] {
        var editor = MathEditor()
        for key in keys { editor.input(key) }
        return editor.expression
    }

    private func expect(_ nodes: [FormulaNode], _ expected: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(FormulaReadableText.text(for: nodes), expected, file: file, line: line)
    }

    private func isReadable(_ text: String) -> Bool {
        var depth = 0
        for character in text {
            if character == "(" { depth += 1 }
            if character == ")" {
                depth -= 1
                if depth < 0 { return false }
            }
        }
        return depth == 0 && !text.contains("\\") && !text.contains("sqrt")
    }
}

private struct RandomFormulaBuilder {
    var state: UInt64
    var numbers: [String] = []
    var hasEmptySlot = false

    init(state: UInt64) {
        self.state = state
    }

    mutating func reset() {
        numbers = []
        hasEmptySlot = false
    }

    mutating func sequence() -> [FormulaNode] {
        var nodes: [FormulaNode] = []
        for _ in 0..<(1 + roll(3)) { nodes.append(node(depth: 0)) }
        return nodes
    }

    private mutating func roll(_ bound: Int) -> Int {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        value ^= value >> 31
        return Int(value % UInt64(bound))
    }

    private mutating func slot(depth: Int) -> [FormulaNode] {
        let count = roll(depth >= 2 ? 2 : 3)
        if count == 0 { hasEmptySlot = true }
        var nodes: [FormulaNode] = []
        for _ in 0..<count { nodes.append(node(depth: depth + 1)) }
        return nodes
    }

    private mutating func leaf() -> FormulaNode {
        let value = String(70000 + numbers.count)
        numbers.append(value)
        return .number(value)
    }

    private mutating func node(depth: Int) -> FormulaNode {
        if depth > 2 { return leaf() }
        let next = depth
        switch roll(16) {
        case 0: return .variable("y")
        case 1: return .operatorSymbol("+")
        case 2:
            let top = slot(depth: next)
            return .fraction(top, slot(depth: next))
        case 3:
            let base = slot(depth: next)
            return .power(base, slot(depth: next))
        case 4:
            let index = roll(2) == 0 ? slot(depth: next) : nil
            return .radical(index: index, radicand: slot(depth: next))
        case 5:
            let base = roll(2) == 0 ? slot(depth: next) : nil
            return .log(base: base, argument: slot(depth: next))
        case 6: return .function("cos", slot(depth: next), close: .real)
        case 7: return .paren(slot(depth: next), close: .ghost)
        case 8: return .abs(slot(depth: next), close: .real)
        case 9:
            let lower = slot(depth: next)
            let upper = slot(depth: next)
            return .integral(lower: lower, upper: upper, body: slot(depth: next), variable: "t")
        case 10:
            let lower = slot(depth: next)
            let upper = slot(depth: next)
            return .sum(lower: lower, upper: upper, body: slot(depth: next))
        case 11: return .derivative(variable: "t", body: slot(depth: next))
        default: return leaf()
        }
    }
}
