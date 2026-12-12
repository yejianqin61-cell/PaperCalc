import Foundation
import XCTest
@testable import PaperCalcUI

final class ResultTypesetterTests: XCTestCase {
    func testIntegersStayAsTheyAre() {
        expect("579", "579")
        expect("-9", "-9")
    }

    func testFraction() {
        expect("5/6", #"\frac{5}{6}"#)
    }

    func testNegativeFractionPutsTheSignOutside() {
        expect("-3/4", #"-\frac{3}{4}"#)
    }

    func testSquareRoot() {
        expect("√2", #"\sqrt{2}"#)
    }

    func testSquareRootOfFraction() {
        expect("√(2/3)", #"\sqrt{\frac{2}{3}}"#)
    }

    func testIndexedRoot() {
        expect("3√(-2)", #"\sqrt[3]{-2}"#)
    }

    func testPiMultipleAndPiFraction() {
        expect("2π", #"2\pi"#)
        expect("π/2", #"\frac{\pi}{2}"#)
    }

    func testNegativePiFraction() {
        expect("-3π/4", #"-\frac{3\pi}{4}"#)
    }

    func testTimesBeforeANumberIsWritten() {
        expect("2×3", #"2\times 3"#)
    }

    func testApproximation() {
        expect("≈0.881373587", #"\approx 0.881373587"#)
    }

    func testLargeScientificNotation() {
        expect("≈1.5e+30", #"\approx 1.5\times 10^{30}"#)
    }

    func testSmallNegativeScientificNotation() {
        expect("≈-2e-7", #"\approx -2\times 10^{-7}"#)
    }

    func testExactRootList() {
        expect("x = -3, 7", #"x=-3,\;7"#)
    }

    func testApproximateRootList() {
        expect("x ≈ -1.5, 1.5", #"x\approx -1.5,\;1.5"#)
    }

    func testRadicalRootList() {
        expect("x = -1/2*sqrt(2), 1/2*sqrt(2)", #"x=-\frac{1}{2}\sqrt{2},\;\frac{1}{2}\sqrt{2}"#)
    }

    func testPowerTimesNaturalLogarithm() {
        expect("2**x*log(2)", #"2^{x}\ln\left(2\right)"#)
    }

    func testQuotientOverRadical() {
        expect("x/sqrt(1 + x**2)", #"\frac{x}{\sqrt{1+x^{2}}}"#)
    }

    func testDenominatorLosesOnlyItsOuterParentheses() {
        expect("180/(pi*(1 + x**2))", #"\frac{180}{\pi\left(1+x^{2}\right)}"#)
    }

    func testPowerOfFunction() {
        expect("1 - tanh(x)**2", #"1-\tanh\left(x\right)^{2}"#)
    }

    func testChainRuleProduct() {
        expect("(1/90)*x*pi*cos((1/180)*x**2*pi)", #"\frac{1}{90}x\pi\cos\left(\frac{1}{180}x^{2}\pi\right)"#)
    }

    func testUnconvertibleInputsFromTheBriefReturnNil() {
        expectNil("")
        expectNil("无实数解")
        expectNil("计算超时")
        expectNil("1+")
        expectNil("(2")
        expectNil(String(repeating: "7", count: 201))
    }

    func testLongNumbersAreKeptDigitForDigit() {
        let numbers = ["0", "-18", "9223372036854775807", "100891344545564193334812497256",
                       "25545471085854720000.5", "0.333333333333333333333333333333",
                       String(repeating: "7", count: 200)]
        for number in numbers {
            expect(number, number)
        }
    }

    func testLengthLimitCountsCharactersNotBytes() {
        let atLimit = "x = π" + String(repeating: ", π", count: 65)
        XCTAssertEqual(atLimit.count, 200)
        XCTAssertGreaterThan(atLimit.utf8.count, 200)
        expect(atLimit, #"x=\pi"# + String(repeating: #",\;\pi"#, count: 65))
        expectNil(atLimit + " ")
    }

    func testHugeInputsReturnNil() {
        expectNil(String(repeating: "7", count: 100_000))
        expectNil(String(repeating: "(", count: 100_000))
        expectNil(String(repeating: "√", count: 100_000))
        expectNil("x = " + String(repeating: "1, ", count: 10_000) + "1")
    }

    func testMoreFractions() {
        expect("1/2", #"\frac{1}{2}"#)
        expect("100/3", #"\frac{100}{3}"#)
        expect("-1/5", #"-\frac{1}{5}"#)
        expect("102181884343418880005/2", #"\frac{102181884343418880005}{2}"#)
    }

    func testMorePiForms() {
        expect("π", #"\pi"#)
        expect("-π", #"-\pi"#)
        expect("pi", #"\pi"#)
        expect("12π", #"12\pi"#)
        expect("3π/4", #"\frac{3\pi}{4}"#)
        expect("-π/2", #"-\frac{\pi}{2}"#)
    }

    func testMoreRoots() {
        expect("√10", #"\sqrt{10}"#)
        expect("3√(2)", #"\sqrt[3]{2}"#)
        expect("12√(7)", #"\sqrt[12]{7}"#)
        expect("5√(-32)", #"\sqrt[5]{-32}"#)
        expect("3√(2/3)", #"\sqrt[3]{\frac{2}{3}}"#)
        expect("sqrt(2)", #"\sqrt{2}"#)
        expect("-sqrt(2)", #"-\sqrt{2}"#)
    }

    func testRootListsFromTheEquationSolver() {
        expect("x = 2", #"x=2"#)
        expect("x = 1, 2, 3", #"x=1,\;2,\;3"#)
        expect("x = 2/3, 10/3", #"x=\frac{2}{3},\;\frac{10}{3}"#)
        expect("x = -sqrt(2), 0, sqrt(2)", #"x=-\sqrt{2},\;0,\;\sqrt{2}"#)
        expect("x = -sqrt(2), 1/2, sqrt(2)", #"x=-\sqrt{2},\;\frac{1}{2},\;\sqrt{2}"#)
        expect("x ≈ 0.5", #"x\approx 0.5"#)
        expect("x ≈ -1.414213562, 0, 1.414213562", #"x\approx -1.414213562,\;0,\;1.414213562"#)
    }

    func testMoreApproximations() {
        expect("≈3.141592654", #"\approx 3.141592654"#)
        expect("≈-0.5", #"\approx -0.5"#)
        expect("≈1e-10", #"\approx 1\times 10^{-10}"#)
        expect("≈-1.234567891e+100", #"\approx -1.234567891\times 10^{100}"#)
    }

    func testMultiplicationSignIsDroppedUnlessANumberFollows() {
        expect("2*x", #"2x"#)
        expect("-2*x", #"-2x"#)
        expect("24*x", #"24x"#)
        expect("2×π", #"2\pi"#)
        expect("3000000000*sqrt(2)", #"3000000000\sqrt{2}"#)
        expect("2*3", #"2\times 3"#)
        expect("x*2", #"x\times 2"#)
        expect("2*x*3", #"2x\times 3"#)
    }

    func testFactorsThatStartWithADigitKeepTheMultiplicationSign() {
        expect("3*2**x", #"3\times 2^{x}"#)
        expect("2*2**x", #"2\times 2^{x}"#)
        expect("x**2*3", #"x^{2}\times 3"#)
    }

    func testDerivativeOutputs() {
        expect("cos(x)", #"\cos\left(x\right)"#)
        expect("log(x)", #"\ln\left(x\right)"#)
        expect("2*x/(1 + x**2)", #"\frac{2x}{1+x^{2}}"#)
        expect("2*x/(log(2)*(1 + x**2))", #"\frac{2x}{\ln\left(2\right)\left(1+x^{2}\right)}"#)
        expect("(1/90)*pi*cos((1/90)*x*pi)", #"\frac{1}{90}\pi\cos\left(\frac{1}{90}x\pi\right)"#)
        expect("(1/60)*x**2*pi*cos((1/180)*x**3*pi)", #"\frac{1}{60}x^{2}\pi\cos\left(\frac{1}{180}x^{3}\pi\right)"#)
        expect("(1/18)*x**9*pi*cos((1/180)*x**10*pi)", #"\frac{1}{18}x^{9}\pi\cos\left(\frac{1}{180}x^{10}\pi\right)"#)
    }

    func testParenthesesThatCarryMeaningAreKept() {
        expect("(-2)**2", #"\left(-2\right)^{2}"#)
        expect("2*(x + 1)", #"2\left(x+1\right)"#)
        expect("(x + 1)*2", #"\left(x+1\right)\times 2"#)
        expect("-(x + 1)", #"-\left(x+1\right)"#)
    }

    func testRedundantParenthesesAreDropped() {
        expect("(x + 1)/(x - 1)", #"\frac{x+1}{x-1}"#)
        expect("1/(1/2)", #"\frac{1}{\frac{1}{2}}"#)
        expect("x**(1/2)", #"x^{\frac{1}{2}}"#)
        expect("(1/2)*x", #"\frac{1}{2}x"#)
    }

    func testPowersAssociateToTheRight() {
        expect("x**2**3", #"x^{2^{3}}"#)
        expect("-x**2", #"-x^{2}"#)
    }

    func testNegativeCoefficientDerivativeKeepsItsStructure() {
        let output = ResultTypesetter.latex(for: "(-1/180)*pi*sin((1/180)*x*pi)")
        XCTAssertEqual(output?.hasSuffix(#"\pi\sin\left(\frac{1}{180}x\pi\right)"#), true, output ?? "nil")
        XCTAssertEqual(output?.contains("-"), true, output ?? "nil")
    }

    func testQuotientPlusNegativePowerKeepsItsStructure() {
        let output = ResultTypesetter.latex(for: "-2*x**2/(1 + x**2)**2 + (1 + x**2)**(-1)")
        XCTAssertEqual(output?.hasPrefix(#"-\frac{2x^{2}}{\left(1+x^{2}\right)^{2}}+"#), true, output ?? "nil")
        XCTAssertEqual(output?.contains(#"\left(1+x^{2}\right)^{"#), true, output ?? "nil")
    }

    func testTruncatedOrUnbalancedInputsReturnNil() {
        let inputs = ["   ", "(", ")", "()", "2)", "((2)", "sqrt(", "sqrt(2", "sqrt()", "√", "√(", "√(2",
                      "1/", "/2", "*", "**", "2**", "2×", "≈", "x =", "x = ", "x ≈ ", "x = 1,"]
        for input in inputs {
            expectNil(input)
        }
    }

    func testChineseMessagesReturnNil() {
        for input in ["无解", "无穷多解", "无穷多解（x ≠ 1）", "分母不能为零", "超出实数定义域", "x = 无解"] {
            expectNil(input)
        }
    }

    func testOtherAppResultsNeverLeakSourceSyntax() {
        let inputs = [
            "-1/5 + 2/5i", "-2 + 6i", "2 - i", "2i", "sqrt(2)i", "1000000000 + 1000000000i",
            "(5, 7, 9)", "(3/5, 4/5)", "(-2, 4, -1)", "(1/2*sqrt(2), 1/2*sqrt(2))",
            "x = 1/2，y = -1/2", "x = 1，y = 2，z = 3", "x ≈ 0.3333333333，y ≈ -0.1666666667",
            "x；x ≥ 0", "x + 1；x ≠ 1", "(x + 1)/(x - 1)；(x - 1) ≠ 0",
            "exp(x)", "(1 + x**2)**(-1)", "(-1/90)*pi*cos((1/90)*x*pi)",
            "180/(2×π)", "32400/(4×π^2)", "(1/π)×x", "x = -1/2*sqrt(2), 1/2*sqrt(2), 2",
            "≈1.5e30", "1.5e+30", "x ≈ 1.5e+30, 2", "2*(1/3)", "(1/2)**2", "3√2"
        ]
        for input in inputs {
            expectNilOrClean(input)
            if let output = ResultTypesetter.latex(for: input) {
                XCTAssertFalse(output.replacingOccurrences(of: "\\pi", with: "").contains("pi"), "\(input) -> \(output)")
            }
        }
    }

    func testDeeplyNestedInputsDoNotCrash() {
        expectNilOrClean(String(repeating: "(", count: 99) + "1" + String(repeating: ")", count: 99))
        expectNilOrClean(String(repeating: "sqrt(", count: 33) + "2" + String(repeating: ")", count: 33))
        expectNilOrClean(String(repeating: "√", count: 199) + "2")
        expectNilOrClean(String(repeating: "-", count: 199) + "1")
        expectNilOrClean("2" + String(repeating: "**2", count: 66))
        expectNilOrClean("1" + String(repeating: "/1", count: 99))
        expectNil(String(repeating: "(", count: 100) + "1" + String(repeating: ")", count: 99))
    }

    func testStrangeCharactersDoNotCrashOrLeak() {
        let inputs = ["１２３", "🧮", "1\u{301}", "\u{0}", "1\n2", "٣/٤", #"\frac{1}{2}"#, "{", "}", "1}{2",
                      "$x$", "x_1", "50%", "1&2", "#", "Ⅻ", "½", "2²", "\\"]
        for input in inputs {
            expectNilOrClean(input)
        }
    }

    func testRandomInputsAreEitherRejectedOrClean() {
        let tokens = ["0", "1", "7", "12", ".", "+", "-", "*", "**", "/", "(", ")", "√", "π", "≈", "×", "=", ",",
                      " ", "x", "y", "e+", "e-", "sqrt(", "pi", "log(", "tanh(", "cos(", "无", "，", "；", "^", "{", "}", "\\"]
        var generator = TypesetterRandom(state: 20261210)
        var failures: [String] = []
        for _ in 0..<4000 {
            var input = ""
            for _ in 0..<Int.random(in: 1...12, using: &generator) {
                input += tokens[Int.random(in: 0..<tokens.count, using: &generator)]
            }
            guard let output = ResultTypesetter.latex(for: input) else { continue }
            let problems = Self.problems(in: output)
            if !problems.isEmpty {
                failures.append("\(input.debugDescription) -> \(output.debugDescription) \(problems)")
            }
        }
        XCTAssertTrue(failures.isEmpty, "\(failures.count) bad outputs, first: \(failures.prefix(5))")
    }

    private func expect(_ input: String, _ expected: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(ResultTypesetter.latex(for: input), expected, "input: \(input)", file: file, line: line)
    }

    private func expectNil(_ input: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertNil(ResultTypesetter.latex(for: input), "input: \(input.prefix(60))", file: file, line: line)
    }

    private func expectNilOrClean(_ input: String, file: StaticString = #filePath, line: UInt = #line) {
        guard let output = ResultTypesetter.latex(for: input) else { return }
        let problems = Self.problems(in: output)
        XCTAssertTrue(problems.isEmpty, "input: \(input) output: \(output) problems: \(problems)", file: file, line: line)
    }

    private static func problems(in latex: String) -> [String] {
        var found: [String] = []
        if latex.isEmpty { found.append("empty output") }
        if latex.contains("*") { found.append("asterisk") }
        if latex.replacingOccurrences(of: "\\sqrt", with: "").contains("sqrt") { found.append("bare sqrt") }
        for symbol in ["√", "π", "≈", "×", "□"] where latex.contains(symbol) {
            found.append("raw \(symbol)")
        }
        if latex.unicodeScalars.contains(where: isChinese) { found.append("Chinese text") }
        if !hasBalancedBraces(latex) { found.append("unbalanced braces") }
        if latex.components(separatedBy: "\\left").count != latex.components(separatedBy: "\\right").count {
            found.append("unpaired left and right")
        }
        return found
    }

    private static func isChinese(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x2E80...0x9FFF, 0xF900...0xFAFF, 0xFF00...0xFFEF: return true
        default: return false
        }
    }

    private static func hasBalancedBraces(_ latex: String) -> Bool {
        var depth = 0
        var escaped = false
        for character in latex {
            if escaped {
                escaped = false
            } else if character == "\\" {
                escaped = true
            } else if character == "{" {
                depth += 1
            } else if character == "}" {
                depth -= 1
                if depth < 0 { return false }
            }
        }
        return depth == 0 && !escaped
    }
}

private struct TypesetterRandom: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}
